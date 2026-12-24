--!strict
-- TagBinder: run setup code for every instance with a CollectionService tag, and clean it up after.
-- Place at: ReplicatedStorage/Shared/TagBinder (Rojo: src/shared/TagBinder.luau)
-- Requires: Cleaner in the same folder.
--
-- One script drives every door, coin or lava brick, including ones added or streamed in later.
--
-- Usage:
--   TagBinder.bind("SpinningCoin", function(coin, cleaner)
--       cleaner:connect(RunService.PostSimulation, function(deltaTime)
--           (coin :: BasePart).CFrame *= CFrame.Angles(0, deltaTime, 0)
--       end)
--   end)

local CollectionService = game:GetService("CollectionService")

local Cleaner = require(script.Parent.Cleaner)

export type Setup = (instance: Instance, cleaner: Cleaner.Cleaner) -> ()

local TagBinder = {}

--[=[
	Calls `setup` for every current and future instance tagged `tag`. The cleaner is destroyed when
	the instance loses the tag or leaves the game. Returns a function that unbinds everything.
]=]
function TagBinder.bind(tag: string, setup: Setup): () -> ()
	local active: { [Instance]: Cleaner.Cleaner } = {}
	local binding = Cleaner.new()

	local function add(instance: Instance)
		if active[instance] then
			return
		end
		local cleaner = Cleaner.new()
		active[instance] = cleaner
		task.spawn(setup, instance, cleaner)
	end

	local function remove(instance: Instance)
		local cleaner = active[instance]
		if cleaner then
			active[instance] = nil
			cleaner:destroy()
		end
	end

	binding:connect(CollectionService:GetInstanceAddedSignal(tag), add)
	binding:connect(CollectionService:GetInstanceRemovedSignal(tag), remove)
	for _, instance in CollectionService:GetTagged(tag) do
		add(instance)
	end

	return function()
		binding:destroy()
		for instance in active do
			remove(instance)
		end
	end
end

return TagBinder
