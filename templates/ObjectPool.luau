--!strict
-- ObjectPool: reuse short-lived objects (bullets, effects, damage numbers) instead of recreating them.
-- Place at: ReplicatedStorage/Shared/ObjectPool (Rojo: src/shared/ObjectPool.luau)
--
-- Usage:
--   local bullets = ObjectPool.new({
--       create = function() return bulletTemplate:Clone() end,
--       reset = function(part) part.Parent = nil end,
--       dispose = function(part) part:Destroy() end,
--   })
--   local bullet = bullets:take()
--   bullet.Parent = workspace
--   bullets:give(bullet)

export type Options<T> = {
	create: () -> T,
	reset: ((item: T) -> ())?, -- runs on every give
	dispose: ((item: T) -> ())?, -- runs on items the pool will not keep
	maxIdle: number?, -- default 100
}

export type ObjectPool<T> = {
	take: (self: ObjectPool<T>) -> T,
	give: (self: ObjectPool<T>, item: T) -> (),
	prewarm: (self: ObjectPool<T>, count: number) -> (),
	destroy: (self: ObjectPool<T>) -> (),
}

local DEFAULT_MAX_IDLE = 100

local ObjectPool = {}

type State = {
	idle: { any },
	isIdle: { [any]: boolean },
	maxIdle: number,
	dispose: ((item: any) -> ())?,
	destroyed: boolean,
}

local function discard(state: State, item: any)
	if state.dispose then
		state.dispose(item)
	end
end

local function keep(state: State, item: any)
	if state.destroyed or #state.idle >= state.maxIdle then
		discard(state, item)
	else
		table.insert(state.idle, item)
		state.isIdle[item] = true
	end
end

function ObjectPool.new<T>(options: Options<T>): ObjectPool<T>
	local state: State = {
		idle = {},
		isIdle = {},
		maxIdle = options.maxIdle or DEFAULT_MAX_IDLE,
		dispose = options.dispose :: any,
		destroyed = false,
	}
	local pool = {}

	function pool.take(_self: any): any
		local item = table.remove(state.idle)
		if item == nil then
			return options.create()
		end
		state.isIdle[item] = nil
		return item
	end

	-- Giving the same item twice is ignored, so it can never be handed to two users at once.
	function pool.give(_self: any, item: any)
		if state.isIdle[item] then
			return
		end
		if options.reset then
			options.reset(item)
		end
		keep(state, item)
	end

	function pool.prewarm(_self: any, count: number)
		for _ = #state.idle + 1, math.min(count, state.maxIdle) do
			keep(state, options.create())
		end
	end

	function pool.destroy(_self: any)
		state.destroyed = true
		for _, item in state.idle do
			discard(state, item)
		end
		table.clear(state.idle)
		table.clear(state.isIdle)
	end

	return (pool :: any) :: ObjectPool<T>
end

return ObjectPool
