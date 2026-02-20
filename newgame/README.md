# Don't Repeat - Roblox Word Game

A fast-paced social elimination word game for up to 9 players.

## Game Overview

Players sit around a table. A category appears. Players take turns naming unique answers.
- Repeat something? Lose a heart.
- Fail to answer? Lose a heart.
- Run out of time? Lose a heart.

3 hearts lost = elimination. Last player alive wins!

## Project Structure

```
src/
├── ReplicatedStorage/
│   ├── Modules/
│   │   ├── GameConfig.lua      # Game constants and settings
│   │   ├── Categories.lua      # Word categories and validation
│   │   └── SoundModule.lua     # Sound IDs and configuration
│   └── RemoteEvents/
│       └── SetupRemotes.lua    # Remote event creation
│
├── ServerScriptService/
│   ├── GameManager.lua         # Main game orchestrator
│   ├── TurnSystem.lua          # Turn order and timer
│   ├── WordValidator.lua       # Word validation logic
│   ├── HeartSystem.lua         # Heart tracking and elimination
│   ├── CategoryManager.lua     # Category selection and difficulty
│   ├── LobbyManager.lua        # Player spawning and seating
│   └── LeaderboardManager.lua  # Wins tracking with DataStore
│
├── StarterGui/
│   └── GameGui.lua             # UI creation (wood-board style)
│
├── StarterPlayerScripts/
│   ├── GameUIController.lua    # UI updates and state management
│   ├── InputHandler.lua        # Word submission handling
│   ├── SoundClient.lua         # Client-side sound playback
│   └── CameraController.lua    # Camera zoom effects
│
└── StarterCharacterScripts/
    └── HeartDisplay.lua        # BillboardGui hearts above head
```

## Workspace Setup Required

You need to create these objects in Roblox Studio:

### Workspace
```
Workspace
├── SpawnLobby (SpawnLocation)
│   - Position it where players should wait
│
└── Table (Model)
    ├── TableTop (Part - circular table)
    ├── Chair1 (Seat)
    ├── Chair2 (Seat)
    ├── Chair3 (Seat)
    ├── Chair4 (Seat)
    ├── Chair5 (Seat)
    ├── Chair6 (Seat)
    ├── Chair7 (Seat)
    ├── Chair8 (Seat)
    └── Chair9 (Seat)
```

### Chair Setup
- Each chair should be a `Seat` object
- Arrange chairs in a circle around the table
- Face chairs toward the table center

## Installation

1. Open Roblox Studio
2. Create the Workspace objects (SpawnLobby and Table with chairs)
3. Copy each script to its corresponding location:
   - Scripts in `src/ServerScriptService/` → ServerScriptService
   - Scripts in `src/ReplicatedStorage/` → ReplicatedStorage
   - Scripts in `src/StarterGui/` → StarterGui
   - Scripts in `src/StarterPlayerScripts/` → StarterPlayer/StarterPlayerScripts
   - Scripts in `src/StarterCharacterScripts/` → StarterPlayer/StarterCharacterScripts

## Configuration

Edit `GameConfig.lua` to adjust:
- `MAX_PLAYERS` - Maximum players (default: 9)
- `STARTING_HEARTS` - Hearts per player (default: 3)
- `BASE_TURN_TIME` - Phase 1 turn time (default: 10 seconds)
- `PHASE2_TURN_TIME` - Phase 2 turn time (default: 8 seconds)
- `PHASE2_ROUND_THRESHOLD` - Rounds before Phase 2 (default: 5)

## Sound Setup

Replace placeholder sound IDs in `SoundModule.lua` with your preferred Roblox audio assets:
- BackgroundMusic
- RoundStart
- WordSubmit
- LoseHeart
- Elimination
- Victory
- etc.

## Categories

### Phase 1 (Easy)
- Animals
- Colors
- Fruits
- Countries

### Phase 2 (Tricky)
- Animals starting with "S"
- Countries in Europe
- 4-letter fruits
- Fast food chains
- Things in a kitchen
- Sports

Add more categories in `Categories.lua`!

## Game Flow

1. **Lobby**: Players join and click Ready
2. **Countdown**: 10 second countdown when all ready
3. **Game Start**: Players seated, category shown
4. **Turns**: Clockwise turns, type valid unique words
5. **Elimination**: Lose 3 hearts = out (funny explosion!)
6. **Victory**: Last player wins, gets +1 Win on leaderboard
7. **Reset**: Return to lobby

## Features

- Progressive difficulty (faster timer, harder categories)
- Wood-board themed UI (subtle, transparent)
- Heart display above player heads
- Word history panel
- Animated eliminations
- Camera zoom effects
- Full sound system
- DataStore-persisted wins

## Credits

Created with Cursor AI assistance.

## License

Free to use and modify for your Roblox games!
