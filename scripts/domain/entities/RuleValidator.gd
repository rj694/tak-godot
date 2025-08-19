# Rule Validator - Move and game state validation logic
# Focused single responsibility: validate all game moves and state changes
# Handles placement rules, movement rules, opening phase, and Tak constraints
class_name RuleValidator
extends RefCounted

# Components needed for validation
var core_game_state: CoreGameState
var game_inventory: GameInventory
var board: Board

# Constructor
func _init(p_core_state: CoreGameState, p_inventory: GameInventory, p_board: Board):
	core_game_state = p_core_state
	game_inventory = p_inventory
	board = p_board

# Stone placement validation
func get_placement_error(position: Vector2i, stone_type: Stone.Type) -> String:
	# Check if game is over
	if core_game_state.is_game_over():
		return "Game is over"
	
	# Check if turn already has an action
	if core_game_state.has_turn_action():
		return "Already performed action this turn"
	
	# Check position validity
	var pos_error = validate_board_position(position)
	if pos_error != "":
		return pos_error
	
	# Check opening phase restrictions
	if core_game_state.is_opening_turn():
		if stone_type != Stone.Type.FLAT:
			return "Only flat stones allowed in opening phase"
	
	# Check inventory availability
	var inventory_error = validate_stone_inventory(stone_type)
	if inventory_error != "":
		return inventory_error
	
	# Check board position availability
	var board_square = board.get_square(position.x, position.y)
	if not board_square:
		return "Invalid board position"
	
	# For placement from reserves, square must be empty or suitable for stacking
	if not board_square.is_empty():
		return "Cannot place from reserves on occupied square"
	
	return ""  # Valid placement

# Source selection validation for movement
func get_source_selection_error(position: Vector2i) -> String:
	# Check if game is over
	if core_game_state.is_game_over():
		return "Game is over"
	
	# Check if turn already has an action
	if core_game_state.has_turn_action():
		return "Already performed action this turn"
	
	# Check position validity
	var pos_error = validate_board_position(position)
	if pos_error != "":
		return pos_error
	
	# Check opening phase restrictions
	if core_game_state.is_opening_turn():
		return "Cannot move stacks in opening phase"
	
	# Check if square has stones
	var board_square = board.get_square(position.x, position.y)
	if not board_square or board_square.is_empty():
		return "No stones to move"
	
	# Check if current player controls the stack
	var top_stone = board_square.get_top_stone()
	if top_stone.player != core_game_state.get_current_player():
		return "Cannot move opponent's stack"
	
	return ""  # Valid source

# Get maximum moveable stones from position
func get_max_moveable_stones(position: Vector2i) -> int:
	var board_square = board.get_square(position.x, position.y)
	if not board_square or board_square.is_empty():
		return 0
	
	var stack_height = board_square.get_stack_height()
	var carry_limit = core_game_state.get_carry_limit()
	
	return min(stack_height, carry_limit)

# Validate stone-by-stone movement placement
func can_place_stone_stone_by_stone(destination: Vector2i, current_pos: Vector2i, stone: Stone) -> bool:
	# Check destination validity
	var pos_error = validate_board_position(destination)
	if pos_error != "":
		return false
	
	var dest_square = board.get_square(destination.x, destination.y)
	if not dest_square:
		return false
	
	# Check if destination can accept the stone
	if dest_square.is_empty():
		return true  # Can always place on empty square
	
	var dest_top = dest_square.get_top_stone()
	
	# Cannot place on capstone
	if dest_top.type == Stone.Type.CAPSTONE:
		return false
	
	# Can place on flat stones
	if dest_top.type == Stone.Type.FLAT:
		return true
	
	# Can only place capstone on standing stone (wall)
	if dest_top.type == Stone.Type.STANDING:
		return stone.type == Stone.Type.CAPSTONE
	
	return false

# Adjacency validation
func is_adjacent_orthogonal(pos1: Vector2i, pos2: Vector2i) -> bool:
	var diff = pos1 - pos2
	var manhattan_distance = abs(diff.x) + abs(diff.y)
	
	# Adjacent means exactly 1 step orthogonally
	return manhattan_distance == 1

# Movement direction validation
func validate_movement_direction(from: Vector2i, to: Vector2i, locked_direction: Vector2i) -> String:
	if not is_adjacent_orthogonal(from, to):
		return "Can only move to adjacent squares"
	
	# Check direction locking
	if locked_direction != Vector2i.ZERO:
		var current_direction = to - from
		if current_direction != locked_direction:
			return "Must continue in same direction"
	
	return ""

# Private helper methods

func validate_board_position(position: Vector2i) -> String:
	if position.x < 0 or position.x >= board.size:
		return "Invalid x coordinate"
	if position.y < 0 or position.y >= board.size:
		return "Invalid y coordinate"
	return ""

func validate_stone_inventory(stone_type: Stone.Type) -> String:
	var current_player = core_game_state.get_current_player()
	
	match stone_type:
		Stone.Type.FLAT, Stone.Type.STANDING:
			if not game_inventory.has_flat_stones(current_player):
				return "No flat stones remaining"
		Stone.Type.CAPSTONE:
			if not game_inventory.has_capstones(current_player):
				return "No capstones remaining"
	
	return ""

# Complex validation helpers

# Validate entire movement path
func validate_movement_path(source: Vector2i, path: Array[Vector2i]) -> String:
	if path.is_empty():
		return "No movement path provided"
	
	var current_pos = source
	var direction = Vector2i.ZERO
	
	for step_pos in path:
		# Check adjacency
		if not is_adjacent_orthogonal(current_pos, step_pos):
			return "Movement path contains non-adjacent positions"
		
		# Check direction consistency  
		var step_direction = step_pos - current_pos
		if direction == Vector2i.ZERO:
			direction = step_direction
		elif step_direction != direction:
			return "Movement path changes direction"
		
		current_pos = step_pos
	
	return ""

# Check if movement would violate stone placement rules
func validate_stone_placement_on_path(path: Array[Vector2i], stones: Array[Stone]) -> String:
	if path.size() != stones.size():
		return "Path and stone count mismatch"
	
	for i in range(path.size()):
		var position = path[i]
		var stone = stones[i]
		
		# Validate each placement
		var dest_square = board.get_square(position.x, position.y)
		if not dest_square:
			return "Invalid position in path"
		
		if not dest_square.is_empty():
			var dest_top = dest_square.get_top_stone()
			
			# Cannot place on capstone
			if dest_top.type == Stone.Type.CAPSTONE:
				return "Cannot place stone on capstone"
			
			# Only capstone can crush standing stone
			if dest_top.type == Stone.Type.STANDING and stone.type != Stone.Type.CAPSTONE:
				return "Only capstone can crush standing stone"
	
	return ""

# Get validation info for debugging
func get_validation_info() -> Dictionary:
	var current_player = core_game_state.get_current_player()
	
	return {
		"game_phase": core_game_state.get_game_phase(),
		"turn_number": core_game_state.get_turn_number(),
		"current_player": current_player,
		"has_turn_action": core_game_state.has_turn_action(),
		"player_flats": game_inventory.get_flat_count(current_player),
		"player_capstones": game_inventory.get_capstone_count(current_player),
		"is_game_over": core_game_state.is_game_over(),
		"board_size": board.size,
		"carry_limit": core_game_state.get_carry_limit()
	}