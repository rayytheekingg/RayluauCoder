--!strict
-- Spring: smooth, interruptible motion for numbers or Vector3s (camera, recoil, UI, pets).
-- Place at: ReplicatedStorage/Shared/Spring (Rojo: src/shared/Spring.luau)
--
-- Usage:
--   local recoil = Spring.new(Vector3.zero, 18, 0.6)
--   recoil:impulse(Vector3.new(2, 0, 0))
--   RunService.PreRender:Connect(function(deltaTime)
--       local offset = recoil:step(deltaTime)
--   end)

export type Spring<T> = {
	position: T,
	velocity: T,
	target: T,
	speed: number, -- higher is snappier; around 10 to 40 feels good
	damper: number, -- 1 settles without overshoot; below 1 bounces
	step: (self: Spring<T>, deltaTime: number) -> T,
	impulse: (self: Spring<T>, velocity: T) -> (),
}

local MAX_SUBSTEP = 1 / 240 -- keeps the integration stable at low frame rates
local MAX_STEP = 0.25 -- after a long hitch, do not simulate the whole gap

local Spring = {}

--[=[
	Creates a spring resting at `initial`.
]=]
function Spring.new<T>(initial: T, speed: number?, damper: number?): Spring<T>
	-- any: the same arithmetic works on numbers and Vector3s, which generics cannot express.
	local spring = {
		position = initial :: any,
		velocity = (initial :: any) * 0,
		target = initial :: any,
		speed = speed or 20,
		damper = damper or 1,
	}

	local methods = {}

	function methods.step(self: any, deltaTime: number): any
		local remaining = math.min(deltaTime, MAX_STEP)
		while remaining > 1e-9 do
			local h = math.min(remaining, MAX_SUBSTEP)
			local pull = (self.target - self.position) * (self.speed * self.speed)
			local drag = self.velocity * (2 * self.damper * self.speed)
			self.velocity += (pull - drag) * h
			self.position += self.velocity * h
			remaining -= h
		end
		return self.position
	end

	function methods.impulse(self: any, velocity: any)
		self.velocity += velocity
	end

	return (setmetatable(spring, { __index = methods }) :: any) :: Spring<T>
end

return Spring
