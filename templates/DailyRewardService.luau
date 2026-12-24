--!strict
-- DailyRewardService: one reward per UTC day with a streak, decided entirely on the server.
-- Place at: ServerScriptService/Server/Services/DailyRewardService
--           (Rojo: src/server/Services/DailyRewardService.luau)
-- Requires: PlayerData (same folder), RemoteHandler, Remotes and DailyStreak.
-- Client: Remotes.ClaimDaily:FireServer(), then show the Remotes.Notify message.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DailyStreak = require(ReplicatedStorage.Shared.DailyStreak)
local PlayerData = require(script.Parent.PlayerData)
local RemoteHandler = require(ServerScriptService.Server.RemoteHandler)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local function noArguments(): boolean?
	return true
end

local function onClaim(player: Player)
	local profile = PlayerData.get(player)
	if not profile then
		Remotes.Notify:FireClient(player, "error", "Your data is still loading.")
		return
	end
	local today = DailyStreak.dayNumber(os.time())
	local allowed, streak = DailyStreak.claim(profile.dailyLastDay, profile.dailyStreak, today)
	if not allowed then
		Remotes.Notify:FireClient(player, "error", "Come back tomorrow for your next reward.")
		return
	end
	local coins = DailyStreak.reward(streak)
	profile.dailyLastDay = today
	profile.dailyStreak = streak
	profile.coins += coins
	Remotes.Notify:FireClient(player, "success", `Day {streak}: +{coins} coins!`)
end

local DailyRewardService = {}

function DailyRewardService.start()
	RemoteHandler.connect(Remotes.ClaimDaily, noArguments, onClaim, { capacity = 2, refillPerSecond = 0.2 })
end

return DailyRewardService
