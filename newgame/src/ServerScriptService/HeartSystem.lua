--[[
	HeartSystem.lua
	Manages player hearts, damage, elimination, and heart rebuy system
	Includes proper MarketplaceService integration for Robux purchases
	Compatible with donation board processor system
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

local HeartSystem = {}
HeartSystem.__index = HeartSystem

-- IMPORTANT: Replace this with your actual Developer Product ID from Roblox Creator Dashboard
-- Create a Developer Product (NOT a Game Pass) for "Refill Hearts" with your desired price
local REBUY_PRODUCT_ID = 0 -- <-- REPLACE WITH YOUR DEVELOPER PRODUCT ID

-- Store reference to HeartSystem instance for receipt processing
local HeartSystemInstance = nil

function HeartSystem.new()
	local self = setmetatable({}, HeartSystem)
	
	self.playerHearts = {}
	self.remotes = nil
	self.onPlayerEliminated = nil
	self.onHeartLoss = nil
	
	-- Track who has already used their rebuy this round
	self.hasUsedRebuy = {}
	
	-- Track pending purchases (player -> true if waiting for purchase)
	self.pendingPurchases = {}
	
	-- Store instance reference
	HeartSystemInstance = self
	
	return self
end

function HeartSystem:Init(remotes)
	self.remotes = remotes
	
	-- Handle rebuy life requests (prompt purchase)
	local rebuyRemote = remotes:FindFirstChild("RebuyLife")
	if rebuyRemote then
		rebuyRemote.OnServerEvent:Connect(function(player)
			self:PromptRebuyPurchase(player)
		end)
	end
	
	-- Handle GetAllHearts requests (for spectators)
	local getAllHeartsRemote = remotes:FindFirstChild("GetAllHearts")
	if getAllHeartsRemote then
		getAllHeartsRemote.OnServerInvoke = function(requestingPlayer)
			return self:GetAllHeartsData()
		end
	end
	
	-- Set up MarketplaceService receipt processing
	self:SetupReceiptProcessing()
	
	print("[HeartSystem] Initialized with MarketplaceService")
end

function HeartSystem:SetupReceiptProcessing()
	-- PRIMARY METHOD: Use PromptProductPurchaseFinished
	-- This event ALWAYS fires when a purchase completes, regardless of ProcessReceipt handlers
	-- This makes it reliable even when other scripts (like donation board) control ProcessReceipt
	
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, isPurchased)
		print("[HeartSystem] PromptProductPurchaseFinished - ProductId:", productId, "Purchased:", isPurchased)
		
		if REBUY_PRODUCT_ID == 0 then return end
		if productId ~= REBUY_PRODUCT_ID then return end
		
		if not isPurchased then 
			-- Purchase was cancelled
			print("[HeartSystem] Purchase cancelled by user")
			if HeartSystemInstance then
				HeartSystemInstance.pendingPurchases[userId] = nil
			end
			return 
		end
		
		-- Purchase completed!
		local player = Players:GetPlayerByUserId(userId)
		if not player then
			warn("[HeartSystem] Player left after purchase")
			return
		end
		
		if HeartSystemInstance then
			print("[HeartSystem] Granting hearts via PromptProductPurchaseFinished")
			HeartSystemInstance.pendingPurchases[userId] = nil
			HeartSystemInstance:RefillHearts(player)
		end
	end)
	
	print("[HeartSystem] Set up PromptProductPurchaseFinished listener")
	
	-- SECONDARY: Also set up ProcessReceipt for proper purchase acknowledgment
	-- This tells Roblox the purchase was handled so it doesn't retry
	task.spawn(function()
		task.wait(3) -- Wait for donation board to initialize
		
		-- Check if donation board exists
		if shared["_db/connect"] then
			print("[HeartSystem] Donation board detected - registering processor")
			pcall(function()
				shared["_db/connect"]:AddProcessor("HeartSystem_Rebuy", "Highest", function(receiptInfo)
					if REBUY_PRODUCT_ID == 0 then return nil end
					if receiptInfo.ProductId ~= REBUY_PRODUCT_ID then return nil end
					
					print("[HeartSystem] ProcessReceipt acknowledging rebuy purchase")
					return Enum.ProductPurchaseDecision.PurchaseGranted
				end)
			end)
		elseif shared["_db/processors"] then
			print("[HeartSystem] Donation board processors detected - adding to table")
			table.insert(shared["_db/processors"], {
				name = "HeartSystem_Rebuy",
				callback = function(receiptInfo)
					if REBUY_PRODUCT_ID == 0 then return nil end
					if receiptInfo.ProductId ~= REBUY_PRODUCT_ID then return nil end
					return Enum.ProductPurchaseDecision.PurchaseGranted
				end,
				priority = 999
			})
		else
			-- No donation board, set up our own ProcessReceipt
			print("[HeartSystem] No donation board - setting up standalone ProcessReceipt")
			MarketplaceService.ProcessReceipt = function(receiptInfo)
				if REBUY_PRODUCT_ID == 0 then 
					return Enum.ProductPurchaseDecision.NotProcessedYet 
				end
				if receiptInfo.ProductId ~= REBUY_PRODUCT_ID then 
					return Enum.ProductPurchaseDecision.NotProcessedYet 
				end
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
		end
	end)
end

function HeartSystem:PromptRebuyPurchase(player)
	-- Check if player can rebuy
	if not self:CanPlayerRebuy(player) then
		warn("[HeartSystem] Player " .. player.Name .. " cannot rebuy (already used or eliminated)")
		return
	end
	
	-- Check if product ID is set
	if REBUY_PRODUCT_ID == 0 then
		warn("[HeartSystem] REBUY_PRODUCT_ID is not set! Please set your Developer Product ID.")
		-- For testing without a product, refill directly (REMOVE IN PRODUCTION)
		self:RefillHearts(player)
		return
	end
	
	-- Mark as pending purchase
	self.pendingPurchases[player.UserId] = true
	
	print("[HeartSystem] Prompting purchase for: " .. player.Name)
	
	-- Prompt the purchase
	local success, err = pcall(function()
		MarketplaceService:PromptProductPurchase(player, REBUY_PRODUCT_ID)
	end)
	
	if not success then
		warn("[HeartSystem] Failed to prompt purchase: " .. tostring(err))
		self.pendingPurchases[player.UserId] = nil
	end
end

function HeartSystem:CanPlayerRebuy(player)
	-- Check if already used rebuy this round
	if self.hasUsedRebuy[player] then
		return false
	end
	
	-- Check if player is still alive (has hearts)
	local currentHearts = self:GetHearts(player)
	if currentHearts <= 0 then
		return false
	end
	
	-- Check if already has max hearts (no need to rebuy)
	if currentHearts >= GameConfig.STARTING_HEARTS then
		return false
	end
	
	return true
end

function HeartSystem:RefillHearts(player)
	-- Mark that this player has used their rebuy
	self.hasUsedRebuy[player] = true
	
	-- Refill to max hearts
	self.playerHearts[player] = GameConfig.STARTING_HEARTS
	self:BroadcastHeartUpdate(player, true) -- true = refilled
	
	-- Stop heartbeat sound and play success sound
	if self.remotes then
		local stopSound = self.remotes:FindFirstChild("StopSound")
		if stopSound then
			stopSound:FireClient(player, "Heartbeat")
		end
		
		local playSound = self.remotes:FindFirstChild("PlaySound")
		if playSound then
			playSound:FireClient(player, "PlayerReady")
		end
	end
	
	print("[HeartSystem] Refilled hearts for: " .. player.Name)
end

function HeartSystem:SetEliminationCallback(callback)
	self.onPlayerEliminated = callback
end

function HeartSystem:SetHeartLossCallback(callback)
	self.onHeartLoss = callback
end

function HeartSystem:InitializePlayer(player)
	self.playerHearts[player] = GameConfig.STARTING_HEARTS
	self.hasUsedRebuy[player] = false -- Reset rebuy status for new game
	self:BroadcastHeartUpdate(player, false)
end

function HeartSystem:InitializePlayers(players)
	for _, player in ipairs(players) do
		self:InitializePlayer(player)
	end
end

function HeartSystem:GetHearts(player)
	return self.playerHearts[player] or 0
end

function HeartSystem:SetHearts(player, count)
	self.playerHearts[player] = math.max(0, count)
	self:BroadcastHeartUpdate(player, false)
end

function HeartSystem:RemoveHeart(player, reason)
	local currentHearts = self:GetHearts(player)
	if currentHearts <= 0 then return false end
	
	local previousHearts = currentHearts
	currentHearts = currentHearts - 1
	self.playerHearts[player] = currentHearts
	
	-- Play lose heart sound
	if self.remotes then
		local playSound = self.remotes:FindFirstChild("PlaySound")
		if playSound then
			playSound:FireClient(player, "LoseHeart")
			
			if currentHearts == 1 then
				playSound:FireClient(player, "Heartbeat")
			end
		end
	end
	
	-- Broadcast with lostHeart flag
	self:BroadcastHeartUpdate(player, false, true, previousHearts)
	
	-- Check for elimination
	local eliminated = currentHearts <= 0
	
	-- Call heart loss callback (for category change)
	if self.onHeartLoss then
		self.onHeartLoss(player, eliminated)
	end
	
	if eliminated then
		self:EliminatePlayer(player, reason)
		return true
	end
	
	return false
end

function HeartSystem:EliminatePlayer(player, reason)
	print("[HeartSystem] Player eliminated: " .. player.Name .. " - Reason: " .. (reason or "Unknown"))
	
	self:PlayEliminationEffect(player)
	
	if self.remotes then
		-- Stop heartbeat sound for eliminated player
		local stopSound = self.remotes:FindFirstChild("StopSound")
		if stopSound then
			stopSound:FireClient(player, "Heartbeat")
		end
		
		local eliminatedRemote = self.remotes:FindFirstChild("PlayerEliminated")
		if eliminatedRemote then
			eliminatedRemote:FireAllClients({
				player = player,
				playerName = player.Name,
				reason = reason
			})
		end
		
		local playSound = self.remotes:FindFirstChild("PlaySound")
		if playSound then
			playSound:FireAllClients("Elimination")
		end
	end
	
	if self.onPlayerEliminated then
		self.onPlayerEliminated(player)
	end
end

function HeartSystem:PlayEliminationEffect(player)
	local character = player.Character
	if not character then return end
	
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChild("Humanoid")
	
	if rootPart then
		local explosionPos = rootPart.Position
		
		-- Create actual Explosion instance for visual effect
		local explosion = Instance.new("Explosion")
		explosion.BlastRadius = 0 -- No damage radius
		explosion.BlastPressure = 0 -- No actual force to other objects
		explosion.DestroyJointRadiusPercent = 0 -- Don't break joints of other objects
		explosion.Position = explosionPos
		explosion.ExplosionType = Enum.ExplosionType.NoCraters -- No terrain damage
		explosion.Visible = true
		explosion.Parent = workspace
		
		-- Create cartoon smoke/poof particles
		local effectPart = Instance.new("Part")
		effectPart.Name = "ExplosionEffect"
		effectPart.Size = Vector3.new(1, 1, 1)
		effectPart.Position = explosionPos
		effectPart.Anchored = true
		effectPart.CanCollide = false
		effectPart.Transparency = 1
		effectPart.Parent = workspace
		
		-- Smoke/cloud particles
		local smokeParticles = Instance.new("ParticleEmitter")
		smokeParticles.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(220, 220, 220)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(180, 180, 180))
		})
		smokeParticles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 3),
			NumberSequenceKeypoint.new(0.5, 5),
			NumberSequenceKeypoint.new(1, 0)
		})
		smokeParticles.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(0.5, 0.5),
			NumberSequenceKeypoint.new(1, 1)
		})
		smokeParticles.Lifetime = NumberRange.new(0.8, 1.5)
		smokeParticles.Speed = NumberRange.new(15, 30)
		smokeParticles.SpreadAngle = Vector2.new(360, 360)
		smokeParticles.Rate = 0
		smokeParticles.RotSpeed = NumberRange.new(-100, 100)
		smokeParticles.Rotation = NumberRange.new(0, 360)
		smokeParticles.Parent = effectPart
		
		-- Sparkle/star particles for cartoon effect
		local sparkleParticles = Instance.new("ParticleEmitter")
		sparkleParticles.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 150)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 200, 100)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 150, 50))
		})
		sparkleParticles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 1.5),
			NumberSequenceKeypoint.new(1, 0)
		})
		sparkleParticles.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.7, 0.3),
			NumberSequenceKeypoint.new(1, 1)
		})
		sparkleParticles.Lifetime = NumberRange.new(0.3, 0.6)
		sparkleParticles.Speed = NumberRange.new(25, 50)
		sparkleParticles.SpreadAngle = Vector2.new(360, 360)
		sparkleParticles.Rate = 0
		sparkleParticles.LightEmission = 0.8
		sparkleParticles.LightInfluence = 0.2
		sparkleParticles.Parent = effectPart
		
		-- Emit the particles
		smokeParticles:Emit(40)
		sparkleParticles:Emit(25)
		
		Debris:AddItem(effectPart, 3)
		
		-- Make humanoid ragdoll and fly up
		if humanoid then
			-- Disable character controls and physics state
			humanoid:ChangeState(Enum.HumanoidStateType.Physics)
			humanoid.PlatformStand = true
			
			-- Break all Motor6D joints to create ragdoll effect
			for _, descendant in pairs(character:GetDescendants()) do
				if descendant:IsA("Motor6D") then
					-- Create ball socket to replace motor for ragdoll
					local socket = Instance.new("BallSocketConstraint")
					local a0 = Instance.new("Attachment")
					local a1 = Instance.new("Attachment")
					a0.Parent = descendant.Part0
					a1.Parent = descendant.Part1
					socket.Attachment0 = a0
					socket.Attachment1 = a1
					socket.Parent = descendant.Part0
					
					Debris:AddItem(socket, 2)
					Debris:AddItem(a0, 2)
					Debris:AddItem(a1, 2)
					
					descendant.Enabled = false
				end
			end
			
			-- Apply upward and random horizontal force
			if rootPart then
				rootPart.Anchored = false
				
				local bodyVelocity = Instance.new("BodyVelocity")
				bodyVelocity.Velocity = Vector3.new(
					math.random(-30, 30),
					80, -- Strong upward force
					math.random(-30, 30)
				)
				bodyVelocity.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
				bodyVelocity.Parent = rootPart
				Debris:AddItem(bodyVelocity, 0.2)
				
				-- Add spinning effect
				local bodyAngularVelocity = Instance.new("BodyAngularVelocity")
				bodyAngularVelocity.AngularVelocity = Vector3.new(
					math.random(-20, 20),
					math.random(-20, 20),
					math.random(-20, 20)
				)
				bodyAngularVelocity.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
				bodyAngularVelocity.Parent = rootPart
				Debris:AddItem(bodyAngularVelocity, 0.5)
			end
			
			-- Make all parts in character less heavy and more bouncy for cartoon effect
			for _, part in pairs(character:GetDescendants()) do
				if part:IsA("BasePart") then
					part.CanCollide = true
					-- Apply small random velocity to each part for scatter effect
					if part ~= rootPart then
						local randomVel = Instance.new("BodyVelocity")
						randomVel.Velocity = Vector3.new(
							math.random(-15, 15),
							math.random(20, 40),
							math.random(-15, 15)
						)
						randomVel.MaxForce = Vector3.new(5000, 5000, 5000)
						randomVel.Parent = part
						Debris:AddItem(randomVel, 0.15)
					end
				end
			end
		end
	end
end

function HeartSystem:BroadcastHeartUpdate(player, refilled, lostHeart, previousHearts)
	if not self.remotes then return end
	
	local heartsRemote = self.remotes:FindFirstChild("UpdateHearts")
	if not heartsRemote then return end
	
	local hearts = self:GetHearts(player)
	local canRebuy = self:CanPlayerRebuy(player)
	
	heartsRemote:FireAllClients({
		player = player,
		playerName = player.Name,
		hearts = hearts,
		maxHearts = GameConfig.STARTING_HEARTS,
		refilled = refilled or false,
		lostHeart = lostHeart or false,
		previousHearts = previousHearts,
		canRebuy = canRebuy
	})
end

function HeartSystem:IsPlayerAlive(player)
	return self:GetHearts(player) > 0
end

function HeartSystem:GetAlivePlayers(playerList)
	local alive = {}
	for _, player in ipairs(playerList) do
		if self:IsPlayerAlive(player) then
			table.insert(alive, player)
		end
	end
	return alive
end

function HeartSystem:GetAliveCount(playerList)
	return #self:GetAlivePlayers(playerList)
end

-- Get all hearts data for spectators
function HeartSystem:GetAllHeartsData()
	local heartsData = {}
	
	for player, hearts in pairs(self.playerHearts) do
		-- Make sure player still exists
		if player and player.Parent then
			table.insert(heartsData, {
				player = player,
				playerName = player.Name,
				hearts = hearts,
				maxHearts = GameConfig.STARTING_HEARTS
			})
		end
	end
	
	return heartsData
end

function HeartSystem:Reset()
	self.playerHearts = {}
	self.hasUsedRebuy = {}
	self.pendingPurchases = {}
end

function HeartSystem:CleanupPlayer(player)
	self.playerHearts[player] = nil
	self.hasUsedRebuy[player] = nil
	self.pendingPurchases[player.UserId] = nil
end

return HeartSystem
