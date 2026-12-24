--@load Cleaner=templates/Cleaner.luau
--@load TagBinder=templates/TagBinder.luau
--@load Theme=templates/Theme.luau

local env = mock.world()
env.script.Parent.Cleaner = __load_Cleaner(env)
local TagBinder = __load_TagBinder(env)
local Theme = __load_Theme(env)
local tags = env.services.CollectionService

do -- TagBinder runs setup for existing and new instances and cleans up after them
	local first, second = env.Instance.new("Part"), env.Instance.new("Part")
	tags:AddTag(first, "Coin")
	local live, cleaned = 0, 0
	local unbind = TagBinder.bind("Coin", function(_, cleaner)
		live += 1
		cleaner:add(function()
			cleaned += 1
		end)
	end)
	tags:AddTag(second, "Coin")
	check(live == 2 and cleaned == 0, "set up both")
	tags:RemoveTag(first, "Coin")
	check(cleaned == 1, "cleaned the removed one")
	unbind()
	check(cleaned == 2, "unbind cleans the rest")
	tags:AddTag(first, "Coin")
	check(live == 2, "no setup after unbind")
end

do -- Theme.paint repaints when the palette changes
	local button = env.Instance.new("TextButton")
	Theme.paint(button, "BackgroundColor3", "primary")
	Theme.paint(button, "TextColor3", "onPrimary")
	check(button.BackgroundColor3 == "#1E63D6", "painted")
	Theme.setPalette("NeonNight")
	check(button.BackgroundColor3 == "#00E5FF" and button.TextColor3 == "#04141A", "repainted")
	Theme.paint(button, "BackgroundColor3", "secondary")
	Theme.setPalette("CandyPop")
	check(button.BackgroundColor3 == "#6A3DE8", "a repaint uses the latest token")
end

print("DONE")
