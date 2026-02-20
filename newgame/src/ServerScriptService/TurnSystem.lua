--[[
	TurnSystem.lua
	Manages turn order, timers, and word submission handling
	Wrong words just get rejected (no heart loss) - only timeout loses heart
	
	IMPORTANT: All user-generated text is filtered through Roblox's TextService
	to prevent inappropriate content from being displayed.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Players = game:GetService("Players")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

-- Cache for filtered text to avoid excessive API calls
local filterCache = {}
local FILTER_CACHE_EXPIRE = 60 -- Seconds before cache entry expires

-- Helper function to filter text using Roblox's TextService
local function FilterTextForBroadcast(text, fromPlayer)
	if not text or text == "" then
		return ""
	end
	
	-- Check cache first
	local cacheKey = fromPlayer.UserId .. ":" .. text
	local cached = filterCache[cacheKey]
	if cached and (tick() - cached.time) < FILTER_CACHE_EXPIRE then
		return cached.filtered
	end
	
	local success, result = pcall(function()
		local textObject = TextService:FilterStringAsync(text, fromPlayer.UserId)
		-- Use GetNonChatStringForBroadcastAsync for game content visible to all players
		return textObject:GetNonChatStringForBroadcastAsync()
	end)
	
	local filteredText
	if success then
		filteredText = result
	else
		-- If filtering fails, replace with hashtags for safety
		warn("[TurnSystem] Text filtering failed:", result)
		filteredText = string.rep("#", #text)
	end
	
	-- Cache the result
	filterCache[cacheKey] = {
		filtered = filteredText,
		time = tick()
	}
	
	return filteredText
end

-- Clean up old cache entries periodically
task.spawn(function()
	while true do
		task.wait(120) -- Clean every 2 minutes
		local now = tick()
		for key, entry in pairs(filterCache) do
			if (now - entry.time) > FILTER_CACHE_EXPIRE then
				filterCache[key] = nil
			end
		end
	end
end)

local TurnSystem = {}
TurnSystem.__index = TurnSystem

function TurnSystem.new()
	local self = setmetatable({}, TurnSystem)
	
	self.players = {}
	self.currentTurnIndex = 0
	self.currentPlayer = nil
	self.turnTime = GameConfig.BASE_TURN_TIME
	self.timeRemaining = 0
	self.isRunning = false
	self.timerConnection = nil
	
	self.remotes = nil
	self.wordValidator = nil
	self.heartSystem = nil
	self.categoryManager = nil
	
	-- Callbacks
	self.onTurnTimeout = nil
	self.onWordSubmitted = nil
	self.onTurnAdvanced = nil
	
	return self
end

function TurnSystem:Init(remotes, wordValidator, heartSystem, categoryManager)
	self.remotes = remotes
	self.wordValidator = wordValidator
	self.heartSystem = heartSystem
	self.categoryManager = categoryManager
	self.lobbyManager = nil -- Will be set later
	
	local submitRemote = remotes:FindFirstChild("SubmitWord")
	if submitRemote then
		submitRemote.OnServerEvent:Connect(function(player, word)
			self:HandleWordSubmission(player, word)
		end)
	end
	
	-- Handle typing updates - broadcast to all other players
	local typingRemote = remotes:FindFirstChild("TypingUpdate")
	if typingRemote then
		typingRemote.OnServerEvent:Connect(function(player, word)
			self:HandleTypingUpdate(player, word)
		end)
	end
	
	print("[TurnSystem] Initialized")
end

function TurnSystem:SetLobbyManager(lobbyManager)
	self.lobbyManager = lobbyManager
end

function TurnSystem:HandleTypingUpdate(player, word)
	-- Only broadcast if it's the current player's turn
	if player ~= self.currentPlayer then return end
	if not self.isRunning then return end
	
	-- CRITICAL: Filter the text before broadcasting to other players
	-- This prevents inappropriate content from being displayed
	local filteredWord = FilterTextForBroadcast(word, player)
	
	local typingRemote = self.remotes:FindFirstChild("TypingUpdate")
	if typingRemote then
		-- Broadcast FILTERED text to ALL players (including spectators)
		-- Use FireAllClients so eliminated players who are spectating can see
		for _, otherPlayer in ipairs(Players:GetPlayers()) do
			if otherPlayer ~= player then
				typingRemote:FireClient(otherPlayer, {
					player = player,
					playerName = player.Name,
					word = filteredWord -- Send filtered version
				})
			end
		end
		
		-- Also send filtered version back to the typing player so they see what others see
		-- This provides immediate feedback if their text is being filtered
		if filteredWord ~= word then
			typingRemote:FireClient(player, {
				player = player,
				playerName = player.Name,
				word = filteredWord,
				isFiltered = true -- Flag to indicate filtering occurred
			})
		end
	end
end

function TurnSystem:SetPlayers(players)
	self.players = players
	self.currentTurnIndex = 0
	print("[TurnSystem] Set " .. #players .. " players")
end

function TurnSystem:SetTurnTime(time)
	self.turnTime = time
end

function TurnSystem:Start()
	if #self.players == 0 then
		warn("[TurnSystem] Cannot start - no players!")
		return
	end
	
	self.isRunning = true
	self:NextTurn()
end

function TurnSystem:Stop()
	self.isRunning = false
	self:StopTimer()
end

function TurnSystem:GetCurrentPlayer()
	return self.currentPlayer
end

function TurnSystem:GetTimeRemaining()
	return self.timeRemaining
end

function TurnSystem:NextTurn()
	if not self.isRunning then return end
	
	local startIndex = self.currentTurnIndex
	local foundPlayer = false
	local attempts = 0
	
	repeat
		self.currentTurnIndex = self.currentTurnIndex + 1
		if self.currentTurnIndex > #self.players then
			self.currentTurnIndex = 1
		end
		
		local player = self.players[self.currentTurnIndex]
		if player and self.heartSystem:IsPlayerAlive(player) then
			self.currentPlayer = player
			foundPlayer = true
		end
		
		attempts = attempts + 1
	until foundPlayer or attempts > #self.players
	
	if not foundPlayer then
		print("[TurnSystem] No alive players found!")
		return
	end
	
	if self.categoryManager then
		self.turnTime = self.categoryManager:GetTurnTime()
	end
	
	self:StartTurn()
end

function TurnSystem:StartTurn()
	self.timeRemaining = self.turnTime
	
	self:BroadcastTurnUpdate()
	
	if self.remotes then
		local playSound = self.remotes:FindFirstChild("PlaySound")
		if playSound and self.currentPlayer then
			playSound:FireClient(self.currentPlayer, "TurnStart")
		end
	end
	
	self:StartTimer()
	
	if self.onTurnAdvanced then
		self.onTurnAdvanced(self.currentPlayer)
	end
end

function TurnSystem:StartTimer()
	self:StopTimer()
	
	local lastTick = tick()
	local lastWarningSecond = self.timeRemaining
	
	self.timerConnection = RunService.Heartbeat:Connect(function()
		if not self.isRunning then
			self:StopTimer()
			return
		end
		
		local now = tick()
		local delta = now - lastTick
		lastTick = now
		
		self.timeRemaining = self.timeRemaining - delta
		
		local currentSecond = math.ceil(self.timeRemaining)
		if currentSecond <= GameConfig.TIMER_WARNING_THRESHOLD and currentSecond ~= lastWarningSecond and currentSecond > 0 then
			lastWarningSecond = currentSecond
			
			if self.remotes and self.currentPlayer then
				local playSound = self.remotes:FindFirstChild("PlaySound")
				if playSound then
					playSound:FireClient(self.currentPlayer, "TimerTick")
				end
			end
		end
		
		if math.floor(self.timeRemaining * 10) % 1 == 0 then
			self:BroadcastTimerUpdate()
		end
		
		if self.timeRemaining <= 0 then
			self:HandleTimeout()
		end
	end)
end

function TurnSystem:StopTimer()
	if self.timerConnection then
		self.timerConnection:Disconnect()
		self.timerConnection = nil
	end
end

function TurnSystem:HandleTimeout()
	self:StopTimer()
	
	if not self.currentPlayer then return end
	
	local player = self.currentPlayer
	
	print("[TurnSystem] Timeout for player: " .. player.Name)
	
	if self.remotes then
		local playSound = self.remotes:FindFirstChild("PlaySound")
		if playSound then
			playSound:FireAllClients("TimeUp")
		end
	end
	
	-- Only lose heart on timeout
	if self.heartSystem then
		local eliminated = self.heartSystem:RemoveHeart(player, "Timeout")
		
		if self.onTurnTimeout then
			self.onTurnTimeout(player, eliminated)
		end
	end
	
	task.wait(0.5)
	self:NextTurn()
end

function TurnSystem:HandleWordSubmission(player, word)
	if player ~= self.currentPlayer then
		return
	end
	
	if not self.isRunning then return end
	
	-- Don't stop timer - player can keep trying until timeout
	
	local result, message = self.wordValidator:ValidateWord(word, player)
	
	print("[TurnSystem] Word '" .. word .. "' from " .. player.Name .. ": " .. result)
	
	if result == self.wordValidator.Result.Valid then
		self:StopTimer()
		self:HandleValidWord(player, word)
	else
		-- Wrong word - just reject it, let them try again
		self:HandleInvalidWord(player, word, result, message)
	end
end

function TurnSystem:HandleValidWord(player, word)
	-- Filter the word before broadcasting
	local filteredWord = FilterTextForBroadcast(word, player)
	
	if self.remotes then
		local wordRemote = self.remotes:FindFirstChild("WordSubmitted")
		if wordRemote then
			wordRemote:FireAllClients({
				player = player,
				playerName = player.Name,
				word = filteredWord -- Send filtered version
			})
		end
		
		local historyRemote = self.remotes:FindFirstChild("UpdateWordHistory")
		if historyRemote then
			-- Get filtered word history
			local history = self.wordValidator:GetWordHistory()
			-- Filter each word in history for display
			local filteredHistory = {}
			for _, entry in ipairs(history) do
				table.insert(filteredHistory, {
					word = FilterTextForBroadcast(entry.word, entry.player or player),
					player = entry.player,
					playerName = entry.playerName
				})
			end
			historyRemote:FireAllClients(filteredHistory)
		end
		
		local playSound = self.remotes:FindFirstChild("PlaySound")
		if playSound then
			playSound:FireAllClients("WordSubmit")
		end
	end
	
	if self.onWordSubmitted then
		self.onWordSubmitted(player, word, true)
	end
	
	task.wait(0.3)
	self:NextTurn()
end

function TurnSystem:HandleInvalidWord(player, word, result, message)
	-- Just notify client of rejection - NO heart loss
	if self.remotes then
		local rejectRemote = self.remotes:FindFirstChild("WordRejected")
		if rejectRemote then
			rejectRemote:FireClient(player, {
				word = word,
				reason = result,
				message = message
			})
		end
		
		local playSound = self.remotes:FindFirstChild("PlaySound")
		if playSound then
			playSound:FireClient(player, "WordInvalid")
		end
	end
	
	-- Timer keeps running - player can try again
end

function TurnSystem:BroadcastTurnUpdate()
	if not self.remotes then return end
	
	local turnRemote = self.remotes:FindFirstChild("UpdateTurn")
	if not turnRemote then return end
	
	-- Get chair number for camera
	local chairNumber = nil
	if self.lobbyManager and self.currentPlayer then
		chairNumber = self.lobbyManager:GetPlayerChair(self.currentPlayer)
	end
	
	turnRemote:FireAllClients({
		player = self.currentPlayer,
		playerName = self.currentPlayer and self.currentPlayer.Name or "",
		turnTime = self.turnTime,
		turnIndex = self.currentTurnIndex,
		chairNumber = chairNumber
	})
	
	-- Also broadcast camera update
	local cameraRemote = self.remotes:FindFirstChild("UpdateCamera")
	if cameraRemote and chairNumber then
		cameraRemote:FireAllClients({
			chairNumber = chairNumber,
			player = self.currentPlayer
		})
	end
end

function TurnSystem:BroadcastTimerUpdate()
	if not self.remotes then return end
	
	local timerRemote = self.remotes:FindFirstChild("UpdateTimer")
	if not timerRemote then return end
	
	timerRemote:FireAllClients({
		timeRemaining = self.timeRemaining,
		totalTime = self.turnTime,
		player = self.currentPlayer
	})
end

function TurnSystem:RemovePlayer(player)
	local wasCurrentPlayer = (self.currentPlayer == player)
	local removedIndex = nil
	
	-- Remove from players list
	for i, p in ipairs(self.players) do
		if p == player then
			removedIndex = i
			table.remove(self.players, i)
			-- Adjust current turn index if needed
			if i <= self.currentTurnIndex then
				self.currentTurnIndex = self.currentTurnIndex - 1
			end
			break
		end
	end
	
	-- Ensure turn index stays valid (at least 0, and wrap if needed)
	if #self.players > 0 then
		-- If index became 0 or negative, wrap to end of list
		if self.currentTurnIndex < 1 then
			self.currentTurnIndex = #self.players
		end
		-- If index is greater than player count, wrap to start
		if self.currentTurnIndex > #self.players then
			self.currentTurnIndex = 1
		end
	else
		-- No players left
		self.currentTurnIndex = 0
	end
	
	print("[TurnSystem] Removed player. Remaining: " .. #self.players .. ", TurnIndex: " .. self.currentTurnIndex)
	
	-- If it was this player's turn, advance to next
	if wasCurrentPlayer and self.isRunning then
		self:StopTimer()
		if #self.players > 0 then
			self:NextTurn()
		end
	end
end

function TurnSystem:Reset()
	self:Stop()
	self.players = {}
	self.currentTurnIndex = 0
	self.currentPlayer = nil
	self.timeRemaining = 0
end

return TurnSystem
