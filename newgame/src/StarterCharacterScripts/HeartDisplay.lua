--[[
	HeartDisplay.lua
	Creates and manages the BillboardGui showing hearts above player heads
	Placed in StarterCharacterScripts so it runs for each character spawn
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local character = script.Parent
local humanoid = character:WaitForChild("Humanoid")
local head = character:WaitForChild("Head")

-- Wait for remotes
local remotes = ReplicatedStorage:WaitForChild("RemoteEvents")

-- Configuration
local HEART_SIZE = 24
local HEART_SPACING = 4
local MAX_HEARTS = 3
local HEART_IMAGE = "rbxassetid://6031094678" -- Red heart icon (replace with your asset)

local HeartDisplay = {}

-- Storage for all player heart displays
local heartDisplays = {} -- {player = billboardGui}

function HeartDisplay.Init()
	-- Create heart display for local character
	HeartDisplay.CreateHeartDisplay(character, player)
	
	-- Listen for heart updates
	remotes:WaitForChild("UpdateHearts").OnClientEvent:Connect(function(data)
		HeartDisplay.UpdatePlayerHearts(data.player, data.hearts, data.maxHearts)
	end)
	
	-- Create displays for existing characters
	for _, otherPlayer in ipairs(Players:GetPlayers()) do
		if otherPlayer ~= player and otherPlayer.Character then
			HeartDisplay.CreateHeartDisplay(otherPlayer.Character, otherPlayer)
		end
	end
	
	-- Handle new players
	Players.PlayerAdded:Connect(function(newPlayer)
		newPlayer.CharacterAdded:Connect(function(newChar)
			task.wait(0.5) -- Wait for character to load
			HeartDisplay.CreateHeartDisplay(newChar, newPlayer)
		end)
	end)
	
	-- Handle existing players getting new characters
	for _, otherPlayer in ipairs(Players:GetPlayers()) do
		if otherPlayer ~= player then
			otherPlayer.CharacterAdded:Connect(function(newChar)
				task.wait(0.5)
				HeartDisplay.CreateHeartDisplay(newChar, otherPlayer)
			end)
		end
	end
	
	print("[HeartDisplay] Initialized for " .. player.Name)
end

function HeartDisplay.CreateHeartDisplay(targetCharacter, targetPlayer)
	if not targetCharacter then return end
	
	local targetHead = targetCharacter:FindFirstChild("Head")
	if not targetHead then return end
	
	-- Remove existing display if any
	local existing = targetHead:FindFirstChild("HeartDisplay")
	if existing then
		existing:Destroy()
	end
	
	-- Create BillboardGui
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "HeartDisplay"
	billboard.Size = UDim2.new(0, (HEART_SIZE + HEART_SPACING) * MAX_HEARTS, 0, HEART_SIZE + 10)
	billboard.StudsOffset = Vector3.new(0, 2.5, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 50
	billboard.Parent = targetHead
	
	-- Create container frame
	local container = Instance.new("Frame")
	container.Name = "Container"
	container.Size = UDim2.new(1, 0, 1, 0)
	container.BackgroundTransparency = 1
	container.Parent = billboard
	
	-- Create layout for hearts
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, HEART_SPACING)
	layout.Parent = container
	
	-- Create heart images
	for i = 1, MAX_HEARTS do
		local heartFrame = Instance.new("Frame")
		heartFrame.Name = "Heart" .. i
		heartFrame.Size = UDim2.new(0, HEART_SIZE, 0, HEART_SIZE)
		heartFrame.BackgroundTransparency = 1
		heartFrame.LayoutOrder = i
		heartFrame.Parent = container
		
		local heartImage = Instance.new("ImageLabel")
		heartImage.Name = "HeartImage"
		heartImage.Size = UDim2.new(1, 0, 1, 0)
		heartImage.BackgroundTransparency = 1
		heartImage.Image = HEART_IMAGE
		heartImage.ImageColor3 = Color3.fromRGB(255, 80, 80)
		heartImage.Parent = heartFrame
	end
	
	-- Store reference
	heartDisplays[targetPlayer] = billboard
	
	-- Initially hide (shown during game)
	billboard.Enabled = false
	
	return billboard
end

function HeartDisplay.UpdatePlayerHearts(targetPlayer, hearts, maxHearts)
	if not targetPlayer then return end
	
	-- Find or create display
	local billboard = heartDisplays[targetPlayer]
	
	if not billboard or not billboard.Parent then
		-- Try to create if character exists
		if targetPlayer.Character then
			billboard = HeartDisplay.CreateHeartDisplay(targetPlayer.Character, targetPlayer)
		end
		if not billboard then return end
	end
	
	-- Show the display
	billboard.Enabled = true
	
	local container = billboard:FindFirstChild("Container")
	if not container then return end
	
	-- Update each heart
	for i = 1, maxHearts do
		local heartFrame = container:FindFirstChild("Heart" .. i)
		if heartFrame then
			local heartImage = heartFrame:FindFirstChild("HeartImage")
			if heartImage then
				if i <= hearts then
					-- Heart is active
					heartImage.ImageTransparency = 0
					heartImage.ImageColor3 = Color3.fromRGB(255, 80, 80)
				else
					-- Heart is lost
					heartImage.ImageTransparency = 0.7
					heartImage.ImageColor3 = Color3.fromRGB(100, 100, 100)
				end
			end
		end
	end
	
	-- If hearts changed, animate
	HeartDisplay.AnimateHeartLoss(billboard, hearts)
end

function HeartDisplay.AnimateHeartLoss(billboard, currentHearts)
	local container = billboard:FindFirstChild("Container")
	if not container then return end
	
	-- Find the heart that was just lost (current hearts + 1)
	local lostHeartIndex = currentHearts + 1
	local heartFrame = container:FindFirstChild("Heart" .. lostHeartIndex)
	
	if heartFrame then
		local heartImage = heartFrame:FindFirstChild("HeartImage")
		if heartImage then
			-- Shake animation
			local originalPos = heartFrame.Position
			
			-- Quick shake
			for i = 1, 3 do
				heartFrame.Position = originalPos + UDim2.new(0, math.random(-3, 3), 0, math.random(-3, 3))
				task.wait(0.05)
			end
			heartFrame.Position = originalPos
			
			-- Fade to gray
			TweenService:Create(heartImage, TweenInfo.new(0.3), {
				ImageTransparency = 0.7,
				ImageColor3 = Color3.fromRGB(100, 100, 100)
			}):Play()
		end
	end
	
	-- If at 1 heart, pulse the remaining heart
	if currentHearts == 1 then
		HeartDisplay.StartHeartPulse(billboard)
	end
end

function HeartDisplay.StartHeartPulse(billboard)
	local container = billboard:FindFirstChild("Container")
	if not container then return end
	
	local heartFrame = container:FindFirstChild("Heart1")
	if not heartFrame then return end
	
	-- Pulse animation loop
	task.spawn(function()
		while heartFrame and heartFrame.Parent do
			local heartImage = heartFrame:FindFirstChild("HeartImage")
			if not heartImage then break end
			
			-- Check if still at 1 heart (would need to track this better)
			if heartImage.ImageTransparency > 0.5 then break end
			
			-- Pulse bigger
			TweenService:Create(heartFrame, TweenInfo.new(0.3, Enum.EasingStyle.Sine), {
				Size = UDim2.new(0, HEART_SIZE * 1.2, 0, HEART_SIZE * 1.2)
			}):Play()
			
			task.wait(0.3)
			
			-- Pulse back
			TweenService:Create(heartFrame, TweenInfo.new(0.3, Enum.EasingStyle.Sine), {
				Size = UDim2.new(0, HEART_SIZE, 0, HEART_SIZE)
			}):Play()
			
			task.wait(0.5)
		end
	end)
end

function HeartDisplay.HideAllDisplays()
	for player, billboard in pairs(heartDisplays) do
		if billboard then
			billboard.Enabled = false
		end
	end
end

function HeartDisplay.ShowAllDisplays()
	for player, billboard in pairs(heartDisplays) do
		if billboard then
			billboard.Enabled = true
		end
	end
end

-- Initialize when character spawns
HeartDisplay.Init()

return HeartDisplay
