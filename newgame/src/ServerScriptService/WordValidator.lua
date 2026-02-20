--[[
	WordValidator.lua
	Validates words against categories and tracks used words
	Allows plurals (adds 's' or 'es' variants)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Categories = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Categories"))
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

local WordValidator = {}
WordValidator.__index = WordValidator

WordValidator.Result = {
	Valid = "Valid",
	Invalid = "Invalid",
	Repeated = "Repeated",
	TooShort = "TooShort",
	TooLong = "TooLong",
	Empty = "Empty"
}

function WordValidator.new()
	local self = setmetatable({}, WordValidator)
	
	self.usedWords = {}
	self.wordHistory = {}
	self.currentCategory = nil
	
	return self
end

function WordValidator:Init()
	print("[WordValidator] Initialized")
end

function WordValidator:SetCategory(categoryName)
	self.currentCategory = categoryName
	self:ClearHistory()
	print("[WordValidator] Category set to: " .. categoryName)
end

function WordValidator:ClearHistory()
	self.usedWords = {}
	self.wordHistory = {}
end

function WordValidator:NormalizeWord(word)
	if not word then return "" end
	
	word = string.gsub(word, "^%s*(.-)%s*$", "%1")
	word = string.lower(word)
	
	return word
end

-- Get the singular form of a word (remove common plural endings)
function WordValidator:GetSingularForm(word)
	-- Remove trailing 's' for simple plurals
	if string.sub(word, -1) == "s" and #word > 2 then
		local withoutS = string.sub(word, 1, -2)
		
		-- Handle 'es' endings (boxes -> box, dishes -> dish)
		if string.sub(word, -2) == "es" and #word > 3 then
			local withoutEs = string.sub(word, 1, -3)
			-- Check if base word ends in s, x, z, ch, sh
			local lastTwo = string.sub(withoutEs, -2)
			local lastOne = string.sub(withoutEs, -1)
			if lastOne == "s" or lastOne == "x" or lastOne == "z" or lastTwo == "ch" or lastTwo == "sh" then
				return withoutEs
			end
		end
		
		-- Handle 'ies' -> 'y' (berries -> berry)
		if string.sub(word, -3) == "ies" and #word > 4 then
			return string.sub(word, 1, -4) .. "y"
		end
		
		return withoutS
	end
	
	return word
end

-- Check if word matches (including plural variants)
function WordValidator:IsWordMatch(inputWord, validWord)
	-- Direct match
	if inputWord == validWord then
		return true
	end
	
	-- Check if input is plural of valid word
	local singularInput = self:GetSingularForm(inputWord)
	if singularInput == validWord then
		return true
	end
	
	-- Check if valid word is plural of input (input: dog, valid: dogs)
	local singularValid = self:GetSingularForm(validWord)
	if inputWord == singularValid then
		return true
	end
	
	-- Check common plural forms of the valid word
	local pluralS = validWord .. "s"
	local pluralEs = validWord .. "es"
	
	if inputWord == pluralS or inputWord == pluralEs then
		return true
	end
	
	-- Handle y -> ies (berry -> berries)
	if string.sub(validWord, -1) == "y" then
		local pluralIes = string.sub(validWord, 1, -2) .. "ies"
		if inputWord == pluralIes then
			return true
		end
	end
	
	return false
end

function WordValidator:ValidateWord(word, player)
	local normalizedWord = self:NormalizeWord(word)
	
	if normalizedWord == "" then
		return WordValidator.Result.Empty, "Please enter a word!"
	end
	
	if #normalizedWord < GameConfig.MIN_WORD_LENGTH then
		return WordValidator.Result.TooShort, "Word is too short!"
	end
	
	if #normalizedWord > GameConfig.MAX_WORD_LENGTH then
		return WordValidator.Result.TooLong, "Word is too long!"
	end
	
	-- Check if already used (including plural/singular variants)
	for usedWord, _ in pairs(self.usedWords) do
		if self:IsWordMatch(normalizedWord, usedWord) then
			return WordValidator.Result.Repeated, "'" .. string.upper(word) .. "' was already used!"
		end
	end
	
	-- Check if valid for category
	if not self.currentCategory then
		return WordValidator.Result.Invalid, "No category set!"
	end
	
	local words = Categories.GetWords(self.currentCategory)
	if not words then
		return WordValidator.Result.Invalid, "Invalid category!"
	end
	
	local isValid = false
	for _, validWord in ipairs(words) do
		if self:IsWordMatch(normalizedWord, string.lower(validWord)) then
			isValid = true
			break
		end
	end
	
	if not isValid then
		return WordValidator.Result.Invalid, "'" .. string.upper(word) .. "' is not valid!"
	end
	
	-- Word is valid - add to history
	self.usedWords[normalizedWord] = true
	table.insert(self.wordHistory, {
		word = word,
		normalizedWord = normalizedWord,
		player = player,
		playerName = player and player.Name or "Unknown"
	})
	
	return WordValidator.Result.Valid, "Correct!"
end

function WordValidator:GetWordHistory()
	return self.wordHistory
end

function WordValidator:GetUsedWordCount()
	local count = 0
	for _ in pairs(self.usedWords) do
		count = count + 1
	end
	return count
end

function WordValidator:IsWordUsed(word)
	local normalizedWord = self:NormalizeWord(word)
	return self.usedWords[normalizedWord] == true
end

function WordValidator:GetLastWord()
	if #self.wordHistory > 0 then
		return self.wordHistory[#self.wordHistory]
	end
	return nil
end

return WordValidator
