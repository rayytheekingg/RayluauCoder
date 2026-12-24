--!strict
-- NpcChaser: every model tagged "Chaser" hunts the nearest player, pathfinding around walls.
-- Place at: ServerScriptService/Server/Services/NpcChaser (Rojo: src/server/Services/NpcChaser.luau)
-- Requires: TagBinder and Cleaner.
-- Setup: an unanchored rig with a Humanoid and HumanoidRootPart, tagged "Chaser".
-- Optional number attributes on the model: AggroRange, AttackDamage.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TagBinder = require(ReplicatedStorage.Shared.TagBinder)

local TAG = "Chaser"
local THINK_SECONDS = 0.25
local DEFAULT_AGGRO_RANGE = 60
local DEFAULT_DAMAGE = 10
local ATTACK_RANGE = 5
local ATTACK_COOLDOWN = 1.2

local function numberAttribute(instance: Instance, name: string, fallback: number): number
	local value = instance:GetAttribute(name)
	return if typeof(value) == "number" then value else fallback
end

local function nearestPlayer(origin: Vector3, range: number): (Humanoid?, BasePart?)
	local bestHumanoid: Humanoid? = nil
	local bestRoot: BasePart? = nil
	local bestDistance = range
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
			local distance = (root.Position - origin).Magnitude
			if distance <= bestDistance then
				bestHumanoid, bestRoot, bestDistance = humanoid, root, distance
			end
		end
	end
	return bestHumanoid, bestRoot
end

local function canSee(model: Model, from: BasePart, target: BasePart): boolean
	local params = RaycastParams.new()
	params.ExcludeInstances = { model }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(from.Position, target.Position - from.Position, params)
	return hit == nil or hit.Instance:IsDescendantOf(target.Parent :: Instance)
end

-- Walk straight when the way is clear; only pay for a path when something is in the way.
local function moveToward(model: Model, humanoid: Humanoid, root: BasePart, target: BasePart)
	if canSee(model, root, target) then
		humanoid:MoveTo(target.Position)
		return
	end
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
	local ok = pcall(function()
		path:ComputeAsync(root.Position, target.Position)
	end)
	if not ok or path.Status ~= Enum.PathStatus.Success then
		return
	end
	local nextPoint = path:GetWaypoints()[2] -- the first waypoint is where we already are
	if nextPoint then
		if nextPoint.Action == Enum.PathWaypointAction.Jump then
			humanoid.Jump = true
		end
		humanoid:MoveTo(nextPoint.Position)
	end
end

local function think(model: Model, humanoid: Humanoid, root: BasePart)
	local nextAttackAt = 0
	while humanoid.Health > 0 and model:IsDescendantOf(workspace) do
		local range = numberAttribute(model, "AggroRange", DEFAULT_AGGRO_RANGE)
		local prey, preyRoot = nearestPlayer(root.Position, range)
		if prey and preyRoot then
			if (preyRoot.Position - root.Position).Magnitude > ATTACK_RANGE then
				moveToward(model, humanoid, root, preyRoot)
			elseif os.clock() >= nextAttackAt then
				nextAttackAt = os.clock() + ATTACK_COOLDOWN
				prey:TakeDamage(numberAttribute(model, "AttackDamage", DEFAULT_DAMAGE))
			end
		end
		task.wait(THINK_SECONDS)
	end
end

local NpcChaser = {}

function NpcChaser.start()
	TagBinder.bind(TAG, function(instance, cleaner)
		if not instance:IsA("Model") or not instance:IsDescendantOf(workspace) then
			return -- tagged templates kept in ServerStorage wake up when they are cloned into the workspace
		end
		local humanoid = instance:FindFirstChildOfClass("Humanoid")
		local root = instance:FindFirstChild("HumanoidRootPart")
		if not humanoid or not root or not root:IsA("BasePart") or root.Anchored then
			warn(`[NpcChaser] {instance:GetFullName()} needs a Humanoid and an unanchored HumanoidRootPart`)
			return
		end
		root:SetNetworkOwner(nil) -- the server simulates it, so it does not stutter near players
		cleaner:add(task.spawn(think, instance, humanoid, root))
	end)
end

return NpcChaser
