--[[
	SetupRemotes.lua
	Creates all RemoteEvents and RemoteFunctions for client-server communication
	This script should be required by the server on startup
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SetupRemotes = {}

-- List of all RemoteEvents needed
local remoteEvents = {
	-- Client → Server
	"SubmitWord",      -- Player submits a word answer
	"PlayerReady",     -- Player clicks ready in lobby
	"TypingUpdate",    -- Player is typing (client -> server -> all clients)
	
	-- Server → Client
	"UpdateGameState", -- Game state changes (Lobby, Playing, etc.)
	"UpdateTimer",     -- Timer updates during turns
	"UpdateHearts",    -- Heart count changes for a player
	"ShowCategory",    -- Display new category
	"WordSubmitted",   -- A word was successfully submitted
	"WordRejected",    -- A word was rejected (invalid/repeated)
	"PlayerEliminated",-- A player was eliminated
	"GameOver",        -- Game ended, show winner
	"PlaySound",       -- Play a sound on client
	"UpdateTurn",      -- Turn changed to a new player
	"UpdateWordHistory", -- Update the word history list
	"LobbyUpdate",     -- Lobby state update (players, ready status)
	"StartCountdown",  -- Lobby countdown started
	"SeatPlayer",      -- Tell client to seat a player
	"UpdateCamera",    -- Switch camera to current player's chair
	"UpdatePlayers",   -- Update player list for highlights
	"RebuyLife",       -- Player wants to rebuy a life (client -> server)
	"StopSound",       -- Stop a specific sound or all looping sounds
}

-- List of RemoteFunctions if needed
local remoteFunctions = {
	"GetGameState",    -- Client requests current game state
	"GetAllHearts",    -- Client requests current hearts for all players (for spectators)
}

function SetupRemotes.Init()
	-- Create RemoteEvents folder if it doesn't exist
	local eventsFolder = ReplicatedStorage:FindFirstChild("RemoteEvents")
	if not eventsFolder then
		eventsFolder = Instance.new("Folder")
		eventsFolder.Name = "RemoteEvents"
		eventsFolder.Parent = ReplicatedStorage
	end
	
	-- Create all RemoteEvents
	for _, eventName in ipairs(remoteEvents) do
		if not eventsFolder:FindFirstChild(eventName) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = eventName
			remote.Parent = eventsFolder
		end
	end
	
	-- Create all RemoteFunctions
	for _, funcName in ipairs(remoteFunctions) do
		if not eventsFolder:FindFirstChild(funcName) then
			local remote = Instance.new("RemoteFunction")
			remote.Name = funcName
			remote.Parent = eventsFolder
		end
	end
	
	print("[SetupRemotes] All remote events created successfully")
	return eventsFolder
end

-- Helper to get a remote event
function SetupRemotes.GetRemote(name)
	local eventsFolder = ReplicatedStorage:FindFirstChild("RemoteEvents")
	if eventsFolder then
		return eventsFolder:FindFirstChild(name)
	end
	return nil
end

return SetupRemotes
