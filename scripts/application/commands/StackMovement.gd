# Concrete implementation of Move for stack movement
# Handles complex stack movement with stone distribution and path validation
# Decoupled from visual system for pure game logic
class_name StackMovement
extends Move

# Movement-specific properties
var source_position: Vector2i
var target_position: Vector2i  # Final destination
var stone_count: int
var movement_path: Array[Vector2i] = []  # Complete path from source to target
var stone_distribution: Array[int] = []  # Stones to drop at each path position

# Constructor for simple single-square movement
func _init(p_source: Vector2i, p_target: Vector2i, p_stone_count: int, p_player: Stone.Player):
	super(MoveType.MOVEMENT, p_player)
	source_position = p_source
	target_position = p_target
	stone_count = p_stone_count
	
	# Create simple path for single-square movement
	movement_path = [target_position]
	stone_distribution = [stone_count]

# Alternative constructor for complex multi-square movement with explicit path
func init_with_path(p_source: Vector2i, p_path: Array[Vector2i], p_distribution: Array[int], p_player: Stone.Player):
	source_position = p_source
	movement_path = p_path.duplicate()
	stone_distribution = p_distribution.duplicate()
	
	# Calculate total stone count and target position
	stone_count = 0
	for count in stone_distribution:
		stone_count += count
	
	target_position = movement_path[-1] if not movement_path.is_empty() else Vector2i(-1, -1)

# Validates movement according to Tak rules
func validate(game_state: GameState) -> String:
	# Check basic preconditions
	var basic_error = validate_basic_preconditions(game_state)
	if basic_error != "":
		return basic_error
	
	# Check turn type restriction (cannot move if already placed)
	var turn_type_error = validate_turn_type_restriction(game_state, GameState.TurnType.MOVE)
	if turn_type_error != "":
		return turn_type_error
	
	# Validate source selection
	var source_error = game_state.get_source_selection_error(source_position)
	if source_error != "":
		return source_error
	
	# Validate stone count
	if stone_count <= 0:
		return "Must move at least one stone"
	
	var max_stones = game_state.get_max_moveable_stones(source_position)
	if stone_count > max_stones:
		return "Cannot move %d stones (max: %d)" % [stone_count, max_stones]
	
	# Validate path and distribution
	var path_error = validate_path_and_distribution(game_state)
	if path_error != "":
		return path_error
	
	# Validate each step in the movement
	return validate_movement_execution(game_state)

# Validates the movement path and stone distribution
func validate_path_and_distribution(game_state: GameState) -> String:
	if movement_path.is_empty():
		return "No movement path specified"
	
	if stone_distribution.is_empty():
		return "No stone distribution specified"
	
	if movement_path.size() != stone_distribution.size():
		return "Path and distribution size mismatch"
	
	# Check that distribution adds up to stone count
	var total_distributed = 0
	for count in stone_distribution:
		if count <= 0:
			return "Each position must receive at least one stone"
		total_distributed += count
	
	if total_distributed != stone_count:
		return "Stone distribution doesn't match stone count"
	
	# Validate path continuity and direction
	var current_pos = source_position
	var locked_direction = Vector2i.ZERO
	
	for i in range(movement_path.size()):
		var dest_pos = movement_path[i]
		
		# Check adjacency
		if not game_state.is_adjacent_orthogonal(current_pos, dest_pos):
			return "Path position [%d,%d] not adjacent to previous position" % [dest_pos.x, dest_pos.y]
		
		# Check direction locking (Tak rule: must move in straight line)
		var direction = dest_pos - current_pos
		if locked_direction == Vector2i.ZERO:
			locked_direction = direction
		elif direction != locked_direction:
			return "Movement must be in a straight line"
		
		current_pos = dest_pos
	
	return ""

# Validates the actual execution of the movement
func validate_movement_execution(game_state: GameState) -> String:
	# Get stones that would be moved
	var stones_to_move = game_state.get_stones_to_move(source_position, stone_count)
	if stones_to_move.is_empty():
		return "No stones available to move"
	
	# Validate each placement along the path
	var stones_used = 0
	for i in range(movement_path.size()):
		var dest_pos = movement_path[i]
		var stones_for_position = stone_distribution[i]
		
		# Check each stone being placed at this position
		for j in range(stones_for_position):
			if stones_used + j >= stones_to_move.size():
				return "Not enough stones for distribution"
			
			var stone = stones_to_move[stones_used + j]
			if not game_state.can_place_stone_during_movement(dest_pos, stone):
				return "Cannot place stone at [%d,%d]" % [dest_pos.x, dest_pos.y]
		
		stones_used += stones_for_position
	
	return ""

# Executes the movement
func execute(game_state: GameState) -> MoveResult:
	if executed:
		return MoveResult.EXECUTION_FAILED
	
	# Validate first
	var validation_error = validate(game_state)
	if validation_error != "":
		return MoveResult.VALIDATION_FAILED
	
	# Store undo data
	store_movement_undo_data(game_state)
	
	# Execute using existing GameState logic with path
	var success = game_state.execute_movement(source_position, movement_path, stone_count)
	
	if success:
		# Set turn type to indicate movement occurred
		game_state.set_turn_type(GameState.TurnType.MOVE)
		mark_executed()
		return MoveResult.SUCCESS
	else:
		return MoveResult.EXECUTION_FAILED

# Stores comprehensive undo data for movement
func store_movement_undo_data(game_state: GameState):
	# Store basic move info
	store_undo_data("source_position", source_position)
	store_undo_data("movement_path", movement_path.duplicate())
	store_undo_data("stone_distribution", stone_distribution.duplicate())
	store_undo_data("stone_count", stone_count)
	store_undo_data("previous_turn_type", game_state.get_turn_type())
	
	# Store source square state
	var source_square = game_state.board.get_square(source_position.x, source_position.y)
	if source_square:
		store_undo_data("source_original_stack", source_square.stack.duplicate())
	
	# Store destination squares' original states
	var dest_states = {}
	for dest_pos in movement_path:
		var dest_square = game_state.board.get_square(dest_pos.x, dest_pos.y)
		if dest_square:
			dest_states["%d,%d" % [dest_pos.x, dest_pos.y]] = {
				"original_stack": dest_square.stack.duplicate(),
				"position": dest_pos
			}
	store_undo_data("destination_states", dest_states)

# Undoes the movement (complex operation)
func undo(game_state: GameState) -> MoveResult:
	if not executed:
		return MoveResult.UNDO_FAILED
	
	# Get undo data
	var undo_source = get_undo_data("source_position")
	var undo_path = get_undo_data("movement_path", [])
	var undo_stone_count = get_undo_data("stone_count", 0)
	var source_original_stack = get_undo_data("source_original_stack", [])
	var destination_states = get_undo_data("destination_states", {})
	var previous_turn_type = get_undo_data("previous_turn_type")
	
	if not undo_source or undo_path.is_empty():
		return MoveResult.UNDO_FAILED
	
	# Restore all affected squares to their original states
	var board = game_state.board
	
	# Restore source square
	var source_square = board.get_square(undo_source.x, undo_source.y)
	if source_square:
		source_square.stack = source_original_stack.duplicate()
	
	# Restore destination squares
	for dest_key in destination_states.keys():
		var dest_state = destination_states[dest_key]
		var dest_pos = dest_state.position
		var dest_square = board.get_square(dest_pos.x, dest_pos.y)
		if dest_square:
			dest_square.stack = dest_state.original_stack.duplicate()
	
	# Restore turn type
	game_state.set_turn_type(previous_turn_type)
	
	# Mark as not executed
	executed = false
	
	return MoveResult.SUCCESS

# Gets human-readable description
func get_description() -> String:
	var player_name = Stone.Player.keys()[player]
	var source_coord = Board.coordinate_to_alphanumeric(source_position.x, source_position.y)
	var target_coord = Board.coordinate_to_alphanumeric(target_position.x, target_position.y)
	
	if movement_path.size() == 1:
		return "%s moves %d stone(s) from %s to %s" % [player_name, stone_count, source_coord, target_coord]
	else:
		return "%s moves %d stone(s) from %s through %d squares to %s" % [
			player_name, stone_count, source_coord, movement_path.size(), target_coord
		]

# Converts this stack movement to PTN notation
func to_ptn() -> String:
	return PTNNotation.movement_to_ptn(source_position, movement_path, stone_distribution)

# Gets target position for UI highlighting
func get_target_position() -> Vector2i:
	return target_position

# Gets all affected positions for visual updates
func get_affected_positions() -> Array[Vector2i]:
	var affected: Array[Vector2i] = [source_position]
	affected.append_array(movement_path)
	return affected

# Move-specific equality comparison
func equals_specific(other_move: Move) -> bool:
	if not other_move is StackMovement:
		return false
	
	var other_movement = other_move as StackMovement
	return (source_position == other_movement.source_position and
			target_position == other_movement.target_position and
			stone_count == other_movement.stone_count and
			movement_path == other_movement.movement_path and
			stone_distribution == other_movement.stone_distribution)

# Creates a deep copy
func duplicate_move() -> Move:
	var duplicate = StackMovement.new(source_position, target_position, stone_count, player)
	duplicate.movement_path = movement_path.duplicate()
	duplicate.stone_distribution = stone_distribution.duplicate()
	return duplicate

# Move-specific serialization
func serialize_specific(data: Dictionary):
	data["source_position"] = source_position
	data["target_position"] = target_position
	data["stone_count"] = stone_count
	data["movement_path"] = movement_path
	data["stone_distribution"] = stone_distribution

# Static factory methods for creating different types of movements

# Simple single-square movement
static func create_simple_movement(source: Vector2i, target: Vector2i, stone_count: int, player: Stone.Player) -> StackMovement:
	return StackMovement.new(source, target, stone_count, player)

# Complex multi-square movement with explicit path and distribution
static func create_path_movement(source: Vector2i, path: Array[Vector2i], distribution: Array[int], player: Stone.Player) -> StackMovement:
	var movement = StackMovement.new(Vector2i(), Vector2i(), 0, player)
	movement.init_with_path(source, path, distribution, player)
	return movement

# Generate default stone distribution for a path (all stones at end)
static func create_movement_with_default_distribution(source: Vector2i, path: Array[Vector2i], stone_count: int, player: Stone.Player) -> StackMovement:
	if path.is_empty():
		return null
	
	# Default distribution: 1 stone per square except last gets remainder
	var distribution: Array[int] = []
	for i in range(path.size() - 1):
		distribution.append(1)
	
	# Last square gets remaining stones
	var remaining = stone_count - (path.size() - 1)
	if remaining <= 0:
		return null  # Not enough stones for path
	
	distribution.append(remaining)
	
	return create_path_movement(source, path, distribution, player)

# Validates movement without creating move object (utility method)
static func validate_movement_at(game_state: GameState, source: Vector2i, target: Vector2i, stone_count: int) -> String:
	var temp_move = StackMovement.new(source, target, stone_count, game_state.get_current_player())
	return temp_move.validate(game_state)

# Gets all valid movement destinations from a source position
static func get_valid_movements(game_state: GameState, source: Vector2i, player: Stone.Player) -> Array[StackMovement]:
	var valid_movements: Array[StackMovement] = []
	
	# Check source selection first
	if game_state.get_source_selection_error(source) != "":
		return valid_movements
	
	var max_stones = game_state.get_max_moveable_stones(source)
	var board = game_state.board
	
	# Test all four orthogonal directions
	var directions = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	
	for direction in directions:
		# Test different stone counts
		for stones in range(1, max_stones + 1):
			# Test different path lengths in this direction
			for distance in range(1, min(stones + 1, board.size)):
				var target = source + (direction * distance)
				
				if not board.is_valid_position(target.x, target.y):
					break
				
				var temp_move = StackMovement.new(source, target, stones, player)
				if temp_move.validate(game_state) == "":
					valid_movements.append(temp_move)
	
	return valid_movements