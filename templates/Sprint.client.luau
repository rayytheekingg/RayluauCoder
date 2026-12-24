--!strict
-- Sprint: hold Shift, click the left stick, or hold the on-screen button. Uses the Input Action System.
-- Place at: StarterPlayer/StarterPlayerScripts/Sprint (LocalScript) (Rojo: src/client/Sprint.client.luau)
-- WalkSpeed is set on the client because the client simulates its own character. Do not treat it as
-- anti-cheat: check movement on the server if speed matters.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local SPRINT_SPEED = 24

local player = Players.LocalPlayer
local restoreSpeed: number? = nil -- the speed to return to, so perks and slows set elsewhere survive

local context = Instance.new("InputContext")
context.Name = "SprintContext"

local action = Instance.new("InputAction")
action.Name = "Sprint"
action.Type = Enum.InputActionType.Bool
action.Parent = context

for _, keyCode in { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 } do
	local binding = Instance.new("InputBinding")
	binding.KeyCode = keyCode
	binding.Parent = action
end

local function addTouchButton()
	local screen = Instance.new("ScreenGui")
	screen.Name = "SprintButton"
	screen.ResetOnSpawn = false

	local button = Instance.new("TextButton")
	button.Text = "Sprint"
	button.TextScaled = true
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = UDim2.fromScale(0.8, 0.95)
	button.Size = UDim2.fromOffset(64, 64)
	button.Parent = screen

	local binding = Instance.new("InputBinding")
	binding.UIButton = button
	binding.Parent = action
	screen.Parent = player:WaitForChild("PlayerGui")
end

local function apply(sprinting: boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if sprinting then
		local base = restoreSpeed or humanoid.WalkSpeed
		restoreSpeed = base
		humanoid.WalkSpeed = math.max(SPRINT_SPEED, base)
	elseif restoreSpeed then
		humanoid.WalkSpeed = restoreSpeed
		restoreSpeed = nil
	end
end

action.Pressed:Connect(function()
	apply(true)
end)
action.Released:Connect(function()
	apply(false)
end)
player.CharacterAdded:Connect(function(character: Model)
	restoreSpeed = nil
	character:WaitForChild("Humanoid")
	apply(action:GetState() == true)
end)

context.Parent = player:WaitForChild("PlayerScripts")
if UserInputService.TouchEnabled then
	addTouchButton()
end
