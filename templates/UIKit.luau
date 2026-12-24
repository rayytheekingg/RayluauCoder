--!strict
-- UIKit: builds styled, scale-based UI pieces from Theme tokens. Client-side only.
-- Place at: ReplicatedStorage/Shared/UIKit (Rojo: src/shared/UIKit.luau)
-- Requires: Theme, IconAtlas and UIKitParts in the same folder.
--
-- Every element gets a CollectionService tag (Panel, ButtonPrimary, ...) for the Theme StyleSheet, and
-- its colors are set with Theme.paint so they follow palette changes. Connections are made on the
-- element itself, so Destroy() on the element cleans them up; no Cleaner needed inside this module.

local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local IconAtlas = require(script.Parent.IconAtlas)
local Parts = require(script.Parent.UIKitParts)
local Theme = require(script.Parent.Theme)

export type ButtonVariant = "Primary" | "Secondary" | "Accent" | "Danger"
export type PanelVariant = "Panel" | "Card" | "Page"
export type TextStyle = Theme.TextStyle

-- Prop types are flat (no intersections) so table literals type check cleanly in both solvers.
export type PanelProps = {
	name: string?,
	size: UDim2?,
	position: UDim2?,
	anchorPoint: Vector2?,
	parent: Instance?,
	variant: PanelVariant?,
	studded: boolean?,
	padding: number?,
}

export type LabelProps = {
	name: string?,
	size: UDim2?,
	position: UDim2?,
	anchorPoint: Vector2?,
	parent: Instance?,
	text: string,
	style: TextStyle?,
	muted: boolean?,
	alignment: Enum.TextXAlignment?,
}

export type ButtonProps = {
	name: string?,
	size: UDim2?,
	position: UDim2?,
	anchorPoint: Vector2?,
	parent: Instance?,
	text: string,
	variant: ButtonVariant?,
	onActivated: (() -> ())?,
}

export type IconButtonProps = {
	name: string?,
	size: UDim2?,
	position: UDim2?,
	anchorPoint: Vector2?,
	parent: Instance?,
	icon: string,
	variant: ButtonVariant?,
	onActivated: (() -> ())?,
}

export type ProgressBarProps = {
	name: string?,
	size: UDim2?,
	position: UDim2?,
	anchorPoint: Vector2?,
	parent: Instance?,
	fill: Theme.ColorToken?,
}

export type Modal = {
	root: Frame,
	panel: Frame,
	content: Frame,
	closeButton: TextButton,
	open: () -> (),
	close: () -> (),
}

export type ProgressBar = {
	root: Frame,
	setProgress: (fraction: number) -> (),
}

local function applyFrameProps(
	instance: GuiObject,
	props: PanelProps | LabelProps | ButtonProps | IconButtonProps | ProgressBarProps
)
	instance.Name = props.name or instance.ClassName
	instance.Size = props.size or instance.Size
	instance.Position = props.position or instance.Position
	instance.AnchorPoint = props.anchorPoint or instance.AnchorPoint
end

local UIKit = {}

--[=[
	Creates a ScreenGui with safe-area insets, no reset on spawn, and the Theme StyleSheet linked.
	Parent it to the local player's PlayerGui.
]=]
function UIKit.screen(name: string, displayOrder: number, parent: Instance): ScreenGui
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = name
	screenGui.DisplayOrder = displayOrder
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	local link = Instance.new("StyleLink")
	link.StyleSheet = Theme.getStyleSheet()
	link.Parent = screenGui

	screenGui.Parent = parent
	return screenGui
end

--[=[
	A rounded, outlined container. `studded` adds the faint stud tile behind content.
]=]
function UIKit.panel(props: PanelProps): Frame
	local variant: PanelVariant = props.variant or "Panel"
	local frame = Instance.new("Frame")
	applyFrameProps(frame, props)
	local fill: Theme.ColorToken = if variant == "Card" then "bg2" elseif variant == "Page" then "bg0" else "bg1"
	Theme.paint(frame, "BackgroundColor3", fill)
	frame.BorderSizePixel = 0
	CollectionService:AddTag(frame, variant)

	Parts.addCorner(frame, Theme.radius.large)
	Parts.addStroke(frame, Theme.stroke.normal)
	Parts.addShadow(frame)

	if props.studded then
		Parts.addStudTile(frame)
	end

	Parts.addPadding(frame, props.padding or Theme.spacing.lg)
	frame.Parent = props.parent
	return frame
end

--[=[
	A text label sized by Scale with readable min and max text sizes.
]=]
function UIKit.label(props: LabelProps): TextLabel
	local style: TextStyle = props.style or "body"
	local label = Instance.new("TextLabel")
	applyFrameProps(label, props)
	label.BackgroundTransparency = 1
	label.Text = props.text
	label.FontFace = if style == "display" or style == "title" then Theme.fonts.title else Theme.fonts.body
	Theme.paint(label, "TextColor3", if props.muted then "textMuted" else "text")
	label.TextXAlignment = props.alignment or Enum.TextXAlignment.Center
	label.TextWrapped = true
	label.TextScaled = true
	CollectionService:AddTag(label, if props.muted then "TextMuted" else "TextBody")
	Parts.addTextLimits(label, style)

	if style == "display" or style == "title" then
		Parts.addStroke(label, Theme.stroke.normal, Enum.ApplyStrokeMode.Contextual)
	end

	label.Parent = props.parent
	return label
end

--[=[
	A chunky text button with hover, press, click sound and gamepad selection support.
]=]
function UIKit.button(props: ButtonProps): TextButton
	local variant: ButtonVariant = props.variant or "Primary"
	local tokens = Parts.tokens(variant)
	local button = Instance.new("TextButton")
	applyFrameProps(button, props)
	button.AutoButtonColor = false
	Theme.paint(button, "BackgroundColor3", tokens.fill)
	button.BorderSizePixel = 0
	button.Text = props.text
	Theme.paint(button, "TextColor3", tokens.label)
	button.FontFace = Theme.fonts.bodyBold
	button.Selectable = true
	button.TextScaled = true
	CollectionService:AddTag(button, `Button{variant}`)

	Parts.addTextLimits(button, "heading")
	Parts.addCorner(button, Theme.radius.medium)
	Parts.addStroke(button, Theme.stroke.normal)
	Parts.addShadow(button)
	Parts.addMinTouchSize(button)
	Parts.addFeedback(button)
	Parts.onActivated(button, props.onActivated)

	button.Parent = props.parent
	return button
end

--[=[
	A square button with an atlas icon tinted to the variant's label color.
]=]
function UIKit.iconButton(props: IconButtonProps): ImageButton
	local variant: ButtonVariant = props.variant or "Primary"
	local tokens = Parts.tokens(variant)
	local button = Instance.new("ImageButton")
	applyFrameProps(button, props)
	button.AutoButtonColor = false
	Theme.paint(button, "BackgroundColor3", tokens.fill)
	button.BorderSizePixel = 0
	button.Selectable = true
	CollectionService:AddTag(button, `Button{variant}`)

	Parts.addSquare(button)
	Parts.addMinTouchSize(button)
	Parts.addCorner(button, Theme.radius.medium)
	Parts.addStroke(button, Theme.stroke.normal)
	Parts.addShadow(button)

	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(0.65, 0.65)
	Theme.paint(icon, "ImageColor3", tokens.label)
	IconAtlas.apply(icon, props.icon)
	icon.Parent = button

	Parts.addFeedback(button)
	Parts.onActivated(button, props.onActivated)

	button.Parent = props.parent
	return button
end

-- The square X button in the modal panel's top-right corner.
local function modalCloseButton(panel: Frame, onClose: () -> ()): TextButton
	local closeButton = UIKit.button({
		name = "Close",
		text = "X",
		variant = "Danger",
		size = UDim2.fromScale(0.1, 0.12),
		position = UDim2.fromScale(1, 0),
		anchorPoint = Vector2.new(0.6, 0.4),
		parent = panel,
		onActivated = onClose,
	})
	Parts.addSquare(closeButton)
	return closeButton
end

--[=[
	A centered modal: dimmed backdrop, titled panel, content frame and close button.
	Starts hidden; call open() / close(), or register it with MenuManager.
	`onCloseRequested` runs when the close button is pressed (pass MenuManager.back); without it the
	close button just hides the modal.
]=]
function UIKit.modal(title: string, size: UDim2, parent: Instance, onCloseRequested: (() -> ())?): Modal
	local root = Parts.modalBackdrop(`{title}Modal`)
	local panel = UIKit.panel({
		name = "Panel",
		size = size,
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		studded = true,
		parent = root,
	})
	local openScale = Instance.new("UIScale")
	openScale.Name = "OpenScale"
	openScale.Parent = panel
	panel.SelectionGroup = true

	UIKit.label({
		name = "Title",
		text = title,
		style = "title",
		size = UDim2.fromScale(0.8, 0.14),
		position = UDim2.fromScale(0.5, 0),
		anchorPoint = Vector2.new(0.5, 0),
		parent = panel,
	})

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.Size = UDim2.fromScale(1, 0.82)
	content.Position = UDim2.fromScale(0, 0.18)
	content.Parent = panel

	local function open()
		root.Visible = true
		openScale.Scale = if Theme.reducedMotion then 1 else 0.9
		TweenService:Create(openScale, Theme.tweenInfo("normal", Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end

	local function close()
		root.Visible = false
	end

	local closeButton = modalCloseButton(panel, onCloseRequested or close)
	root.Parent = parent
	return { root = root, panel = panel, content = content, closeButton = closeButton, open = open, close = close }
end

--[=[
	A row of tab buttons. Calls onChanged with the selected tab name; the first tab starts selected.
]=]
function UIKit.tabs(names: { string }, parent: Instance, onChanged: (name: string) -> ()): Frame
	local row = Instance.new("Frame")
	row.Name = "Tabs"
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(1, 0.12)

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalFlex = Enum.UIFlexAlignment.Fill
	layout.Padding = UDim.new(0, Theme.spacing.sm)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row

	local buttons: { [string]: TextButton } = {}

	local function selectTab(selected: string)
		for name, button in buttons do
			local variant: ButtonVariant = if name == selected then "Primary" else "Secondary"
			local tokens = Parts.tokens(variant)
			-- Swap tags so a linked StyleSheet restyles the tab; set colors too for unstyled use.
			CollectionService:RemoveTag(button, "ButtonPrimary")
			CollectionService:RemoveTag(button, "ButtonSecondary")
			CollectionService:AddTag(button, `Button{variant}`)
			Theme.paint(button, "BackgroundColor3", tokens.fill)
			Theme.paint(button, "TextColor3", tokens.label)
		end
		onChanged(selected)
	end

	for index, name in names do
		local button = UIKit.button({
			name = name,
			text = name,
			variant = "Secondary",
			size = UDim2.fromScale(0, 1),
			parent = row,
			onActivated = function()
				selectTab(name)
			end,
		})
		button.LayoutOrder = index
		buttons[name] = button
	end

	row.Parent = parent
	if names[1] then
		selectTab(names[1])
	end
	return row
end

--[=[
	Shows a short message at the top of `parent` and removes it after a few seconds.
	Signature: (parent: Instance, text: string, variant: ButtonVariant?)
]=]
UIKit.toast = Parts.toast

--[=[
	A horizontal progress bar. setProgress takes 0 to 1 and animates the fill.
]=]
function UIKit.progressBar(props: ProgressBarProps): ProgressBar
	local root = Instance.new("Frame")
	applyFrameProps(root, props)
	Theme.paint(root, "BackgroundColor3", "bg2")
	root.BorderSizePixel = 0
	Parts.addCorner(root, Theme.radius.pill)
	Parts.addStroke(root, Theme.stroke.normal)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	Theme.paint(fill, "BackgroundColor3", props.fill or "success")
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	Parts.addCorner(fill, Theme.radius.pill)
	fill.Parent = root

	root.Parent = props.parent

	local function setProgress(fraction: number)
		local clamped = math.clamp(fraction, 0, 1)
		TweenService:Create(fill, Theme.tweenInfo("normal"), { Size = UDim2.fromScale(clamped, 1) }):Play()
	end

	return { root = root, setProgress = setProgress }
end

return UIKit
