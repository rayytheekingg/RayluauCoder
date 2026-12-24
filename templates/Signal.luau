--!strict
-- Signal: a typed event for Luau code, without creating a BindableEvent.
-- Place at: ReplicatedStorage/Shared/Signal (Rojo: src/shared/Signal.luau)
--
-- Usage:
--   local died = Signal.new() :: Signal.Signal<Player, number>
--   local connection = died:Connect(function(player, damage) end)
--   died:Fire(player, 25)
--   connection:Disconnect()
--
-- Arguments are passed by reference (a BindableEvent would copy tables). Each handler runs in its
-- own thread, in connection order, so one that errors or yields never blocks the others.

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal<T...> = {
	Connect: (self: Signal<T...>, handler: (T...) -> ()) -> Connection,
	Once: (self: Signal<T...>, handler: (T...) -> ()) -> Connection,
	Wait: (self: Signal<T...>) -> T...,
	Fire: (self: Signal<T...>, T...) -> (),
	DisconnectAll: (self: Signal<T...>) -> (),
}

type Entry = {
	handler: (...any) -> (),
	once: boolean,
	connection: Connection,
}

local Signal = {}

local function connect(entries: { Entry }, handler: (...any) -> (), once: boolean): Connection
	local connection = { Connected = true } :: any
	local entry: Entry = { handler = handler, once = once, connection = connection }
	connection.Disconnect = function()
		local index = table.find(entries, entry)
		if index then
			table.remove(entries, index)
		end
		connection.Connected = false
	end
	table.insert(entries, entry)
	return connection
end

local function fire(entries: { Entry }, ...: any)
	-- Iterate over a copy so handlers can connect and disconnect while the signal is firing.
	for _, entry in table.clone(entries) do
		if entry.connection.Connected then
			if entry.once then
				entry.connection:Disconnect()
			end
			task.spawn(entry.handler, ...)
		end
	end
end

--[=[
	Creates a signal. Cast the result to say what it carries: Signal.new() :: Signal.Signal<number>
]=]
function Signal.new<T...>(): Signal<T...>
	local entries: { Entry } = {}
	local signal = {}

	function signal.Connect(_self: any, handler: (...any) -> ()): Connection
		return connect(entries, handler, false)
	end

	function signal.Once(_self: any, handler: (...any) -> ()): Connection
		return connect(entries, handler, true)
	end

	function signal.Wait(_self: any): ...any
		local thread = coroutine.running()
		connect(entries, function(...)
			task.spawn(thread, ...)
		end, true)
		return coroutine.yield()
	end

	function signal.Fire(_self: any, ...: any)
		fire(entries, ...)
	end

	function signal.DisconnectAll(_self: any)
		for _, entry in entries do
			entry.connection.Connected = false
		end
		table.clear(entries)
	end

	return (signal :: any) :: Signal<T...>
end

return Signal
