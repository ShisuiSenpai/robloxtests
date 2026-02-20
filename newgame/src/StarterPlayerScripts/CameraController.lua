--[[
	CameraController.lua
	Handles camera switching to chair cameras based on current turn
	Also manages player highlights (green for self, dark outline for opponents)
	Supports spectator mode for dead/lobby players
	
	IMPORTANT: This script ensures only one instance runs per player.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local remotes = ReplicatedStorage:WaitForChild("RemoteEvents", 10)

local CameraController = {}

-- Check if already initialized (prevent duplicate initialization)
local existingEvents = player:FindFirstChild("SpectatorEvents")
if existingEvents then
	print("[CameraController] Already initialized - cleaning up old instance")
	existingEvents:Destroy()
end

local existingValues = player:FindFirstChild("SpectatorValues")
if existingValues then
	existingValues:Destroy()
end

-- Create BindableEvents for communication with GameGui
local spectatorEvents = Instance.new("Folder")
spectatorEvents.Name = "SpectatorEvents"
spectatorEvents.Parent = player

local startSpectateEvent = Instance.new("BindableEvent")
startSpectateEvent.Name = "StartSpectate"
startSpectateEvent.Parent = spectatorEvents

local stopSpectateEvent = Instance.new("BindableEvent")
stopSpectateEvent.Name = "StopSpectate"
stopSpectateEvent.Parent = spectatorEvents

local spectatorStateChanged = Instance.new("BindableEvent")
spectatorStateChanged.Name = "StateChanged"
spectatorStateChanged.Parent = spectatorEvents

-- Store values for GameGui to read
local spectatorValues = Instance.new("Folder")
spectatorValues.Name = "SpectatorValues"
spectatorValues.Parent = player

local isGameActiveValue = Instance.new("BoolValue")
isGameActiveValue.Name = "IsGameActive"
isGameActiveValue.Value = false
isGameActiveValue.Parent = spectatorValues

local isPlayerAliveValue = Instance.new("BoolValue")
isPlayerAliveValue.Name = "IsPlayerAlive"
isPlayerAliveValue.Value = false
isPlayerAliveValue.Parent = spectatorValues

local isSpectatingValue = Instance.new("BoolValue")
isSpectatingValue.Name = "IsSpectating"
isSpectatingValue.Value = false
isSpectatingValue.Parent = spectatorValues

-- Camera settings
local defaultFOV = 70
local gameFOV = 65
local transitionTime = 0.8

local isGameActive = false
local currentChairCamera = nil
local originalCameraType = nil
local highlightInstances = {} -- Store highlight instances

-- Spectator state
local isPlayerAlive = false -- Is local player alive in the current game?
local isSpectating = false -- Is the player in spectator mode?
local lastKnownChair = nil -- Last chair camera to switch to when spectating

-- Callbacks for UI updates
local onSpectatorStateChanged = nil -- Callback when spectator state changes

function CameraController.SetSpectatorCallback(callback)
	onSpectatorStateChanged = callback
end

function CameraController.IsSpectating()
	return isSpectating
end

function CameraController.IsPlayerAlive()
	return isPlayerAlive
end

function CameraController.IsGameActive()
	return isGameActive
end

function CameraController.StartSpectating()
	print("[CameraController] StartSpectating called - isGameActive:", isGameActive, "isPlayerAlive:", isPlayerAlive, "lastKnownChair:", lastKnownChair)
	
	if not isGameActive then 
		print("[CameraController] Can't spectate - game not active")
		return false
	end
	if isPlayerAlive then 
		print("[CameraController] Can't spectate - player is alive")
		return false -- Can't spectate if alive
	end
	
	isSpectating = true
	isSpectatingValue.Value = true
	
	-- Switch to last known chair camera, or find a fallback
	local chairToUse = lastKnownChair
	
	-- If no lastKnownChair, try to find any valid chair with a camera
	if not chairToUse then
		local tableModel = workspace:FindFirstChild("Table")
		if tableModel then
			for i = 1, 9 do
				local chair = tableModel:FindFirstChild("Chair" .. i)
				if chair and chair:FindFirstChild("Camera") then
					chairToUse = i
					lastKnownChair = i -- Set it for future use
					print("[CameraController] Using fallback chair:", i)
					break
				end
			end
		end
	end
	
	if chairToUse then
		CameraController.SwitchToChairCamera(chairToUse, true) -- force = true
	else
		print("[CameraController] Warning: No chair found for spectating")
	end
	
	-- Notify via BindableEvent
	spectatorStateChanged:Fire(true)
	
	-- Notify callback (if any)
	if onSpectatorStateChanged then
		onSpectatorStateChanged(true)
	end
	
	print("[CameraController] Started spectating successfully")
	return true
end

function CameraController.StopSpectating()
	print("[CameraController] StopSpectating called")
	isSpectating = false
	isSpectatingValue.Value = false
	CameraController.ResetCamera()
	
	-- Notify via BindableEvent
	spectatorStateChanged:Fire(false)
	
	-- Notify callback (if any)
	if onSpectatorStateChanged then
		onSpectatorStateChanged(false)
	end
	
	print("[CameraController] Stopped spectating successfully")
end

-- Listen for events from GameGui
startSpectateEvent.Event:Connect(function()
	CameraController.StartSpectating()
end)

stopSpectateEvent.Event:Connect(function()
	CameraController.StopSpectating()
end)

function CameraController.Init()
	if not remotes then
		warn("[CameraController] RemoteEvents not found!")
		return
	end
	
	-- Listen for game state changes
	local updateState = remotes:FindFirstChild("UpdateGameState")
	if updateState then
		updateState.OnClientEvent:Connect(function(data)
			CameraController.OnGameStateChange(data.state)
		end)
	end
	
	-- Listen for camera updates (turn changes)
	local updateCamera = remotes:FindFirstChild("UpdateCamera")
	if updateCamera then
		updateCamera.OnClientEvent:Connect(function(data)
			if data.chairNumber then
				lastKnownChair = data.chairNumber
				-- Only switch camera if player is alive OR spectating
				if isPlayerAlive or isSpectating then
					CameraController.SwitchToChairCamera(data.chairNumber)
				end
			end
		end)
	end
	
	-- Also listen to UpdateTurn as backup (contains chairNumber)
	-- This ensures camera switches on EVERY turn change
	local updateTurn = remotes:FindFirstChild("UpdateTurn")
	if updateTurn then
		updateTurn.OnClientEvent:Connect(function(data)
			-- If we get a turn update, game must be active
			if data.chairNumber then
				lastKnownChair = data.chairNumber
				isGameActive = true -- Ensure game is marked active
				-- Only switch if alive OR spectating
				if isPlayerAlive or isSpectating then
					CameraController.SwitchToChairCamera(data.chairNumber)
				end
			end
		end)
	end
	
	-- Listen for player list updates (for highlights)
	local updatePlayers = remotes:FindFirstChild("UpdatePlayers")
	if updatePlayers then
		updatePlayers.OnClientEvent:Connect(function(playerData)
			-- Check if local player is in the game
			local foundSelf = false
			for _, data in ipairs(playerData) do
				if data.player == player then
					foundSelf = true
					break
				end
			end
			isPlayerAlive = foundSelf
			isPlayerAliveValue.Value = foundSelf
			
			-- Update highlights only if spectating or alive
			if isPlayerAlive or isSpectating then
				CameraController.UpdateHighlights(playerData)
			end
			
			-- Notify UI of state
			if onSpectatorStateChanged then
				onSpectatorStateChanged(isSpectating)
			end
		end)
	end
	
	-- Listen for eliminations (remove highlight)
	local eliminated = remotes:FindFirstChild("PlayerEliminated")
	if eliminated then
		eliminated.OnClientEvent:Connect(function(data)
			CameraController.RemoveHighlight(data.player)
			
			-- Check if local player was eliminated
			if data.player == player then
				isPlayerAlive = false
				
				-- Stop spectating and reset camera when eliminated
				if isSpectating then
					CameraController.StopSpectating()
				else
					CameraController.ResetCamera()
				end
				
				-- Notify UI
				if onSpectatorStateChanged then
					onSpectatorStateChanged(isSpectating)
				end
			end
			
			-- Only shake if alive or spectating
			if isPlayerAlive or isSpectating then
				CameraController.ShakeCamera(0.3, 3)
			end
		end)
	end
	
	-- Listen for game over
	local gameOver = remotes:FindFirstChild("GameOver")
	if gameOver then
		gameOver.OnClientEvent:Connect(function()
			isSpectating = false
			isPlayerAlive = false
			CameraController.ResetCamera()
			CameraController.ClearAllHighlights()
			
			-- Notify UI
			if onSpectatorStateChanged then
				onSpectatorStateChanged(false)
			end
		end)
	end
	
	print("[CameraController] Initialized")
end

function CameraController.OnGameStateChange(state)
	if state == "Playing" then
		isGameActive = true
		isGameActiveValue.Value = true
		-- isPlayerAlive will be set by UpdatePlayers event
		-- Camera will be set by UpdateCamera event (only if alive)
	elseif state == "Lobby" or state == "GameOver" then
		isGameActive = false
		isSpectating = false
		isPlayerAlive = false
		lastKnownChair = nil
		
		-- Update values
		isGameActiveValue.Value = false
		isPlayerAliveValue.Value = false
		isSpectatingValue.Value = false
		
		CameraController.ResetCamera()
		CameraController.ClearAllHighlights()
		
		-- Notify via BindableEvent
		spectatorStateChanged:Fire(false)
		
		-- Notify callback (if any)
		if onSpectatorStateChanged then
			onSpectatorStateChanged(false)
		end
	end
end

function CameraController.SwitchToChairCamera(chairNumber, force)
	if not isGameActive and not force then 
		print("[CameraController] Not switching - game not active")
		return 
	end
	
	-- Only switch if player is alive OR spectating (or forced)
	if not force and not isPlayerAlive and not isSpectating then
		print("[CameraController] Not switching - player not alive and not spectating")
		return
	end
	
	print("[CameraController] Switching to Chair" .. chairNumber .. " camera")
	
	local tableModel = workspace:FindFirstChild("Table")
	if not tableModel then
		warn("[CameraController] Table not found!")
		return
	end
	
	local chair = tableModel:FindFirstChild("Chair" .. chairNumber)
	if not chair then
		warn("[CameraController] Chair" .. chairNumber .. " not found!")
		return
	end
	
	local cameraPart = chair:FindFirstChild("Camera")
	if not cameraPart then
		warn("[CameraController] Camera part not found in Chair" .. chairNumber .. ". Make sure each chair has a 'Camera' part inside it!")
		return
	end
	
	-- Store original camera type if not already stored
	if not originalCameraType then
		originalCameraType = camera.CameraType
	end
	
	-- Set camera to scriptable for manual control
	camera.CameraType = Enum.CameraType.Scriptable
	
	-- Calculate camera CFrame (Left face looks at player)
	-- The camera part's Left face (-X axis) points at the player
	-- So we use the part's CFrame but look in the -X direction (Left)
	local camCFrame = cameraPart.CFrame * CFrame.Angles(0, math.rad(-90), 0)
	
	-- Smooth transition
	local tweenInfo = TweenInfo.new(
		transitionTime,
		Enum.EasingStyle.Quad,
		Enum.EasingDirection.Out
	)
	
	local tween = TweenService:Create(camera, tweenInfo, {
		CFrame = camCFrame,
		FieldOfView = gameFOV
	})
	
	tween:Play()
	currentChairCamera = chairNumber
end

function CameraController.ResetCamera()
	if originalCameraType then
		camera.CameraType = originalCameraType
		originalCameraType = nil
	else
		camera.CameraType = Enum.CameraType.Custom
	end
	
	-- Reset FOV
	local tweenInfo = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween = TweenService:Create(camera, tweenInfo, {
		FieldOfView = defaultFOV
	})
	tween:Play()
	
	currentChairCamera = nil
end

function CameraController.UpdateHighlights(playerData)
	-- Clear existing highlights first
	CameraController.ClearAllHighlights()
	
	for _, data in ipairs(playerData) do
		local targetPlayer = data.player
		if targetPlayer then
			CameraController.CreateHighlight(targetPlayer)
		end
	end
end

function CameraController.CreateHighlight(targetPlayer)
	local character = targetPlayer.Character
	if not character then return end
	
	-- Remove existing highlight if any
	local existingHighlight = character:FindFirstChild("PlayerHighlight")
	if existingHighlight then
		existingHighlight:Destroy()
	end
	
	local highlight = Instance.new("Highlight")
	highlight.Name = "PlayerHighlight"
	highlight.Adornee = character
	
	if targetPlayer == player then
		-- Self - green highlight
		highlight.FillColor = Color3.fromRGB(100, 200, 100)
		highlight.FillTransparency = 0.7
		highlight.OutlineColor = Color3.fromRGB(50, 150, 50)
		highlight.OutlineTransparency = 0
	else
		-- Opponent - dark outline only
		highlight.FillColor = Color3.fromRGB(50, 50, 50)
		highlight.FillTransparency = 1 -- No fill, just outline
		highlight.OutlineColor = Color3.fromRGB(80, 80, 80)
		highlight.OutlineTransparency = 0.3
	end
	
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = character
	
	-- Store reference
	highlightInstances[targetPlayer] = highlight
	
	-- Handle character respawning
	targetPlayer.CharacterAdded:Connect(function(newCharacter)
		task.wait(0.5) -- Wait for character to load
		if isGameActive and highlightInstances[targetPlayer] then
			CameraController.CreateHighlight(targetPlayer)
		end
	end)
end

function CameraController.RemoveHighlight(targetPlayer)
	if highlightInstances[targetPlayer] then
		highlightInstances[targetPlayer]:Destroy()
		highlightInstances[targetPlayer] = nil
	end
	
	-- Also try to remove from character directly
	if targetPlayer and targetPlayer.Character then
		local highlight = targetPlayer.Character:FindFirstChild("PlayerHighlight")
		if highlight then
			highlight:Destroy()
		end
	end
end

function CameraController.ClearAllHighlights()
	for targetPlayer, highlight in pairs(highlightInstances) do
		if highlight and highlight.Parent then
			highlight:Destroy()
		end
	end
	highlightInstances = {}
	
	-- Also clear from all player characters
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			local highlight = p.Character:FindFirstChild("PlayerHighlight")
			if highlight then
				highlight:Destroy()
			end
		end
	end
end

function CameraController.ShakeCamera(duration, intensity)
	if camera.CameraType ~= Enum.CameraType.Scriptable then return end
	
	local startCFrame = camera.CFrame
	local startTime = tick()
	
	local shakeConnection
	shakeConnection = RunService.RenderStepped:Connect(function()
		local elapsed = tick() - startTime
		
		if elapsed >= duration then
			shakeConnection:Disconnect()
			camera.CFrame = startCFrame
			return
		end
		
		local currentIntensity = intensity * (1 - (elapsed / duration))
		
		local offsetX = (math.random() - 0.5) * currentIntensity * 0.1
		local offsetY = (math.random() - 0.5) * currentIntensity * 0.1
		
		camera.CFrame = startCFrame * CFrame.new(offsetX, offsetY, 0)
	end)
end

-- Initialize
CameraController.Init()

return CameraController
