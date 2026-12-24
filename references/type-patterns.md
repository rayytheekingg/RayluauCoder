# Strict typing patterns

The error text below was captured from luau-lsp 1.70.1, with the old and the New Type Solver. Wording changes between releases, so match on the meaning.

## 1. Errors you will hit, and the fix

| Error | Cause | Fix |
| --- | --- | --- |
| `Value of type 'Humanoid?' could be nil` | A find can fail | `if humanoid then`, or return early |
| `Key 'Position' not found in external type 'Instance'` | `FindFirstChild` returns any Instance | `if root and root:IsA("BasePart") then` |
| `Expected this to be 'number', but got 'number?'` (old), `Operator '+' could not be applied to operands of types number? and number` (new) | `tonumber` and friends can return nil | `tonumber(text) or 0`, or reject nil |
| `This function must be called with self` (old), `Argument count mismatch` (new) | `part.Destroy()` | `part:Destroy()` |
| `Expected type table, got 'unknown'` (old), `Value of type 'unknown' could be nil` (new) | A remote or JSON value used directly | Narrow with `typeof` first |

Narrow once, then use the value freely:

```lua
local function heal(character: Model, amount: unknown)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or typeof(amount) ~= "number" then
		return
	end
	humanoid.Health += amount
end

heal(workspace:FindFirstChild("Rig") :: Model, 5)
```

## 2. Results that carry a reason

A tagged union makes the caller check before reading the value:

```lua
type Result = { ok: true, coins: number } | { ok: false, reason: "poor" | "owned" }

local function buy(coins: number, price: number): Result
	if coins < price then
		return { ok = false, reason = "poor" }
	end
	return { ok = true, coins = coins - price }
end

local result = buy(100, 30)
if result.ok then
	print(result.coins)
else
	print(result.reason)
end
```

## 3. Fixed sets of strings

A string union catches typos at analysis time:

```lua
type Rarity = "Common" | "Rare" | "Legendary"

local PRICE: { [Rarity]: number } = { Common = 10, Rare = 100, Legendary = 1000 }

local function priceOf(rarity: Rarity): number
	return PRICE[rarity]
end

print(priceOf("Rare"))
```

## 4. Module types

Export the types next to the functions. Callers write `Inventory.Item`.

```lua
export type Item = { id: string, count: number }

local Inventory = {}

function Inventory.add(items: { [string]: Item }, id: string, count: number): Item
	local item = items[id] or { id = id, count = 0 }
	item.count += count
	items[id] = item
	return item
end

return Inventory
```

For objects with methods, use the `setmetatable` pattern in `templates/code/TypedModule.luau`.

## 5. Generics

```lua
local function largest<T>(list: { T }, score: (T) -> number): T?
	local best: T? = nil
	local bestScore = -math.huge
	for _, item in list do
		local value = score(item)
		if value > bestScore then
			best, bestScore = item, value
		end
	end
	return best
end

local winner = largest({ { name = "a", kills = 3 }, { name = "b", kills = 9 } }, function(entry)
	return entry.kills
end)
if winner then
	print(winner.name)
end
```

## 6. Values the checker cannot know

- Attributes: `local value = part:GetAttribute("Damage")`, then `if typeof(value) == "number" then`.
- Remote arguments: declare `unknown`, never `any`, and validate on the server.
- `require` of a path the checker cannot resolve: add a Rojo sourcemap so `--sourcemap` can resolve it.
- A cast (`::`) tells the checker, it does not check at runtime. Cast only after a runtime check, and comment any `:: any`.
