# Tak - A Godot Implementation

A 3D implementation of Tak, the abstract strategy game from Patrick Rothfuss's "The Wise Man's Fear", built with Godot 4.4.

## Overview

Tak is a two-player abstract strategy game where players compete to build a road connecting opposite edges of the board using their stones. This implementation provides a complete 3D visualisation with full rules enforcement, PTN (Portable Tak Notation) support, and an intuitive user interface.

### Key Features

- **Multiple Board Sizes**: Play on 3×3 to 8×8 boards with appropriate stone counts
- **Complete Rules Implementation**: All standard Tak rules including the opening phase, capstone flattening, and carry limits
- **3D Visualisation**: Beautiful 3D rendering with stone stacking, camera controls, and visual feedback
- **PTN Support**: Full Portable Tak Notation for recording and replaying games
- **Game History**: Complete move history with navigation controls
- **Interactive UI**: Intuitive controls for stone placement and stack movement
- **Win Detection**: Automatic detection of road victories and flat wins

## Getting Started

### Prerequisites

- Godot Engine 4.4 or later

### Installation

1. Clone this repository
2. Open the project in Godot 4.4+
3. Run the project from the Godot editor or export to your platform of choice

### Basic Controls

#### Camera
- **Left Mouse Drag**: Rotate camera around the board
- **Scroll Wheel**: Zoom in/out

#### Gameplay
- **Left Click**: Select stones from reserves or board squares
- **Left Click (on board)**: Place selected stone or move stacks
- **Right Click (after flat stone selection)**: Toggle between flat and standing stone placement
- **Escape**: Cancel current selection

#### During Stack Movement
- **Left Click**: Place next stone in sequence
- **Escape**: Cancel movement

## Game Features

### Stone Types

1. **Flat Stones**: Basic pieces that count towards roads
2. **Standing Stones (Walls)**: Block roads but don't count towards them
3. **Capstones**: Powerful pieces that can flatten walls and count towards roads

### Game Phases

1. **Opening Phase** (Turns 1-2): Players place opponent's flat stones
2. **Normal Play**: Players place or move their own stones
3. **Game Over**: Triggered by road completion or board fill

### Win Conditions

- **Road Victory**: Connect opposite board edges with your flat stones and capstones
- **Flat Win**: Control more squares when the board fills or stones run out
- **Dragon Clause**: If one move creates roads for both players, the moving player wins

## Architecture

### Technology Stack

- **Engine**: Godot 4.4
- **Language**: GDScript
- **Rendering**: Godot's 3D engine with CSG primitives
- **UI**: Godot's Control nodes with custom theming

### Design Principles

- **Separation of Concerns**: Clear distinction between game logic, visualisation, and UI
- **Component-Based**: Modular components for easy maintenance and extension
- **Event-Driven**: Signal-based communication between systems
- **State Management**: Centralised game state with history tracking

## Project Structure

```
tak/
├── scenes/               # Visual scene files (.tscn)
│   ├── board/           # Board and square visuals
│   ├── reserves/        # Stone reserve displays
│   ├── stones/          # Individual stone visuals
│   └── ui/              # User interface scenes
├── scripts/             # Game logic and systems
│   ├── domain/          # Core game entities
│   │   ├── entities/    # Game state, board, stones
│   │   ├── rules/       # Rule validation
│   │   └── values/      # Game constants and enums
│   ├── infrastructure/  # Supporting systems
│   │   ├── persistence/ # PTN notation, game history
│   │   ├── ui/          # UI services and management
│   │   └── visual/      # 3D rendering components
│   ├── application/     # Game flow control
│   │   ├── handlers/    # Main game controller
│   │   ├── commands/    # Move execution
│   │   └── services/    # Game services
│   ├── shared/          # Shared utilities
│   │   ├── constants/   # Global constants
│   │   ├── utils/       # Helper functions
│   │   └── logging/     # Debug logging system
│   └── ui/              # UI controllers
└── resources/           # Assets and configuration
	├── themes/          # UI styling
	└── icons/           # UI icons
```

## Core Systems

### Game State Management

The `GameState` class (scripts/domain/entities/GameState.gd) manages:
- Turn tracking and player switching
- Stone inventory management
- Phase transitions (opening → normal → game over)
- Win condition checking
- Move validation

### Board System

The `Board` class provides:
- 2D grid of `BoardSquare` objects
- Stone stacking with ownership rules
- Adjacent square queries
- Road detection algorithms
- Board state serialisation

### Visual System

Three-layer visualisation architecture:
1. **Data Layer**: Pure game logic (Board, GameState)
2. **Visual Layer**: 3D representation (BoardVisual, StoneVisual)
3. **Interaction Layer**: Input handling and feedback

### Movement System

Sophisticated stack movement with:
- Carry limit enforcement (max stones = board size)
- Direction locking after first move
- Stone-by-stone placement animation
- Visual preview during movement
- Undo/cancel support

### PTN Integration

Complete Portable Tak Notation support:
- Move recording in standard PTN format
- Move history navigation

## Development Guide

### Adding New Features

1. **Game Logic**: Modify domain entities in `/scripts/domain/`
2. **Visual Elements**: Update scenes in `/scenes/` and visual scripts
3. **UI Components**: Extend UI scenes and controllers
4. **Services**: Add new services in `/scripts/application/services/`

### Code Organisation

- **Domain Layer**: Pure game logic, no Godot dependencies where possible
- **Infrastructure Layer**: Godot-specific implementations
- **Application Layer**: Orchestration and coordination
- **UI Layer**: User interface and interaction

### Key Classes

- `GameState`: Core game state and rules
- `Board`: Board representation and queries
- `GameController`: Main game orchestrator
- `BoardVisual`: 3D board rendering
- `PTNNotation`: PTN format handling
- `TurnExecutor`: Move execution pipeline

## Technical Details

### Coordinate Systems

#### Board Coordinates
- **Origin**: Bottom-left corner (a1)
- **X-axis**: Files (a-h), left to right
- **Y-axis**: Ranks (1-8), bottom to top

#### 3D World Space
- **Origin**: Board centre at (0, 0, 0)
- **X-axis**: West (-) to East (+)
- **Y-axis**: Down (-) to Up (+)
- **Z-axis**: North (-) to South (+)

### Stone Stacking

- Stacks grow upward (positive Y)
- Stack ownership determined by top stone
- Visual offset: 0.08 units per stone
- Maximum stack height: Board size (carry limit)

### Performance Optimisations

- Efficient board state caching
- Minimal scene tree modifications
- Pooled visual resources
- Optimised road detection algorithms

## Configuration

### Game Settings

Settings available in the main menu:
- Board size (3×3 to 8×8)
- Tak notifications (threat warnings)
- Sound effects (when implemented)

### Debug Options

Enable debug mode for:
- Console logging
- Move validation details
- Performance metrics
- State snapshots

## Known Limitations

- No AI opponents (human vs human only)
- No network multiplayer
- No sound effects or music
- Limited animation options
- No tournament clock modes

## Roadmap

### Planned Features

- [ ] AI opponents with difficulty levels
- [ ] Online multiplayer support
- [ ] Sound effects and music
- [ ] Advanced animations
- [ ] Tournament time controls
- [ ] Tutorial system
- [ ] Statistics tracking

### Future Enhancements

- Mobile platform support
- Replay analysis tools
- Opening book database

## Resources

- **Game Rules**: See RULES.md for complete Tak rules
- **PTN Specification**: See PORTABLE_TAK_NOTATION.md
- **TPS Format**: See TAK_POSITIONAL_SYSTEM.md
- **Official Tak**: [UStak.org](https://ustak.org)
- **Godot Documentation**: [docs.godotengine.org](https://docs.godotengine.org)

## Licence

This implementation is an educational project. Tak game rules and concepts are the property of Cheapass Games and James Ernest.

## Acknowledgements

- **James Ernest**: Creator of Tak
- **Patrick Rothfuss**: For featuring Tak in "The Wise Man's Fear"
- **Cheapass Games**: Publishers of Tak
- **UStak Community**: For PTN specification and game resources
