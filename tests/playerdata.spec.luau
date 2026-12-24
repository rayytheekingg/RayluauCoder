--@load PlayerData=templates/PlayerData.luau
--@load ProcessReceipt=templates/ProcessReceipt.luau

local function setup()
	local env = mock.world({ latency = 0.1 })
	local PlayerData = __load_PlayerData(env)
	env.script.Parent.PlayerData = PlayerData
	local ProcessReceipt = __load_ProcessReceipt(env)
	PlayerData.start()
	ProcessReceipt.start()
	local player = env.join(7)
	mock.advance(1)
	return env, PlayerData, player
end

local function receipt(env, purchaseId: string, out: { string })
	env.task.spawn(function()
		local process = env.services.MarketplaceService.ProcessReceipt
		table.insert(out, process({ PlayerId = 7, ProductId = 1111111111, PurchaseId = purchaseId }))
	end)
end

do -- a normal purchase is granted once and saved
	local env, PlayerData, player = setup()
	local results = {}
	receipt(env, "a", results)
	mock.advance(1)
	receipt(env, "a", results)
	mock.advance(1)
	check(results[1] == "PurchaseGranted" and results[2] == "PurchaseGranted", "both deliveries are acknowledged")
	check(PlayerData.get(player).coins == 100, "coins granted exactly once")
	check(env.store.data["7"].data.coins == 100, "grant persisted")
end

do -- a receipt that lands while the shutdown save is in flight must never be acknowledged unless saved
	local env = setup()
	local results = {}
	env.shutdown()
	mock.advance(0.15) -- the release save has already serialised the profile
	receipt(env, "b", results)
	mock.advance(3)
	local saved = env.store.data["7"].data
	if results[1] == "PurchaseGranted" then
		check(saved.coins == 100, "PurchaseGranted was returned but the coins were never saved")
	end
	check(env.store.data["7"].lockJobId == nil, "lock released")
end

do -- leaving during shutdown saves twice without a false lost-lock warning
	local env, _, player = setup()
	env.shutdown()
	env.leave(player)
	mock.advance(3)
	for _, message in env.warnings do
		check(not string.find(message, "lost session lock"), `unexpected warning: {message}`)
	end
	check(env.store.data["7"].lockJobId == nil, "lock released")
end

do -- a lock stolen by another server is never overwritten
	local env, PlayerData, player = setup()
	env.store.data["7"].lockJobId = "server-b"
	env.task.spawn(PlayerData.saveNow, player)
	mock.advance(1)
	check(env.store.data["7"].lockJobId == "server-b", "other server keeps the lock")
	check(player.kicked ~= nil, "player is asked to rejoin")
end

do -- a purchase queued behind a save that discovers a lost lock must not be acknowledged
	local env = setup()
	local results = {}
	env.store.data["7"].lockJobId = "server-b"
	receipt(env, "c", results)
	mock.advance(0.05) -- the first save is in flight
	receipt(env, "d", results)
	mock.advance(3)
	check(results[1] == "NotProcessedYet", "the save that lost the lock is not acknowledged")
	check(results[2] == "NotProcessedYet", "the queued purchase was never saved")
end

print("DONE")
