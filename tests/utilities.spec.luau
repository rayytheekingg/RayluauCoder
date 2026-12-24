--@load Signal=templates/Signal.luau
--@load TableUtil=templates/TableUtil.luau
--@load Format=templates/Format.luau
--@load Cooldown=templates/Cooldown.luau
--@load Retry=templates/Retry.luau
--@load StateMachine=templates/StateMachine.luau
--@load Spring=templates/Spring.luau
--@load ObjectPool=templates/ObjectPool.luau
--@load DailyStreak=templates/DailyStreak.luau

local env = mock.world()
local Signal = __load_Signal(env)
env.script.Parent.Signal = Signal
local TableUtil = __load_TableUtil(env)
local Format = __load_Format(env)
local Cooldown = __load_Cooldown(env)
local Retry = __load_Retry(env)
local StateMachine = __load_StateMachine(env)
local Spring = __load_Spring(env)
local ObjectPool = __load_ObjectPool(env)
local DailyStreak = __load_DailyStreak(env)

do -- Signal
	local signal = Signal.new()
	local seen = {}
	local first = signal:Connect(function(value)
		table.insert(seen, "a" .. value)
	end)
	signal:Once(function(value)
		table.insert(seen, "once" .. value)
	end)
	signal:Fire(1)
	signal:Fire(2)
	check(table.concat(seen, ",") == "a1,once1,a2", table.concat(seen, ","))
	first:Disconnect()
	first:Disconnect()
	check(first.Connected == false, "disconnected")
	signal:Fire(3)
	check(#seen == 3, "no handlers left")

	local waited
	env.task.spawn(function()
		waited = signal:Wait()
	end)
	signal:Fire("x")
	check(waited == "x", "Wait resumes with the argument")

	local late = 0
	signal:Connect(function()
		signal:DisconnectAll()
	end)
	signal:Connect(function()
		late += 1
	end)
	signal:Fire()
	check(late == 0, "a handler disconnected mid-fire does not run")
end

do -- TableUtil
	local shared = { 1 }
	local source = { a = shared, b = shared, nested = { x = 1 } }
	source.self = source
	local copy = TableUtil.deepCopy(source)
	check(copy ~= source and copy.self == copy and copy.a == copy.b and copy.a ~= shared, "deep copy keeps shape")

	local data = TableUtil.reconcile({ coins = 5, settings = { music = false } }, {
		coins = 0,
		gems = 0,
		settings = { music = true, sfx = true },
	})
	check(data.coins == 5 and data.gems == 0, "top level")
	check(data.settings.music == false and data.settings.sfx == true, "nested")

	check(TableUtil.count({ a = 1, b = 2 }) == 2, "count")
	check(#TableUtil.keys({ a = 1 }) == 1, "keys")
	check(TableUtil.map({ 1, 2 }, function(v) return v * 10 end)[2] == 20, "map")
	check(#TableUtil.filter({ 1, 2, 3 }, function(v) return v % 2 == 1 end) == 2, "filter")

	local original = { 1, 2, 3, 4, 5 }
	local shuffled = TableUtil.shuffle(original, function(low) return low end)
	check(original[1] == 1 and #shuffled == 5, "shuffle copies")
	local sum = 0
	for _, v in shuffled do
		sum += v
	end
	check(sum == 15, "shuffle keeps every item")

	local loot = { { value = "common", weight = 9 }, { value = "never", weight = 0 }, { value = "rare", weight = 1 } }
	check(TableUtil.weightedPick(loot, 0) == "common", "low roll")
	check(TableUtil.weightedPick(loot, 0.899) == "common", "just under the boundary")
	check(TableUtil.weightedPick(loot, 0.9) == "rare", "boundary")
	check(TableUtil.weightedPick(loot, 0.999999) == "rare", "high roll")
	check(TableUtil.weightedPick({ { value = "a", weight = 0 } }, 0.5) == nil, "no positive weight")
end

do -- Format
	local cases = {
		{ Format.commas(0), "0" },
		{ Format.commas(999), "999" },
		{ Format.commas(1000), "1,000" },
		{ Format.commas(-1234567), "-1,234,567" },
		{ Format.commas(100000), "100,000" },
		{ Format.short(950), "950" },
		{ Format.short(1500), "1.5K" },
		{ Format.short(999999), "999.9K" },
		{ Format.short(2000000), "2M" },
		{ Format.short(-1250), "-1.2K" },
		{ Format.short(1234567890123), "1.2T" },
		{ Format.clock(75), "1:15" },
		{ Format.clock(3725), "1:02:05" },
		{ Format.clock(-3), "0:00" },
	}
	for _, case in cases do
		check(case[1] == case[2], `got {case[1]}, expected {case[2]}`)
	end
end

do -- Cooldown
	local now = 0
	local cooldown = Cooldown.new(function()
		return now
	end)
	check(cooldown:try("a", 2), "first use")
	check(not cooldown:try("a", 2), "still cooling")
	check(cooldown:remaining("a") == 2 and cooldown:remaining("b") == 0, "remaining")
	now = 2
	check(cooldown:try("a", 2), "ready again")
	cooldown:clear("a")
	check(cooldown:try("a", 2), "cleared")
end

do -- Retry
	local calls, ok, value = 0, nil, nil
	env.task.spawn(function()
		ok, value = Retry.call("flaky", function()
			calls += 1
			assert(calls == 3, "not yet")
			return "done"
		end)
	end)
	mock.advance(10)
	check(ok == true and value == "done" and calls == 3, "succeeds on the third try")

	local attempts, message = 0, nil
	env.task.spawn(function()
		local _, _, failure = Retry.call("fatal", function()
			attempts += 1
			error("403")
		end, {
			shouldRetry = function()
				return false
			end,
		})
		message = failure
	end)
	mock.advance(1)
	check(attempts == 1 and string.find(message, "403"), "gives up on errors that cannot succeed")
end

do -- StateMachine
	local machine = StateMachine.new("Waiting", { Waiting = { "Playing" }, Playing = { "Waiting" } })
	local log = {}
	machine.changed:Connect(function(to, from)
		table.insert(log, `{from}>{to}`)
	end)
	check(not machine:go("Waiting"), "no self move unless listed")
	check(machine:go("Playing") and machine:get() == "Playing", "moves")
	check(log[1] == "Waiting>Playing", "reports the move")
	check(not pcall(StateMachine.new, "A", { A = { "B" } }), "rejects a state with no entry")
end

do -- Spring
	local spring = Spring.new(0, 20, 1)
	spring.target = 10
	local peak = 0
	for _ = 1, 120 do
		peak = math.max(peak, spring:step(1 / 60))
	end
	check(math.abs(spring.position - 10) < 0.01, "settles on the target")
	check(peak <= 10.001, "critical damping does not overshoot")
	spring:impulse(50)
	check(spring:step(1 / 60) > 10, "impulse moves it")
	for _ = 1, 40 do
		spring:step(0.25) -- very low frame rate
	end
	check(math.abs(spring.position - 10) < 0.01, "stable at low frame rates")
end

do -- ObjectPool
	local made, disposed = 0, 0
	local pool = ObjectPool.new({
		create = function()
			made += 1
			return { id = made }
		end,
		dispose = function()
			disposed += 1
		end,
		maxIdle = 1,
	})
	local a, b = pool:take(), pool:take()
	pool:give(a)
	pool:give(a)
	check(disposed == 0, "double give is ignored")
	pool:give(b)
	check(disposed == 1, "over the cap is disposed")
	check(pool:take() == a and made == 2, "reused")
	pool:prewarm(5)
	check(made == 3, "prewarm respects the cap")
	pool:destroy()
	check(disposed == 2, "destroy disposes idle items")
	pool:give(a)
	check(disposed == 3, "give after destroy disposes")
end

do -- DailyStreak
	local day = DailyStreak.dayNumber(86400 * 10 + 5)
	check(day == 10, "day number")
	local ok, streak = DailyStreak.claim(0, 0, day)
	check(ok and streak == 1, "first claim")
	ok, streak = DailyStreak.claim(day, streak, day)
	check(not ok and streak == 1, "once a day")
	ok, streak = DailyStreak.claim(day, streak, day + 1)
	check(ok and streak == 2, "consecutive day")
	ok, streak = DailyStreak.claim(day, 5, day + 2)
	check(ok and streak == 1, "missed day restarts")
	check(DailyStreak.reward(1) == 50 and DailyStreak.reward(7) == 350 and DailyStreak.reward(8) == 50, "reward cycle")
end

print("DONE")
