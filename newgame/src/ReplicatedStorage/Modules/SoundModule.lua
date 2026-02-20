--[[
	SoundModule.lua
	Central sound configuration for the Don't Repeat game
	Contains all sound IDs and volume settings
	
	NOTE: Using common Roblox library sounds that should work
	Replace with your own asset IDs for custom sounds
]]

local SoundModule = {}

-- Sound IDs (using common Roblox sounds)
SoundModule.Sounds = {
	-- Background Music
	BackgroundMusic = {
		Id = "rbxassetid://1845756489", -- Calm ambient music
		Volume = 0.2,
		Looped = true
	},
	
	-- Game Events
	RoundStart = {
		Id = "rbxassetid://5273330756", -- Whoosh reveal
		Volume = 0.5,
		Looped = false
	},
	
	NewCategory = {
		Id = "rbxassetid://5273330756", -- Swoosh transition
		Volume = 0.4,
		Looped = false
	},
	
	GameStart = {
		Id = "rbxassetid://4612373233", -- Game beginning
		Volume = 0.5,
		Looped = false
	},
	
	-- Player Actions
	WordSubmit = {
		Id = "rbxassetid://4612374295", -- Success ding
		Volume = 0.4,
		Looped = false
	},
	
	WordInvalid = {
		Id = "rbxassetid://4612374182", -- Error buzz
		Volume = 0.4,
		Looped = false
	},
	
	WordRepeated = {
		Id = "rbxassetid://4612374182", -- Wrong answer
		Volume = 0.4,
		Looped = false
	},
	
	Typing = {
		Id = "rbxassetid://4612373534", -- Keyboard click
		Volume = 0.15,
		Looped = false
	},
	
	-- Heart/Health
	LoseHeart = {
		Id = "rbxassetid://4612374182", -- Painful hit
		Volume = 0.5,
		Looped = false
	},
	
	Heartbeat = {
		Id = "rbxassetid://5273333514", -- Heartbeat loop
		Volume = 0.3,
		Looped = true
	},
	
	-- Elimination
	Elimination = {
		Id = "rbxassetid://5273334837", -- Cartoon explosion
		Volume = 0.6,
		Looped = false
	},
	
	-- Timer
	TimerTick = {
		Id = "rbxassetid://4612373534", -- Clock tick
		Volume = 0.25,
		Looped = false
	},
	
	TimerWarning = {
		Id = "rbxassetid://4612374295", -- Urgent beep
		Volume = 0.3,
		Looped = false
	},
	
	TimeUp = {
		Id = "rbxassetid://4612374182", -- Time's up buzzer
		Volume = 0.5,
		Looped = false
	},
	
	-- Victory
	Victory = {
		Id = "rbxassetid://4612373233", -- Winner celebration
		Volume = 0.6,
		Looped = false
	},
	
	-- UI
	ButtonClick = {
		Id = "rbxassetid://4612373534", -- UI click
		Volume = 0.25,
		Looped = false
	},
	
	ButtonHover = {
		Id = "rbxassetid://4612373534", -- Subtle hover
		Volume = 0.1,
		Looped = false
	},
	
	PlayerReady = {
		Id = "rbxassetid://4612374295", -- Ready confirmation
		Volume = 0.35,
		Looped = false
	},
	
	CountdownTick = {
		Id = "rbxassetid://4612373534", -- Countdown beep
		Volume = 0.35,
		Looped = false
	},
	
	TurnStart = {
		Id = "rbxassetid://4612374295", -- Your turn notification
		Volume = 0.4,
		Looped = false
	}
}

-- Get sound configuration by name
function SoundModule.GetSound(soundName)
	return SoundModule.Sounds[soundName]
end

-- Get all sound names
function SoundModule.GetAllSoundNames()
	local names = {}
	for name, _ in pairs(SoundModule.Sounds) do
		table.insert(names, name)
	end
	return names
end

return SoundModule
