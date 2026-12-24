--!strict
-- GamePassService: checks pass ownership, remembers it, and applies perks on join, respawn and purchase.
-- Place at: ServerScriptService/Server/Services/GamePassService (Rojo: src/server/Services/GamePassService.luau)
-- Requires: Retry. Clients read player:GetAttribute("Pass_Vip") and prompt with
-- MarketplaceService:PromptGamePassPurchase(player, passId).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Retry = require(ReplicatedStorage.Shared.Retry)

type Pass = {
	name: string,
	onCharacter: ((player: Player, character: Model) -> ())?, -- runs on every spawn
}

local VIP_WALK_SPEED = 20

-- Pass ID -> perk. Replace the example ID with a real pass ID.
local PASSES: { [number]: Pass } = {
	[1111111] = {
		name = "Vip",
		onCharacter = function(_player: Player, character: Model)
			local humanoid = character:WaitForChild("Humanoid", 10)
			if humanoid and humanoid:IsA("Humanoid") then
				humanoid.WalkSpeed = VIP_WALK_SPEED
			end
		end,
	},
}

local owned: { [Player]: { [number]: boolean } } = {}

local function applyPerk(player: Player, pass: Pass)
	local character = player.Character
	if pass.onCharacter and character then
		task.spawn(pass.onCharacter, player, character)
	end
end

local function grant(player: Player, passId: number)
	local passes = owned[player]
	local pass = PASSES[passId]
	if not passes or not pass or passes[passId] then
		return
	end
	passes[passId] = true
	player:SetAttribute(`Pass_{pass.name}`, true)
	applyPerk(player, pass)
end

local function onPlayerAdded(player: Player)
	owned[player] = {}
	player.CharacterAdded:Connect(function()
		local passes = owned[player]
		if passes then
			for passId in passes do
				applyPerk(player, PASSES[passId])
			end
		end
	end)
	for passId in PASSES do
		local ok, has = Retry.call(`pass {passId} for {player.UserId}`, function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if ok and has then
			grant(player, passId)
		end
	end
end

local GamePassService = {}

function GamePassService.owns(player: Player, passId: number): boolean
	local passes = owned[player]
	return passes ~= nil and passes[passId] == true
end

function GamePassService.start()
	-- UserOwnsGamePassAsync can still say false right after a purchase, so trust this event.
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased then
			grant(player, passId)
		end
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		owned[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return GamePassService
