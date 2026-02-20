-- DisableReset.lua
-- Type: LocalScript
-- Location: StarterPlayerScripts
-- Purpose: Disables the "Reset Character" button in the Roblox menu

local StarterGui = game:GetService("StarterGui")

-- SetCore may not be available immediately, so we retry until it works
local function disableReset()
	local success, err = pcall(function()
		StarterGui:SetCore("ResetButtonCallback", false)
	end)
	return success
end

-- Keep trying until SetCore is available
while not disableReset() do
	task.wait(0.5)
end

print("[DisableReset] Reset button has been disabled")
