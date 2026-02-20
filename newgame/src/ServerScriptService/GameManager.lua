--[[
	GameManager.lua
	Main game orchestrator - coordinates all systems and manages game state
	Auto-starts when minimum players join (no ready button needed)
	Category changes whenever someone loses a heart
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))

local SetupRemotes = require(ReplicatedStorage:WaitForChild("RemoteEvents"):WaitForChild("SetupRemotes"))

local LobbyManager = require(script.Parent:WaitForChild("LobbyManager"))
local TurnSystem = require(script.Parent:WaitForChild("TurnSystem"))
local WordValidator = require(script.Parent:WaitForChild("WordValidator"))
local HeartSystem = require(script.Parent:WaitForChild("HeartSystem"))
local CategoryManager = require(script.Parent:WaitForChild("CategoryManager"))
local LeaderboardManager = require(script.Parent:WaitForChild("LeaderboardManager"))

local GameState = {
	Lobby = "Lobby",
	Starting = "Starting",
	Playing = "Playing",
	GameOver = "GameOver"
}

local GameManager = {}
GameManager.__index = GameManager

function GameManager.new()
	local self = setmetatable({}, GameManager)
	
	self.state = GameState.Lobby
	self.remotes = nil
	
	self.lobbyManager = LobbyManager.new()
	self.turnSystem = TurnSystem.new()
	self.wordValidator = WordValidator.new()
	self.heartSystem = HeartSystem.new()
	self.categoryManager = CategoryManager.new()
	self.leaderboardManager = LeaderboardManager.new()
	
	self.winner = nil
	self.countdownThread = nil
	self.countdownValue = 0
	
	return self
end

function GameManager:Init()
	print("[GameManager] Initializing...")
	
	self.remotes = SetupRemotes.Init()
	
	self.lobbyManager:Init(self.remotes)
	self.turnSystem:Init(self.remotes, self.wordValidator, self.heartSystem, self.categoryManager)
	self.turnSystem:SetLobbyManager(self.lobbyManager)
	self.wordValidator:Init()
	self.heartSystem:Init(self.remotes)
	self.categoryManager:Init(self.remotes)
	self.leaderboardManager:Init()
	
	-- Heart loss callback - change category when someone loses a heart
	self.heartSystem:SetHeartLossCallback(function(player, eliminated)
		if not eliminated and self.state == GameState.Playing then
			-- Player lost heart but not eliminated - change category
			self:ChangeCategory()
		end
	end)
	
	-- Elimination callback
	self.heartSystem:SetEliminationCallback(function(player)
		self:OnPlayerEliminated(player)
	end)
	
	local getStateRemote = self.remotes:FindFirstChild("GetGameState")
	if getStateRemote then
		getStateRemote.OnServerInvoke = function(player)
			return self:GetGameStateData()
		end
	end
	
	Players.PlayerAdded:Connect(function(player)
		self:OnPlayerCountChanged()
		
		-- When a player's character spawns/respawns, ensure they're unlocked if in lobby
		player.CharacterAdded:Connect(function(character)
			-- Wait for humanoid to load
			local humanoid = character:WaitForChild("Humanoid", 5)
			if humanoid then
				-- If the game is in lobby state, ensure the player can move
				if self.state == GameState.Lobby or self.state == GameState.GameOver then
					task.wait(0.1) -- Small delay to let character fully load
					humanoid.WalkSpeed = 16
					humanoid.JumpPower = 50
					humanoid.JumpHeight = 7.2
					print("[GameManager] Character spawned in lobby - ensuring unlocked: " .. player.Name)
				end
			end
		end)
	end)
	
	-- Also connect CharacterAdded for existing players
	for _, player in ipairs(Players:GetPlayers()) do
		player.CharacterAdded:Connect(function(character)
			local humanoid = character:WaitForChild("Humanoid", 5)
			if humanoid then
				if self.state == GameState.Lobby or self.state == GameState.GameOver then
					task.wait(0.1)
					humanoid.WalkSpeed = 16
					humanoid.JumpPower = 50
					humanoid.JumpHeight = 7.2
					print("[GameManager] Existing player character respawned in lobby - ensuring unlocked: " .. player.Name)
				end
			end
		end)
	end
	
	Players.PlayerRemoving:Connect(function(player)
		self:OnPlayerLeft(player)
		task.wait(0.1)
		self:OnPlayerCountChanged()
	end)
	
	self:StartLobbyLoop()
	self:BroadcastState()
	
	print("[GameManager] Initialized successfully!")
end

function GameManager:OnPlayerLeft(player)
	-- If game is playing, check if we need to end the game
	if self.state == GameState.Playing then
		-- Remove player from turn system
		self.turnSystem:RemovePlayer(player)
		
		-- Get remaining alive players
		local alivePlayers = self.heartSystem:GetAlivePlayers(self.lobbyManager:GetActivePlayers())
		
		print("[GameManager] Player left during game. Alive players: " .. #alivePlayers)
		
		if #alivePlayers <= 1 then
			if #alivePlayers == 1 then
				self.winner = alivePlayers[1]
			end
			self:EndGame()
		end
	end
end

function GameManager:OnPlayerCountChanged()
	self:BroadcastLobbyUpdate()
	
	if self.state == GameState.Lobby then
		if self:CanStartGame() then
			self:StartCountdown()
		end
	elseif self.state == GameState.Starting then
		if not self:CanStartGame() then
			self:CancelCountdown()
		end
	end
end

function GameManager:CanStartGame()
	local playerCount = #Players:GetPlayers()
	return playerCount >= GameConfig.MIN_PLAYERS_TO_START
end

function GameManager:StartLobbyLoop()
	task.spawn(function()
		-- Send immediate lobby update on startup so clients don't wait up to 1 sec for first display
		self:BroadcastLobbyUpdate()
		
		while true do
			task.wait(1)
			
			-- Only start countdown if we're in Lobby state (not already Starting)
			if self.state == GameState.Lobby then
				if self:CanStartGame() then
					self:StartCountdown()
				else
					-- Broadcast lobby update only when not starting
					self:BroadcastLobbyUpdate()
				end
			elseif self.state == GameState.Starting then
				-- Keep broadcasting lobby updates during countdown
				self:BroadcastLobbyUpdate()
			end
		end
	end)
end

function GameManager:BroadcastLobbyUpdate()
	if not self.remotes then return end
	
	local lobbyRemote = self.remotes:FindFirstChild("LobbyUpdate")
	if not lobbyRemote then return end
	
	local playerCount = #Players:GetPlayers()
	local payload = {
		playerCount = playerCount,
		minPlayers = GameConfig.MIN_PLAYERS_TO_START,
		canStart = self:CanStartGame()
	}
	
	-- Include countdown so clients always know when next game starts (fixes intermission not playing for late joiners)
	if self.state == GameState.Starting and self.countdownValue > 0 then
		payload.countdownRemaining = self.countdownValue
		payload.countdownTotal = GameConfig.LOBBY_COUNTDOWN
		payload.state = "Starting"
	elseif self.state == GameState.Lobby then
		payload.state = "Lobby"
	end
	
	lobbyRemote:FireAllClients(payload)
end

function GameManager:CancelCountdown()
	if self.countdownThread then
		task.cancel(self.countdownThread)
		self.countdownThread = nil
	end
	self.countdownValue = 0
	
	self.state = GameState.Lobby
	self:BroadcastState()
	self:BroadcastLobbyUpdate() -- Immediate update so clients show correct lobby state
	print("[GameManager] Countdown cancelled - not enough players")
end

function GameManager:StartCountdown()
	if self.state ~= GameState.Lobby then return end
	
	self.state = GameState.Starting
	self:BroadcastState()
	
	if self.countdownThread then
		task.cancel(self.countdownThread)
		self.countdownThread = nil
	end
	
	self.countdownValue = GameConfig.LOBBY_COUNTDOWN
	
	-- Immediately broadcast lobby update with countdown so clients see it without waiting for next loop
	self:BroadcastLobbyUpdate()
	
	self.countdownThread = task.spawn(function()
		-- Notify clients to start countdown
		local countdownRemote = self.remotes:FindFirstChild("StartCountdown")
		if countdownRemote then
			countdownRemote:FireAllClients(self.countdownValue)
		end
		
		local playSound = self.remotes:FindFirstChild("PlaySound")
		
		print("[GameManager] Starting countdown from:", self.countdownValue)
		
		-- Wait for the full countdown - count each second properly
		for i = self.countdownValue, 1, -1 do
			-- Update countdown value so LobbyUpdate can broadcast it (fixes late joiners / missed StartCountdown)
			self.countdownValue = i
			
			-- Check if we still have enough players
			if not self:CanStartGame() then
				self:CancelCountdown()
				return
			end
			
			-- Check if state was changed externally
			if self.state ~= GameState.Starting then
				print("[GameManager] Countdown cancelled - state changed to:", self.state)
				return
			end
			
			if i <= 3 and playSound then
				playSound:FireAllClients("CountdownTick")
			end
			
			print("[GameManager] Countdown:", i)
			task.wait(1)
		end
		
		-- Final check before starting
		if self.state ~= GameState.Starting then
			print("[GameManager] Countdown finished but state changed - not starting game")
			return
		end
		
		if not self:CanStartGame() then
			self:CancelCountdown()
			return
		end
		
		print("[GameManager] Countdown complete - starting game!")
		
		-- Countdown finished - start game
		self:StartGame()
	end)
end

function GameManager:StartGame()
	print("[GameManager] Starting game!")
	
	self.state = GameState.Playing
	self.winner = nil
	
	self.categoryManager:Reset()
	self.wordValidator:ClearHistory()
	self.heartSystem:Reset()
	
	local players = self.lobbyManager:SeatAllPlayers()
	
	if #players < GameConfig.MIN_PLAYERS_TO_START then
		print("[GameManager] Not enough players seated!")
		self:ResetToLobby()
		return
	end
	
	-- Lock players to chairs
	self:LockPlayersToChairs(players)
	
	self.heartSystem:InitializePlayers(players)
	self.turnSystem:SetPlayers(players)
	
	-- Broadcast player list for highlights
	self:BroadcastPlayers(players)
	
	local category = self.categoryManager:SelectNextCategory()
	self.wordValidator:SetCategory(category)
	
	self:BroadcastState()
	
	local playSound = self.remotes:FindFirstChild("PlaySound")
	if playSound then
		playSound:FireAllClients("GameStart")
	end
	
	task.wait(GameConfig.CATEGORY_DISPLAY_TIME)
	
	self.turnSystem:Start()
end

function GameManager:LockPlayersToChairs(players)
	for _, player in ipairs(players) do
		local character = player.Character
		if character then
			local humanoid = character:FindFirstChild("Humanoid")
			if humanoid then
				humanoid.WalkSpeed = 0
				humanoid.JumpPower = 0
				humanoid.JumpHeight = 0
			end
		end
	end
end

function GameManager:UnlockPlayer(player)
	local character = player.Character
	if character then
		local humanoid = character:FindFirstChild("Humanoid")
		if humanoid then
			humanoid.WalkSpeed = 16
			humanoid.JumpPower = 50
			humanoid.JumpHeight = 7.2
			print("[GameManager] Unlocked player: " .. player.Name)
		end
	end
	
	-- Also unlock when character respawns (in case character wasn't loaded yet)
	-- This ensures the player isn't stuck if their character respawns while locked
	task.spawn(function()
		local newCharacter = player.Character or player.CharacterAdded:Wait()
		if newCharacter then
			local newHumanoid = newCharacter:WaitForChild("Humanoid", 5)
			if newHumanoid then
				-- Only unlock if we're in Lobby state (not during active game)
				if self.state == GameState.Lobby or self.state == GameState.GameOver then
					newHumanoid.WalkSpeed = 16
					newHumanoid.JumpPower = 50
					newHumanoid.JumpHeight = 7.2
				end
			end
		end
	end)
end

function GameManager:ChangeCategory()
	print("[GameManager] Changing category after heart loss")
	
	self.categoryManager:CompleteRound()
	local category = self.categoryManager:SelectNextCategory()
	self.wordValidator:SetCategory(category)
end

function GameManager:OnPlayerEliminated(player)
	print("[GameManager] Player eliminated: " .. player.Name)
	
	self.lobbyManager:RemoveActivePlayer(player)
	
	task.wait(GameConfig.ELIMINATION_DELAY)
	
	-- Unlock and send back to lobby
	self:UnlockPlayer(player)
	self.lobbyManager:SpawnAtLobby(player)
	
	local alivePlayers = self.heartSystem:GetAlivePlayers(self.lobbyManager:GetActivePlayers())
	
	if #alivePlayers <= 1 then
		if #alivePlayers == 1 then
			self.winner = alivePlayers[1]
		end
		self:EndGame()
	else
		-- Change category after elimination too
		self:ChangeCategory()
	end
end

function GameManager:EndGame()
	print("[GameManager] Game Over!")
	
	self.state = GameState.GameOver
	self.turnSystem:Stop()
	
	if self.winner then
		print("[GameManager] Winner: " .. self.winner.Name)
		self.leaderboardManager:AddWin(self.winner)
	end
	
	local gameOverRemote = self.remotes:FindFirstChild("GameOver")
	if gameOverRemote then
		gameOverRemote:FireAllClients({
			winner = self.winner,
			winnerName = self.winner and self.winner.Name or "No one"
		})
	end
	
	local playSound = self.remotes:FindFirstChild("PlaySound")
	if playSound then
		playSound:FireAllClients("Victory")
	end
	
	task.wait(GameConfig.GAME_OVER_DELAY)
	self:ResetToLobby()
end

function GameManager:ResetToLobby()
	print("[GameManager] Resetting to lobby...")
	
	-- Cancel any existing countdown thread
	if self.countdownThread then
		task.cancel(self.countdownThread)
		self.countdownThread = nil
	end
	self.countdownValue = 0
	
	self.state = GameState.Lobby
	self.winner = nil
	
	self.turnSystem:Reset()
	self.wordValidator:ClearHistory()
	self.heartSystem:Reset()
	self.categoryManager:Reset()
	
	-- Stop all looping sounds (like heartbeat) for all players
	local stopSound = self.remotes:FindFirstChild("StopSound")
	if stopSound then
		stopSound:FireAllClients(nil) -- nil = stop all looping sounds except music
	end
	
	-- Unlock all players immediately
	for _, player in ipairs(Players:GetPlayers()) do
		self:UnlockPlayer(player)
	end
	
	self.lobbyManager:ResetForNewGame()
	
	-- Broadcast state change to ALL clients
	self:BroadcastState()
	self:BroadcastLobbyUpdate() -- Immediate lobby update so clients show countdown/waiting state right away
	
	-- Also send empty player list to reset highlights
	local playersRemote = self.remotes:FindFirstChild("UpdatePlayers")
	if playersRemote then
		playersRemote:FireAllClients({})
	end
	
	print("[GameManager] Lobby state broadcasted")
	
	-- Safety check: unlock all players again after a short delay
	-- This catches any edge cases where character wasn't ready
	task.delay(1, function()
		if self.state == GameState.Lobby then
			for _, player in ipairs(Players:GetPlayers()) do
				local character = player.Character
				if character then
					local humanoid = character:FindFirstChild("Humanoid")
					if humanoid and humanoid.WalkSpeed == 0 then
						print("[GameManager] Safety unlock for: " .. player.Name)
						humanoid.WalkSpeed = 16
						humanoid.JumpPower = 50
						humanoid.JumpHeight = 7.2
					end
				end
			end
		end
	end)
end

function GameManager:BroadcastState()
	if not self.remotes then return end
	
	local stateRemote = self.remotes:FindFirstChild("UpdateGameState")
	if not stateRemote then return end
	
	stateRemote:FireAllClients(self:GetGameStateData())
end

function GameManager:BroadcastPlayers(players)
	if not self.remotes then return end
	
	local playersRemote = self.remotes:FindFirstChild("UpdatePlayers")
	if not playersRemote then return end
	
	-- Build player data with chair info
	local playerData = {}
	for _, player in ipairs(players) do
		table.insert(playerData, {
			player = player,
			playerName = player.Name,
			userId = player.UserId,
			chairNumber = self.lobbyManager:GetPlayerChair(player)
		})
	end
	
	playersRemote:FireAllClients(playerData)
end

function GameManager:GetGameStateData()
	local data = {
		state = self.state,
		category = self.categoryManager:GetCurrentCategory(),
		phase = self.categoryManager:GetCurrentPhase(),
		turnTime = self.categoryManager:GetTurnTime(),
		currentPlayer = self.turnSystem:GetCurrentPlayer(),
		winner = self.winner
	}
	
	-- Include countdown for clients that request state during Starting (e.g. late joiners)
	if self.state == GameState.Starting and self.countdownValue > 0 then
		data.countdownRemaining = self.countdownValue
		data.countdownTotal = GameConfig.LOBBY_COUNTDOWN
	end
	
	return data
end

local gameManager = GameManager.new()
gameManager:Init()

return GameManager
