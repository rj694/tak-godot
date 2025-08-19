# Manages the overall game state for a Tak match including turns, inventories, and win conditions
# This is the "game master" that orchestrates the flow of a Tak game
# Extends RefCounted (not Node) because this is pure game logic without visual representation
class_name GameState
extends RefCounted

# The three phases of a Tak game
# OPENING: First 2 turns where players place each other's stones
# NORMAL: Regular gameplay with full rules
# GAME_OVER: Game has ended, no more moves allowed
enum GamePhase {
	OPENING,
	NORMAL,
	GAME_OVER
}

# The possible ways a Tak game can end
# NONE: Game is still in progress
# ROAD_WIN: A player has connected opposite edges with a road
# FLAT_WIN: Game ended due to board full or no stones remaining
enum EndCondition {
	NONE,
	ROAD_WIN,
	FLAT_WIN
}

# The type of action taken during a turn
# NONE: No action taken yet this turn
# PLACE: Player has placed a stone this turn
# MOVE: Player has moved stones this turn
enum TurnType {
	NONE,
	PLACE,
	MOVE
}

# Core game state variables

# Reference to the board - GameState needs to query board state for win conditions
var board: Board

# Current active player whose turn it is to move
var current_player: Stone.Player = Stone.Player.WHITE

# Turn counter - used for opening phase detection and game tracking
var turn_number: int = 1

# Previous player to move - needed for Dragon clause (simultaneous road resolution)
var last_player: Stone.Player

# Type of action taken this turn - enforces place OR move rule
var current_turn_type: TurnType = TurnType.NONE

# Current phase of the game - affects what moves are legal
var game_phase: GamePhase = GamePhase.OPENING

# How the game ended (if it has ended)
var end_condition: EndCondition = EndCondition.NONE

# Which player won (set when game ends)
var winning_player: Stone.Player

# Whether the Dragon Clause was triggered (both players had roads simultaneously)
var dragon_clause_triggered: bool = false

# Player inventories - tracks remaining stones for each player
# Structure: {player: {"flats": count, "capstones": count}}
var inventories: Dictionary = {}

# Track which specific stack/capstone was used (for visual depletion)
var last_used_white_stack_index: int = -1
var last_used_black_stack_index: int = -1
var last_used_white_capstone_index: int = -1
var last_used_black_capstone_index: int = -1

# Track cumulative usage patterns for accurate history restoration
var white_stack_depletion_counts: Array[int] = []  # Stones used from each stack
var black_stack_depletion_counts: Array[int] = []
var white_capstone_used: Array[bool] = []  # Which capstones have been used
var black_capstone_used: Array[bool] = []

# Road threat detection state
var current_road_threats: Dictionary = {}

# TPS (Tak Positional System) tracking for complete game history
# Each entry is a TPS string representing the board state at a specific turn
var tps_history: Array[String] = []

# PTN (Portable Tak Notation) game recording
var ptn_game_record: PTNGameRecord
var pending_move: Move = null  # Store move until turn ends for PTN recording

# Game state history for rewind/replay functionality
var state_history: GameStateHistory

# Logging
var logger: TakLogger

# Constructor - creates a new game state for the given board
# Automatically sets up initial stone inventories based on board size
func _init(game_board: Board):
	board = game_board
	logger = TakLogger.get_global()
	
	# Initialise game state history FIRST (before any other initialisation that might record snapshots)
	state_history = GameStateHistory.new(TakConstants.HISTORY_MAX_SNAPSHOTS)
	
	# Initialize inventories and TPS history
	initialize_inventories()
	initialize_tps_history()
	
	# Initialise PTN game recording
	ptn_game_record = PTNGameRecord.new()
	ptn_game_record.set_board_size(board.size)
	
	# Initialise threat detection for the starting position
	update_road_threats()

# Static factory method for creating a new game
# Following best practices for object creation with proper initialisation order
# This ensures all initialisation steps happen in the correct sequence
static func create_new_game(board: Board) -> GameState:
	var game_state = GameState.new(board)
	# The constructor already handles all initialisation including the initial snapshot
	return game_state

# Sets up initial stone inventories based on official Tak rules
# Each player gets the same number of stones, determined by board size
# Standing stones aren't tracked separately - they use flat stones from inventory
func initialize_inventories():
	var board_size = board.size
	var flat_count = get_initial_flat_count(board_size)
	var capstone_count = get_initial_capstone_count(board_size)
	
	# Both players start with identical inventories
	inventories = {
		Stone.Player.WHITE: {
			"flats": flat_count,
			"capstones": capstone_count
		},
		Stone.Player.BLACK: {
			"flats": flat_count,
			"capstones": capstone_count
		}
	}
	
	# Initialise depletion tracking arrays
	_initialize_depletion_tracking(board_size)

# Initialise depletion tracking arrays based on board size
func _initialize_depletion_tracking(board_size: int):
	var flat_count = get_initial_flat_count(board_size)
	var capstone_count = get_initial_capstone_count(board_size)
	
	# Get stack configuration to determine number of stacks
	var stack_config = _get_stack_configuration(flat_count)
	var num_stacks = stack_config.size()
	
	# Initialise depletion count arrays (all start at 0)
	white_stack_depletion_counts.clear()
	black_stack_depletion_counts.clear()
	for i in range(num_stacks):
		white_stack_depletion_counts.append(0)
		black_stack_depletion_counts.append(0)
	
	# Initialise capstone usage arrays (all start as false)
	white_capstone_used.clear()
	black_capstone_used.clear()
	for i in range(capstone_count):
		white_capstone_used.append(false)
		black_capstone_used.append(false)

# Get stack configuration for given flat count (matches StoneReserve logic)
func _get_stack_configuration(total_flats: int) -> Array[int]:
	match total_flats:
		10: return [5, 5]                    # 2 stacks of 5
		15: return [5, 5, 5]                 # 3 stacks of 5
		21: return [7, 7, 7]                 # 3 stacks of 7
		30: return [10, 10, 10]              # 3 stacks of 10
		40: return [10, 10, 10, 10]          # 4 stacks of 10
		50: return [10, 10, 10, 10, 10]      # 5 stacks of 10
		_: return [5]                        # Default fallback

# Returns the number of flat stones each player starts with (official Tak rules)
# Flat stones are used for both flat and standing stone placements
func get_initial_flat_count(size: int) -> int:
	return TakConstants.get_initial_flat_count(size)

# Returns the number of capstones each player starts with (official Tak rules)
# Smaller boards have no capstones to maintain game balance
func get_initial_capstone_count(size: int) -> int:
	return TakConstants.get_initial_capstone_count(size)

# Basic state queries - these are used constantly throughout the game

# Gets the player whose turn it currently is
func get_current_player() -> Stone.Player:
	return current_player

# Gets the player who is NOT currently active (the other player)
func get_opponent() -> Stone.Player:
	if current_player == Stone.Player.WHITE:
		return Stone.Player.BLACK
	return Stone.Player.WHITE

# Gets the current turn number (starts at 1)
func get_turn_number() -> int:
	return turn_number

# Gets the current move number according to TPS specification
# A "move" consists of both players taking a turn
# Move 1: turns 1-2, Move 2: turns 3-4, etc.
func get_move_number() -> int:
	return ((turn_number - 1) / 2) + 1

# Gets the player who moved last (needed for Dragon clause and flat win tiebreaking)
func get_last_player() -> Stone.Player:
	return last_player

# Gets the turn number when the game ended (only valid if game is over)
# Returns the actual turn when the winning move was made
func get_final_turn_number() -> int:
	if not is_game_over():
		return turn_number  # Game still in progress
	return turn_number - 1  # Game ended, return the actual final turn

# Checks if we're still in the opening phase (turns 1-2)
# During opening, players place each other's stones
func is_opening_turn() -> bool:
	return turn_number <= 2

# Gets the maximum number of stones that can be carried in one move
# In Tak, this equals the board size (5x5 board = carry limit of 5)
func get_carry_limit() -> int:
	return board.size

# Turn type management - enforces place OR move rule

# Gets the current turn type (what action has been taken this turn)
func get_turn_type() -> TurnType:
	return current_turn_type

# Sets the turn type to track what action is being taken
func set_turn_type(type: TurnType):
	current_turn_type = type

# Resets turn type to NONE (called at start of new turn)
func reset_turn_type():
	current_turn_type = TurnType.NONE

# Inventory management - tracks and modifies player stone counts

# Gets the number of flat stones remaining for a player
func get_flat_count(player: Stone.Player) -> int:
	return inventories[player]["flats"]

# Gets the number of capstones remaining for a player
func get_capstone_count(player: Stone.Player) -> int:
	return inventories[player]["capstones"]

# Removes one flat stone from a player's inventory
# Returns true if successful, false if player has no flat stones left
func use_flat(player: Stone.Player) -> bool:
	if inventories[player]["flats"] > 0:
		inventories[player]["flats"] -= 1
		return true
	return false

# Removes one capstone from a player's inventory
# Returns true if successful, false if player has no capstones left
func use_capstone(player: Stone.Player) -> bool:
	if inventories[player]["capstones"] > 0:
		inventories[player]["capstones"] -= 1
		return true
	return false

# Adds one flat stone back to a player's inventory (used for undo operations)
func return_flat(player: Stone.Player):
	inventories[player]["flats"] += 1

# Adds one capstone back to a player's inventory (used for undo operations)
func return_capstone(player: Stone.Player):
	inventories[player]["capstones"] += 1

# Checks if a player has any stones left to place
# Game can end when both players run out of stones
func has_stones_remaining(player: Stone.Player) -> bool:
	return inventories[player]["flats"] > 0 or inventories[player]["capstones"] > 0

# Opening phase special rule - players place each other's stones
# Returns which player's stone should be placed this turn
func get_opening_stone_owner() -> Stone.Player:
	if is_opening_turn():
		return get_opponent()  # During opening: place opponent's stone
	return current_player     # During normal play: place own stone

# Turn management - controls the flow of the game

# Records a move for PTN notation (called when move is executed)
func record_move(move: Move):
	if not move or not ptn_game_record:
		return
	
	# Store the move to be recorded when turn ends
	pending_move = move

# Called at the start of each turn to check for game-ending conditions
func start_turn():
	check_end_conditions()

# Called when the current player finishes their turn
# Switches players, advances turn counter, and checks for phase transitions
func end_turn():
	# Record the pending move in PTN format before switching players
	if pending_move and ptn_game_record:
		var ptn_notation = pending_move.to_ptn()
		var is_white_move = current_player == Stone.Player.WHITE
		ptn_game_record.record_move(ptn_notation, is_white_move)
		pending_move = null  # Clear pending move
	
	# Record game state snapshot for the turn that just completed (before incrementing turn_number)
	if state_history:
		state_history.record_game_state(self)
		logger.debug("Recorded state snapshot for turn", "GAME").with_context("turn_number", turn_number)
	
	last_player = current_player     # Remember who just moved
	current_player = get_opponent()  # Switch to other player
	turn_number += 1                 # Advance turn counter
	
	# Reset turn type for the new player's turn
	reset_turn_type()
	
	# Check if opening phase is over (after turn 2)
	if game_phase == GamePhase.OPENING and turn_number > 2:
		game_phase = GamePhase.NORMAL
	
	# Record and print the current TPS after the turn ends
	record_and_print_tps()
	
	# Update road threat detection for both players
	update_road_threats()
	
	# Check if the game has ended
	check_end_conditions()

# Win condition detection - checks if the game should end
# Called after each turn to see if victory conditions are met
func check_end_conditions():
	# Don't check again if game has already ended
	if end_condition != EndCondition.NONE:
		return
	
	# Check for flat win condition 1: board is completely full
	if board.is_board_full():
		end_condition = EndCondition.FLAT_WIN
		winning_player = determine_flat_winner()
		game_phase = GamePhase.GAME_OVER
		if ptn_game_record:
			ptn_game_record.set_result(end_condition, winning_player)
		return
	
	# Check for flat win condition 2: both players out of stones
	if not has_stones_remaining(Stone.Player.WHITE) and not has_stones_remaining(Stone.Player.BLACK):
		end_condition = EndCondition.FLAT_WIN
		winning_player = determine_flat_winner()
		game_phase = GamePhase.GAME_OVER
		if ptn_game_record:
			ptn_game_record.set_result(end_condition, winning_player)
		return
	
	# Check for road win condition
	# Check both players for roads to handle all scenarios
	var last_player_has_road = check_for_road(last_player)
	var current_player_has_road = check_for_road(current_player)
	
	# Handle all road win scenarios
	if last_player_has_road or current_player_has_road:
		# Determine the winner based on who has roads
		if last_player_has_road and current_player_has_road:
			# Dragon Clause: both players have roads simultaneously
			# Last player wins (the player who just completed their turn)
			dragon_clause_triggered = true
			winning_player = last_player
		elif last_player_has_road:
			# Only last player has a road (normal case)
			winning_player = last_player
		else:
			# Only current player has a road (opponent road completion case)
			# This handles when the last player's move completed a road for their opponent
			winning_player = current_player
		
		# Set game over state
		end_condition = EndCondition.ROAD_WIN
		game_phase = GamePhase.GAME_OVER
		if ptn_game_record:
			ptn_game_record.set_result(end_condition, winning_player)
		return

# Determines the winner of a flat win (board full or no stones remaining)
# Winner is determined by counting controlled flat stones on the board
# Tiebreaker: the player who moved last wins (official Tak rule)
func determine_flat_winner() -> Stone.Player:
	var white_flats = count_controlled_flats(Stone.Player.WHITE)
	var black_flats = count_controlled_flats(Stone.Player.BLACK)
	
	if white_flats > black_flats:
		return Stone.Player.WHITE
	elif black_flats > white_flats:
		return Stone.Player.BLACK
	else:
		# Tie: last player to move wins (Tak rule)
		return last_player

# Counts the number of flat stones controlled by a player on the board
# Only counts flat stones on top of stacks (capstones don't count for flat wins)
# Used for determining flat win victory
func count_controlled_flats(player: Stone.Player) -> int:
	var count = 0
	var squares = board.get_all_squares()
	
	for square in squares:
		# Check if this square is controlled by the player
		if not square.is_empty() and square.is_controlled_by(player):
			var top = square.get_top_stone()
			# Only flat stones count for flat wins
			if top.is_flat():
				count += 1
	
	return count

# Game state queries - used to check current game status

# Checks if the game has ended (no more moves allowed)
func is_game_over() -> bool:
	return game_phase == GamePhase.GAME_OVER

# Gets how the game ended (or NONE if still in progress)
func get_end_condition() -> EndCondition:
	return end_condition

# Gets which player won (only valid if game is over)
func get_winning_player() -> Stone.Player:
	return winning_player

# Gets whether the Dragon Clause was triggered (both players had roads simultaneously)
func get_dragon_clause_triggered() -> bool:
	return dragon_clause_triggered

# Gets the current phase of the game (opening/normal/game_over)
func get_game_phase() -> GamePhase:
	return game_phase

# Convenience methods for stone type handling
# These abstract away the fact that standing stones use flat stone inventory

# Checks if a player can place a stone of the specified type
# Standing stones use flat stone inventory (they're just flat stones placed vertically)
func can_use_stone(player: Stone.Player, stone_type: Stone.Type) -> bool:
	if stone_type == Stone.Type.FLAT:
		return get_flat_count(player) > 0
	elif stone_type == Stone.Type.CAPSTONE:
		return get_capstone_count(player) > 0
	elif stone_type == Stone.Type.STANDING:
		return get_flat_count(player) > 0  # Standing stones use flat inventory
	return false

# Uses a stone of the specified type from the player's inventory
# Returns true if successful, false if player doesn't have the stone
func use_stone_for_type(player: Stone.Player, stone_type: Stone.Type) -> bool:
	if stone_type == Stone.Type.FLAT or stone_type == Stone.Type.STANDING:
		return use_flat(player)  # Both use flat inventory
	elif stone_type == Stone.Type.CAPSTONE:
		return use_capstone(player)
	return false

# Returns a stone of the specified type to the player's inventory
# Used for undo operations and error recovery
func return_stone_for_type(player: Stone.Player, stone_type: Stone.Type):
	if stone_type == Stone.Type.FLAT or stone_type == Stone.Type.STANDING:
		return_flat(player)    # Both use flat inventory
	elif stone_type == Stone.Type.CAPSTONE:
		return_capstone(player)

# Uses a specific flat stone stack from the player's inventory
# Returns true if successful, false if player doesn't have the stone
func use_specific_flat(player: Stone.Player, stack_index: int) -> bool:
	if not use_flat(player):
		return false
	
	# Track which stack was used
	if player == Stone.Player.WHITE:
		last_used_white_stack_index = stack_index
		# Track cumulative usage
		if stack_index >= 0 and stack_index < white_stack_depletion_counts.size():
			white_stack_depletion_counts[stack_index] += 1
	else:
		last_used_black_stack_index = stack_index
		# Track cumulative usage
		if stack_index >= 0 and stack_index < black_stack_depletion_counts.size():
			black_stack_depletion_counts[stack_index] += 1
	
	return true

# Uses a specific capstone from the player's inventory
# Returns true if successful, false if player doesn't have the capstone
func use_specific_capstone(player: Stone.Player, capstone_index: int) -> bool:
	if not use_capstone(player):
		return false
	
	# Track which capstone was used
	if player == Stone.Player.WHITE:
		last_used_white_capstone_index = capstone_index
		# Track cumulative usage
		if capstone_index >= 0 and capstone_index < white_capstone_used.size():
			white_capstone_used[capstone_index] = true
	else:
		last_used_black_capstone_index = capstone_index
		# Track cumulative usage
		if capstone_index >= 0 and capstone_index < black_capstone_used.size():
			black_capstone_used[capstone_index] = true
	
	return true

# Gets the last used stack index for a player (-1 if none)
func get_last_used_stack_index(player: Stone.Player) -> int:
	if player == Stone.Player.WHITE:
		return last_used_white_stack_index
	else:
		return last_used_black_stack_index

# Gets the last used capstone index for a player (-1 if none)
func get_last_used_capstone_index(player: Stone.Player) -> int:
	if player == Stone.Player.WHITE:
		return last_used_white_capstone_index
	else:
		return last_used_black_capstone_index

# Clears the last used indices (for new turn)
func clear_last_used_indices():
	last_used_white_stack_index = -1
	last_used_black_stack_index = -1
	last_used_white_capstone_index = -1
	last_used_black_capstone_index = -1

# Get current stack depletion pattern for a player
func get_stack_depletion_pattern(player: Stone.Player) -> Array[int]:
	if player == Stone.Player.WHITE:
		return white_stack_depletion_counts.duplicate()
	else:
		return black_stack_depletion_counts.duplicate()

# Get current capstone usage pattern for a player
func get_capstone_usage_pattern(player: Stone.Player) -> Array[bool]:
	if player == Stone.Player.WHITE:
		return white_capstone_used.duplicate()
	else:
		return black_capstone_used.duplicate()

# ===== PLACEMENT VALIDATION METHODS =====
# Methods for unified placement validation

# Main validation method - checks if a stone placement is legal
# Returns true if placement is valid, false otherwise
# Use get_placement_error() for detailed error information
func can_place_stone(position: Vector2i, stone_type: Stone.Type) -> bool:
	return get_placement_error(position, stone_type) == ""

# Detailed validation with error reporting
# Returns empty string if valid, otherwise returns the reason why invalid
# Checks all placement rules: game state, inventory, phase restrictions, board rules
func get_placement_error(position: Vector2i, stone_type: Stone.Type) -> String:
	# Check turn type - can't place if already moved this turn
	if current_turn_type == TurnType.MOVE:
		return "Already moved this turn - cannot place"
	
	# Check if game has ended
	if is_game_over():
		return "Game is over"
	
	# Check if player has stones of this type available
	var placing_player = get_current_player()
	if not can_use_stone(placing_player, stone_type):
		return "No %s remaining" % stone_type_name(stone_type)
	
	# Check opening phase restrictions
	if is_opening_turn() and stone_type != Stone.Type.FLAT:
		return "Only flat stones allowed in opening"
	
	# Check if position is valid on the board
	if not board.is_valid_position(position.x, position.y):
		return "Invalid board position"
	
	# Check if the target square can accept this stone
	var square = board.get_square(position.x, position.y)
	var stone_owner = get_placement_stone_owner()
	var test_stone = Stone.new(stone_type, stone_owner)
	
	# For reserve placement, target square must be empty
	if not square.is_empty():
		return "Cannot place from reserves on occupied square"
	
	if not square.can_place_stone(test_stone):
		if square.is_empty():
			return "Unknown placement error"
		elif square.get_top_stone().type == Stone.Type.STANDING:
			return "Cannot place on standing stone"
		elif square.get_top_stone().type == Stone.Type.CAPSTONE:
			return "Cannot place on capstone"
		else:
			return "Square is occupied"
	
	return ""  # Valid placement

# Helper method to get the owner of the stone being placed
# During opening turns, players place opponent's stones
# During normal play, players place their own stones
func get_placement_stone_owner() -> Stone.Player:
	if is_opening_turn():
		return get_opponent()  # Opening: place opponent's stones
	else:
		return get_current_player()  # Normal: place own stones

# Helper method to get readable stone type names for error messages
func stone_type_name(stone_type: Stone.Type) -> String:
	match stone_type:
		Stone.Type.FLAT:
			return "flat stones"
		Stone.Type.STANDING:
			return "flat stones"  # Standing stones use flat inventory
		Stone.Type.CAPSTONE:
			return "capstones"
		_:
			return "stones"

# ===== MOVEMENT VALIDATION METHODS =====
# Methods for movement validation and place OR move rule

# Main movement validation method - checks if a stack movement is legal
# Returns true if movement is valid, false otherwise
# Use get_movement_error() for detailed error information
func can_move_stack(from: Vector2i, to: Vector2i) -> bool:
	return get_movement_error(from, to) == ""

# Detailed movement validation with error reporting
# Returns empty string if valid, otherwise returns the reason why invalid
# Checks all movement rules: turn type, game state, source control, distance, destination
func get_movement_error(from: Vector2i, to: Vector2i) -> String:
	# Check turn type - can't move if already placed this turn
	if current_turn_type == TurnType.PLACE:
		return "Already placed this turn - cannot move"
	
	# Check if game has ended
	if is_game_over():
		return "Game is over"
	
	# Check if we're in opening phase (no movement allowed)
	if is_opening_turn():
		return "Cannot move during opening phase"
	
	# Validate source position
	if not board.is_valid_position(from.x, from.y):
		return "Invalid source position"
	
	var source = board.get_square(from.x, from.y)
	if source.is_empty():
		return "No stack to move"
	
	# Check if current player controls the source stack
	if source.get_controlling_player() != current_player:
		return "You don't control this stack"
	
	# Validate destination position
	if not board.is_valid_position(to.x, to.y):
		return "Invalid destination position"
	
	# Check movement distance and direction (must be exactly one square orthogonal)
	var diff = to - from
	if abs(diff.x) + abs(diff.y) != 1:
		return "Can only move one square orthogonally"
	
	# Validate destination stack compatibility
	var dest = board.get_square(to.x, to.y)
	if not dest.is_empty():
		var dest_top = dest.get_top_stone()
		var source_top = source.get_top_stone()
		
		# Check if we can move onto the destination stone
		if dest_top.type == Stone.Type.STANDING:
			# Only capstones can move onto standing stones (to flatten them)
			if source_top.type != Stone.Type.CAPSTONE:
				return "Only capstones can move onto standing stones"
		elif dest_top.type == Stone.Type.CAPSTONE:
			# Nothing can move onto capstones
			return "Cannot move onto capstone"
	
	return ""  # Valid movement

# ===== STACK MOVEMENT METHODS =====
# Methods for stack selection and movement validation

# Validates that a source position can be selected for movement
# Returns empty string if valid, otherwise returns the reason why invalid
func get_source_selection_error(position: Vector2i) -> String:
	# Check turn type - can't start movement if already placed this turn
	if current_turn_type == TurnType.PLACE:
		return "Already placed this turn - cannot move"
	
	# Check if game has ended
	if is_game_over():
		return "Game is over"
	
	# Check if we're in opening phase (no movement allowed)
	if is_opening_turn():
		return "Cannot move during opening phase"
	
	# Validate source position
	if not board.is_valid_position(position.x, position.y):
		return "Invalid source position"
	
	var source = board.get_square(position.x, position.y)
	if source.is_empty():
		return "No stack to move"
	
	# Check if current player controls the source stack
	if source.get_controlling_player() != current_player:
		return "You don't control this stack"
	
	return ""  # Valid source selection

# Gets the maximum number of stones that can be moved from a stack
# Limited by both stack height and carry limit
func get_max_moveable_stones(position: Vector2i) -> int:
	if not board.is_valid_position(position.x, position.y):
		return 0
	
	var source = board.get_square(position.x, position.y)
	if source.is_empty():
		return 0
	
	var stack_height = source.get_stack_height()
	var carry_limit = get_carry_limit()
	
	return min(stack_height, carry_limit)

# Validates that a specific number of stones can be moved from a position
func can_move_stone_count(position: Vector2i, stone_count: int) -> bool:
	if stone_count <= 0:
		return false
	
	var max_stones = get_max_moveable_stones(position)
	return stone_count <= max_stones

# Gets the stones that would be moved from a stack (top N stones)
# Returns empty array if invalid count or position
func get_stones_to_move(position: Vector2i, stone_count: int) -> Array:
	if not can_move_stone_count(position, stone_count):
		return []
	
	var source = board.get_square(position.x, position.y)
	var stack = source.stack
	var result: Array = []
	
	# Get top N stones from the stack
	for i in range(stone_count):
		var stone_index = stack.size() - 1 - i
		result.append(stack[stone_index])
	
	return result

# Validates that a movement path is valid (straight line, orthogonal)
func is_valid_movement_path(from: Vector2i, to: Vector2i, existing_path: Array = []) -> bool:
	# If this is the first move in the path
	if existing_path.is_empty():
		return is_adjacent_orthogonal(from, to)
	
	# Check that the new destination continues in the same direction
	var last_position = existing_path[-1] if existing_path.size() > 0 else from
	var previous_position = existing_path[-2] if existing_path.size() > 1 else from
	
	# Calculate the direction of the existing path
	var existing_direction = last_position - previous_position
	var new_direction = to - last_position
	
	# New direction must be the same as existing direction (straight line)
	return new_direction == existing_direction and is_adjacent_orthogonal(last_position, to)

# Checks if two positions are adjacent and orthogonal
func is_adjacent_orthogonal(from: Vector2i, to: Vector2i) -> bool:
	var diff = to - from
	return abs(diff.x) + abs(diff.y) == 1

# Validates that a stone can be placed at a destination during movement
func can_place_stone_during_movement(destination: Vector2i, stone: Stone) -> bool:
	if not board.is_valid_position(destination.x, destination.y):
		return false
	
	var dest_square = board.get_square(destination.x, destination.y)
	
	# Empty squares are always valid
	if dest_square.is_empty():
		return true
	
	var dest_top = dest_square.get_top_stone()
	
	# Can't move onto capstones
	if dest_top.type == Stone.Type.CAPSTONE:
		return false
	
	# Can move onto flat stones
	if dest_top.type == Stone.Type.FLAT:
		return true
	
	# Can only move onto standing stones with capstones (for flattening)
	if dest_top.type == Stone.Type.STANDING:
		return stone.type == Stone.Type.CAPSTONE
	
	return false

# Validates stone placement for stone-by-stone movement (includes staying in place)
func can_place_stone_stone_by_stone(destination: Vector2i, current_position: Vector2i, stone: Stone) -> bool:
	if not board.is_valid_position(destination.x, destination.y):
		return false
	
	# If staying in current position, it's always valid (stone just stays where it is)
	if destination == current_position:
		return true
	
	# Otherwise, use the standard movement validation
	return can_place_stone_during_movement(destination, stone)

# Validates stone distribution along a movement path
# Each square in path must receive at least one stone
func validate_stone_distribution(path: Array, total_stones: int) -> String:
	if path.is_empty():
		return "No movement path specified"
	
	if total_stones <= 0:
		return "No stones to distribute"
	
	if total_stones < path.size():
		return "Not enough stones for path length (need at least %d stones for %d squares)" % [path.size(), path.size()]
	
	return ""  # Valid distribution

# ===== MOVEMENT EXECUTION METHODS =====
# Methods for executing stone movements

# Executes a complete stack movement along a specified path
# Returns true if successful, false if execution failed
func execute_movement(source_pos: Vector2i, path: Array, stone_count: int) -> bool:
	# Validate the movement before execution
	var validation_error = validate_complete_movement(source_pos, path, stone_count)
	if validation_error != "":
		logger.warn("Movement execution failed", "MOVEMENT").with_context("validation_error", validation_error).with_context("source", Board.coordinate_to_alphanumeric(source_pos.x, source_pos.y)).with_context("stone_count", stone_count)
		return false
	
	# Remove stones from source
	var source_square = board.get_square(source_pos.x, source_pos.y)
	var stones_to_move = source_square.remove_top_stones(stone_count)
	if stones_to_move.size() != stone_count:
		logger.error("Failed to remove stones from source", "MOVEMENT").with_context("expected_count", stone_count).with_context("actual_count", stones_to_move.size()).with_context("source", Board.coordinate_to_alphanumeric(source_pos.x, source_pos.y))
		# Restore stones to source
		source_square.add_stones(stones_to_move)
		return false
	
	# Execute movement along path
	var stones_placed = 0
	for i in range(path.size()):
		var dest_pos = path[i]
		var dest_square = board.get_square(dest_pos.x, dest_pos.y)
		
		# Determine how many stones to place at this destination
		var stones_for_this_square = 1  # At least one stone per square
		if i == path.size() - 1:
			# Last square gets all remaining stones
			stones_for_this_square = stones_to_move.size() - stones_placed
		
		# Get stones to place at this destination
		var stones_for_destination: Array = []
		for j in range(stones_for_this_square):
			if stones_placed + j < stones_to_move.size():
				stones_for_destination.append(stones_to_move[stones_placed + j])
		
		# Handle capstone flattening if needed
		if not dest_square.is_empty():
			var dest_top = dest_square.get_top_stone()
			if dest_top.type == Stone.Type.STANDING and stones_for_destination.size() > 0:
				var moving_stone = stones_for_destination[-1]  # Top stone being placed
				if moving_stone.type == Stone.Type.CAPSTONE:
					dest_top.flatten_to_flat()
		
		# Place stones at destination
		if not dest_square.add_stones(stones_for_destination):
			logger.error("Failed to place stones at destination", "MOVEMENT").with_context("destination", Board.coordinate_to_alphanumeric(dest_pos.x, dest_pos.y)).with_context("stone_count", stones_for_destination.size()).with_context("step", i)
			# Rollback: restore all stones to source
			rollback_movement(source_pos, path, stones_to_move, i)
			return false
		
		stones_placed += stones_for_this_square
	
	logger.info("Movement executed successfully", "MOVEMENT").with_context("stone_count", stone_count).with_context("source", Board.coordinate_to_alphanumeric(source_pos.x, source_pos.y)).with_context("path_length", path.size())
	return true

# Validates a complete movement before execution
func validate_complete_movement(source_pos: Vector2i, path: Array, stone_count: int) -> String:
	# Basic source validation
	var source_error = get_source_selection_error(source_pos)
	if source_error != "":
		return source_error
	
	# Stone count validation
	if not can_move_stone_count(source_pos, stone_count):
		return "Invalid stone count for movement"
	
	# Path validation
	if path.is_empty():
		return "No movement path specified"
	
	# Distribution validation
	var dist_error = validate_stone_distribution(path, stone_count)
	if dist_error != "":
		return dist_error
	
	# Validate each step in the path
	var current_pos = source_pos
	for i in range(path.size()):
		var dest_pos = path[i]
		
		# Check path continuity
		if i == 0:
			if not is_adjacent_orthogonal(current_pos, dest_pos):
				return "First destination not adjacent to source"
		else:
			var prev_direction = path[i-1] - current_pos
			var curr_direction = dest_pos - path[i-1]
			if prev_direction != curr_direction:
				return "Path is not a straight line"
		
		# Check destination validity for the stone being placed
		var stones_to_move = get_stones_to_move(source_pos, stone_count)
		if stones_to_move.is_empty():
			return "No stones available to move"
		
		# For path validation, check with the bottom stone (first to be placed)
		var stone_to_place = stones_to_move[min(i, stones_to_move.size() - 1)]
		if not can_place_stone_during_movement(dest_pos, stone_to_place):
			return "Cannot place stone at destination [%d,%d]" % [dest_pos.x, dest_pos.y]
		
		current_pos = dest_pos
	
	return ""  # Valid movement

# Rolls back a partially executed movement
func rollback_movement(source_pos: Vector2i, path: Array, original_stones: Array, failed_at_index: int):
	logger.warn("Rolling back movement due to failure", "MOVEMENT").with_context("failed_step", failed_at_index).with_context("source", Board.coordinate_to_alphanumeric(source_pos.x, source_pos.y)).with_context("total_steps", path.size())
	
	# Collect all stones that were placed during the failed movement
	var stones_to_restore: Array = []
	
	# Remove stones from destinations where they were successfully placed
	for i in range(failed_at_index):
		var dest_pos = path[i]
		var dest_square = board.get_square(dest_pos.x, dest_pos.y)
		
		# Determine how many stones were placed at this destination
		var stones_placed_here = 1  # At least one per square
		if i == path.size() - 1:
			stones_placed_here = original_stones.size() - i
		
		# Remove the stones that were placed
		var removed_stones = dest_square.remove_top_stones(stones_placed_here)
		for stone in removed_stones:
			stones_to_restore.append(stone)
	
	# Restore all stones to the source in their original order
	var source_square = board.get_square(source_pos.x, source_pos.y)
	stones_to_restore.reverse()  # Restore in original stack order
	source_square.add_stones(stones_to_restore)

# Simplified movement execution for basic moves (single square)
func execute_simple_movement(from: Vector2i, to: Vector2i, stone_count: int = 1) -> bool:
	var path = [to]
	return execute_movement(from, path, stone_count)

# Calculates stone distribution for a movement path
# Returns array where each index represents stones to place at that path position
func calculate_stone_distribution(path_length: int, total_stones: int) -> Array:
	var distribution: Array = []
	
	if path_length <= 0 or total_stones <= 0:
		return distribution
	
	# Each square must get at least one stone (Tak rule)
	for i in range(path_length):
		distribution.append(1)
	
	# Distribute remaining stones to the last square
	var remaining_stones = total_stones - path_length
	if remaining_stones > 0:
		distribution[path_length - 1] += remaining_stones
	
	return distribution

# Generates all possible stone distributions for a path (for threat detection)
# Returns array of distributions, where each distribution is an array of stone counts per position
func generate_stone_distributions(path_length: int, total_stones: int) -> Array:
	var distributions: Array = []
	
	if path_length <= 0 or total_stones <= 0 or total_stones < path_length:
		return distributions
	
	# Each square must get at least one stone (Tak rule)
	var base_distribution: Array[int] = []
	for i in range(path_length):
		base_distribution.append(1)
	
	var extra_stones = total_stones - path_length
	
	if extra_stones == 0:
		# No extra stones, just the base distribution
		distributions.append(base_distribution)
	else:
		# Generate all ways to distribute extra stones
		distributions = generate_extra_stone_distributions(base_distribution, extra_stones, 0)
	
	return distributions

# Recursive helper to generate all ways to distribute extra stones
# base_dist: current distribution with at least 1 stone per position
# extra_stones: number of extra stones to distribute
# start_pos: position to start distributing from (for ordered generation)
func generate_extra_stone_distributions(base_dist: Array, extra_stones: int, start_pos: int) -> Array:
	var distributions: Array = []
	
	if extra_stones == 0:
		# No more stones to distribute, return the current distribution
		distributions.append(base_dist.duplicate())
		return distributions
	
	if start_pos >= base_dist.size():
		# No more positions to distribute to, this shouldn't happen in valid cases
		return distributions
	
	# Try placing 0, 1, 2, ... extra_stones at the current position
	for stones_here in range(extra_stones + 1):
		var new_dist = base_dist.duplicate()
		new_dist[start_pos] += stones_here
		
		var remaining_extra = extra_stones - stones_here
		
		if remaining_extra == 0:
			# All extra stones distributed
			distributions.append(new_dist)
		else:
			# Recursively distribute remaining stones to subsequent positions
			var sub_distributions = generate_extra_stone_distributions(new_dist, remaining_extra, start_pos + 1)
			distributions.append_array(sub_distributions)
	
	return distributions

# Alternative distribution method for more flexible stone placement
# This could be extended later for UI selection of distribution patterns
func calculate_custom_distribution(path_length: int, total_stones: int, pattern: String = "default") -> Array:
	match pattern:
		"default":
			return calculate_stone_distribution(path_length, total_stones)
		"even":
			# Try to distribute evenly (not always possible due to minimum 1 per square)
			var distribution: Array = []
			var base_stones = total_stones / path_length
			var extra_stones = total_stones % path_length
			
			for i in range(path_length):
				var stones_here = base_stones
				if i < extra_stones:
					stones_here += 1
				distribution.append(max(1, stones_here))  # Ensure minimum 1
			
			return distribution
		"front_heavy":
			# Place more stones at the beginning of the path
			var distribution: Array = []
			var remaining = total_stones
			
			for i in range(path_length):
				if i == path_length - 1:
					# Last square gets whatever is left
					distribution.append(remaining)
				else:
					# Try to place 2 stones if possible, but at least 1
					var stones_here = min(2, remaining - (path_length - i - 1))
					stones_here = max(1, stones_here)
					distribution.append(stones_here)
					remaining -= stones_here
			
			return distribution
		_:
			return calculate_stone_distribution(path_length, total_stones)

# ===== ROAD DETECTION METHODS =====
# Methods for road detection and win condition checking

# Cached road path to avoid redundant computation
var _cached_road_path: Array[Vector2i] = []
var _cached_road_player: Stone.Player

# Main road detection method - checks if a player has a winning road
# Returns true if the player has connected opposite edges with their stones
# Now checks ALL four edges as potential starting points
func check_for_road(player: Stone.Player) -> bool:
	# Clear cache when checking for roads
	_cached_road_path.clear()
	_cached_road_player = player
	
	# Check North-South roads (from both north and south edges)
	for x in range(board.size):
		# Check roads starting from north edge
		if is_road_stone(x, 0, player):
			var road_path = find_road_path(Vector2i(x, 0), player, "north_south")
			if road_path.size() > 0:
				_cached_road_path = road_path
				return true
		
		# Check roads starting from south edge
		if is_road_stone(x, board.size - 1, player):
			var road_path = find_road_path(Vector2i(x, board.size - 1), player, "south_north")
			if road_path.size() > 0:
				_cached_road_path = road_path
				return true
	
	# Check East-West roads (from both west and east edges)
	for y in range(board.size):
		# Check roads starting from west edge
		if is_road_stone(0, y, player):
			var road_path = find_road_path(Vector2i(0, y), player, "west_east")
			if road_path.size() > 0:
				_cached_road_path = road_path
				return true
		
		# Check roads starting from east edge
		if is_road_stone(board.size - 1, y, player):
			var road_path = find_road_path(Vector2i(board.size - 1, y), player, "east_west")
			if road_path.size() > 0:
				_cached_road_path = road_path
				return true
	
	return false

# Returns the squares that form a winning road for a player
# Uses cached result from check_for_road for efficiency
func get_road_squares(player: Stone.Player) -> Array[Vector2i]:
	# Return cached path if available for the same player
	if _cached_road_player == player and _cached_road_path.size() > 0:
		return _cached_road_path
	
	# Otherwise, find the road path by checking for roads
	if check_for_road(player):
		return _cached_road_path
	
	return []

# Checks if a specific square contains a stone that can be part of a road
# Only flat stones and capstones owned by the player count for roads
func is_road_stone(x: int, y: int, player: Stone.Player) -> bool:
	if not board.is_valid_position(x, y):
		return false
		
	var square = board.get_square(x, y)
	if square.is_empty():
		return false
	
	var top_stone = square.get_top_stone()
	if top_stone.player != player:
		return false
	
	# Only flat stones and capstones count for roads (not standing stones)
	return top_stone.type == Stone.Type.FLAT or top_stone.type == Stone.Type.CAPSTONE

# Core road-finding algorithm using proper BFS with parent tracking
# Returns the actual shortest path from start edge to target edge
# Direction indicates which edges we're trying to connect
func find_road_path(start_pos: Vector2i, player: Stone.Player, direction: String) -> Array[Vector2i]:
	var visited = {}  # Set of visited positions using Vector2i as key
	var parent = {}   # Maps each position to its parent for path reconstruction
	var queue = [start_pos]  # BFS queue using Vector2i directly
	
	# Mark starting position as visited with no parent
	visited[start_pos] = true
	parent[start_pos] = Vector2i(-1, -1)  # Special marker for start
	
	while queue.size() > 0:
		var current_pos = queue.pop_front()
		
		# Check if we've reached the target edge
		if has_reached_target_edge(current_pos, direction):
			# Reconstruct the actual path using parent tracking
			return reconstruct_path(current_pos, parent)
		
		# Explore all orthogonal neighbors
		var neighbors = get_orthogonal_neighbors_v2i(current_pos)
		for neighbor_pos in neighbors:
			# Skip if already visited
			if visited.has(neighbor_pos):
				continue
			
			# Skip if not a valid road stone for this player
			if not is_road_stone(neighbor_pos.x, neighbor_pos.y, player):
				continue
			
			# Add to queue and mark as visited
			queue.push_back(neighbor_pos)
			visited[neighbor_pos] = true
			parent[neighbor_pos] = current_pos
	
	return []  # No road found

# Reconstructs the actual path from start to target using parent tracking
# Returns the path in order from start to target
func reconstruct_path(target_pos: Vector2i, parent: Dictionary) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var current_pos = target_pos
	
	# Follow parent pointers back to start
	while current_pos != Vector2i(-1, -1):
		path.push_front(current_pos)  # Add to front to get correct order
		current_pos = parent.get(current_pos, Vector2i(-1, -1))
	
	return path

# Checks if a position has reached the target edge for the given direction
func has_reached_target_edge(pos: Vector2i, direction: String) -> bool:
	match direction:
		"north_south":
			return pos.y == board.size - 1  # Started from north (y=0), target is south
		"south_north":
			return pos.y == 0  # Started from south (y=size-1), target is north
		"west_east":
			return pos.x == board.size - 1  # Started from west (x=0), target is east
		"east_west":
			return pos.x == 0  # Started from east (x=size-1), target is west
		_:
			return false

# Debug method to help diagnose road detection issues
func debug_road_detection(player: Stone.Player) -> String:
	var result = "=== Road Detection Debug for %s ===\n" % Stone.Player.keys()[player]
	
	# Check for road stones on each edge
	result += "North edge stones: "
	for x in range(board.size):
		if is_road_stone(x, 0, player):
			result += "(%d,0) " % x
	result += "\n"
	
	result += "South edge stones: "
	for x in range(board.size):
		if is_road_stone(x, board.size - 1, player):
			result += "(%d,%d) " % [x, board.size - 1]
	result += "\n"
	
	result += "West edge stones: "
	for y in range(board.size):
		if is_road_stone(0, y, player):
			result += "(0,%d) " % y
	result += "\n"
	
	result += "East edge stones: "
	for y in range(board.size):
		if is_road_stone(board.size - 1, y, player):
			result += "(%d,%d) " % [board.size - 1, y]
	result += "\n"
	
	# Test a simple path
	result += "Testing simple north-south path...\n"
	for x in range(board.size):
		if is_road_stone(x, 0, player):
			var path = find_road_path(Vector2i(x, 0), player, "north_south")
			result += "From (%d,0): path length %d\n" % [x, path.size()]
			if path.size() > 0:
				result += "Path: "
				for pos in path:
					result += "(%d,%d) " % [pos.x, pos.y]
				result += "\n"
	
	return result

# Returns orthogonal neighbors using Vector2i for consistency and efficiency
func get_orthogonal_neighbors_v2i(pos: Vector2i) -> Array[Vector2i]:
	var neighbors: Array[Vector2i] = []
	var directions = [
		Vector2i(0, -1),  # North
		Vector2i(0, 1),   # South
		Vector2i(-1, 0),  # West
		Vector2i(1, 0)    # East
	]
	
	for dir in directions:
		var neighbor_pos = pos + dir
		if board.is_valid_position(neighbor_pos.x, neighbor_pos.y):
			neighbors.append(neighbor_pos)
	
	return neighbors


# Creates a detailed text representation of the entire game state
# Useful for debugging, testing, and displaying game information to players
# Uses Godot's enum.keys() to convert enum values to readable strings
func get_display_string() -> String:
	var result = "=== Game State ===\n"
	result += "Turn: %d (%s)\n" % [turn_number, Stone.Player.keys()[current_player]]
	result += "Phase: %s\n" % GamePhase.keys()[game_phase]
	result += "Turn Type: %s\n" % TurnType.keys()[current_turn_type]
	
	# Show remaining stones for both players
	result += "\nInventories:\n"
	for player in [Stone.Player.WHITE, Stone.Player.BLACK]:
		var player_name = Stone.Player.keys()[player]
		result += "%s: %d flats, %d capstones\n" % [
			player_name,
			get_flat_count(player),
			get_capstone_count(player)
		]
	
	# Show game ending information if applicable
	if is_game_over():
		result += "\nGame Over: %s\n" % EndCondition.keys()[end_condition]
		if winning_player != null:
			result += "Winner: %s\n" % Stone.Player.keys()[winning_player]
	
	result += "Carry Limit: %d\n" % get_carry_limit()
	result += "=================="
	
	return result

# ===== TPS (TAK POSITIONAL SYSTEM) METHODS =====
# Methods for TPS notation and game position recording
# TPS format: "[TPS "board_state current_player move_number"]"

# Generates a complete TPS string representing the current game state
# Returns format: "[TPS "board_state player move"]" 
# Example: "[TPS "x5/x5/x5/x5/x5 1 1"]" for empty 5x5 board, white to play, move 1
func generate_tps_string() -> String:
	var board_state = generate_board_state_string()
	var player_number = 1 if current_player == Stone.Player.WHITE else 2
	var move_number = get_move_number()  # Use the dedicated method for consistency
	
	return "[TPS \"%s %d %d\"]" % [board_state, player_number, move_number]

# Generates the board state portion of the TPS string
# Encodes the board row by row from top to bottom (highest rank to lowest rank)
# Rows are separated by '/', squares within rows by ','
# Empty squares are represented as 'x' (consecutive empty as 'x2', 'x3', etc.)
func generate_board_state_string() -> String:
	var rows: Array[String] = []
	
	# Process each row from top to bottom (highest rank to lowest rank)
	# TPS standard requires starting from "top" or "highest row number"
	for y in range(board.size - 1, -1, -1):
		var row_string = generate_row_string(y)
		rows.append(row_string)
	
	# Join all rows with '/' separator
	return "/".join(rows)

# Generates the TPS string for a single row
# Handles empty square compression and comma separation between squares
func generate_row_string(y: int) -> String:
	var squares: Array[String] = []
	var empty_count = 0
	
	# Process each square in the row from left to right
	for x in range(board.size):
		var square = board.get_square(x, y)
		
		if square.is_empty():
			empty_count += 1
		else:
			# Add any accumulated empty squares before this occupied square
			if empty_count > 0:
				if empty_count == 1:
					squares.append("x")
				else:
					squares.append("x%d" % empty_count)
				empty_count = 0
			
			# Add the square's stone stack representation
			squares.append(generate_square_string(square))
	
	# Add any trailing empty squares at the end of the row
	if empty_count > 0:
		if empty_count == 1:
			squares.append("x")
		else:
			squares.append("x%d" % empty_count)
	
	# Join squares with comma separator
	return ",".join(squares)

# Generates the TPS representation for a single square's stone stack
# Stones are listed from bottom to top with player numbers (1=white, 2=black)
# Standing stones get 'S' suffix, capstones get 'C' suffix on the top stone
func generate_square_string(square: BoardSquare) -> String:
	if square.is_empty():
		return "x"
	
	var stack_string = ""
	
	# Build string from bottom stone to top stone
	for i in range(square.get_stack_height()):
		var stone = square.stack[i]
		var player_number = 1 if stone.player == Stone.Player.WHITE else 2
		stack_string += str(player_number)
		
		# Add type suffix only for the top stone
		if i == square.get_stack_height() - 1:
			if stone.type == Stone.Type.STANDING:
				stack_string += "S"
			elif stone.type == Stone.Type.CAPSTONE:
				stack_string += "C"
			# Flat stones have no suffix
	
	return stack_string

# Adds the current TPS to the history and prints it to console
# Should be called whenever the game state changes (after placements, turns, etc.)
func record_and_print_tps():
	var current_tps = generate_tps_string()
	tps_history.append(current_tps)
	logger.debug("TPS recorded for turn", "GAME").with_context("turn_number", turn_number).with_context("tps", current_tps)

# Prints the current TPS without adding to history (for debugging)
func print_current_tps():
	var current_tps = generate_tps_string()
	logger.debug("Current TPS requested", "GAME").with_context("tps", current_tps)

# Gets the complete TPS history for analysis or export
func get_tps_history() -> Array[String]:
	return tps_history.duplicate()

# Gets the current TPS string without modifying history
func get_current_tps() -> String:
	return generate_tps_string()

# Initialises the TPS history with the starting position (empty board)
# Should be called after board creation to record Turn 0
func initialize_tps_history():
	var initial_tps = generate_tps_string()
	tps_history.append(initial_tps)
	logger.debug("Initial TPS recorded", "GAME").with_context("turn_number", turn_number).with_context("initial_tps", initial_tps)
	
	# Record the initial game state snapshot
	record_initial_snapshot()

# Records the initial game state snapshot at the beginning of the game
# This captures the empty board state before any moves are made
# Following best practices for explicit state capture at game initialisation
func record_initial_snapshot():
	if state_history:
		state_history.record_game_state(self, "initial")
		logger.debug("Recorded initial state snapshot", "GAME").with_context("turn_number", turn_number)
	else:
		logger.warn("Cannot record initial snapshot: state_history not initialized", "GAME")
		push_warning("Cannot record initial snapshot: state_history not initialized")

# ===== ROAD THREAT DETECTION METHODS =====
# Methods for detecting imminent road completion threats
# A "threat" is a legal move that would result in an immediate road win

# Data structure for threat information
class RoadThreat:
	var move_type: String      # "placement" or "movement"
	var position: Vector2i     # Target position for placement, or final destination for movement
	var stone_type: Stone.Type # For placement: type of stone to place
	var source_position: Vector2i = Vector2i(-1, -1) # For movement: source position
	var stone_count: int = 1   # For movement: number of stones to move
	
	# Extended properties for path-based movements
	var movement_path: Array = []  # Complete path for multi-square movements
	var stone_distribution: Array = []  # Stones to place at each path position
	
	func _init(p_move_type: String, p_position: Vector2i, p_stone_type: Stone.Type = Stone.Type.FLAT, p_source: Vector2i = Vector2i(-1, -1), p_count: int = 1, p_path: Array = [], p_distribution: Array = []):
		move_type = p_move_type
		position = p_position
		stone_type = p_stone_type
		source_position = p_source
		stone_count = p_count
		movement_path = p_path
		stone_distribution = p_distribution
		
		# For backward compatibility, if no path provided but it's a movement, create simple path
		if move_type == "movement" and movement_path.is_empty() and p_source != Vector2i(-1, -1):
			movement_path = [position]
			stone_distribution = [stone_count]

# Main threat detection method - finds all moves that would create a road win
# Returns array of RoadThreat objects describing winning moves
func detect_road_threats(player: Stone.Player) -> Array[RoadThreat]:
	var threats: Array[RoadThreat] = []
	
	# Don't check for threats if game is already over
	if is_game_over():
		return threats
	
	# Check placement threats (stones from reserves)
	var placement_threats = detect_placement_threats(player)
	threats.append_array(placement_threats)
	
	# Check movement threats (moving existing stacks)
	var movement_threats = detect_movement_threats(player)
	threats.append_array(movement_threats)
	
	return threats

# Detects threats from placing stones from reserves
func detect_placement_threats(player: Stone.Player) -> Array[RoadThreat]:
	var threats: Array[RoadThreat] = []
	
	# Can't place stones if current player doesn't match (threat detection is hypothetical)
	# But we need to temporarily switch context for simulation
	var original_player = current_player
	current_player = player
	
	# Test each stone type the player has available
	var stone_types_to_test: Array[Stone.Type] = []
	
	if can_use_stone(player, Stone.Type.FLAT):
		stone_types_to_test.append(Stone.Type.FLAT)
		# Only test standing stones if we have flats (standing uses flat inventory)
		stone_types_to_test.append(Stone.Type.STANDING)
	
	if can_use_stone(player, Stone.Type.CAPSTONE):
		stone_types_to_test.append(Stone.Type.CAPSTONE)
	
	# Test placing each stone type on every empty square
	for y in range(board.size):
		for x in range(board.size):
			var position = Vector2i(x, y)
			var square = board.get_square(x, y)
			
			# Only test empty squares for placement
			if not square.is_empty():
				continue
			
			for stone_type in stone_types_to_test:
				# Check if this placement would be legal
				if can_place_stone(position, stone_type):
					# Simulate the placement
					if simulate_placement_and_check_road(position, stone_type, player):
						var threat = RoadThreat.new("placement", position, stone_type)
						threats.append(threat)
	
	# Restore original player context
	current_player = original_player
	
	return threats

# Detects threats from moving existing stacks (REWRITTEN for path-based movement)
func detect_movement_threats(player: Stone.Player) -> Array[RoadThreat]:
	var threats: Array[RoadThreat] = []
	
	# Don't check movement threats during opening phase
	if is_opening_turn():
		return threats
	
	# Find all squares controlled by the player
	for y in range(board.size):
		for x in range(board.size):
			var source_pos = Vector2i(x, y)
			var source_square = board.get_square(x, y)
			
			# Skip empty squares and squares not controlled by player
			if source_square.is_empty() or source_square.get_controlling_player() != player:
				continue
			
			# Test moving different numbers of stones from this stack
			var max_stones = get_max_moveable_stones(source_pos)
			
			for stone_count in range(1, max_stones + 1):
				# Generate all possible paths for this stone count
				var paths = generate_movement_paths(source_pos, stone_count)
				
				for path in paths:
					# Generate all possible stone distributions for this path
					var distributions = generate_stone_distributions(path.size(), stone_count)
					
					for distribution in distributions:
						# Validate that this movement is legal before simulation
						if is_path_movement_valid(source_pos, path, distribution):
							# Simulate the path-based movement
							if simulate_path_movement_and_check_road(source_pos, path, distribution, player):
								# Create threat with path information
								var final_position = path[-1]  # Last position in path for UI purposes
								var threat = RoadThreat.new("movement", final_position, Stone.Type.FLAT, source_pos, stone_count, path, distribution)
								threats.append(threat)
	
	return threats

# Validates if a path-based movement is legal (lightweight check before simulation)
func is_path_movement_valid(source_pos: Vector2i, path: Array, stone_distribution: Array) -> bool:
	if path.is_empty() or stone_distribution.is_empty() or path.size() != stone_distribution.size():
		return false
	
	# Check basic path validity
	var path_except_last = path.slice(0, path.size() - 1) if path.size() > 1 else []
	if not is_valid_movement_path(source_pos, path[-1], path_except_last):
		return false
	
	# Check that we have enough stones
	var total_stones_needed = 0
	for count in stone_distribution:
		total_stones_needed += count
	
	var available_stones = get_max_moveable_stones(source_pos)
	if total_stones_needed > available_stones:
		return false
	
	# Basic validation passed, detailed simulation will handle complex cases
	return true

# Simulates a stone placement and checks if it creates a road
func simulate_placement_and_check_road(position: Vector2i, stone_type: Stone.Type, player: Stone.Player) -> bool:
	var square = board.get_square(position.x, position.y)
	
	# Create and place the stone temporarily
	var stone_owner = player # For threat detection, assume player places their own stone
	var test_stone = Stone.new(stone_type, stone_owner)
	
	# Place the stone
	if not square.place_stone(test_stone):
		return false
	
	# Check for road
	var has_road = check_for_road(player)
	
	# Remove the stone to restore original state
	square.remove_top_stones(1)
	
	return has_road

# Simulates a stack movement and checks if it creates a road
func simulate_movement_and_check_road(source_pos: Vector2i, dest_pos: Vector2i, stone_count: int, player: Stone.Player) -> bool:
	var source_square = board.get_square(source_pos.x, source_pos.y)
	var dest_square = board.get_square(dest_pos.x, dest_pos.y)
	
	# Remove stones from source
	var stones_to_move = source_square.remove_top_stones(stone_count)
	if stones_to_move.size() != stone_count:
		# Restore stones if removal failed
		source_square.add_stones(stones_to_move)
		return false
	
	# Handle capstone flattening if needed
	var flattened_stone = null
	if not dest_square.is_empty():
		var dest_top = dest_square.get_top_stone()
		if dest_top.type == Stone.Type.STANDING and stones_to_move.size() > 0:
			var moving_stone = stones_to_move[-1]
			if moving_stone.type == Stone.Type.CAPSTONE:
				flattened_stone = dest_top
				dest_top.flatten_to_flat()
	
	# Place stones at destination
	var placement_successful = dest_square.add_stones(stones_to_move)
	if not placement_successful:
		# Restore source if placement failed
		source_square.add_stones(stones_to_move)
		return false
	
	# Check for road
	var has_road = check_for_road(player)
	
	# Restore original state
	var placed_stones = dest_square.remove_top_stones(stone_count)
	source_square.add_stones(placed_stones)
	
	# Restore flattened stone if needed
	if flattened_stone != null:
		flattened_stone.type = Stone.Type.STANDING
	
	return has_road

# Simulates a path-based movement with stone distribution and checks if it creates a road
func simulate_path_movement_and_check_road(source_pos: Vector2i, path: Array, stone_distribution: Array, player: Stone.Player) -> bool:
	if path.is_empty() or stone_distribution.is_empty() or path.size() != stone_distribution.size():
		return false
	
	var source_square = board.get_square(source_pos.x, source_pos.y)
	var total_stones = 0
	for count in stone_distribution:
		total_stones += count
	
	# Remove stones from source
	var stones_to_move = source_square.remove_top_stones(total_stones)
	if stones_to_move.size() != total_stones:
		# Restore stones if removal failed
		source_square.add_stones(stones_to_move)
		return false
	
	# Track all changes for rollback
	var placement_changes: Array = []
	var flattening_changes: Array = []
	var stones_used = 0
	var simulation_failed = false
	
	# Execute movement along path with stone distribution
	for i in range(path.size()):
		var dest_pos = path[i]
		var stones_for_position = stone_distribution[i]
		var dest_square = board.get_square(dest_pos.x, dest_pos.y)
		
		# Get stones for this position
		var stones_for_this_square: Array = []
		for j in range(stones_for_position):
			if stones_used < stones_to_move.size():
				stones_for_this_square.append(stones_to_move[stones_used])
				stones_used += 1
		
		# Handle capstone flattening if needed
		var flattened_stone = null
		if not dest_square.is_empty() and stones_for_this_square.size() > 0:
			var dest_top = dest_square.get_top_stone()
			if dest_top.type == Stone.Type.STANDING:
				var moving_stone = stones_for_this_square[-1]  # Top stone being placed
				if moving_stone.type == Stone.Type.CAPSTONE:
					flattened_stone = dest_top
					dest_top.flatten_to_flat()
					flattening_changes.append({
						"stone": flattened_stone,
						"position": dest_pos
					})
		
		# Place stones at destination
		var placement_successful = dest_square.add_stones(stones_for_this_square)
		if not placement_successful:
			simulation_failed = true
			break
		
		# Track placement for rollback
		placement_changes.append({
			"position": dest_pos,
			"stone_count": stones_for_this_square.size()
		})
	
	var has_road = false
	if not simulation_failed:
		# Check for road
		has_road = check_for_road(player)
	
	# Rollback all changes
	# Remove placed stones in reverse order
	for i in range(placement_changes.size() - 1, -1, -1):
		var change = placement_changes[i]
		var square = board.get_square(change.position.x, change.position.y)
		square.remove_top_stones(change.stone_count)
	
	# Restore flattened stones
	for change in flattening_changes:
		change.stone.type = Stone.Type.STANDING
	
	# Restore stones to source
	source_square.add_stones(stones_to_move)
	
	return has_road and not simulation_failed

# Generates all valid movement paths from a source position
# Returns array of paths, where each path is an array of positions
func generate_movement_paths(source_pos: Vector2i, max_stones: int) -> Array:
	var paths: Array = []
	
	if max_stones <= 0:
		return paths
	
	# Test all four orthogonal directions
	var directions = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]  # N, S, W, E
	
	for direction in directions:
		# Generate paths of increasing length in this direction
		var current_path: Array = []
		var current_pos = source_pos
		
		# Extend path until we hit a limit or invalid position
		var max_path_length = min(max_stones, board.size)  # Can't move more squares than stones or board size
		
		for path_length in range(1, max_path_length + 1):
			current_pos = source_pos + (direction * path_length)
			
			# Check if this position is valid
			if not board.is_valid_position(current_pos.x, current_pos.y):
				break  # Hit board boundary, stop extending in this direction
			
			# Check if we can move to this position (basic validation)
			if not can_move_to_position_during_path(current_pos):
				break  # Hit impassable obstacle, stop extending in this direction
			
			# Add this position to the current path
			current_path.append(current_pos)
			
			# Add a copy of the current path to our results
			paths.append(current_path.duplicate())
	
	return paths

# Helper function to check if we can move to a position during path generation
# This is a lightweight check for path generation optimization
func can_move_to_position_during_path(position: Vector2i) -> bool:
	var square = board.get_square(position.x, position.y)
	
	# Empty squares are always valid
	if square.is_empty():
		return true
	
	# Squares with flat stones or capstones are valid
	var top_stone = square.get_top_stone()
	if top_stone.type == Stone.Type.FLAT or top_stone.type == Stone.Type.CAPSTONE:
		return true
	
	# Standing stones are valid only if we might have a capstone to flatten them
	# For path generation, we'll be optimistic and allow it (detailed validation happens in simulation)
	if top_stone.type == Stone.Type.STANDING:
		return true
	
	return false

# Gets current road threats for a player
func get_road_threats(player: Stone.Player) -> Array[RoadThreat]:
	if player in current_road_threats:
		return current_road_threats[player]
	return []

# Updates threat detection for both players (called after each turn)
func update_road_threats():
	current_road_threats.clear()
	
	# Detect threats for both players
	current_road_threats[Stone.Player.WHITE] = detect_road_threats(Stone.Player.WHITE)
	current_road_threats[Stone.Player.BLACK] = detect_road_threats(Stone.Player.BLACK)

# Convenience method to check if a player has any road threats
func has_road_threats(player: Stone.Player) -> bool:
	var threats = get_road_threats(player)
	return threats.size() > 0

# Gets the number of road threats for a player
func get_road_threat_count(player: Stone.Player) -> int:
	var threats = get_road_threats(player)
	return threats.size()

# ===== PTN (PORTABLE TAK NOTATION) METHODS =====
# Methods for accessing PTN recording and game analysis

# Gets the PTN game record
func get_ptn_record() -> PTNGameRecord:
	return ptn_game_record

# Gets the complete PTN file content for the current game
func export_game_ptn() -> String:
	if not ptn_game_record:
		return ""
	return ptn_game_record.generate_ptn_file_content()

# Gets the PTN move history as an array of strings
func get_ptn_move_history() -> Array[String]:
	if not ptn_game_record:
		return []
	return ptn_game_record.get_move_history()

# Saves the game to a PTN file
func save_game_to_file(file_path: String) -> bool:
	if not ptn_game_record:
		return false
	return ptn_game_record.save_to_file(file_path)

# Sets player names for PTN export
func set_player_names(white_name: String, black_name: String):
	if ptn_game_record:
		ptn_game_record.player1 = white_name
		ptn_game_record.player2 = black_name

# Gets a suggested filename for saving the game
func get_suggested_ptn_filename() -> String:
	if not ptn_game_record:
		return "tak_game.ptn"
	return ptn_game_record.get_suggested_filename()

# ===== GAME STATE HISTORY METHODS =====
# Methods for accessing game state history

# Gets the game state history manager
func get_state_history() -> GameStateHistory:
	return state_history

# Gets a snapshot of the game state at a specific turn
func get_state_at_turn(turn_number: int) -> GameStateSnapshot:
	if not state_history:
		return null
	return state_history.get_snapshot_by_turn(turn_number)

# Gets the latest state snapshot
func get_latest_state_snapshot() -> GameStateSnapshot:
	if not state_history:
		return null
	return state_history.get_latest_snapshot()

# Gets all recorded state snapshots
func get_all_state_snapshots() -> Array[GameStateSnapshot]:
	if not state_history:
		return []
	return state_history.get_all_snapshots()

# Saves the game state history to a file
func save_state_history(file_path: String) -> bool:
	if not state_history:
		return false
	return state_history.save_to_file(file_path)

# Loads game state history from a file
func load_state_history(file_path: String) -> bool:
	var loaded_history = GameStateHistory.load_from_file(file_path)
	if loaded_history:
		state_history = loaded_history
		return true
	return false

# Gets memory usage statistics for the state history
func get_history_memory_stats() -> Dictionary:
	if not state_history:
		return {}
	return state_history.get_memory_stats()

# Clears the state history (useful for memory management)
func clear_state_history():
	if state_history:
		state_history.clear()

# Gets a summary of the state history
func get_state_history_summary() -> String:
	if not state_history:
		return "No state history available"
	return state_history.get_summary()
