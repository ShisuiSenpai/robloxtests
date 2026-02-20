--[[
	CategoryManager.lua
	Manages category selection and difficulty progression
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Categories = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Categories"))
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

local CategoryManager = {}
CategoryManager.__index = CategoryManager

function CategoryManager.new()
	local self = setmetatable({}, CategoryManager)
	
	self.currentPhase = 1
	self.currentCategory = nil
	self.roundsCompleted = 0
	self.lastCategory = nil -- Prevent immediate repeats
	self.remotes = nil
	
	return self
end

function CategoryManager:Init(remotes)
	self.remotes = remotes
	print("[CategoryManager] Initialized")
end

function CategoryManager:Reset()
	self.currentPhase = 1
	self.currentCategory = nil
	self.roundsCompleted = 0
	self.lastCategory = nil
end

function CategoryManager:GetCurrentPhase()
	return self.currentPhase
end

function CategoryManager:GetCurrentCategory()
	return self.currentCategory
end

function CategoryManager:GetTurnTime()
	if self.currentPhase == 1 then
		return GameConfig.BASE_TURN_TIME
	else
		return GameConfig.PHASE2_TURN_TIME
	end
end

function CategoryManager:SelectNextCategory()
	-- Check if we should advance to Phase 2
	if self.currentPhase == 1 and self.roundsCompleted >= GameConfig.PHASE2_ROUND_THRESHOLD then
		self.currentPhase = 2
		print("[CategoryManager] Advanced to Phase 2!")
	end
	
	-- Get available categories for current phase
	local categoryNames = Categories.GetCategoryNames(self.currentPhase)
	
	-- Remove last category to prevent immediate repeat
	local available = {}
	for _, name in ipairs(categoryNames) do
		if name ~= self.lastCategory or #categoryNames == 1 then
			table.insert(available, name)
		end
	end
	
	-- Select random category
	local selectedIndex = math.random(1, #available)
	local selectedCategory = available[selectedIndex]
	
	self.lastCategory = self.currentCategory
	self.currentCategory = selectedCategory
	
	print("[CategoryManager] Selected category: " .. selectedCategory .. " (Phase " .. self.currentPhase .. ")")
	
	-- Broadcast to clients
	self:BroadcastCategory()
	
	return selectedCategory
end

function CategoryManager:CompleteRound()
	self.roundsCompleted = self.roundsCompleted + 1
	print("[CategoryManager] Round " .. self.roundsCompleted .. " completed")
end

function CategoryManager:BroadcastCategory()
	if not self.remotes then return end
	
	local categoryRemote = self.remotes:FindFirstChild("ShowCategory")
	if not categoryRemote then return end
	
	categoryRemote:FireAllClients({
		category = self.currentCategory,
		phase = self.currentPhase,
		turnTime = self:GetTurnTime()
	})
	
	-- Play new category sound
	local playSound = self.remotes:FindFirstChild("PlaySound")
	if playSound then
		playSound:FireAllClients("NewCategory")
	end
end

function CategoryManager:GetCategoryWords()
	if not self.currentCategory then return {} end
	return Categories.GetWords(self.currentCategory) or {}
end

function CategoryManager:IsValidWord(word)
	if not self.currentCategory then return false end
	return Categories.IsValidWord(self.currentCategory, word)
end

return CategoryManager
