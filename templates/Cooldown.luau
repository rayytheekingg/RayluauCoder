--!strict
-- Cooldown: per-key cooldowns (per player, per ability). The server copy is the one that counts.
-- Place at: ReplicatedStorage/Shared/Cooldown (Rojo: src/shared/Cooldown.luau)
--
-- Usage:
--   local swings = Cooldown.new() :: Cooldown.Cooldown<Player>
--   if not swings:try(player, 0.6) then
--       return
--   end
--   Players.PlayerRemoving:Connect(function(player)
--       swings:clear(player)
--   end)

export type Cooldown<K> = {
	try: (self: Cooldown<K>, key: K, duration: number) -> boolean,
	remaining: (self: Cooldown<K>, key: K) -> number,
	clear: (self: Cooldown<K>, key: K) -> (),
}

local Cooldown = {}

--[=[
	Creates a cooldown set. `clock` defaults to os.clock; pass another one for tests.
]=]
function Cooldown.new<K>(clock: (() -> number)?): Cooldown<K>
	local now = clock or os.clock
	local readyAt: { [any]: number } = {}

	local cooldown = {}

	-- Returns true and starts the cooldown if `key` is ready.
	function cooldown.try(_self: any, key: any, duration: number): boolean
		local current = now()
		local ready = readyAt[key]
		if ready and current < ready then
			return false
		end
		readyAt[key] = current + duration
		return true
	end

	-- Seconds until `key` is ready, or 0.
	function cooldown.remaining(_self: any, key: any): number
		return math.max((readyAt[key] or 0) - now(), 0)
	end

	function cooldown.clear(_self: any, key: any)
		readyAt[key] = nil
	end

	return (cooldown :: any) :: Cooldown<K>
end

return Cooldown
