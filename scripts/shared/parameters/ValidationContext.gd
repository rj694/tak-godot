# Parameter object for validation context
# Consolidates validation parameters into single object
class_name ValidationContext
extends RefCounted

# Game state context
var current_player: Stone.Player
var turn_number: int
var turn_type: GameState.TurnType
var is_opening_phase: bool
var is_game_over: bool

# Board context
var board_size: int
var carry_limit: int
var edge_positions: Array[Vector2i] = []

# Inventory context
var white_flats: int
var white_capstones: int
var black_flats: int
var black_capstones: int

# Position context (for validation)
var position: Vector2i
var is_edge: bool
var is_corner: bool
var adjacent_positions: Array[Vector2i] = []

# Movement context
var source_position: Vector2i
var destination_position: Vector2i
var movement_direction: Vector2i
var stones_to_move: int
var path: Array[Vector2i] = []

# Constructor from GameState
static func from_game_state(game_state: GameState, pos: Vector2i = Vector2i(-1, -1)) -> ValidationContext:
	var context = ValidationContext.new()
	
	# Game state
	context.current_player = game_state.get_current_player()
	context.turn_number = game_state.get_turn_number()
	context.turn_type = game_state.get_turn_type()
	context.is_opening_phase = game_state.is_opening_turn()
	context.is_game_over = game_state.is_game_over()
	
	# Board
	context.board_size = game_state.board.size
	context.carry_limit = game_state.board.size
	
	# Inventory
	var white_inv = game_state.get_inventory(Stone.Player.WHITE)
	var black_inv = game_state.get_inventory(Stone.Player.BLACK)
	context.white_flats = white_inv["flats"]
	context.white_capstones = white_inv["capstones"]
	context.black_flats = black_inv["flats"]
	context.black_capstones = black_inv["capstones"]
	
	# Position context if provided
	if pos != Vector2i(-1, -1):
		context.position = pos
		context.is_edge = game_state.board.is_edge(pos.x, pos.y)
		context.is_corner = _is_corner(pos, context.board_size)
		context.adjacent_positions = _get_adjacent_positions(pos, context.board_size)
	
	return context

# Create movement validation context
static func for_movement(game_state: GameState, src: Vector2i, dest: Vector2i, count: int) -> ValidationContext:
	var context = from_game_state(game_state, src)
	context.source_position = src
	context.destination_position = dest
	context.stones_to_move = count
	
	# Calculate direction
	if dest != Vector2i(-1, -1):
		context.movement_direction = dest - src
	
	return context

# Helper to check if position is corner
static func _is_corner(pos: Vector2i, size: int) -> bool:
	return (pos.x == 0 or pos.x == size - 1) and (pos.y == 0 or pos.y == size - 1)

# Helper to get adjacent positions
static func _get_adjacent_positions(pos: Vector2i, size: int) -> Array[Vector2i]:
	var adjacent: Array[Vector2i] = []
	var directions = [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]
	
	for dir in directions:
		var new_pos = pos + dir
		if new_pos.x >= 0 and new_pos.x < size and new_pos.y >= 0 and new_pos.y < size:
			adjacent.append(new_pos)
	
	return adjacent

# Check if player has stones available
func has_stones_available(player: Stone.Player, stone_type: Stone.Type) -> bool:
	if player == Stone.Player.WHITE:
		if stone_type == Stone.Type.CAPSTONE:
			return white_capstones > 0
		else:
			return white_flats > 0
	else:
		if stone_type == Stone.Type.CAPSTONE:
			return black_capstones > 0
		else:
			return black_flats > 0

# Check if position is valid
func is_valid_position() -> bool:
	return position.x >= 0 and position.x < board_size and position.y >= 0 and position.y < board_size

# Check if movement is orthogonal
func is_orthogonal_movement() -> bool:
	if source_position == Vector2i(-1, -1) or destination_position == Vector2i(-1, -1):
		return false
	
	var diff = destination_position - source_position
	return (diff.x == 0) != (diff.y == 0)  # XOR - either x or y is 0, but not both

# Get inventory for player
func get_inventory(player: Stone.Player) -> Dictionary:
	if player == Stone.Player.WHITE:
		return {"flats": white_flats, "capstones": white_capstones}
	else:
		return {"flats": black_flats, "capstones": black_capstones}

# Convert to dictionary for debugging
func to_dict() -> Dictionary:
	return {
		"player": Stone.Player.keys()[current_player],
		"turn": turn_number,
		"opening": is_opening_phase,
		"position": position,
		"board_size": board_size,
		"inventory": {
			"white": get_inventory(Stone.Player.WHITE),
			"black": get_inventory(Stone.Player.BLACK)
		}
	}