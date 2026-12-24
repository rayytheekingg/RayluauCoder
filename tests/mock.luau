-- Fake Roblox runtime for behaviour tests: virtual clock, task scheduler, signals and a few services.
local realTypeof = typeof or type
local mock = {}
local kinds: { [any]: string } = setmetatable({}, { __mode = "k" }) :: any -- what mocks pretend to be
local now, sequence = 0, 0
local queue: { { at: number, order: number, thread: thread, args: { any } } } = {}

local function schedule(at: number, thread: thread, args: { any })
	sequence += 1
	table.insert(queue, { at = at, order = sequence, thread = thread, args = args })
end

local function resume(thread: thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		error(`{err}\n{debug.traceback(thread)}`, 0)
	end
end

local task = {}
function task.spawn(target, ...)
	local thread = if type(target) == "thread" then target else coroutine.create(target)
	resume(thread, ...)
	return thread
end
function task.defer(target, ...)
	local thread = coroutine.create(target)
	schedule(now, thread, { ... })
	return thread
end
function task.delay(seconds: number, target, ...)
	local thread = coroutine.create(target)
	schedule(now + seconds, thread, { ... })
	return thread
end
function task.wait(seconds: number?)
	local start = now
	schedule(now + (seconds or 0), coroutine.running(), {})
	coroutine.yield()
	return now - start
end
function task.cancel(thread: thread)
	for index = #queue, 1, -1 do
		if queue[index].thread == thread then
			table.remove(queue, index)
		end
	end
end

-- Advances virtual time by `seconds`, running everything that becomes due.
function mock.advance(seconds: number)
	local target = now + seconds
	while true do
		local best: number? = nil
		for index, item in queue do
			local current = best and queue[best]
			if item.at <= target and (not current or item.at < current.at or (item.at == current.at and item.order < current.order)) then
				best = index
			end
		end
		if not best then
			break
		end
		local item = table.remove(queue, best) :: any
		now = item.at
		if coroutine.status(item.thread) == "suspended" then
			resume(item.thread, table.unpack(item.args))
		end
	end
	now = target
end

function mock.signal()
	local handlers: { { callback: any, once: boolean } } = {}
	local signal = {}
	local function connect(callback, once)
		local entry = { callback = callback, once = once }
		table.insert(handlers, entry)
		local connection = {
			Disconnect = function()
				local index = table.find(handlers, entry)
				if index then
					table.remove(handlers, index)
				end
			end,
		}
		kinds[connection] = "RBXScriptConnection"
		return connection
	end
	function signal:Connect(callback)
		return connect(callback, false)
	end
	function signal:Once(callback)
		return connect(callback, true)
	end
	function signal:Fire(...)
		for _, entry in table.clone(handlers) do
			if entry.once then
				table.remove(handlers, table.find(handlers, entry) :: number)
			end
			task.spawn(entry.callback, ...)
		end
	end
	return signal
end

-- Just enough of an Instance: properties are plain fields, plus attributes and a BindableEvent.
function mock.instance(className: string)
	local attributes: { [string]: any } = {}
	local instance = { ClassName = className } :: any
	function instance:SetAttribute(name: string, value: any)
		attributes[name] = value
	end
	function instance:GetAttribute(name: string)
		return attributes[name]
	end
	function instance:GetAttributes()
		return table.clone(attributes)
	end
	if className == "BindableEvent" then
		local signal = mock.signal()
		instance.Event = signal
		function instance:Fire(...)
			signal:Fire(...)
		end
	end
	kinds[instance] = "Instance"
	return instance
end

local function collectionService()
	local tagged: { [string]: { any } } = {}
	local added: { [string]: any } = {}
	local removed: { [string]: any } = {}
	local service = {}
	function service:GetTagged(tag: string)
		return table.clone(tagged[tag] or {})
	end
	function service:GetInstanceAddedSignal(tag: string)
		added[tag] = added[tag] or mock.signal()
		return added[tag]
	end
	function service:GetInstanceRemovedSignal(tag: string)
		removed[tag] = removed[tag] or mock.signal()
		return removed[tag]
	end
	function service:AddTag(instance: any, tag: string)
		tagged[tag] = tagged[tag] or {}
		if not table.find(tagged[tag], instance) then
			table.insert(tagged[tag], instance)
			service:GetInstanceAddedSignal(tag):Fire(instance)
		end
	end
	function service:RemoveTag(instance: any, tag: string)
		local index = table.find(tagged[tag] or {}, instance)
		if index then
			table.remove(tagged[tag], index)
			service:GetInstanceRemovedSignal(tag):Fire(instance)
		end
	end
	return service
end

-- Datatypes the templates construct at load time. Colors are just their hex text.
Color3 = {
	fromHex = function(hex: string)
		return "#" .. hex
	end,
	new = function()
		return "#000000"
	end,
}
UDim = {
	new = function(scale: number, offset: number)
		return { scale, offset }
	end,
}
UDim2 = {
	fromOffset = function(x: number, y: number)
		return { x, y }
	end,
}
Font = {
	fromEnum = function(item: any)
		return item
	end,
}

local function anyEnum(path: string): any
	return setmetatable({}, {
		__index = function(self, key: string)
			local child = anyEnum(`{path}.{key}`)
			rawset(self, key, child)
			return child
		end,
		__tostring = function()
			return path
		end,
	})
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value do
		copy[key] = deepCopy(child)
	end
	return copy
end

-- UpdateAsync calls on one key run one at a time, each with a latency before and after the callback.
function mock.dataStore(latency: number)
	local data: { [string]: any } = {}
	local busy: { [string]: boolean } = {}
	local store = { data = data }
	function store:UpdateAsync(key: string, transform)
		while busy[key] do
			task.wait(0.01)
		end
		busy[key] = true
		task.wait(latency)
		-- Roblox serialises the value as soon as the callback returns, so later mutations are not saved.
		local result = deepCopy(transform(deepCopy(data[key])))
		if result ~= nil then
			task.wait(latency)
			data[key] = result
		end
		busy[key] = false
		return deepCopy(result)
	end
	return store
end

-- Builds the environment handed to each loaded template.
function mock.world(options: { latency: number?, jobId: string? }?)
	local opts = options or {}
	local warnings: { string } = {}
	local players = { PlayerAdded = mock.signal(), PlayerRemoving = mock.signal(), list = {} :: { any } }
	function players:GetPlayers()
		return table.clone(self.list)
	end
	function players:GetPlayerByUserId(userId: number)
		for _, player in self.list do
			if player.UserId == userId then
				return player
			end
		end
		return nil
	end

	local store = mock.dataStore(opts.latency or 0.1)
	local services: { [string]: any } = {
		Players = players,
		DataStoreService = {
			GetDataStore = function()
				return store
			end,
		},
		HttpService = {
			GenerateGUID = function()
				return "guid"
			end,
		},
		MarketplaceService = {},
		CollectionService = collectionService(),
		ReplicatedStorage = {},
		RunService = {
			IsServer = function()
				return true
			end,
			IsStudio = function()
				return false
			end,
		},
	}

	local closeCallbacks: { () -> () } = {}
	local game = { JobId = opts.jobId or "server-a" }
	function game:GetService(name: string)
		return assert(services[name], `mock has no service {name}`)
	end
	function game:BindToClose(callback: () -> ())
		table.insert(closeCallbacks, callback)
	end

	local env = {
		game = game,
		workspace = {},
		script = { Parent = {} },
		require = function(module: any)
			return module
		end,
		task = task,
		os = {
			clock = function()
				return now
			end,
			time = function()
				return 1_000_000 + math.floor(now)
			end,
		},
		warn = function(...)
			table.insert(warnings, tostring((...)))
		end,
		Instance = { new = mock.instance },
		Enum = anyEnum("Enum"),
		typeof = function(value: any): string
			return kinds[value] or realTypeof(value)
		end,
		-- test handles
		services = services,
		players = players,
		store = store,
		warnings = warnings,
	}

	env.Enum.ProductPurchaseDecision = { NotProcessedYet = "NotProcessedYet", PurchaseGranted = "PurchaseGranted" }

	function env.join(userId: number)
		local player = { UserId = userId, Parent = players, kicked = nil :: string? }
		function player:Kick(message: string)
			self.kicked = message
		end
		table.insert(players.list, player)
		players.PlayerAdded:Fire(player)
		return player
	end
	function env.leave(player: any)
		players.PlayerRemoving:Fire(player)
		table.remove(players.list, table.find(players.list, player) :: number)
		player.Parent = nil
	end
	function env.shutdown()
		for _, callback in closeCallbacks do
			task.spawn(callback)
		end
	end
	return env
end

local function check(condition: any, message: string)
	if not condition then
		error(`check failed: {message}`, 2)
	end
end
