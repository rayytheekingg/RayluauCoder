--!strict
-- TableUtil: the table helpers Luau does not ship with.
-- Place at: ReplicatedStorage/Shared/TableUtil (Rojo: src/shared/TableUtil.luau)

export type Weighted<T> = { value: T, weight: number }

local TableUtil = {}

--[=[
	Copies a table and every table inside it. Handles cycles and shared tables. Metatables are kept.
]=]
function TableUtil.deepCopy<T>(value: T): T
	local seen: { [any]: any } = {}
	local function copy(item: any): any
		if type(item) ~= "table" then
			return item
		end
		if seen[item] then
			return seen[item]
		end
		local result = {}
		seen[item] = result
		for key, child in item do
			result[copy(key)] = copy(child)
		end
		return setmetatable(result, getmetatable(item))
	end
	return copy(value) :: any
end

--[=[
	Fills keys that `target` is missing with copies from `template`, including nested tables.
	Never overwrites a value that exists. Use it to migrate saved data after adding fields.
]=]
function TableUtil.reconcile(target: { [any]: any }, template: { [any]: any }): { [any]: any }
	for key, value in template do
		if target[key] == nil then
			target[key] = TableUtil.deepCopy(value)
		elseif type(target[key]) == "table" and type(value) == "table" then
			TableUtil.reconcile(target[key], value)
		end
	end
	return target
end

--[=[
	Number of entries in a dictionary (the # operator only counts arrays).
]=]
function TableUtil.count(dictionary: { [any]: any }): number
	local total = 0
	for _ in dictionary do
		total += 1
	end
	return total
end

function TableUtil.keys<K, V>(dictionary: { [K]: V }): { K }
	local result: { K } = {}
	for key in dictionary do
		table.insert(result, key)
	end
	return result
end

function TableUtil.map<T, U>(array: { T }, transform: (T, number) -> U): { U }
	local result: { U } = table.create(#array)
	for index, value in array do
		result[index] = transform(value, index)
	end
	return result
end

function TableUtil.filter<T>(array: { T }, keep: (T, number) -> boolean): { T }
	local result: { T } = {}
	for index, value in array do
		if keep(value, index) then
			table.insert(result, value)
		end
	end
	return result
end

--[=[
	Returns a shuffled copy (Fisher-Yates). Pass `randomInt` for a seeded or testable order.
]=]
function TableUtil.shuffle<T>(array: { T }, randomInt: ((number, number) -> number)?): { T }
	local pick: (number, number) -> number = randomInt
		or function(low: number, high: number): number
			return math.random(low, high)
		end
	local result = table.clone(array)
	for index = #result, 2, -1 do
		local other = pick(1, index)
		result[index], result[other] = result[other], result[index]
	end
	return result
end

--[=[
	Picks one entry with probability proportional to its weight, such as for loot tables.
	`roll` is a number from 0 up to 1; it defaults to math.random(). Returns nil if no weight is positive.
	Roll on the server.
]=]
function TableUtil.weightedPick<T>(entries: { Weighted<T> }, roll: number?): T?
	local total = 0
	for _, entry in entries do
		total += math.max(entry.weight, 0)
	end
	if total <= 0 then
		return nil
	end
	local remaining = (roll or math.random()) * total
	local last: T? = nil
	for _, entry in entries do
		if entry.weight > 0 then
			last = entry.value
			remaining -= entry.weight
			if remaining < 0 then
				break
			end
		end
	end
	return last
end

return TableUtil
