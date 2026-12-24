--!strict
-- MeleeService: server-authoritative sword hits. The client only names what it swung at.
-- Place at: ServerScriptService/Server/Services/MeleeService (Rojo: src/server/Services/MeleeService.luau)
-- Requires: RemoteHandler, Remotes and Cooldown. Pairs with templates/Melee.client.luau.
-- Setup: a Tool with a Handle and the attribute Melee = true. Optional number attributes on the Tool:
-- Damage, Range, Cooldown. Connect Remotes.Swing in one place only (this replaces Service.luau's demo).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local RemoteHandler = require(ServerScriptService.Server.RemoteHandler)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local DEFAULT_DAMAGE = 20
local DEFAULT_RANGE = 9
local DEFAULT_COOLDOWN = 0.5
local LAG_ALLOWANCE = 3 -- studs the target may have moved while the request travelled
local COOLDOWN_SLACK = 0.9 -- accept swings that arrive slightly early because of network jitter
local MIN_FACING_DOT = 0.2 -- about 78 degrees either side of where the attacker looks

type Weapon = { damage: number, range: number, cooldown: number }

local swings = Cooldown.new() :: Cooldown.Cooldown<Player>

local function numberAttribute(instance: Instance, name: string, fallback: number): number
	local value = instance:GetAttribute(name)
	return if typeof(value) == "number" then value else fallback
end

-- The server reads weapon stats from its own copy of the Tool, never from the request.
local function equippedWeapon(character: Model): Weapon?
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool or tool:GetAttribute("Melee") ~= true then
		return nil
	end
	return {
		damage = numberAttribute(tool, "Damage", DEFAULT_DAMAGE),
		range = numberAttribute(tool, "Range", DEFAULT_RANGE),
		cooldown = numberAttribute(tool, "Cooldown", DEFAULT_COOLDOWN),
	}
end

local function aliveParts(model: Model): (Humanoid?, BasePart?)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil, nil
	end
	return humanoid, root
end

local function isTeammate(player: Player, target: Model): boolean
	local other = Players:GetPlayerFromCharacter(target)
	return other ~= nil and not player.Neutral and not other.Neutral and other.Team == player.Team
end

local function canReach(character: Model, root: BasePart, target: Model, targetRoot: BasePart, range: number): boolean
	local offset = targetRoot.Position - root.Position
	if offset.Magnitude > range + LAG_ALLOWANCE then
		return false
	end
	local flat = offset * Vector3.new(1, 0, 1)
	if flat.Magnitude > 0.5 and root.CFrame.LookVector:Dot(flat.Unit) < MIN_FACING_DOT then
		return false
	end
	local params = RaycastParams.new()
	params.ExcludeInstances = { character, target }
	params.RespectCanCollide = true
	return workspace:Raycast(root.Position, offset, params) == nil -- no wall in between
end

local function validateTarget(target: unknown): Model?
	local instance = RemoteHandler.instanceUnder(target, "Model", workspace)
	return if instance then instance :: Model else nil
end

local function onSwing(player: Player, target: Model)
	local character = player.Character
	if not character or target == character then
		return
	end
	local weapon = equippedWeapon(character)
	local _, root = aliveParts(character)
	local humanoid, targetRoot = aliveParts(target)
	if not weapon or not root or not humanoid or not targetRoot or isTeammate(player, target) then
		return
	end
	if not canReach(character, root, target, targetRoot, weapon.range) then
		return
	end
	if not swings:try(player, weapon.cooldown * COOLDOWN_SLACK) then
		return
	end
	humanoid:SetAttribute("LastHitBy", player.UserId) -- read it in Humanoid.Died for kill credit
	humanoid:TakeDamage(weapon.damage) -- respects ForceField
end

local MeleeService = {}

function MeleeService.start()
	RemoteHandler.connect(Remotes.Swing, validateTarget, onSwing, { capacity = 5, refillPerSecond = 4 })
	Players.PlayerRemoving:Connect(function(player: Player)
		swings:clear(player)
	end)
end

return MeleeService
