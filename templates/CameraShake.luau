--!strict
-- CameraShake: spring-driven screen shake for hits and explosions. Client only.
-- Place at: ReplicatedStorage/Shared/CameraShake (Rojo: src/shared/CameraShake.luau)
-- Requires: Spring.
--
-- Usage: CameraShake.shake(40)  -- about 10 is a light tap, 80 a big explosion
--
-- The offset is removed before the camera scripts run and re-applied after them. Without that, the
-- default camera reads last frame's shaken CFrame and the view drifts.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local Spring = require(script.Parent.Spring)

local UNDO_BINDING = "CameraShakeUndo"
local APPLY_BINDING = "CameraShakeApply"

local spring = Spring.new(Vector3.zero, 22, 0.35)
local applied = CFrame.identity
local bound = false

local function undo()
	local camera = workspace.CurrentCamera
	if camera then
		camera.CFrame *= applied:Inverse()
	end
	applied = CFrame.identity
end

local function apply(deltaTime: number)
	local offset = spring:step(deltaTime) -- degrees
	local camera = workspace.CurrentCamera
	if camera then
		applied = CFrame.Angles(math.rad(offset.X), math.rad(offset.Y), math.rad(offset.Z))
		camera.CFrame *= applied
	end
end

local function randomSign(): number
	return math.random() * 2 - 1
end

local CameraShake = {}

function CameraShake.shake(strength: number)
	if GuiService.ReducedMotionEnabled then
		return
	end
	if not bound then
		local priority = Enum.RenderPriority.Camera.Value
		RunService:BindToRenderStep(UNDO_BINDING, priority - 1, undo)
		RunService:BindToRenderStep(APPLY_BINDING, priority + 1, apply)
		bound = true
	end
	spring:impulse(Vector3.new(randomSign(), randomSign(), randomSign() * 0.5) * strength)
end

return CameraShake
