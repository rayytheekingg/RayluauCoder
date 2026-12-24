--!strict
-- Format: numbers and times as players expect to read them.
-- Place at: ReplicatedStorage/Shared/Format (Rojo: src/shared/Format.luau)

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi" }

local Format = {}

--[=[
	1234567 -> "1,234,567". The fraction is dropped.
]=]
function Format.commas(value: number): string
	local digits = string.format("%.0f", math.floor(math.abs(value)))
	local grouped = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	grouped = (string.gsub(grouped, "^,", ""))
	return if value < 0 and digits ~= "0" then "-" .. grouped else grouped
end

--[=[
	950 -> "950", 1500 -> "1.5K", 2000000 -> "2M". Rounds down, so a player never sees more than they have.
]=]
function Format.short(value: number): string
	local magnitude = math.abs(value)
	local tier = 1
	while magnitude >= 1000 and tier < #SUFFIXES do
		magnitude /= 1000
		tier += 1
	end
	local decimals = if tier == 1 then 1 else 10
	local truncated = math.floor(magnitude * decimals + 1e-9) / decimals
	local text = string.format("%.14g", truncated) .. SUFFIXES[tier]
	return if value < 0 and truncated ~= 0 then "-" .. text else text
end

--[=[
	75 -> "1:15", 3725 -> "1:02:05". Negative input shows as "0:00".
]=]
function Format.clock(seconds: number): string
	local total = math.floor(math.max(seconds, 0))
	local hours = total // 3600
	local minutes = (total % 3600) // 60
	local rest = total % 60
	if hours > 0 then
		return string.format("%d:%02d:%02d", hours, minutes, rest)
	end
	return string.format("%d:%02d", minutes, rest)
end

return Format
