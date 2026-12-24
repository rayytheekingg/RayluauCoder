--!strict
-- Leaderboard: in-game leaderstats for coins, plus an all-time top list from an OrderedDataStore.
-- Place at: ServerScriptService/Server/Services/Leaderboard (Rojo: src/server/Services/Leaderboard.luau)
-- Requires: PlayerData (same folder) and Retry.
-- Clients read the top list: HttpService:JSONDecode(ReplicatedStorage.TopCoins.Value)

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerData = require(script.Parent.PlayerData)
local Retry = require(ReplicatedStorage.Shared.Retry)

local STORE_NAME = "TopCoins_v1"
local TOP_SIZE = 10
local STATS_SECONDS = 1
local PUBLISH_SECONDS = 120 -- ordered stores have small request budgets

type Row = { userId: number, name: string, coins: number }

local store = DataStoreService:GetOrderedDataStore(STORE_NAME)
local latest: { [number]: number } = {} -- coins last seen per player, still known after they leave
local written: { [number]: number } = {}
local names: { [number]: string } = {}

local function leaderstats(player: Player): Instance
	local existing = player:FindFirstChild("leaderstats")
	if existing then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats" -- this exact name shows up in the player list
	folder.Parent = player
	return folder
end

local function coinsValue(player: Player): IntValue
	local folder = leaderstats(player)
	local existing = folder:FindFirstChild("Coins")
	if existing and existing:IsA("IntValue") then
		return existing
	end
	local value = Instance.new("IntValue")
	value.Name = "Coins"
	value.Parent = folder
	return value
end

local function updateStats()
	for _, player in Players:GetPlayers() do
		local profile = PlayerData.get(player)
		if profile then
			coinsValue(player).Value = profile.coins
			latest[player.UserId] = math.max(math.floor(profile.coins), 0) -- ordered values: whole, not negative
		end
	end
end

local function writeScore(userId: number)
	local coins = latest[userId]
	if not coins or written[userId] == coins then
		return
	end
	-- SetAsync is fine here: this is a derived copy, and PlayerData stays the real record.
	local ok = Retry.call(`leaderboard write {userId}`, function()
		store:SetAsync(tostring(userId), coins)
		return true
	end, { attempts = 2 })
	if ok then
		written[userId] = coins
	end
end

local function onPlayerRemoving(player: Player)
	writeScore(player.UserId)
	latest[player.UserId] = nil
	written[player.UserId] = nil
end

local function nameOf(userId: number): string
	if not names[userId] then
		local ok, name = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		if not ok then
			return `User {userId}`
		end
		names[userId] = name
	end
	return names[userId]
end

local function readTop(): { Row }?
	local ok, page = Retry.call("leaderboard read", function()
		return store:GetSortedAsync(false, TOP_SIZE):GetCurrentPage()
	end, { attempts = 2 })
	if not ok or not page then
		return nil
	end
	local rows: { Row } = {}
	for _, entry in page :: { any } do
		local userId = tonumber(entry.key)
		if userId then
			table.insert(rows, { userId = userId, name = nameOf(userId), coins = entry.value })
		end
	end
	return rows
end

local Leaderboard = {}

function Leaderboard.start()
	local topValue = Instance.new("StringValue")
	topValue.Name = "TopCoins"
	topValue.Value = "[]"
	topValue.Parent = ReplicatedStorage

	task.spawn(function()
		while true do
			updateStats()
			task.wait(STATS_SECONDS)
		end
	end)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	task.spawn(function()
		while true do
			for userId in table.clone(latest) do -- a copy: players join and leave while this yields
				writeScore(userId)
			end
			local rows = readTop()
			if rows then
				topValue.Value = HttpService:JSONEncode(rows)
			end
			task.wait(PUBLISH_SECONDS)
		end
	end)
end

return Leaderboard
