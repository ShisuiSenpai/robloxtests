--[[
	ParkourTeleport.lua
	Handles all parkour-related teleportation:
	- Miku proximity prompt → teleport to parkour start
	- Reset touch → instant teleport back to parkour start
	- GoBack proximity prompt → teleport to lobby
	- BringBackToLobby touch → teleport to lobby after 1.5s delay
]]

local Players = game:GetService("Players")

-- Debounce tables to prevent rapid re-triggering
local resetDebounce = {}
local bringBackDebounce = {}
local DEBOUNCE_TIME = 1 -- Seconds

-- Track players on BringBackToLobby for delayed teleport
local playersOnBringBack = {}

-- =====================
-- HELPER FUNCTIONS
-- =====================

-- Get a random spawn point from the SpawnLobby folder
local function GetRandomLobbySpawn()
	local spawnLobby = workspace:FindFirstChild("SpawnLobby")
	if not spawnLobby then
		warn("[ParkourTeleport] SpawnLobby not found!")
		return nil
	end
	
	local spawnPoints = {}
	
	-- Check for SpawnLocation1-6
	for i = 1, 6 do
		local spawn = spawnLobby:FindFirstChild("SpawnLocation" .. i)
		if spawn then
			table.insert(spawnPoints, spawn)
		end
	end
	
	-- Also check for any other spawn locations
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

-- Teleport player smoothly and fast to a position
local function TeleportPlayer(player, targetCFrame)
	local character = player.Character
	if not character then return end
	
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChild("Humanoid")
	
	if rootPart then
		-- Unseat if seated
		if humanoid and humanoid.Sit then
			humanoid.Sit = false
			task.wait(0.1)
		end
		
		-- Teleport with small vertical offset to prevent clipping
		rootPart.CFrame = targetCFrame + Vector3.new(0, 3, 0)
	end
end

-- Teleport player to parkour start
local function TeleportToParkour(player)
	local parkourEB = workspace:FindFirstChild("ParkourEB")
	if not parkourEB then
		warn("[ParkourTeleport] ParkourEB not found!")
		return
	end
	
	local bringToParkour = parkourEB:FindFirstChild("BringToParkour")
	if not bringToParkour then
		warn("[ParkourTeleport] BringToParkour not found!")
		return
	end
	
	TeleportPlayer(player, bringToParkour.CFrame)
	print("[ParkourTeleport] Teleported", player.Name, "to parkour")
end

-- Teleport player to lobby
local function TeleportToLobby(player)
	local spawn = GetRandomLobbySpawn()
	if spawn then
		TeleportPlayer(player, spawn.CFrame)
		print("[ParkourTeleport] Teleported", player.Name, "to lobby")
	else
		warn("[ParkourTeleport] No lobby spawn found for", player.Name)
	end
end

-- =====================
-- 1. MIKU PROXIMITY PROMPT → PARKOUR
-- =====================
local function SetupMikuPrompt()
	local miku = workspace:FindFirstChild("Miku")
	if not miku then
		warn("[ParkourTeleport] Miku not found in Workspace!")
		return
	end
	
	local prompt = miku:FindFirstChild("ProximityPrompt")
	if not prompt then
		warn("[ParkourTeleport] ProximityPrompt not found in Miku!")
		return
	end
	
	prompt.Triggered:Connect(function(player)
		TeleportToParkour(player)
	end)
	
	print("[ParkourTeleport] Miku prompt setup complete")
end

-- =====================
-- 2. RESET TOUCH → PARKOUR START
-- =====================
local function SetupResetTouch()
	local parkourEB = workspace:FindFirstChild("ParkourEB")
	if not parkourEB then
		warn("[ParkourTeleport] ParkourEB not found!")
		return
	end
	
	local resetPart = parkourEB:FindFirstChild("Reset")
	if not resetPart then
		warn("[ParkourTeleport] Reset part not found in ParkourEB!")
		return
	end
	
	resetPart.Touched:Connect(function(hit)
		local character = hit.Parent
		local player = Players:GetPlayerFromCharacter(character)
		
		if player then
			-- Debounce check
			if resetDebounce[player] then return end
			resetDebounce[player] = true
			
			-- Teleport back to parkour start
			TeleportToParkour(player)
			
			-- Clear debounce after delay
			task.delay(DEBOUNCE_TIME, function()
				resetDebounce[player] = nil
			end)
		end
	end)
	
	print("[ParkourTeleport] Reset touch setup complete")
end

-- =====================
-- 3. GOBACK PROXIMITY PROMPT → LOBBY
-- =====================
local function SetupGoBackPrompt()
	local parkourEB = workspace:FindFirstChild("ParkourEB")
	if not parkourEB then
		warn("[ParkourTeleport] ParkourEB not found!")
		return
	end
	
	local goBack = parkourEB:FindFirstChild("GoBack")
	if not goBack then
		warn("[ParkourTeleport] GoBack not found in ParkourEB!")
		return
	end
	
	local prompt = goBack:FindFirstChild("ProximityPrompt")
	if not prompt then
		warn("[ParkourTeleport] ProximityPrompt not found in GoBack!")
		return
	end
	
	prompt.Triggered:Connect(function(player)
		TeleportToLobby(player)
	end)
	
	print("[ParkourTeleport] GoBack prompt setup complete")
end

-- =====================
-- 4. BRINGBACKTOLOBBY TOUCH → LOBBY (1.5s DELAY)
-- This part is inside shrekmorph and also morphs the player
-- We need to wait for the morph to complete before teleporting
-- =====================
local function SetupBringBackToLobby()
	local shrekmorph = workspace:FindFirstChild("shrekmorph")
	if not shrekmorph then
		warn("[ParkourTeleport] shrekmorph not found in Workspace!")
		return
	end
	
	local bringBack = shrekmorph:FindFirstChild("BringBackToLobby")
	if not bringBack then
		warn("[ParkourTeleport] BringBackToLobby not found in shrekmorph!")
		return
	end
	
	bringBack.Touched:Connect(function(hit)
		local character = hit.Parent
		local player = Players:GetPlayerFromCharacter(character)
		
		if player then
			-- Debounce check
			if bringBackDebounce[player] then return end
			bringBackDebounce[player] = true
			
			-- Mark player as pending teleport
			playersOnBringBack[player] = true
			
			-- Wait 1.5 seconds for morph to complete, then teleport
			task.delay(1.5, function()
				if playersOnBringBack[player] then
					-- Get the NEW character after morph (player.Character may have changed)
					local newCharacter = player.Character
					if newCharacter then
						local rootPart = newCharacter:FindFirstChild("HumanoidRootPart")
						local humanoid = newCharacter:FindFirstChild("Humanoid")
						
						-- Get random lobby spawn
						local spawn = GetRandomLobbySpawn()
						if spawn and rootPart then
							-- Unseat if seated
							if humanoid and humanoid.Sit then
								humanoid.Sit = false
								task.wait(0.1)
							end
							
							-- Teleport the NEW morphed character to lobby
							rootPart.CFrame = spawn.CFrame + Vector3.new(0, 3, 0)
							print("[ParkourTeleport] Teleported morphed", player.Name, "to lobby")
						end
					end
					playersOnBringBack[player] = nil
				end
				bringBackDebounce[player] = nil
			end)
		end
	end)
	
	-- Note: TouchEnded won't work reliably here since the character changes
	-- The morph replaces the character, so TouchEnded fires for the old character
	-- We just use the delay-based approach
	
	print("[ParkourTeleport] BringBackToLobby (shrekmorph) setup complete")
end

-- =====================
-- CLEANUP ON PLAYER LEAVE
-- =====================
Players.PlayerRemoving:Connect(function(player)
	resetDebounce[player] = nil
	bringBackDebounce[player] = nil
	playersOnBringBack[player] = nil
end)

-- =====================
-- INITIALIZE
-- =====================
SetupMikuPrompt()
SetupResetTouch()
SetupGoBackPrompt()
SetupBringBackToLobby()

print("[ParkourTeleport] Initialized")
