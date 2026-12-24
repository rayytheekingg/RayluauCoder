--!strict
-- StateMachine: named states with an explicit list of allowed moves, for rounds, doors, NPCs.
-- Place at: ReplicatedStorage/Shared/StateMachine (Rojo: src/shared/StateMachine.luau)
-- Requires: Signal in the same folder.
--
-- Usage:
--   local round = StateMachine.new("Waiting", {
--       Waiting = { "Intermission" },
--       Intermission = { "Playing", "Waiting" },
--       Playing = { "Results" },
--       Results = { "Waiting" },
--   })
--   round.changed:Connect(function(to, from) end)
--   round:go("Intermission")

local Signal = require(script.Parent.Signal)

export type Transitions = { [string]: { string } }

export type StateMachine = {
	changed: Signal.Signal<string, string>, -- (new state, previous state)
	get: (self: StateMachine) -> string,
	can: (self: StateMachine, to: string) -> boolean,
	go: (self: StateMachine, to: string) -> boolean,
}

local StateMachine = {}

--[=[
	Creates a machine in `initial`. Every state named in `transitions` must have its own entry.
]=]
function StateMachine.new(initial: string, transitions: Transitions): StateMachine
	assert(transitions[initial], `StateMachine: unknown initial state {initial}`)
	for from, targets in transitions do
		for _, to in targets do
			assert(transitions[to], `StateMachine: {from} leads to {to}, which has no entry`)
		end
	end

	local current = initial
	local changed = Signal.new() :: Signal.Signal<string, string>
	local machine = { changed = changed }

	function machine.get(_self: any): string
		return current
	end

	function machine.can(_self: any, to: string): boolean
		return table.find(transitions[current], to) ~= nil
	end

	-- Moves to `to` if allowed and returns whether it moved.
	function machine.go(self: any, to: string): boolean
		if not machine.can(self, to) then
			return false
		end
		local previous = current
		current = to
		changed:Fire(to, previous)
		return true
	end

	return (machine :: any) :: StateMachine
end

return StateMachine
