# Math and CFrame cookbook

Every snippet assumes `root` and `target` are BaseParts.

## 1. Directions and ranges

```lua
local offset = target.Position - root.Position
local distance = offset.Magnitude
local flat = offset * Vector3.new(1, 0, 1) -- ignore height
-- .Unit of a zero vector is NaN, so guard it.
local direction = if flat.Magnitude > 1e-3 then flat.Unit else root.CFrame.LookVector

local inRange = distance <= 12
-- Dot of two unit vectors is the cosine of the angle: 1 ahead, 0 beside, -1 behind.
local inFront = root.CFrame.LookVector:Dot(direction) >= math.cos(math.rad(60))
-- Positive when the target is on the right.
local side = root.CFrame:PointToObjectSpace(target.Position).X
-- Signed angle around the up axis, in radians.
local turn = root.CFrame.LookVector:Angle(direction, Vector3.yAxis)
print(inRange, inFront, side, turn)
```

## 2. CFrame

A CFrame is a position plus an orientation. In `a * b`, `b` is applied in `a`'s local space, so order matters.

| Want | Code |
| --- | --- |
| Face a point | `CFrame.lookAt(position, point)` |
| Face a direction | `CFrame.lookAlong(position, direction)` |
| 5 studs in front (forward is -Z) | `root.CFrame * CFrame.new(0, 0, -5)` |
| Turn 90 degrees in place | `root.CFrame * CFrame.Angles(0, math.rad(90), 0)` |
| Move 5 studs along the world X axis | `root.CFrame + Vector3.xAxis * 5` |
| Offset of B from A | `a:ToObjectSpace(b)` |
| Put it back | `a * offset` |
| Local point to world | `cframe:PointToWorldSpace(point)` |
| World direction to local | `cframe:VectorToObjectSpace(direction)` |

Orbit a pivot, or place things in a ring:

```lua
local COUNT, RADIUS = 8, 20
local center = root.CFrame
for index = 1, COUNT do
	local angle = (index - 1) / COUNT * math.pi * 2
	local slot = center * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -RADIUS)
	print(slot.Position)
end
```

Rotate something around a different point, such as a door on its hinge:

```lua
local hinge = root.CFrame * CFrame.new(-root.Size.X / 2, 0, 0)
local offset = hinge:ToObjectSpace(root.CFrame) -- save this once, while the door is closed
root.CFrame = hinge * CFrame.Angles(0, math.rad(100), 0) * offset
```

Move a whole model with `model:PivotTo(cframe)`. Setting each part's position breaks welds and drifts.

## 3. Smoothing

`a:Lerp(b, 0.1)` every frame moves faster at higher frame rates. Derive the alpha from the frame time:

```lua
local RunService = game:GetService("RunService")
local camera = workspace.CurrentCamera
local SHARPNESS = 12 -- higher follows faster

RunService.PreRender:Connect(function(deltaTime: number)
	if camera then
		local alpha = 1 - math.exp(-SHARPNESS * deltaTime)
		camera.CFrame = camera.CFrame:Lerp(target.CFrame, alpha)
	end
end)
```

For motion that keeps momentum or bounces, use templates/Spring.luau. For a fixed start, end and duration, use TweenService.

## 4. Projectiles

Under gravity, `position = start + velocity * t + gravity * t^2 / 2`.

```lua
local gravity = Vector3.new(0, -workspace.Gravity, 0)

-- Velocity that lands on `goal` after `flightTime` seconds.
local function launchVelocity(start: Vector3, goal: Vector3, flightTime: number): Vector3
	return (goal - start - gravity * (flightTime * flightTime / 2)) / flightTime
end

-- Step the arc and raycast each segment, so fast projectiles cannot tunnel through walls.
local function trace(start: Vector3, velocity: Vector3, params: RaycastParams): RaycastResult?
	local STEP, LIFETIME = 1 / 30, 3
	local previous = start
	for index = 1, math.floor(LIFETIME / STEP) do
		local t = index * STEP
		local position = start + velocity * t + gravity * (t * t / 2)
		local hit = workspace:Raycast(previous, position - previous, params)
		if hit then
			return hit
		end
		previous = position
	end
	return nil
end

print(trace(root.Position, launchVelocity(root.Position, target.Position, 1), RaycastParams.new()))
```

`trace` answers "what would this hit". To animate a projectile, advance one step per frame.

## 5. Jump reach for obbies

Calculated for JumpHeight 7.2, WalkSpeed 16 and gravity 196.2. Confirm in a playtest.

| Landing height above takeoff | Horizontal travel in the air |
| --- | --- |
| 0 studs | 8.7 studs |
| 2.5 studs | 7.8 studs |
| 5 studs | 6.7 studs |

The body is about 2 studs wide, so an edge-to-edge gap slightly longer than the travel is still possible, but only with good timing. For a beginner obby keep flat gaps at 7 or less. templates/StudMap.luau allows 9 with a 2.5 rise, which is its hardest jump; lower `MAX_GAP` for young players.

## 6. Spatial queries

| Question | Call |
| --- | --- |
| What is along a line | `workspace:Raycast(origin, direction, params)` (direction includes the length) |
| Along a thick line | `workspace:Spherecast(origin, radius, direction, params)` |
| What is near a point | `workspace:GetPartBoundsInRadius(position, radius, overlap)` |
| What is inside a box | `workspace:GetPartBoundsInBox(cframe, size, overlap)` |

`RaycastParams` and `OverlapParams` take `ExcludeInstances` or `IncludeInstances`. Set `RespectCanCollide` to skip decorative parts.

## 7. Randomness

```lua
local random = Random.new() -- create once and reuse; pass a seed only for repeatable layouts

-- A uniform point in a circle. Without the square root, points bunch in the middle.
local function pointInCircle(center: Vector3, radius: number): Vector3
	local angle = random:NextNumber(0, math.pi * 2)
	local distance = radius * math.sqrt(random:NextNumber())
	return center + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
end

print(pointInCircle(root.Position, 10), random:NextInteger(1, 6), random:NextUnitVector())
```
