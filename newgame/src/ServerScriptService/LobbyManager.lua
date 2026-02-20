--[[
	LobbyManager.lua
	Manages player spawning, seating, and lobby flow
	No ready system - game auto-starts when enough players
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

local LobbyManager = {}
LobbyManager.__index = LobbyManager

function LobbyManager.new()
	local self = setmetatable({}, LobbyManager)
	
	self.seatedPlayers = {} -- {chairNumber = player}
	self.playerChairs = {} -- {player = chairNumber}
	self.activePlayers = {} -- Players currently in the game
	self.remotes = nil
	
	return self
end

function LobbyManager:Init(remotes)
	self.remotes = remotes
	
	-- Handle player joining
	Players.PlayerAdded:Connect(function(player)
		self:OnPlayerJoined(player)
	end)
	
	-- Handle player leaving
	Players.PlayerRemoving:Connect(function(player)
		self:OnPlayerLeft(player)
	end)
	
	-- Handle existing players
	for _, player in ipairs(Players:GetPlayers()) do
		self:OnPlayerJoined(player)
	end
	
	print("[LobbyManager] Initialized")
end

function LobbyManager:OnPlayerJoined(player)
	-- Spawn at lobby
	self:SpawnAtLobby(player)
end

function LobbyManager:OnPlayerLeft(player)
	-- Remove from seated/active
	local chairNum = self.playerChairs[player]
	if chairNum then
		self.seatedPlayers[chairNum] = nil
		self.playerChairs[player] = nil
	end
	
	-- Remove from active players
	for i, p in ipairs(self.activePlayers) do
		if p == player then
			table.remove(self.activePlayers, i)
			break
		end
	end
end

function LobbyManager:GetRandomSpawnPoint(spawnLobby)
	-- Collect all spawn locations
	local spawnPoints = {}
	for i = 1, 6 do
		local spawn = spawnLobby:FindFirstChild("SpawnLocation" .. i)
		if spawn then
			table.insert(spawnPoints, spawn)
		end
	end
	
	-- Also check for generic SpawnLocation children
	for _, child in ipairs(spawnLobby:GetChildren()) do
		if child:IsA("SpawnLocation") or child:IsA("BasePart") then
			local alreadyAdded = false
			for _, sp in ipairs(spawnPoints) do
				if sp == child then
					alreadyAdded = true
					break
				end
			end
			if not alreadyAdded then
				table.insert(spawnPoints, child)
			end
		end
	end
	
	if #spawnPoints > 0 then
		return spawnPoints[math.random(1, #spawnPoints)]
	end
	
	return nil
end

function LobbyManager:SpawnAtLobby(player)
	-- Find lobby spawn
	local spawnLobby = workspace:FindFirstChild("SpawnLobby")
	if not spawnLobby then
		warn("[LobbyManager] SpawnLobby not found in Workspace!")
		return
	end
	
	-- Wait for character
	local character = player.Character or player.CharacterAdded:Wait()
	local humanoid = character:FindFirstChild("Humanoid")
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	
	if rootPart then
		-- Unseat if seated
		if humanoid and humanoid.Sit then
			humanoid.Sit = false
		end
		
		-- ALWAYS unlock the player when spawning at lobby
		if humanoid then
			humanoid.WalkSpeed = 16
			humanoid.JumpPower = 50
			humanoid.JumpHeight = 7.2
		end
		
		-- Teleport to lobby - handle different object types
		task.wait(0.1) -- Brief wait to ensure unseat
		
		local spawnPosition
		
		-- Try to get a random spawn point from the folder
		local randomSpawn = self:GetRandomSpawnPoint(spawnLobby)
		if randomSpawn then
			spawnPosition = randomSpawn.CFrame + Vector3.new(0, 3, 0)
		elseif spawnLobby:IsA("BasePart") or spawnLobby:IsA("SpawnLocation") then
			spawnPosition = spawnLobby.CFrame + Vector3.new(0, 3, 0)
		elseif spawnLobby:IsA("Model") then
			local primaryPart = spawnLobby.PrimaryPart or spawnLobby:FindFirstChildOfClass("Part")
			if primaryPart then
				spawnPosition = primaryPart.CFrame + Vector3.new(0, 3, 0)
			else
				spawnPosition = CFrame.new(0, 10, 0)
			end
		else
			warn("[LobbyManager] SpawnLobby has no valid spawn points! Using world origin.")
			spawnPosition = CFrame.new(0, 10, 0)
		end
		
		rootPart.CFrame = spawnPosition
	end
	
	-- Remove from seat tracking
	local chairNum = self.playerChairs[player]
	if chairNum then
		self.seatedPlayers[chairNum] = nil
		self.playerChairs[player] = nil
	end
end

function LobbyManager:GetPlayerCount()
	return #Players:GetPlayers()
end

-- Helper function to clear a seat of any existing occupant
local function ClearSeat(seat)
	if seat and seat:IsA("Seat") and seat.Occupant then
		local humanoid = seat.Occupant
		humanoid.Sit = false
		humanoid.Jump = true
		task.wait(0.1) -- Brief wait for unseat to take effect
	end
end

-- Seat ALL current players at the table (no ready system)
-- Players are seated SEQUENTIALLY: Chair1, Chair2, Chair3, etc. with no gaps
function LobbyManager:SeatAllPlayers()
	local tableModel = workspace:FindFirstChild("Table")
	if not tableModel then
		warn("[LobbyManager] Table not found in Workspace!")
		return {}
	end
	
	-- Reset tracking tables
	self.seatedPlayers = {}
	self.playerChairs = {}
	self.activePlayers = {}
	
	-- STEP 1: Clear ALL seats first to prevent conflicts
	for i = 1, GameConfig.MAX_PLAYERS do
		local chair = tableModel:FindFirstChild("Chair" .. i)
		if chair then
			local seat = chair:FindFirstChild("Seat")
			if seat then
				ClearSeat(seat)
			end
		end
	end
	
	-- Brief wait after clearing all seats
	task.wait(0.2)
	
	-- STEP 2: Get all players and sort them consistently by UserId
	-- This ensures the same order every time regardless of join timing
	local allPlayers = Players:GetPlayers()
	table.sort(allPlayers, function(a, b)
		return a.UserId < b.UserId
	end)
	
	-- STEP 3: Seat players sequentially (Chair1, Chair2, Chair3...)
	-- Only increment chairNum AFTER a successful seating
	local chairNum = 1
	local seatedCount = 0
	
	for _, player in ipairs(allPlayers) do
		-- Stop if we've reached max players
		if chairNum > GameConfig.MAX_PLAYERS then break end
		
		local character = player.Character
		if not character then
			print("[LobbyManager] Skipping " .. player.Name .. " - no character")
			continue
		end
		
		local humanoid = character:FindFirstChild("Humanoid")
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		
		if not humanoid or not rootPart then
			print("[LobbyManager] Skipping " .. player.Name .. " - missing humanoid/rootpart")
			continue
		end
		
		-- Find the next available chair
		local chair = tableModel:FindFirstChild("Chair" .. chairNum)
		if not chair then
			warn("[LobbyManager] Chair" .. chairNum .. " not found!")
			chairNum = chairNum + 1
			continue
		end
		
		local seat = chair:FindFirstChild("Seat")
		if seat and seat:IsA("Seat") then
			-- Clear seat again just in case
			ClearSeat(seat)
			
			-- Position character at seat
			rootPart.CFrame = seat.CFrame + Vector3.new(0, 2, 0)
			task.wait(0.1)
			
			-- Sit the player
			seat:Sit(humanoid)
			
			-- Verify the player is actually seated
			task.wait(0.1)
			if seat.Occupant == humanoid then
				-- Successfully seated
				self.seatedPlayers[chairNum] = player
				self.playerChairs[player] = chairNum
				table.insert(self.activePlayers, player)
				seatedCount = seatedCount + 1
				
				print("[LobbyManager] Seated " .. player.Name .. " on Chair" .. chairNum)
				
				-- Notify client
				if self.remotes then
					local seatRemote = self.remotes:FindFirstChild("SeatPlayer")
					if seatRemote then
						seatRemote:FireClient(player, chairNum)
					end
				end
				
				-- Only increment chair number after SUCCESSFUL seating
				chairNum = chairNum + 1
			else
				-- Seating failed, try to force it
				warn("[LobbyManager] Seat verification failed for " .. player.Name .. " on Chair" .. chairNum .. ", forcing position")
				rootPart.CFrame = seat.CFrame + Vector3.new(0, 2, 0)
				
				-- Still track them even if seat didn't work perfectly
				self.seatedPlayers[chairNum] = player
				self.playerChairs[player] = chairNum
				table.insert(self.activePlayers, player)
				seatedCount = seatedCount + 1
				
				if self.remotes then
					local seatRemote = self.remotes:FindFirstChild("SeatPlayer")
					if seatRemote then
						seatRemote:FireClient(player, chairNum)
					end
				end
				
				chairNum = chairNum + 1
			end
		else
			-- Fallback: just position at chair location
			warn("[LobbyManager] Seat not found inside Chair" .. chairNum .. ", using fallback")
			rootPart.CFrame = chair.CFrame + Vector3.new(0, 2, 0)
			
			self.seatedPlayers[chairNum] = player
			self.playerChairs[player] = chairNum
			table.insert(self.activePlayers, player)
			seatedCount = seatedCount + 1
			
			if self.remotes then
				local seatRemote = self.remotes:FindFirstChild("SeatPlayer")
				if seatRemote then
					seatRemote:FireClient(player, chairNum)
				end
			end
			
			chairNum = chairNum + 1
		end
	end
	
	print("[LobbyManager] Seated " .. seatedCount .. " players on chairs 1-" .. (chairNum - 1))
	return self.activePlayers
end

function LobbyManager:GetActivePlayers()
	return self.activePlayers
end

function LobbyManager:GetPlayerChair(player)
	return self.playerChairs[player]
end

function LobbyManager:GetChairPlayer(chairNum)
	return self.seatedPlayers[chairNum]
end

function LobbyManager:RemoveActivePlayer(player)
	-- Remove from active players list
	for i, p in ipairs(self.activePlayers) do
		if p == player then
			table.remove(self.activePlayers, i)
			break
		end
	end
end

function LobbyManager:ResetForNewGame()
	self.seatedPlayers = {}
	self.playerChairs = {}
	self.activePlayers = {}
	
	-- Send all players back to lobby
	for _, player in ipairs(Players:GetPlayers()) do
		self:SpawnAtLobby(player)
	end
end

return LobbyManager
