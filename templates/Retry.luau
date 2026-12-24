--!strict
-- Retry: runs a yielding call that can fail (DataStore, MessagingService, HTTP) with exponential backoff.
-- Place at: ReplicatedStorage/Shared/Retry (Rojo: src/shared/Retry.luau)
--
-- Usage:
--   local ok, name = Retry.call("username", function()
--       return Players:GetNameFromUserIdAsync(userId)
--   end)

export type Options = {
	attempts: number?, -- total tries, default 4
	baseDelay: number?, -- wait after the first failure, default 1 second; doubles each time
	maxDelay: number?, -- default 30 seconds
	shouldRetry: ((message: string) -> boolean)?, -- return false for errors that can never succeed
}

local DEFAULT_ATTEMPTS = 4
local DEFAULT_BASE_DELAY = 1
local DEFAULT_MAX_DELAY = 30
local JITTER = 0.25 -- spreads retries from many servers apart

local Retry = {}

--[=[
	Returns true and the callback's result, or false and the last error message. Yields while it waits.
]=]
function Retry.call<T>(label: string, callback: () -> T, options: Options?): (boolean, T?, string?)
	local settings: Options = options or {}
	local attempts = settings.attempts or DEFAULT_ATTEMPTS
	local baseDelay = settings.baseDelay or DEFAULT_BASE_DELAY
	local maxDelay = settings.maxDelay or DEFAULT_MAX_DELAY
	local shouldRetry = settings.shouldRetry

	local message = "no attempts were made"
	for attempt = 1, attempts do
		local ok, result = pcall(callback)
		if ok then
			return true, result, nil
		end
		message = tostring(result)
		warn(`[Retry] {label} attempt {attempt}/{attempts} failed: {message}`)
		if attempt == attempts or (shouldRetry and not shouldRetry(message)) then
			break
		end
		local delay = math.min(baseDelay * 2 ^ (attempt - 1), maxDelay)
		task.wait(delay * (1 + math.random() * JITTER))
	end
	return false, nil, message
end

return Retry
