--[[
	GameConfig.lua
	Central configuration for the Don't Repeat game
	All game constants and settings in one place
]]

local GameConfig = {}

-- Player Settings
GameConfig.MAX_PLAYERS = 9
GameConfig.MIN_PLAYERS_TO_START = 2
GameConfig.STARTING_HEARTS = 3

-- Timer Settings
GameConfig.BASE_TURN_TIME = 15 -- Phase 1: 15 seconds per turn
GameConfig.PHASE2_TURN_TIME = 12 -- Phase 2: 12 seconds per turn
GameConfig.LOBBY_COUNTDOWN = 5 -- Seconds before game auto-starts when enough players

-- Difficulty Settings
GameConfig.PHASE2_ROUND_THRESHOLD = 5 -- Switch to Phase 2 after this many rounds

-- Game Flow
GameConfig.GAME_OVER_DELAY = 3 -- Seconds to show winner before resetting
GameConfig.ELIMINATION_DELAY = 2 -- Seconds to show elimination effect
GameConfig.CATEGORY_DISPLAY_TIME = 3 -- Seconds to show new category

-- UI Settings
GameConfig.TIMER_WARNING_THRESHOLD = 3 -- Start warning sound at this many seconds

-- Validation Settings
GameConfig.MIN_WORD_LENGTH = 2 -- Minimum characters for a valid word
GameConfig.MAX_WORD_LENGTH = 50 -- Maximum characters for a valid word

return GameConfig
