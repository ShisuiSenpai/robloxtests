--[[
	GameGui.lua
	Creates the game UI - Clean, minimal black & white design
	No backgrounds, fully transparent, simple
	All players can see what the current player is typing
	Supports spectator mode for dead/lobby players
	
	IMPORTANT: This script ensures only ONE GameGui exists per player.
	Uses a marker value to prevent multiple initializations.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- CRITICAL: Check if GameGui has already been initialized for this player
-- This prevents duplicate scripts from running when character respawns
local initMarker = player:FindFirstChild("_GameGuiInitialized")
if initMarker then
	print("[GameGui] Already initialized - skipping duplicate initialization")
	return -- Exit early, don't create duplicate UI
end

-- Create marker to prevent re-initialization
initMarker = Instance.new("BoolValue")
initMarker.Name = "_GameGuiInitialized"
initMarker.Value = true
initMarker.Parent = player

-- Also destroy any leftover GameGui (safety cleanup)
local existingGui = playerGui:FindFirstChild("GameGui")
if existingGui then
	print("[GameGui] Found orphan GameGui - destroying")
	existingGui:Destroy()
	task.wait()
end

-- Wait for remotes to be ready
local remotes = ReplicatedStorage:WaitForChild("RemoteEvents", 10)

-- Detect if player is on mobile
local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- UI scale factor for mobile (smaller UI)
local mobileScale = isMobile and 0.75 or 1.0
-- UI vertical offset for mobile (push UI down more)
local mobileYOffset = isMobile and 40 or 0

-- Spectator communication via BindableEvents (created by CameraController)
local spectatorEvents = nil
local spectatorValues = nil
local startSpectateEvent = nil
local stopSpectateEvent = nil
local spectatorStateChanged = nil

-- UI Colors (Black & White only, with subtle accents)
local Colors = {
	White = Color3.fromRGB(255, 255, 255),
	Black = Color3.fromRGB(0, 0, 0),
	Gray = Color3.fromRGB(150, 150, 150),
	DarkGray = Color3.fromRGB(80, 80, 80),
	LightGray = Color3.fromRGB(200, 200, 200),
	Error = Color3.fromRGB(180, 100, 100),
	Success = Color3.fromRGB(100, 180, 100),
}

-- Create the ScreenGui (only one will exist now)
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "GameGui"
screenGui.ResetOnSpawn = false -- Don't reset on spawn, we handle cleanup ourselves
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- =====================
-- INTERMISSION / STATUS (Top Center)
-- =====================
local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "StatusLabel"
statusLabel.Size = UDim2.new(0, 500 * mobileScale, 0, 40 * mobileScale)
statusLabel.Position = UDim2.new(0.5, -250 * mobileScale, 0, 20 + mobileYOffset)
statusLabel.BackgroundTransparency = 1
statusLabel.Font = Enum.Font.GothamMedium
statusLabel.TextColor3 = Colors.White
statusLabel.TextSize = math.floor(22 * mobileScale)
statusLabel.Text = ""
statusLabel.Parent = screenGui

-- =====================
-- CATEGORY DISPLAY (Top Center)
-- =====================
local categoryLabel = Instance.new("TextLabel")
categoryLabel.Name = "CategoryLabel"
categoryLabel.Size = UDim2.new(0, 500 * mobileScale, 0, 50 * mobileScale)
categoryLabel.Position = UDim2.new(0.5, -250 * mobileScale, 0, 20 + mobileYOffset)
categoryLabel.BackgroundTransparency = 1
categoryLabel.Font = Enum.Font.GothamBold
categoryLabel.TextColor3 = Colors.White
categoryLabel.TextSize = math.floor(32 * mobileScale)
categoryLabel.Text = ""
categoryLabel.Visible = false
categoryLabel.Parent = screenGui

-- Phase indicator
local phaseLabel = Instance.new("TextLabel")
phaseLabel.Name = "PhaseLabel"
phaseLabel.Size = UDim2.new(0, 100 * mobileScale, 0, 20 * mobileScale)
phaseLabel.Position = UDim2.new(0.5, -50 * mobileScale, 0, 70 * mobileScale + mobileYOffset)
phaseLabel.BackgroundTransparency = 1
phaseLabel.Font = Enum.Font.GothamMedium
phaseLabel.TextColor3 = Colors.Gray
phaseLabel.TextSize = math.floor(14 * mobileScale)
phaseLabel.Text = "Phase 1"
phaseLabel.Visible = false
phaseLabel.Parent = screenGui

-- =====================
-- TURN INDICATOR
-- =====================
local turnLabel = Instance.new("TextLabel")
turnLabel.Name = "TurnLabel"
turnLabel.Size = UDim2.new(0, 400 * mobileScale, 0, 30 * mobileScale)
turnLabel.Position = UDim2.new(0.5, -200 * mobileScale, 0, 95 * mobileScale + mobileYOffset)
turnLabel.BackgroundTransparency = 1
turnLabel.Font = Enum.Font.GothamMedium
turnLabel.TextColor3 = Colors.LightGray
turnLabel.TextSize = math.floor(18 * mobileScale)
turnLabel.Text = ""
turnLabel.Visible = false
turnLabel.Parent = screenGui

-- =====================
-- LINE-STYLE INPUT (Letters with underlines)
-- =====================
local inputContainer = Instance.new("Frame")
inputContainer.Name = "InputContainer"
inputContainer.Size = UDim2.new(0, 800 * mobileScale, 0, 80 * mobileScale) -- Wider to fit longer words
inputContainer.Position = UDim2.new(0.5, -400 * mobileScale, 0, 130 * mobileScale + mobileYOffset)
inputContainer.BackgroundTransparency = 1
inputContainer.ClipsDescendants = false -- IMPORTANT: Don't clip content
inputContainer.Visible = false
inputContainer.Parent = screenGui

-- Container for letters
local letterContainer = Instance.new("Frame")
letterContainer.Name = "LetterContainer"
letterContainer.Size = UDim2.new(1, 0, 0, 60 * mobileScale)
letterContainer.Position = UDim2.new(0, 0, 0, 0)
letterContainer.BackgroundTransparency = 1
letterContainer.ClipsDescendants = false -- IMPORTANT: Don't clip letters
letterContainer.Parent = inputContainer

local letterLayout = Instance.new("UIListLayout")
letterLayout.FillDirection = Enum.FillDirection.Horizontal
letterLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
letterLayout.SortOrder = Enum.SortOrder.LayoutOrder -- Sort by LayoutOrder, not Name (fixes ordering after 10+ characters)
letterLayout.Padding = UDim.new(0, math.floor(2 * mobileScale)) -- Reduced padding for more characters
letterLayout.Parent = letterContainer

-- Hidden text input
local hiddenInput = Instance.new("TextBox")
hiddenInput.Name = "HiddenInput"
hiddenInput.Size = UDim2.new(0, 1, 0, 1)
hiddenInput.Position = UDim2.new(0, -100, 0, -100)
hiddenInput.BackgroundTransparency = 1
hiddenInput.TextTransparency = 1
hiddenInput.Text = ""
hiddenInput.ClearTextOnFocus = false
hiddenInput.Parent = inputContainer

-- Timer bar
local timerBarBg = Instance.new("Frame")
timerBarBg.Name = "TimerBarBg"
timerBarBg.Size = UDim2.new(0, 300 * mobileScale, 0, 3)
timerBarBg.Position = UDim2.new(0.5, -150 * mobileScale, 0, 65 * mobileScale)
timerBarBg.BackgroundColor3 = Colors.DarkGray
timerBarBg.BackgroundTransparency = 0.5
timerBarBg.BorderSizePixel = 0
timerBarBg.Parent = inputContainer

local timerBarFill = Instance.new("Frame")
timerBarFill.Name = "TimerBarFill"
timerBarFill.Size = UDim2.new(1, 0, 1, 0)
timerBarFill.BackgroundColor3 = Colors.White
timerBarFill.BorderSizePixel = 0
timerBarFill.Parent = timerBarBg

-- Timer text
local timerLabel = Instance.new("TextLabel")
timerLabel.Name = "TimerLabel"
timerLabel.Size = UDim2.new(0, 40 * mobileScale, 0, 20 * mobileScale)
timerLabel.Position = UDim2.new(0.5, -20 * mobileScale, 0, 70 * mobileScale)
timerLabel.BackgroundTransparency = 1
timerLabel.Font = Enum.Font.GothamMedium
timerLabel.TextColor3 = Colors.Gray
timerLabel.TextSize = math.floor(14 * mobileScale)
timerLabel.Text = "15"
timerLabel.Parent = inputContainer

-- =====================
-- WORD HISTORY (Right Side)
-- =====================
local historyFrame = Instance.new("Frame")
historyFrame.Name = "WordHistory"
historyFrame.Size = UDim2.new(0, 180, 0, 300)
historyFrame.Position = UDim2.new(1, -200, 0, 120)
historyFrame.BackgroundTransparency = 1
historyFrame.Visible = false
historyFrame.Parent = screenGui

local historyTitle = Instance.new("TextLabel")
historyTitle.Name = "Title"
historyTitle.Size = UDim2.new(1, 0, 0, 30)
historyTitle.BackgroundTransparency = 1
historyTitle.Font = Enum.Font.GothamBold
historyTitle.TextColor3 = Colors.LightGray
historyTitle.TextSize = 16
historyTitle.Text = "USED WORDS"
historyTitle.TextXAlignment = Enum.TextXAlignment.Right
historyTitle.Parent = historyFrame

local historyScroll = Instance.new("ScrollingFrame")
historyScroll.Name = "WordList"
historyScroll.Size = UDim2.new(1, 0, 1, -30)
historyScroll.Position = UDim2.new(0, 0, 0, 28)
historyScroll.BackgroundTransparency = 1
historyScroll.BorderSizePixel = 0
historyScroll.ScrollBarThickness = 2
historyScroll.ScrollBarImageColor3 = Colors.DarkGray
historyScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
historyScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
historyScroll.Parent = historyFrame

local historyLayout = Instance.new("UIListLayout")
historyLayout.Padding = UDim.new(0, 2)
historyLayout.SortOrder = Enum.SortOrder.LayoutOrder
historyLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
historyLayout.Parent = historyScroll

-- =====================
-- FEEDBACK LABEL
-- =====================
local feedbackLabel = Instance.new("TextLabel")
feedbackLabel.Name = "FeedbackLabel"
feedbackLabel.Size = UDim2.new(0, 400 * mobileScale, 0, 25 * mobileScale)
feedbackLabel.Position = UDim2.new(0.5, -200 * mobileScale, 0, 220 * mobileScale + mobileYOffset)
feedbackLabel.BackgroundTransparency = 1
feedbackLabel.Font = Enum.Font.GothamMedium
feedbackLabel.TextColor3 = Colors.Gray
feedbackLabel.TextSize = math.floor(14 * mobileScale)
feedbackLabel.Text = ""
feedbackLabel.Parent = screenGui

-- =====================
-- WINNER DISPLAY (Simple text at top)
-- =====================
local winnerLabel = Instance.new("TextLabel")
winnerLabel.Name = "WinnerLabel"
winnerLabel.Size = UDim2.new(0, 500 * mobileScale, 0, 50 * mobileScale)
winnerLabel.Position = UDim2.new(0.5, -250 * mobileScale, 0, 30 + mobileYOffset)
winnerLabel.BackgroundTransparency = 1
winnerLabel.Font = Enum.Font.GothamBold
winnerLabel.TextColor3 = Colors.White
winnerLabel.TextSize = math.floor(28 * mobileScale)
winnerLabel.Text = ""
winnerLabel.Visible = false
winnerLabel.Parent = screenGui

-- =====================
-- REBUY LIFE UI (Bottom popup)
-- =====================
local rebuyContainer = Instance.new("Frame")
rebuyContainer.Name = "RebuyContainer"
rebuyContainer.Size = UDim2.new(0, 280, 0, 90)
rebuyContainer.Position = UDim2.new(0.5, -140, 1, 100) -- Start below screen
rebuyContainer.AnchorPoint = Vector2.new(0, 0)
rebuyContainer.BackgroundColor3 = Colors.Black
rebuyContainer.BackgroundTransparency = 0.3
rebuyContainer.BorderSizePixel = 0
rebuyContainer.Visible = false
rebuyContainer.Parent = screenGui

local rebuyCorner = Instance.new("UICorner")
rebuyCorner.CornerRadius = UDim.new(0, 12)
rebuyCorner.Parent = rebuyContainer

local rebuyStroke = Instance.new("UIStroke")
rebuyStroke.Color = Colors.White
rebuyStroke.Transparency = 0.7
rebuyStroke.Thickness = 1
rebuyStroke.Parent = rebuyContainer

local rebuyText = Instance.new("TextLabel")
rebuyText.Name = "RebuyText"
rebuyText.Size = UDim2.new(1, 0, 0, 35)
rebuyText.Position = UDim2.new(0, 0, 0, 8)
rebuyText.BackgroundTransparency = 1
rebuyText.Font = Enum.Font.GothamMedium
rebuyText.TextColor3 = Colors.White
rebuyText.TextSize = 14
rebuyText.Text = "Lost a life? Get back in!"
rebuyText.Parent = rebuyContainer

local rebuyButton = Instance.new("TextButton")
rebuyButton.Name = "RebuyButton"
rebuyButton.Size = UDim2.new(0, 200, 0, 36)
rebuyButton.Position = UDim2.new(0.5, -100, 0, 45)
rebuyButton.BackgroundColor3 = Colors.White
rebuyButton.BackgroundTransparency = 0.1
rebuyButton.BorderSizePixel = 0
rebuyButton.Font = Enum.Font.GothamBold
rebuyButton.TextColor3 = Colors.Black
rebuyButton.TextSize = 15
rebuyButton.Text = "REFILL HEARTS - 25 R$"
rebuyButton.AutoButtonColor = true
rebuyButton.Parent = rebuyContainer

local rebuyButtonCorner = Instance.new("UICorner")
rebuyButtonCorner.CornerRadius = UDim.new(0, 8)
rebuyButtonCorner.Parent = rebuyButton

-- Close button (X)
local rebuyClose = Instance.new("TextButton")
rebuyClose.Name = "CloseButton"
rebuyClose.Size = UDim2.new(0, 24, 0, 24)
rebuyClose.Position = UDim2.new(1, -28, 0, 4)
rebuyClose.BackgroundTransparency = 1
rebuyClose.Font = Enum.Font.GothamBold
rebuyClose.TextColor3 = Colors.Gray
rebuyClose.TextSize = 16
rebuyClose.Text = "X"
rebuyClose.Parent = rebuyContainer

-- Game state (declared early for rebuy UI)
local isMyTurn = false

-- Rebuy UI state
local rebuyVisible = false
local canShowRebuy = false -- Can we show rebuy (lost a heart, haven't refilled)
local hasUsedRebuyThisRound = false -- Already used rebuy this round

local function ShowRebuyUI()
	-- Show rebuy UI whenever player can rebuy (regardless of whose turn it is)
	if rebuyVisible then return end
	if not canShowRebuy then return end
	if hasUsedRebuyThisRound then return end
	
	rebuyVisible = true
	rebuyContainer.Visible = true
	rebuyContainer.Position = UDim2.new(0.5, -140, 1, 100) -- Below screen
	
	-- Slide up animation
	local tween = TweenService:Create(rebuyContainer, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, -140, 1, -110)
	})
	tween:Play()
end

local function HideRebuyUI()
	if not rebuyVisible then return end
	rebuyVisible = false
	
	-- Slide down animation
	local tween = TweenService:Create(rebuyContainer, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Position = UDim2.new(0.5, -140, 1, 100)
	})
	tween:Play()
	tween.Completed:Connect(function()
		if not rebuyVisible then
			rebuyContainer.Visible = false
		end
	end)
end

local function ResetRebuyState()
	canShowRebuy = false
	hasUsedRebuyThisRound = false
	HideRebuyUI()
end

-- Button hover effects
rebuyButton.MouseEnter:Connect(function()
	TweenService:Create(rebuyButton, TweenInfo.new(0.15), {
		BackgroundTransparency = 0,
		Size = UDim2.new(0, 206, 0, 38)
	}):Play()
	rebuyButton.Position = UDim2.new(0.5, -103, 0, 44)
end)

rebuyButton.MouseLeave:Connect(function()
	TweenService:Create(rebuyButton, TweenInfo.new(0.15), {
		BackgroundTransparency = 0.1,
		Size = UDim2.new(0, 200, 0, 36)
	}):Play()
	rebuyButton.Position = UDim2.new(0.5, -100, 0, 45)
end)

-- Close button hover
rebuyClose.MouseEnter:Connect(function()
	rebuyClose.TextColor3 = Colors.White
end)

rebuyClose.MouseLeave:Connect(function()
	rebuyClose.TextColor3 = Colors.Gray
end)

-- Close button click
rebuyClose.MouseButton1Click:Connect(function()
	HideRebuyUI()
end)

-- Rebuy button click
rebuyButton.MouseButton1Click:Connect(function()
	if remotes then
		local rebuyRemote = remotes:FindFirstChild("RebuyLife")
		if rebuyRemote then
			rebuyRemote:FireServer()
		end
	end
	-- Don't hide yet - wait for server confirmation via UpdateHearts
end)

-- =====================
-- SPECTATE BUTTON (Right Center)
-- =====================
local spectateButton = Instance.new("TextButton")
spectateButton.Name = "SpectateButton"
spectateButton.Size = UDim2.new(0, 140, 0, 45)
spectateButton.Position = UDim2.new(1, -160, 0.5, -22)
spectateButton.BackgroundColor3 = Colors.Black
spectateButton.BackgroundTransparency = 0.3
spectateButton.BorderSizePixel = 0
spectateButton.Font = Enum.Font.GothamBold
spectateButton.TextColor3 = Colors.White
spectateButton.TextSize = 16
spectateButton.Text = "SPECTATE"
spectateButton.Visible = false
spectateButton.Parent = screenGui

local spectateCorner = Instance.new("UICorner")
spectateCorner.CornerRadius = UDim.new(0, 10)
spectateCorner.Parent = spectateButton

local spectateStroke = Instance.new("UIStroke")
spectateStroke.Color = Colors.White
spectateStroke.Transparency = 0.6
spectateStroke.Thickness = 1
spectateStroke.Parent = spectateButton

-- Spectate button hover effects
spectateButton.MouseEnter:Connect(function()
	TweenService:Create(spectateButton, TweenInfo.new(0.15), {
		BackgroundTransparency = 0.1,
		Size = UDim2.new(0, 146, 0, 48)
	}):Play()
	spectateButton.Position = UDim2.new(1, -163, 0.5, -24)
end)

spectateButton.MouseLeave:Connect(function()
	TweenService:Create(spectateButton, TweenInfo.new(0.15), {
		BackgroundTransparency = 0.3,
		Size = UDim2.new(0, 140, 0, 45)
	}):Play()
	spectateButton.Position = UDim2.new(1, -160, 0.5, -22)
end)

-- Spectator state
local isSpectating = false
local isPlayerAliveInGame = true -- Start as true, will be updated by UpdatePlayers

-- Forward declare currentState (defined later)
local currentState = "Lobby"

-- Helper to show/hide game UI
local function SetGameUIVisible(visible)
	categoryLabel.Visible = visible
	phaseLabel.Visible = visible
	turnLabel.Visible = visible
	inputContainer.Visible = visible
	historyFrame.Visible = visible
end

-- Function to update UI based on spectator mode
local function UpdateSpectatorUI(spectating)
	isSpectating = spectating
	print("[GameGui] UpdateSpectatorUI called, spectating:", spectating, "currentState:", currentState)
	
	if currentState ~= "Playing" then
		-- Not in playing state, hide spectate button
		spectateButton.Visible = false
		return
	end
	
	if spectating then
		-- In spectator mode - show game UI (read-only)
		spectateButton.Text = "STOP SPECTATING"
		spectateButton.Visible = true
		SetGameUIVisible(true)
	else
		-- Not spectating
		if not isPlayerAliveInGame then
			-- Dead/not in game - show spectate button, hide game UI
			spectateButton.Text = "SPECTATE"
			spectateButton.Visible = true
			SetGameUIVisible(false)
		else
			-- Alive in game - hide spectate button, show game UI
			spectateButton.Visible = false
			SetGameUIVisible(true)
		end
	end
end

-- Spectate button click
spectateButton.MouseButton1Click:Connect(function()
	print("[GameGui] Spectate button clicked, isSpectating:", isSpectating, "startSpectateEvent:", startSpectateEvent ~= nil)
	
	if isSpectating then
		-- Stop spectating
		isSpectating = false
		spectateButton.Text = "SPECTATE"
		SetGameUIVisible(false)
		
		-- Tell camera controller to stop spectating via BindableEvent
		if stopSpectateEvent then
			stopSpectateEvent:Fire()
		else
			print("[GameGui] stopSpectateEvent not found!")
		end
	else
		-- Start spectating - update UI first, then fire event
		isSpectating = true
		spectateButton.Text = "STOP SPECTATING"
		SetGameUIVisible(true)
		
		-- Request current hearts for all players so spectator can see them
		task.spawn(function()
			local getAllHeartsRemote = remotes:FindFirstChild("GetAllHearts")
			if getAllHeartsRemote then
				local heartsData = getAllHeartsRemote:InvokeServer()
				if heartsData then
					-- Fire UpdateHearts for each player to update their heart displays
					local updateHeartsRemote = remotes:FindFirstChild("UpdateHearts")
					for _, data in ipairs(heartsData) do
						-- Manually trigger the heart display update
						-- The HeartDisplay script listens for UpdateHearts
						-- We'll directly call the update via a local event simulation
						if data.player and data.hearts then
							-- Find the HeartDisplay on that player's head and update it
							local character = data.player.Character
							if character then
								local head = character:FindFirstChild("Head")
								if head then
									local heartDisplay = head:FindFirstChild("HeartDisplay")
									if heartDisplay then
										heartDisplay.Enabled = true
										local container = heartDisplay:FindFirstChild("Container")
										if container then
											for i = 1, data.maxHearts do
												local heartFrame = container:FindFirstChild("Heart" .. i)
												if heartFrame then
													local heartImage = heartFrame:FindFirstChild("HeartImage")
													if heartImage then
														if i <= data.hearts then
															heartImage.ImageTransparency = 0
															heartImage.ImageColor3 = Color3.fromRGB(255, 80, 80)
														else
															heartImage.ImageTransparency = 0.7
															heartImage.ImageColor3 = Color3.fromRGB(100, 100, 100)
														end
													end
												end
											end
										end
									end
								end
							end
						end
					end
					print("[GameGui] Updated heart displays for spectating - found", #heartsData, "players")
				end
			end
		end)
		
		-- Tell camera controller to start spectating via BindableEvent
		if startSpectateEvent then
			startSpectateEvent:Fire()
		else
			print("[GameGui] startSpectateEvent not found!")
		end
	end
end)

-- =====================
-- GAME STATE VARIABLES
-- =====================
-- currentState is forward-declared earlier for spectator UI
-- isMyTurn declared earlier for rebuy UI
local currentTurnTime = 10
local currentWord = ""
local displayedWord = "" -- What's shown (from server for other players)
local dotAnimation = nil
local countdownThread = nil
local cursorBlink = nil
local inputDisabled = false -- Disabled after losing heart until next turn

-- =====================
-- HELPER FUNCTIONS
-- =====================
local slots = {} -- Array of slot frames
local cursorIndex = 0 -- Which slot is the cursor (0 = none)

local function StopCursorBlink()
	if cursorBlink then
		task.cancel(cursorBlink)
		cursorBlink = nil
	end
end

local function StartCursorBlink(underline)
	StopCursorBlink()
	cursorBlink = task.spawn(function()
		while underline and underline.Parent do
			underline.BackgroundTransparency = 0
			task.wait(0.4)
			if not underline or not underline.Parent then break end
			underline.BackgroundTransparency = 0.7
			task.wait(0.4)
		end
	end)
end

local function ClearLetterDisplay()
	StopCursorBlink()
	cursorIndex = 0
	
	-- Clear slots from end to beginning to avoid index issues
	for i = #slots, 1, -1 do
		if slots[i] and slots[i].Parent then
			slots[i]:Destroy()
		end
		slots[i] = nil
	end
	slots = {}
	
	-- Also clear any orphaned children in letterContainer (safety cleanup)
	for _, child in ipairs(letterContainer:GetChildren()) do
		if child:IsA("Frame") and child.Name:find("Slot") then
			child:Destroy()
		end
	end
end

local function CreateSlot(index)
	local frame = Instance.new("Frame")
	frame.Name = "Slot_" .. tostring(index)
	frame.Size = UDim2.new(0, math.floor(24 * mobileScale), 0, math.floor(45 * mobileScale)) -- Slightly smaller for more characters
	frame.BackgroundTransparency = 1
	frame.LayoutOrder = index -- CRITICAL: Set layout order to maintain proper sequence
	
	local letterLabel = Instance.new("TextLabel")
	letterLabel.Name = "Letter"
	letterLabel.Size = UDim2.new(1, 0, 0, math.floor(35 * mobileScale))
	letterLabel.Position = UDim2.new(0, 0, 0, 0)
	letterLabel.BackgroundTransparency = 1
	letterLabel.Font = Enum.Font.GothamBold
	letterLabel.TextColor3 = Colors.White
	letterLabel.TextSize = math.floor(24 * mobileScale) -- Slightly smaller text
	letterLabel.Text = ""
	letterLabel.Parent = frame
	
	local underline = Instance.new("Frame")
	underline.Name = "Underline"
	underline.Size = UDim2.new(1, -2, 0, 2)
	underline.Position = UDim2.new(0, 1, 0, math.floor(37 * mobileScale))
	underline.BackgroundColor3 = Colors.White
	underline.BackgroundTransparency = 0
	underline.BorderSizePixel = 0
	underline.Parent = frame
	
	frame.Parent = letterContainer
	return frame
end

local function SetSlotLetter(slot, letter, color)
	local letterLabel = slot:FindFirstChild("Letter")
	local underline = slot:FindFirstChild("Underline")
	if letterLabel then
		letterLabel.Text = letter and string.upper(letter) or ""
		letterLabel.TextColor3 = color or Colors.White
	end
	if underline then
		underline.BackgroundColor3 = color or Colors.White
		underline.BackgroundTransparency = 0
	end
end

local function SetSlotAsCursor(slot)
	local letterLabel = slot:FindFirstChild("Letter")
	local underline = slot:FindFirstChild("Underline")
	if letterLabel then
		letterLabel.Text = ""
		letterLabel.TextColor3 = Colors.White
	end
	if underline then
		underline.BackgroundColor3 = Colors.White
		StartCursorBlink(underline)
	end
end

local function UpdateLetterDisplay(word, isError, showCursor)
	local color = isError and Colors.Error or Colors.White
	local wordLen = #word
	
	-- Stop any existing cursor blink
	StopCursorBlink()
	cursorIndex = 0
	
	-- STATE 1: Empty word + showing cursor = show blinking cursor only
	if wordLen == 0 and showCursor and not isError then
		-- Clear all existing slots first
		for i = #slots, 1, -1 do
			if slots[i] and slots[i].Parent then
				slots[i]:Destroy()
			end
			slots[i] = nil
		end
		slots = {}
		
		-- Create exactly 1 slot for cursor
		local newSlot = CreateSlot(1)
		slots[1] = newSlot
		
		-- Make it a blinking cursor
		SetSlotAsCursor(slots[1])
		cursorIndex = 1
		return
	end
	
	-- STATE 2: No letters and no cursor needed = clear everything
	if wordLen == 0 then
		ClearLetterDisplay()
		return
	end
	
	-- STATE 3: Has letters - show letters without cursor
	-- First, ensure we have the right number of slots
	local currentSlotCount = #slots
	
	-- Remove excess slots from the END (important for ordering)
	if currentSlotCount > wordLen then
		for i = currentSlotCount, wordLen + 1, -1 do
			if slots[i] and slots[i].Parent then
				slots[i]:Destroy()
			end
			slots[i] = nil
		end
	end
	
	-- Add new slots if needed
	if currentSlotCount < wordLen then
		for i = currentSlotCount + 1, wordLen do
			local newSlot = CreateSlot(i)
			slots[i] = newSlot
		end
	end
	
	-- CRITICAL: Update each slot with the correct letter in sequence
	-- This ensures letters are always in the correct order
	for i = 1, wordLen do
		local letter = string.sub(word, i, i)
		if slots[i] then
			-- Update the layout order to ensure proper sequencing
			slots[i].LayoutOrder = i
			slots[i].Name = "Slot_" .. tostring(i)
			SetSlotLetter(slots[i], letter, color)
		end
	end
end

-- Flash letters green for correct answer
local function FlashLettersGreen()
	StopCursorBlink()
	for _, slot in ipairs(slots) do
		local letterLabel = slot:FindFirstChild("Letter")
		local underline = slot:FindFirstChild("Underline")
		if letterLabel then
			letterLabel.TextColor3 = Colors.Success
		end
		if underline then
			underline.BackgroundColor3 = Colors.Success
			underline.BackgroundTransparency = 0
		end
	end
end

local function ShakeInput()
	local originalPos = inputContainer.Position
	task.spawn(function()
		for _ = 1, 3 do
			inputContainer.Position = originalPos + UDim2.new(0, 6, 0, 0)
			task.wait(0.03)
			inputContainer.Position = originalPos + UDim2.new(0, -6, 0, 0)
			task.wait(0.03)
		end
		inputContainer.Position = originalPos
	end)
end

local function ClearWordHistory()
	for _, child in ipairs(historyScroll:GetChildren()) do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
end

local function ResetInput()
	currentWord = ""
	displayedWord = ""
	hiddenInput.Text = ""
	-- Fully clear slots first to reset any color states (like green from correct answer)
	ClearLetterDisplay()
	UpdateLetterDisplay("", false, isMyTurn)
end

local function StopCountdown()
	if countdownThread then
		task.cancel(countdownThread)
		countdownThread = nil
	end
end

local function StopDotAnimation()
	if dotAnimation then
		task.cancel(dotAnimation)
		dotAnimation = nil
	end
end

local lastLobbyUpdateTime = 0
local function StartDotAnimation()
	StopDotAnimation()
	
	-- Dot animation only runs when in Lobby with < 2 players; LobbyUpdate is primary source when available
	dotAnimation = task.spawn(function()
		local dots = 0
		while currentState == "Lobby" do
			dots = (dots % 3) + 1
			local dotString = string.rep(".", dots)
			
			local playerCount = #Players:GetPlayers()
			-- Only show dot animation when waiting for players; don't overwrite if we got recent LobbyUpdate
			if playerCount < 2 and (tick() - lastLobbyUpdateTime) > 1.5 then
				statusLabel.Text = "Waiting for players" .. dotString
			end
			
			task.wait(0.4)
		end
	end)
end

-- Full UI reset function - call this to reset ALL UI state
local function FullUIReset()
	print("[GameGui] FullUIReset called - resetting all UI elements")
	
	-- Stop all animations/threads
	StopDotAnimation()
	StopCountdown()
	StopCursorBlink()
	
	-- Reset game state variables
	isMyTurn = false
	inputDisabled = false
	isSpectating = false
	isPlayerAliveInGame = true
	currentWord = ""
	displayedWord = ""
	
	-- Reset all UI elements
	statusLabel.Text = ""
	statusLabel.Visible = false
	
	categoryLabel.Text = ""
	categoryLabel.Visible = false
	categoryLabel.TextTransparency = 0
	
	phaseLabel.Text = "Phase 1"
	phaseLabel.Visible = false
	
	turnLabel.Text = ""
	turnLabel.Visible = false
	
	inputContainer.Visible = false
	
	historyFrame.Visible = false
	
	winnerLabel.Text = ""
	winnerLabel.Visible = false
	
	feedbackLabel.Text = ""
	
	spectateButton.Visible = false
	spectateButton.Text = "SPECTATE"
	
	-- Reset timer bar
	timerBarFill.Size = UDim2.new(1, 0, 1, 0)
	timerBarFill.BackgroundColor3 = Colors.White
	timerLabel.Text = "15"
	
	-- Reset hidden input
	hiddenInput.Text = ""
	hiddenInput:ReleaseFocus()
	
	-- Clear letter display
	ClearLetterDisplay()
	
	-- Clear word history
	ClearWordHistory()
	
	-- Reset rebuy state
	ResetRebuyState()
end

local function SetState(state)
	local previousState = currentState
	currentState = state
	
	StopDotAnimation()
	StopCountdown()
	
	print("[GameGui] SetState:", state, "from:", previousState, "isPlayerAliveInGame:", isPlayerAliveInGame, "isSpectating:", isSpectating)
	
	if state == "Lobby" then
		-- Full reset when entering lobby
		FullUIReset()
		
		-- Then set lobby-specific state
		statusLabel.Visible = true
		isPlayerAliveInGame = true -- Reset to true for next game
		isSpectating = false
		
		StartDotAnimation()
		
	elseif state == "Starting" then
		-- Hide everything except status, clear winner
		StopDotAnimation()
		
		statusLabel.Visible = true
		SetGameUIVisible(false)
		winnerLabel.Visible = false
		winnerLabel.Text = ""
		spectateButton.Visible = false
		isSpectating = false
		isPlayerAliveInGame = true -- Assume alive until UpdatePlayers says otherwise
		feedbackLabel.Text = ""
		
		-- Reset input/history for new game
		ResetInput()
		ClearWordHistory()
		ResetRebuyState()
		
	elseif state == "Playing" then
		statusLabel.Visible = false
		statusLabel.Text = ""
		winnerLabel.Visible = false
		winnerLabel.Text = ""
		feedbackLabel.Text = ""
		
		-- Show UI based on alive/spectating status
		-- isPlayerAliveInGame should have been set by UpdatePlayers before this
		if isPlayerAliveInGame or isSpectating then
			SetGameUIVisible(true)
			spectateButton.Visible = isSpectating -- Only show if spectating (to stop)
		else
			-- Not alive and not spectating - show spectate button, hide game UI
			SetGameUIVisible(false)
			spectateButton.Visible = true
			spectateButton.Text = "SPECTATE"
		end
		
	elseif state == "GameOver" then
		statusLabel.Visible = false
		statusLabel.Text = ""
		SetGameUIVisible(false)
		winnerLabel.Visible = true
		spectateButton.Visible = false
		isSpectating = false
		HideRebuyUI()
	end
end

-- =====================
-- REMOTE EVENT HANDLERS
-- =====================
if remotes then
	-- Update Game State
	remotes:WaitForChild("UpdateGameState").OnClientEvent:Connect(function(data)
		print("[GameGui] UpdateGameState received:", data.state)
		
		-- Reset spectator state on lobby/new game
		if data.state == "Lobby" then
			-- Full reset for lobby
			isSpectating = false
			isPlayerAliveInGame = true -- Will be in next game
			isMyTurn = false
			inputDisabled = false
		elseif data.state == "GameOver" then
			isSpectating = false
			isPlayerAliveInGame = false
			isMyTurn = false
			inputDisabled = true
		elseif data.state == "Starting" then
			-- Prepare for new game
			isSpectating = false
			isPlayerAliveInGame = true
			isMyTurn = false
			inputDisabled = false
			
			-- Sync countdown for late joiners (intermission fix) - show immediately if we have countdown data
			if data.countdownRemaining and data.countdownRemaining > 0 then
				StopDotAnimation()
				StopCountdown()
				statusLabel.Visible = true
				statusLabel.Text = "Game starting in: " .. tostring(data.countdownRemaining)
			end
		end
		
		SetState(data.state)
		
		-- Set category/phase if provided
		if data.category and data.category ~= "" then
			categoryLabel.Text = string.upper(data.category)
		end
		
		if data.phase then
			phaseLabel.Text = "Phase " .. data.phase
		end
		
		if data.turnTime then
			currentTurnTime = data.turnTime
		end
	end)
	
	-- Update Timer
	remotes:WaitForChild("UpdateTimer").OnClientEvent:Connect(function(data)
		-- Only update timer if alive or spectating
		if not isPlayerAliveInGame and not isSpectating then
			return
		end
		
		local timeRemaining = data.timeRemaining
		local totalTime = data.totalTime or currentTurnTime
		
		timerLabel.Text = tostring(math.ceil(math.max(0, timeRemaining)))
		
		local percent = math.clamp(timeRemaining / totalTime, 0, 1)
		
		TweenService:Create(timerBarFill, TweenInfo.new(0.1), {
			Size = UDim2.new(percent, 0, 1, 0)
		}):Play()
		
		if percent < 0.25 then
			timerBarFill.BackgroundColor3 = Colors.Error
		else
			timerBarFill.BackgroundColor3 = Colors.White
		end
	end)
	
	-- Show Category
	remotes:WaitForChild("ShowCategory").OnClientEvent:Connect(function(data)
		categoryLabel.Text = string.upper(data.category)
		phaseLabel.Text = "Phase " .. data.phase
		currentTurnTime = data.turnTime
		
		-- Only show category animation if player is alive or spectating
		if isPlayerAliveInGame or isSpectating then
			categoryLabel.TextTransparency = 1
			categoryLabel.Visible = true
			TweenService:Create(categoryLabel, TweenInfo.new(0.5), {
				TextTransparency = 0
			}):Play()
		end
		
		-- Only clear/reset if alive (spectators shouldn't have input anyway)
		if isPlayerAliveInGame then
			ClearWordHistory()
			ResetInput()
		end
	end)
	
	-- Update Turn
	remotes:WaitForChild("UpdateTurn").OnClientEvent:Connect(function(data)
		local currentPlayer = data.player
		local playerName = data.playerName
		
		local wasMyTurn = isMyTurn
		isMyTurn = (currentPlayer == player)
		
		-- Only process turn updates if alive or spectating
		if not isPlayerAliveInGame and not isSpectating then
			-- Player is dead and not spectating - don't update UI
			return
		end
		
		inputDisabled = false -- Re-enable input on new turn
		ResetInput()
		
		if isMyTurn and isPlayerAliveInGame and not isSpectating then
			turnLabel.Text = "YOUR TURN"
			turnLabel.TextColor3 = Colors.White
			
			-- Focus input for typing (works on mobile too) - only if alive
			task.defer(function()
				if isPlayerAliveInGame and not isSpectating then
					hiddenInput:CaptureFocus()
				end
			end)
		else
			turnLabel.Text = string.upper(playerName)
			turnLabel.TextColor3 = Colors.Gray
		end
		
		-- Rebuy UI stays visible regardless of turn - don't hide it on turn change
		
		-- Show cursor only if it's our turn AND we're alive (not spectating)
		UpdateLetterDisplay("", false, isMyTurn and isPlayerAliveInGame and not isSpectating)
	end)
	
	-- Update Hearts - handle heart changes for local player
	remotes:WaitForChild("UpdateHearts").OnClientEvent:Connect(function(data)
		if data.player == player then
			-- Check if hearts were refilled
			if data.refilled then
				-- Hearts refilled - hide rebuy UI and mark as used
				canShowRebuy = false
				hasUsedRebuyThisRound = true
				HideRebuyUI()
				return
			end
			
			-- Check if we lost a heart
			if data.lostHeart then
				-- Local player lost a heart - disable input immediately
				inputDisabled = true
				hiddenInput:ReleaseFocus()
				hiddenInput.Text = ""
				
				-- Enable rebuy UI if player still has hearts and can rebuy
				if data.hearts and data.hearts > 0 and data.canRebuy then
					canShowRebuy = true
					-- Show rebuy UI immediately (regardless of whose turn it is)
					ShowRebuyUI()
				end
			end
		end
	end)
	
	-- Update Word History
	remotes:WaitForChild("UpdateWordHistory").OnClientEvent:Connect(function(history)
		ClearWordHistory()
		
		for i, entry in ipairs(history) do
			local wordLabel = Instance.new("TextLabel")
			wordLabel.Name = "Word" .. i
			wordLabel.Size = UDim2.new(1, 0, 0, 20)
			wordLabel.BackgroundTransparency = 1
			wordLabel.Font = Enum.Font.GothamMedium
			wordLabel.TextColor3 = Colors.Gray
			wordLabel.TextSize = 13
			wordLabel.Text = string.upper(entry.word)
			wordLabel.TextXAlignment = Enum.TextXAlignment.Right
			wordLabel.LayoutOrder = i
			wordLabel.Parent = historyScroll
		end
	end)
	
	-- Word Submitted (correct word)
	remotes:WaitForChild("WordSubmitted").OnClientEvent:Connect(function(data)
		-- Flash green for correct word
		FlashLettersGreen()
		
		-- Brief delay to show green, then reset
		task.delay(0.3, function()
			ResetInput()
		end)
	end)
	
	-- Word Rejected (wrong word - quick reset)
	remotes:WaitForChild("WordRejected").OnClientEvent:Connect(function(data)
		-- Show error state briefly
		UpdateLetterDisplay(currentWord, true, false)
		ShakeInput()
		
		feedbackLabel.Text = data.message
		feedbackLabel.TextColor3 = Colors.Error
		
		-- Quick reset
		task.delay(0.25, function()
			ResetInput()
			feedbackLabel.Text = ""
			if isMyTurn then
				hiddenInput:CaptureFocus()
			end
		end)
	end)
	
	-- Typing Update (see what current player is typing)
	-- Server sends FILTERED text to ensure no inappropriate content is displayed
	remotes:WaitForChild("TypingUpdate").OnClientEvent:Connect(function(data)
		if data.player ~= player then
			-- Show what the other player is typing (already filtered by server)
			displayedWord = data.word or ""
			UpdateLetterDisplay(displayedWord, false, false)
		elseif data.isFiltered then
			-- Server sent back filtered version of our own text
			-- Update both the display and the hidden input to show censored text
			currentWord = data.word or ""
			displayedWord = currentWord
			hiddenInput.Text = currentWord
			UpdateLetterDisplay(currentWord, false, true)
		end
	end)
	
	-- Lobby Update - Primary source for lobby/intermission display (fixes countdown not showing for late joiners)
	remotes:WaitForChild("LobbyUpdate").OnClientEvent:Connect(function(data)
		lastLobbyUpdateTime = tick()
		
		-- Update status display based on lobby state - ensures countdown shows every round
		if currentState == "Lobby" or currentState == "Starting" then
			statusLabel.Visible = true
			
			if currentState == "Starting" and data.countdownRemaining and data.countdownRemaining > 0 then
				-- Show "Game starting in: X" format
				statusLabel.Text = "Game starting in: " .. tostring(data.countdownRemaining)
			elseif currentState == "Lobby" then
				if data.canStart then
					statusLabel.Text = "Starting soon..."
				else
					statusLabel.Text = "Waiting for players (" .. (data.playerCount or 0) .. "/" .. (data.minPlayers or 2) .. ")"
				end
			end
		end
	end)
	
	-- Update Players (track if local player is in the game)
	remotes:WaitForChild("UpdatePlayers").OnClientEvent:Connect(function(playerData)
		-- Check if local player is in the active game
		local wasAlive = isPlayerAliveInGame
		isPlayerAliveInGame = false
		
		for _, data in ipairs(playerData) do
			if data.player == player then
				isPlayerAliveInGame = true
				break
			end
		end
		
		print("[GameGui] UpdatePlayers - wasAlive:", wasAlive, "isNowAlive:", isPlayerAliveInGame, "isSpectating:", isSpectating)
		
		if currentState == "Playing" then
			if isPlayerAliveInGame then
				-- Player is alive - show game UI, hide spectate button
				spectateButton.Visible = false
				SetGameUIVisible(true)
			elseif isSpectating then
				-- Player is spectating - show game UI, show stop spectating button
				spectateButton.Visible = true
				spectateButton.Text = "STOP SPECTATING"
				SetGameUIVisible(true)
			else
				-- Player not in game and not spectating - hide game UI, show spectate button
				spectateButton.Visible = true
				spectateButton.Text = "SPECTATE"
				SetGameUIVisible(false)
			end
		end
	end)
	
	-- Start Countdown - Use "Game starting in: X" format; LobbyUpdate provides backup for late joiners
	remotes:WaitForChild("StartCountdown").OnClientEvent:Connect(function(seconds)
		StopDotAnimation()
		StopCountdown()
		
		-- Make sure status label is visible
		statusLabel.Visible = true
		
		countdownThread = task.spawn(function()
			for i = seconds, 1, -1 do
				-- Check if state changed (game started or cancelled)
				if currentState ~= "Starting" then
					break
				end
				statusLabel.Text = "Game starting in: " .. tostring(i)
				task.wait(1)
			end
			-- Only clear if we finished naturally and still in Starting state
			if currentState == "Starting" then
				statusLabel.Text = "GO!"
				task.wait(0.3)
				if currentState == "Starting" then
					statusLabel.Text = ""
				end
			end
		end)
	end)
	
	-- Game Over
	remotes:WaitForChild("GameOver").OnClientEvent:Connect(function(data)
		print("[GameGui] GameOver received - winner:", data.winnerName)
		
		-- Reset all game state variables
		isSpectating = false
		isPlayerAliveInGame = false
		inputDisabled = true
		isMyTurn = false
		currentWord = ""
		displayedWord = ""
		
		-- Stop any cursor blink
		StopCursorBlink()
		
		-- Clear input
		hiddenInput.Text = ""
		hiddenInput:ReleaseFocus()
		
		-- Use SetState to properly handle the state transition
		SetState("GameOver")
		
		-- Set the winner text AFTER SetState (since SetState might clear it)
		if data.winner == player then
			winnerLabel.Text = "YOU WON!"
		else
			winnerLabel.Text = string.upper(data.winnerName or "NO ONE") .. " WON!"
		end
		winnerLabel.Visible = true
		
		-- Ensure all game UI is hidden
		ClearLetterDisplay()
	end)
	
	-- Player Eliminated
	remotes:WaitForChild("PlayerEliminated").OnClientEvent:Connect(function(data)
		print("[GameGui] PlayerEliminated:", data.playerName, "isLocalPlayer:", data.player == player)
		
		if data.player == player then
			-- Local player eliminated - full reset of player game state
			ResetRebuyState()
			isPlayerAliveInGame = false
			isMyTurn = false
			inputDisabled = true
			currentWord = ""
			displayedWord = ""
			hiddenInput.Text = ""
			hiddenInput:ReleaseFocus()
			
			-- If spectating, keep showing UI; otherwise hide ALL game UI
			if not isSpectating then
				-- Hide ALL game UI immediately - player is dead
				categoryLabel.Visible = false
				phaseLabel.Visible = false
				turnLabel.Visible = false
				inputContainer.Visible = false
				historyFrame.Visible = false
				feedbackLabel.Text = ""
				ClearLetterDisplay()
				
				-- Show spectate button after a short delay (let elimination effect play)
				task.delay(1, function()
					if currentState == "Playing" and not isSpectating then
						spectateButton.Visible = true
						spectateButton.Text = "SPECTATE"
					end
				end)
			end
		else
			-- Show feedback only if alive or spectating
			if isPlayerAliveInGame or isSpectating then
				feedbackLabel.Text = string.upper(data.playerName) .. " ELIMINATED"
				feedbackLabel.TextColor3 = Colors.Gray
				
				task.delay(2, function()
					if currentState == "Playing" then
						feedbackLabel.Text = ""
					end
				end)
			end
		end
	end)
end

-- =====================
-- INPUT HANDLERS
-- =====================
local MAX_WORD_LENGTH = 25

hiddenInput:GetPropertyChangedSignal("Text"):Connect(function()
	-- Spectators can't type, only alive players on their turn
	if not isMyTurn or inputDisabled or isSpectating or not isPlayerAliveInGame then 
		hiddenInput.Text = ""
		return 
	end
	
	-- Filter to letters and spaces only
	local text = hiddenInput.Text
	text = string.gsub(text, "[^%a ]", "")
	
	-- Limit to max length
	if #text > MAX_WORD_LENGTH then
		text = string.sub(text, 1, MAX_WORD_LENGTH)
	end
	
	currentWord = text
	hiddenInput.Text = text
	
	-- Update local display (no cursor when letters exist)
	UpdateLetterDisplay(currentWord, false, true)
	
	-- Send to server so others can see
	if remotes then
		local typingRemote = remotes:FindFirstChild("TypingUpdate")
		if typingRemote then
			typingRemote:FireServer(currentWord)
		end
	end
end)

-- Submit on Enter
hiddenInput.FocusLost:Connect(function(enterPressed)
	-- Spectators can't submit
	if enterPressed and isMyTurn and not inputDisabled and not isSpectating and isPlayerAliveInGame then
		local word = currentWord
		word = string.gsub(word, "^%s*(.-)%s*$", "%1")
		
		if word == "" then 
			if isMyTurn and not inputDisabled and not isSpectating then
				hiddenInput:CaptureFocus()
			end
			return 
		end
		
		if remotes then
			local submitRemote = remotes:FindFirstChild("SubmitWord")
			if submitRemote then
				submitRemote:FireServer(word)
			end
		end
	elseif isMyTurn and not inputDisabled and not isSpectating and isPlayerAliveInGame then
		task.wait()
		hiddenInput:CaptureFocus()
	end
end)

-- Click/touch anywhere on input area to focus (works on mobile)
inputContainer.InputBegan:Connect(function(input)
	if (input.UserInputType == Enum.UserInputType.MouseButton1 or 
		input.UserInputType == Enum.UserInputType.Touch) and isMyTurn and not inputDisabled and not isSpectating and isPlayerAliveInGame then
		hiddenInput:CaptureFocus()
	end
end)

-- Also allow clicking anywhere on screen to focus when it's your turn
-- Use UserInputService instead of screenGui.InputBegan (ScreenGui doesn't have InputBegan)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if (input.UserInputType == Enum.UserInputType.MouseButton1 or 
		input.UserInputType == Enum.UserInputType.Touch) and isMyTurn and not inputDisabled and not isSpectating and isPlayerAliveInGame then
		-- Only if game is playing and input area is visible
		if currentState == "Playing" and inputContainer.Visible then
			task.defer(function()
				hiddenInput:CaptureFocus()
			end)
		end
	end
end)

-- Initial state
SetState("Lobby")

-- Connect to CameraController via BindableEvents
-- CameraController creates these events when it initializes
local function ConnectToSpectatorEvents()
	print("[GameGui] Connecting to spectator events...")
	
	-- Wait for SpectatorEvents folder created by CameraController
	spectatorEvents = player:WaitForChild("SpectatorEvents", 15)
	if not spectatorEvents then
		warn("[GameGui] SpectatorEvents folder not found after 15 seconds!")
		return false
	end
	
	-- Get the events
	startSpectateEvent = spectatorEvents:WaitForChild("StartSpectate", 5)
	stopSpectateEvent = spectatorEvents:WaitForChild("StopSpectate", 5)
	spectatorStateChanged = spectatorEvents:WaitForChild("StateChanged", 5)
	
	if not startSpectateEvent or not stopSpectateEvent or not spectatorStateChanged then
		warn("[GameGui] Some spectator events not found!")
		return false
	end
	
	-- Get values folder
	spectatorValues = player:WaitForChild("SpectatorValues", 5)
	
	-- Listen for state changes from CameraController
	spectatorStateChanged.Event:Connect(function(spectating)
		print("[GameGui] Received spectator state change:", spectating)
		UpdateSpectatorUI(spectating)
	end)
	
	print("[GameGui] Connected to spectator events successfully!")
	return true
end

-- Connect to events (CameraController should create them)
task.spawn(function()
	-- Small delay to let CameraController initialize and create events
	task.wait(1)
	
	if not ConnectToSpectatorEvents() then
		-- Retry after a longer delay
		task.wait(3)
		ConnectToSpectatorEvents()
	end
end)

print("[GameGui] UI initialized successfully (single instance)")

-- Cleanup handler - if the init marker is destroyed, allow re-initialization
-- This handles edge cases like player leaving and rejoining
if initMarker then
	initMarker.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			print("[GameGui] Init marker removed - UI will reinitialize on next spawn")
		end
	end)
end

return screenGui
