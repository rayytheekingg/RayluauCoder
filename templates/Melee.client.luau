--!strict
-- Melee client: when a melee Tool is activated, picks the best target in front and tells the server.
-- Place at: StarterPlayer/StarterPlayerScripts/Melee (LocalScript) (Rojo: src/client/Melee.client.luau)
-- Requires: Remotes. The server (MeleeService) decides whether the hit counts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local DEFAULT_RANGE = 9
local DEFAULT_COOLDOWN = 0.5
local MIN_FACING_DOT = 0.2

local player = Players.LocalPlayer
local nextSwingAt = 0
local bound: { [Tool]: boolean } = {}

local function numberAttribute(instance: Instance, name: string, fallback: number): number
	local value = instance:GetAttribute(name)
	return if typeof(value) == "number" then value else fallback
end

local function findTarget(character: Model, root: BasePart, range: number): Model?
	local params = OverlapParams.new()
	params.ExcludeInstances = { character }

	local best: Model? = nil
	local bestDistance = math.huge
	for _, part in workspace:GetPartBoundsInRadius(root.Position, range, params) do
		local model = part:FindFirstAncestorOfClass("Model")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		if model and humanoid and humanoid.Health > 0 then
			local offset = (model:GetPivot().Position - root.Position) * Vector3.new(1, 0, 1)
			local inFront = offset.Magnitude < 0.5 or root.CFrame.LookVector:Dot(offset.Unit) >= MIN_FACING_DOT
			if inFront and offset.Magnitude < bestDistance then
				best, bestDistance = model, offset.Magnitude
			end
		end
	end
	return best
end

local function swing(tool: Tool)
	local now = os.clock()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if now < nextSwingAt or not character or not root or not root:IsA("BasePart") then
		return
	end
	nextSwingAt = now + numberAttribute(tool, "Cooldown", DEFAULT_COOLDOWN)
	-- Play the swing animation and sound here, so the attack feels instant.
	local target = findTarget(character, root, numberAttribute(tool, "Range", DEFAULT_RANGE))
	if target then
		Remotes.Swing:FireServer(target)
	end
end

local function bindTool(child: Instance)
	if not child:IsA("Tool") or child:GetAttribute("Melee") ~= true or bound[child] then
		return
	end
	local tool: Tool = child
	bound[tool] = true
	tool.Activated:Connect(function()
		swing(tool)
	end)
	tool.Destroying:Connect(function()
		bound[tool] = nil
	end)
end

local function onCharacter(character: Model)
	character.ChildAdded:Connect(bindTool)
	for _, child in character:GetChildren() do
		bindTool(child)
	end
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	onCharacter(player.Character)
end
