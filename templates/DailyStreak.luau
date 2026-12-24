--!strict
-- DailyStreak: the daily reward rules, kept pure so the server enforces them and the client can show them.
-- Place at: ReplicatedStorage/Shared/DailyStreak (Rojo: src/shared/DailyStreak.luau)

local SECONDS_PER_DAY = 86400
local CYCLE_DAYS = 7
local COINS_PER_STEP = 50

local DailyStreak = {}

--[=[
	The UTC day number for a Unix time. A new day starts at 00:00 UTC.
]=]
function DailyStreak.dayNumber(unixSeconds: number): number
	return math.floor(unixSeconds / SECONDS_PER_DAY)
end

--[=[
	Returns whether a claim is allowed today and the streak it would give.
	Claiming on consecutive days grows the streak; missing a day restarts it at 1.
]=]
function DailyStreak.claim(lastDay: number, streak: number, today: number): (boolean, number)
	if today <= lastDay then
		return false, streak
	end
	return true, if today == lastDay + 1 then streak + 1 else 1
end

--[=[
	Coins for a streak: 50, 100, ... 350, then the week starts over.
]=]
function DailyStreak.reward(streak: number): number
	return COINS_PER_STEP * ((math.max(streak, 1) - 1) % CYCLE_DAYS + 1)
end

return DailyStreak
