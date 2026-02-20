--[[
	LeaderboardManager.lua
	Manages player wins and DataStore persistence
]]

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")

local LeaderboardManager = {}
LeaderboardManager.__index = LeaderboardManager

-- DataStore for wins
local winsDataStore = nil
pcall(function()
	winsDataStore = DataStoreService:GetDataStore("DontRepeatWins")
end)

function LeaderboardManager.new()
	local self = setmetatable({}, LeaderboardManager)
	
	self.playerWins = {} -- Cache of player wins
	
	return self
end

function LeaderboardManager:Init()
	-- Set up player join/leave handlers
	Players.PlayerAdded:Connect(function(player)
		self:OnPlayerJoined(player)
	end)
	
	Players.PlayerRemoving:Connect(function(player)
		self:OnPlayerLeaving(player)
	end)
	
	-- Handle existing players
	for _, player in ipairs(Players:GetPlayers()) do
		self:OnPlayerJoined(player)
	end
	
	print("[LeaderboardManager] Initialized")
end

function LeaderboardManager:OnPlayerJoined(player)
	-- Create leaderstats folder
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player
	
	-- Create Wins value
	local wins = Instance.new("IntValue")
	wins.Name = "Wins"
	wins.Value = 0
	wins.Parent = leaderstats
	
	-- Load saved wins
	self:LoadPlayerWins(player)
end

function LeaderboardManager:OnPlayerLeaving(player)
	-- Save wins
	self:SavePlayerWins(player)
	
	-- Clean up cache
	self.playerWins[player.UserId] = nil
end

function LeaderboardManager:LoadPlayerWins(player)
	if not winsDataStore then
		warn("[LeaderboardManager] DataStore not available")
		return
	end
	
	local success, result = pcall(function()
		return winsDataStore:GetAsync("Player_" .. player.UserId)
	end)
	
	if success and result then
		self.playerWins[player.UserId] = result
		
		local leaderstats = player:FindFirstChild("leaderstats")
		if leaderstats then
			local winsValue = leaderstats:FindFirstChild("Wins")
			if winsValue then
				winsValue.Value = result
			end
		end
		
		print("[LeaderboardManager] Loaded " .. result .. " wins for " .. player.Name)
	else
		self.playerWins[player.UserId] = 0
	end
end

function LeaderboardManager:SavePlayerWins(player)
	if not winsDataStore then return end
	
	local wins = self.playerWins[player.UserId] or 0
	
	local success, err = pcall(function()
		winsDataStore:SetAsync("Player_" .. player.UserId, wins)
	end)
	
	if success then
		print("[LeaderboardManager] Saved " .. wins .. " wins for " .. player.Name)
	else
		warn("[LeaderboardManager] Failed to save wins for " .. player.Name .. ": " .. tostring(err))
	end
end

function LeaderboardManager:AddWin(player)
	if not player then return end
	
	-- Update cache
	self.playerWins[player.UserId] = (self.playerWins[player.UserId] or 0) + 1
	
	-- Update leaderstats
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats then
		local winsValue = leaderstats:FindFirstChild("Wins")
		if winsValue then
			winsValue.Value = self.playerWins[player.UserId]
		end
	end
	
	-- Save immediately
	self:SavePlayerWins(player)
	
	print("[LeaderboardManager] " .. player.Name .. " now has " .. self.playerWins[player.UserId] .. " wins!")
end

function LeaderboardManager:GetWins(player)
	if not player then return 0 end
	return self.playerWins[player.UserId] or 0
end

return LeaderboardManager
