--!strict
-- UIKitParts: variant colors and the small style helpers that UIKit builds with. Client-side only.
-- Place at: ReplicatedStorage/Shared/UIKitParts (Rojo: src/shared/UIKitParts.luau)
-- Requires: Theme in the same folder. Game code uses UIKit; this module holds UIKit's shared pieces.

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

type ButtonVariant = "Primary" | "Secondary" | "Accent" | "Danger"
type TextStyle = Theme.TextStyle
export type VariantTokens = { fill: Theme.ColorToken, label: Theme.ColorToken }

local PRESS_SCALE = 0.95
local HOVER_SCALE = 1.05
local MIN_TOUCH_PX = 44
local TOAST_SECONDS = 2.5
local MODAL_DIM_TRANSPARENCY = 0.45

local VARIANT_TOKENS: { [ButtonVariant]: VariantTokens } = {
	Primary = { fill = "primary", label = "onPrimary" },
	Secondary = { fill = "secondary", label = "onSecondary" },
	Accent = { fill = "accent", label = "onAccent" },
	Danger = { fill = "danger", label = "onDanger" },
}

local clickSound: Sound? = nil

local UIKitParts = {}

function UIKitParts.tokens(variant: ButtonVariant): VariantTokens
	return VARIANT_TOKENS[variant]
end

function UIKitParts.playClick()
	if Theme.assets.clickSound == "rbxassetid://0" then
		return
	end
	if not clickSound then
		local sound = Instance.new("Sound")
		sound.Name = "UIKitClick"
		sound.SoundId = Theme.assets.clickSound
		sound.Volume = 0.4
		sound.Parent = SoundService
		clickSound = sound
	end
	SoundService:PlayLocalSound(clickSound :: Sound)
end

function UIKitParts.addCorner(instance: GuiObject, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = instance
end

function UIKitParts.addStroke(instance: GuiObject, thickness: number, mode: Enum.ApplyStrokeMode?)
	local stroke = Instance.new("UIStroke")
	Theme.paint(stroke, "Color", "stroke")
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border
	stroke.Parent = instance
end

function UIKitParts.addShadow(instance: GuiObject)
	local shadow = Instance.new("UIShadow")
	shadow.Color = Color3.new(0, 0, 0)
	shadow.Offset = Theme.shadow.offset
	shadow.BlurRadius = Theme.shadow.blur
	shadow.Transparency = Theme.shadow.transparency
	shadow.Parent = instance
end

function UIKitParts.addPadding(instance: GuiObject, pixels: number)
	local padding = Instance.new("UIPadding")
	local amount = UDim.new(0, pixels)
	padding.PaddingTop = amount
	padding.PaddingBottom = amount
	padding.PaddingLeft = amount
	padding.PaddingRight = amount
	padding.Parent = instance
end

-- Callers set TextScaled = true themselves; this adds the min and max size clamp.
function UIKitParts.addTextLimits(label: GuiObject, style: TextStyle)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = Theme.textSize[style]
	limit.MinTextSize = Theme.minTextSize
	limit.Parent = label
end

-- Keeps buttons big enough to tap on small phone screens.
function UIKitParts.addMinTouchSize(button: GuiButton)
	local minSize = Instance.new("UISizeConstraint")
	minSize.MinSize = Vector2.new(MIN_TOUCH_PX, MIN_TOUCH_PX)
	minSize.Parent = button
end

-- Hover and press feedback through a UIScale, so layout is never disturbed.
function UIKitParts.addFeedback(button: GuiButton)
	local scale = Instance.new("UIScale")
	scale.Parent = button

	local function scaleTo(target: number)
		if Theme.reducedMotion then
			return
		end
		TweenService:Create(scale, Theme.tweenInfo("fast"), { Scale = target }):Play()
	end

	button.MouseEnter:Connect(function()
		scaleTo(HOVER_SCALE)
	end)
	button.MouseLeave:Connect(function()
		scaleTo(1)
	end)
	button.SelectionGained:Connect(function()
		scaleTo(HOVER_SCALE)
	end)
	button.SelectionLost:Connect(function()
		scaleTo(1)
	end)
	button.InputBegan:Connect(function(input: InputObject)
		local inputType = input.UserInputType
		if
			inputType == Enum.UserInputType.MouseButton1
			or inputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.ButtonA
		then
			scaleTo(PRESS_SCALE)
		end
	end)
	button.InputEnded:Connect(function()
		scaleTo(1)
	end)
end

-- Keeps a button or frame square at any size.
function UIKitParts.addSquare(instance: GuiObject)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1
	ratio.Parent = instance
end

-- The faint stud tile behind a panel's content. Skipped until Theme.assets.studTile is set.
function UIKitParts.addStudTile(frame: Frame)
	if Theme.assets.studTile == "rbxassetid://0" then
		return
	end
	local studs = Instance.new("ImageLabel")
	studs.Name = "Studs"
	studs.BackgroundTransparency = 1
	studs.Size = UDim2.fromScale(1, 1)
	studs.Image = Theme.assets.studTile
	Theme.paint(studs, "ImageColor3", "studTint")
	studs.ImageTransparency = Theme.studTransparency
	studs.ScaleType = Enum.ScaleType.Tile
	studs.TileSize = Theme.studTileSize
	studs.ZIndex = 0
	UIKitParts.addCorner(studs, Theme.radius.large)
	studs.Parent = frame
end

-- Plays the click sound, then runs the optional callback, on every activation.
function UIKitParts.onActivated(button: GuiButton, callback: (() -> ())?)
	button.Activated:Connect(function()
		UIKitParts.playClick()
		if callback then
			callback()
		end
	end)
end

-- The dimmed full-screen frame behind a modal. It starts hidden.
function UIKitParts.modalBackdrop(name: string): Frame
	local root = Instance.new("Frame")
	root.Name = name
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.new(0, 0, 0)
	root.BackgroundTransparency = MODAL_DIM_TRANSPARENCY
	root.Active = true -- blocks clicks from reaching the game behind the modal
	root.Visible = false
	return root
end

--[=[
	Shows a short message at the top of `parent` and removes it after a few seconds.
]=]
function UIKitParts.toast(parent: Instance, text: string, variant: ButtonVariant?)
	local tokens = UIKitParts.tokens(variant or "Primary")
	local toast = Instance.new("TextLabel")
	toast.Name = "Toast"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.fromScale(0.5, 0.04)
	toast.Size = UDim2.fromScale(0.4, 0.07)
	Theme.paint(toast, "BackgroundColor3", tokens.fill)
	Theme.paint(toast, "TextColor3", tokens.label)
	toast.FontFace = Theme.fonts.bodyBold
	toast.Text = text
	toast.TextScaled = true
	UIKitParts.addTextLimits(toast, "body")
	UIKitParts.addCorner(toast, Theme.radius.pill)
	UIKitParts.addStroke(toast, Theme.stroke.normal)
	UIKitParts.addShadow(toast)
	toast.Parent = parent

	task.delay(TOAST_SECONDS, function()
		if toast.Parent then
			toast:Destroy()
		end
	end)
end

return UIKitParts
