# Recipes: what to copy for what

Find the goal, add the templates, do the setup. Requirements and the server bootstrap come along:

```bash
bash "${CLAUDE_PLUGIN_ROOT}/scripts/run" add MeleeService Leaderboard --project path/to/game
```

Without the plugin, run `python3 scripts/add.py`, or copy each file to the path in its header.

## Game systems

| Goal | Templates | Setup |
| --- | --- | --- |
| Save player data safely | PlayerData | Publish the place, enable Studio API access for tests |
| Sell developer products | ProcessReceipt | Replace the example product IDs in `GRANTS` |
| Sell game passes | GamePassService | Replace the example pass ID in `PASSES` |
| Coin shop with a UI | ShopCatalog, ShopService, ShopUI.client | Edit the catalog; optional icon atlas |
| Daily reward and streak | DailyRewardService | A button that fires `Remotes.ClaimDaily` |
| Leaderstats and all-time top list | Leaderboard | Clients decode `ReplicatedStorage.TopCoins.Value` |
| Sword or melee combat | MeleeService (brings Melee.client) | Tool with `Handle`, attribute `Melee = true` |
| Enemies that chase | NpcChaser | Unanchored rig tagged `Chaser` |
| Sprinting | Sprint.client | Nothing |
| Screen shake | CameraShake | Call `CameraShake.shake(strength)` on the client |
| Obby with kill bricks and checkpoints | StudMap | Run `obbySection`, then `startHazards` on the server |
| Zone lighting | LightingPresets | Pick a preset |
| Menus that work on phone and gamepad | UIKit, MenuManager, Theme | Call `MenuManager.start()` on the client |

## Building blocks

| Need | Template | One line |
| --- | --- | --- |
| Disconnect and destroy together | Cleaner | `cleaner:connect(signal, handler)` |
| Script behaviour for many tagged objects | TagBinder | `TagBinder.bind(tag, setup)` |
| Events between your own modules | Signal | `signal:Fire(player, amount)` |
| Rate or ability cooldowns | Cooldown | `if cooldown:try(player, 1) then` |
| Retrying web calls | Retry | `local ok, value = Retry.call(label, fn)` |
| Round or NPC states | StateMachine | `machine:go("Playing")` |
| Smooth motion | Spring | `spring.target = goal; spring:step(dt)` |
| Reusing bullets and effects | ObjectPool | `pool:take()`, `pool:give(item)` |
| Loot tables, shuffles, data migration | TableUtil | `TableUtil.weightedPick(entries)` |
| "1.5K", "1,234,567", "1:05" | Format | `Format.short(coins)` |
| Safe RemoteEvents | Remotes, RemoteHandler | `RemoteHandler.connect(remote, validate, handler)` |

## Combined examples

These run on the server.

A coin that pays once per second per player, for every part tagged `Coin`:

```lua
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local TagBinder = require(ReplicatedStorage.Shared.TagBinder)
local PlayerData = require(ServerScriptService.Server.Services.PlayerData)

local touched = Cooldown.new() :: Cooldown.Cooldown<Player>

TagBinder.bind("Coin", function(coin, cleaner)
	if not coin:IsA("BasePart") then
		return
	end
	cleaner:connect(coin.Touched, function(hit: BasePart)
		local character = hit.Parent
		if not character or not character:IsA("Model") then
			return
		end
		local player = Players:GetPlayerFromCharacter(character)
		local profile = player and PlayerData.get(player)
		if player and profile and touched:try(player, 1) then
			profile.coins += 1
		end
	end)
end)
```

A round loop where the legal moves are written down once:

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StateMachine = require(ReplicatedStorage.Shared.StateMachine)

local round = StateMachine.new("Waiting", {
	Waiting = { "Playing" },
	Playing = { "Results" },
	Results = { "Waiting" },
})

round.changed:Connect(function(state: string)
	workspace:SetAttribute("RoundState", state) -- clients read and watch this
end)

round:go("Playing")
```

A server-side loot roll:

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TableUtil = require(ReplicatedStorage.Shared.TableUtil)

local LOOT: { TableUtil.Weighted<string> } = {
	{ value = "Common", weight = 80 },
	{ value = "Rare", weight = 18 },
	{ value = "Legendary", weight = 2 },
}

local drop = TableUtil.weightedPick(LOOT)
print(drop)
```

Sold random rewards need their odds shown to the player before purchase. Check the current Roblox rules on paid random items before selling one.
