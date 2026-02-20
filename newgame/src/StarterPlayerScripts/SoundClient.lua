--[[
	SoundClient.lua
	Handles all client-side sound playback
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer

-- Wait for modules
local Modules = ReplicatedStorage:WaitForChild("Modules", 10)
if not Modules then
	warn("[SoundClient] Modules folder not found!")
	return
end

local SoundModule = require(Modules:WaitForChild("SoundModule"))
local remotes = ReplicatedStorage:WaitForChild("RemoteEvents", 10)

local SoundClient = {}

-- Sound instance cache
local soundInstances = {}
local loopingSounds = {}

function SoundClient.Init()
	-- Create sound instances for all defined sounds
	for soundName, config in pairs(SoundModule.Sounds) do
		local sound = Instance.new("Sound")
		sound.Name = soundName
		sound.SoundId = config.Id
		sound.Volume = config.Volume
		sound.Looped = config.Looped or false
		sound.Parent = SoundService
		
		soundInstances[soundName] = sound
	end
	
	-- Listen for server sound events
	if remotes then
		local playSound = remotes:FindFirstChild("PlaySound")
		if playSound then
			playSound.OnClientEvent:Connect(function(soundName, options)
				SoundClient.PlaySound(soundName, options)
			end)
		end
		
		-- Listen for stop sound events
		local stopSound = remotes:FindFirstChild("StopSound")
		if stopSound then
			stopSound.OnClientEvent:Connect(function(soundName)
				if soundName then
					SoundClient.StopSound(soundName)
				else
					-- No sound name = stop all looping sounds (except background music)
					SoundClient.StopAllLoopingExceptMusic()
				end
			end)
		end
	end
	
	-- Start background music after short delay
	task.delay(2, function()
		SoundClient.PlaySound("BackgroundMusic")
	end)
	
	print("[SoundClient] Initialized with " .. SoundClient.GetSoundCount() .. " sounds")
end

function SoundClient.PlaySound(soundName, options)
	options = options or {}
	
	local soundConfig = SoundModule.GetSound(soundName)
	if not soundConfig then
		warn("[SoundClient] Unknown sound: " .. tostring(soundName))
		return
	end
	
	local sound = soundInstances[soundName]
	if not sound then
		warn("[SoundClient] Sound instance not found: " .. soundName)
		return
	end
	
	-- Handle looping sounds
	if soundConfig.Looped then
		-- Stop if already playing and requested to stop
		if options.stop then
			sound:Stop()
			loopingSounds[soundName] = nil
			return
		end
		
		-- Don't restart if already playing
		if sound.IsPlaying then
			return
		end
		
		loopingSounds[soundName] = sound
	end
	
	-- Apply options
	if options.volume then
		sound.Volume = options.volume
	else
		sound.Volume = soundConfig.Volume
	end
	
	if options.pitch then
		sound.PlaybackSpeed = options.pitch
	else
		sound.PlaybackSpeed = 1
	end
	
	-- Play the sound
	if soundConfig.Looped then
		sound:Play()
	else
		-- For non-looping sounds, clone to allow overlapping
		local clone = sound:Clone()
		clone.Parent = SoundService
		clone:Play()
		
		-- Clean up after playing
		clone.Ended:Connect(function()
			clone:Destroy()
		end)
	end
end

function SoundClient.StopSound(soundName)
	local sound = soundInstances[soundName]
	if sound and sound.IsPlaying then
		sound:Stop()
	end
	loopingSounds[soundName] = nil
end

function SoundClient.StopAllLooping()
	for name, sound in pairs(loopingSounds) do
		if sound then
			sound:Stop()
		end
	end
	loopingSounds = {}
end

function SoundClient.StopAllLoopingExceptMusic()
	for name, sound in pairs(loopingSounds) do
		if sound and name ~= "BackgroundMusic" then
			sound:Stop()
			loopingSounds[name] = nil
		end
	end
end

function SoundClient.GetSoundCount()
	local count = 0
	for _ in pairs(soundInstances) do
		count = count + 1
	end
	return count
end

-- Initialize
SoundClient.Init()

return SoundClient
