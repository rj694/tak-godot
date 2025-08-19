# GameStateSnapshot - Captures a complete snapshot of the game state at a specific turn
# Used for game history tracking, rewind/replay functionality, and save/load features
# Designed to be memory-efficient and serializable
class_name GameStateSnapshot
extends RefCounted

# Metadata
var turn_number: int = 0
var timestamp_ms: int = 0
var snapshot_type: String = "full"  # "full" or "delta" for future optimization
var snapshot_reason: String = "turn_end"  # "initial", "turn_end", "manual", "save", etc.

# Core game state
var current_player: Stone.Player
var game_phase: GameState.GamePhase
var end_condition: GameState.EndCondition = GameState.EndCondition.NONE
var winning_player: Stone.Player = Stone.Player.WHITE  # Only valid if game ended
var dragon_clause_triggered: bool = false

# Turn state
var current_turn_type: GameState.TurnType = GameState.TurnType.NONE
var last_player: Stone.Player = Stone.Player.WHITE

# Inventories - storing as simple dictionaries for efficiency
var white_inventory: Dictionary = {}  # {"flats": n, "capstones": n}
var black_inventory: Dictionary = {}

# Reserve stack usage patterns - tracks which stacks were depleted for accurate history restoration
var white_stack_depletion_pattern: Array[int] = []  # Stones removed from each stack [stack0_used, stack1_used, ...]
var black_stack_depletion_pattern: Array[int] = []
var white_capstone_usage_pattern: Array[bool] = []  # Which capstones are used [cap0_used, cap1_used]
var black_capstone_usage_pattern: Array[bool] = []

# Board state - 2D array where each cell contains array of stone data
# Format: board_state[y][x] = [{type: Stone.Type, player: Stone.Player}, ...]
var board_state: Array = []
var board_size: int = 5

# Pure turn-based game state snapshot without move details

# Compact representations for efficiency
var tps_string: String = ""  # TPS notation of the board state
var board_hash: int = 0  # Quick comparison hash

# Road detection cache
var white_has_road: bool = false
var black_has_road: bool = false
var road_squares_white: Array[Vector2i] = []
var road_squares_black: Array[Vector2i] = []

# Constructor
func _init():
	timestamp_ms = Time.get_ticks_msec()

# Create a snapshot from the current game state
# The reason parameter indicates why this snapshot was taken (e.g., "initial", "turn_end", "manual")
static func create_from_game_state(game_state: GameState, reason: String = "turn_end") -> GameStateSnapshot:
	var snapshot = GameStateSnapshot.new()
	
	# Capture metadata
	snapshot.turn_number = game_state.turn_number
	snapshot.snapshot_reason = reason
	
	# Capture core game state
	snapshot.current_player = game_state.current_player
	snapshot.game_phase = game_state.game_phase
	snapshot.end_condition = game_state.end_condition
	if game_state.end_condition != GameState.EndCondition.NONE:
		snapshot.winning_player = game_state.winning_player
	snapshot.dragon_clause_triggered = game_state.dragon_clause_triggered
	
	# Capture turn state
	snapshot.current_turn_type = game_state.current_turn_type
	snapshot.last_player = game_state.last_player
	
	# Capture inventories (deep copy)
	snapshot.white_inventory = {
		"flats": game_state.get_flat_count(Stone.Player.WHITE),
		"capstones": game_state.get_capstone_count(Stone.Player.WHITE)
	}
	snapshot.black_inventory = {
		"flats": game_state.get_flat_count(Stone.Player.BLACK),
		"capstones": game_state.get_capstone_count(Stone.Player.BLACK)
	}
	
	# Capture stack usage patterns
	snapshot.white_stack_depletion_pattern = game_state.get_stack_depletion_pattern(Stone.Player.WHITE)
	snapshot.black_stack_depletion_pattern = game_state.get_stack_depletion_pattern(Stone.Player.BLACK)
	snapshot.white_capstone_usage_pattern = game_state.get_capstone_usage_pattern(Stone.Player.WHITE)
	snapshot.black_capstone_usage_pattern = game_state.get_capstone_usage_pattern(Stone.Player.BLACK)
	
	# Capture board state
	snapshot.board_size = game_state.board.size
	snapshot._capture_board_state(game_state.board)
	
	# Move information removed - focusing on pure turn-based snapshots
	
	# Capture compact representations
	snapshot.tps_string = game_state.get_current_tps()
	snapshot.board_hash = snapshot._calculate_board_hash()
	
	# Capture road detection results
	snapshot.white_has_road = game_state.check_for_road(Stone.Player.WHITE)
	snapshot.black_has_road = game_state.check_for_road(Stone.Player.BLACK)
	if snapshot.white_has_road:
		snapshot.road_squares_white = game_state.get_road_squares(Stone.Player.WHITE)
	if snapshot.black_has_road:
		snapshot.road_squares_black = game_state.get_road_squares(Stone.Player.BLACK)
	
	return snapshot

# Capture the board state as a 2D array of stone data
func _capture_board_state(board: Board):
	board_state.clear()
	
	for y in range(board.size):
		var row = []
		for x in range(board.size):
			var square = board.get_square(x, y)
			var square_data = []
			
			# Capture all stones in the stack (bottom to top)
			for stone in square.stack:
				square_data.append({
					"type": stone.type,
					"player": stone.player
				})
			
			row.append(square_data)
		board_state.append(row)

# Calculate a hash of the board state for quick comparison
func _calculate_board_hash() -> int:
	var hash_value = 0
	var multiplier = 1
	
	for y in range(board_state.size()):
		for x in range(board_state[y].size()):
			var square_data = board_state[y][x]
			for stone_data in square_data:
				# Simple hash combining stone type and player
				var stone_hash = (stone_data.type + 1) * 10 + (stone_data.player + 1)
				hash_value += stone_hash * multiplier
				multiplier = (multiplier * 31) % 2147483647  # Keep within int bounds
	
	return hash_value

# Compare this snapshot with another for equality
func equals(other: GameStateSnapshot) -> bool:
	# Quick hash comparison first
	if board_hash != other.board_hash:
		return false
	
	# Then detailed comparison
	return turn_number == other.turn_number and \
		   current_player == other.current_player and \
		   game_phase == other.game_phase and \
		   tps_string == other.tps_string

# Get the size of this snapshot in memory (approximate bytes)
func get_memory_size() -> int:
	var size = 0
	
	# Base object overhead
	size += 64
	
	# Metadata and state variables
	size += 4 * 10  # ints and enums
	size += 8 * 2   # bools
	
	# Inventories
	size += 32  # Two dictionaries with 2 ints each
	
	# Board state (biggest component)
	for row in board_state:
		for square_data in row:
			size += 16 * square_data.size()  # Each stone data entry
	
	# Strings
	size += tps_string.length() * 2  # UTF-16 chars
	
	# Arrays
	size += 16 * (road_squares_white.size() + road_squares_black.size())
	
	return size

# Convert to a dictionary for serialization
func to_dict() -> Dictionary:
	return {
		# Metadata
		"turn_number": turn_number,
		"timestamp_ms": timestamp_ms,
		"snapshot_type": snapshot_type,
		"snapshot_reason": snapshot_reason,
		
		# Core state
		"current_player": current_player,
		"game_phase": game_phase,
		"end_condition": end_condition,
		"winning_player": winning_player,
		"dragon_clause_triggered": dragon_clause_triggered,
		
		# Turn state
		"current_turn_type": current_turn_type,
		"last_player": last_player,
		
		# Inventories
		"white_inventory": white_inventory,
		"black_inventory": black_inventory,
		
		# Stack usage patterns
		"white_stack_depletion_pattern": white_stack_depletion_pattern,
		"black_stack_depletion_pattern": black_stack_depletion_pattern,
		"white_capstone_usage_pattern": white_capstone_usage_pattern,
		"black_capstone_usage_pattern": black_capstone_usage_pattern,
		
		# Board
		"board_state": board_state,
		"board_size": board_size,
		
		# Move info removed - pure turn-based snapshots
		
		# Compact representations
		"tps_string": tps_string,
		"board_hash": board_hash,
		
		# Roads
		"white_has_road": white_has_road,
		"black_has_road": black_has_road,
		"road_squares_white": _vector2i_array_to_array(road_squares_white),
		"road_squares_black": _vector2i_array_to_array(road_squares_black)
	}

# Create from a dictionary (deserialization)
static func from_dict(data: Dictionary) -> GameStateSnapshot:
	var snapshot = GameStateSnapshot.new()
	
	# Metadata
	snapshot.turn_number = data.get("turn_number", 0)
	snapshot.timestamp_ms = data.get("timestamp_ms", 0)
	snapshot.snapshot_type = data.get("snapshot_type", "full")
	snapshot.snapshot_reason = data.get("snapshot_reason", "turn_end")
	
	# Core state
	snapshot.current_player = data.get("current_player", Stone.Player.WHITE)
	snapshot.game_phase = data.get("game_phase", GameState.GamePhase.OPENING)
	snapshot.end_condition = data.get("end_condition", GameState.EndCondition.NONE)
	snapshot.winning_player = data.get("winning_player", Stone.Player.WHITE)
	snapshot.dragon_clause_triggered = data.get("dragon_clause_triggered", false)
	
	# Turn state
	snapshot.current_turn_type = data.get("current_turn_type", GameState.TurnType.NONE)
	snapshot.last_player = data.get("last_player", Stone.Player.WHITE)
	
	# Inventories
	snapshot.white_inventory = data.get("white_inventory", {})
	snapshot.black_inventory = data.get("black_inventory", {})
	
	# Stack usage patterns (with empty defaults for backward compatibility)
	snapshot.white_stack_depletion_pattern = data.get("white_stack_depletion_pattern", [])
	snapshot.black_stack_depletion_pattern = data.get("black_stack_depletion_pattern", [])
	snapshot.white_capstone_usage_pattern = data.get("white_capstone_usage_pattern", [])
	snapshot.black_capstone_usage_pattern = data.get("black_capstone_usage_pattern", [])
	
	# Board
	snapshot.board_state = data.get("board_state", [])
	snapshot.board_size = data.get("board_size", 5)
	
	# Move info removed - pure turn-based snapshots
	
	# Compact representations
	snapshot.tps_string = data.get("tps_string", "")
	snapshot.board_hash = data.get("board_hash", 0)
	
	# Roads
	snapshot.white_has_road = data.get("white_has_road", false)
	snapshot.black_has_road = data.get("black_has_road", false)
	snapshot.road_squares_white = _array_to_vector2i_array(data.get("road_squares_white", []))
	snapshot.road_squares_black = _array_to_vector2i_array(data.get("road_squares_black", []))
	
	return snapshot

# Utility function to convert Vector2i array to regular array for serialization
func _vector2i_array_to_array(vec_array: Array[Vector2i]) -> Array:
	var result = []
	for vec in vec_array:
		result.append([vec.x, vec.y])
	return result

# Utility function to convert regular array to Vector2i array
static func _array_to_vector2i_array(array: Array) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for item in array:
		if item is Array and item.size() == 2:
			result.append(Vector2i(item[0], item[1]))
	return result

# Get a display string for debugging
func get_display_string() -> String:
	var result = "=== Game State Snapshot ===\n"
	result += "Turn: %d\n" % turn_number
	result += "Player: %s, Phase: %s\n" % [Stone.Player.keys()[current_player], GameState.GamePhase.keys()[game_phase]]
	result += "White: %d flats, %d caps\n" % [white_inventory.flats, white_inventory.capstones]
	result += "Black: %d flats, %d caps\n" % [black_inventory.flats, black_inventory.capstones]
	result += "TPS: %s\n" % tps_string
	result += "Memory size: ~%d bytes\n" % get_memory_size()
	return result
