# Movement Manager - Handles all stone movement logic and state
# Extracted from GameController to follow Single Responsibility Principle
# Manages stone-by-stone movement, validation, and execution
class_name MovementManager
extends RefCounted

# Movement states
enum MovementState {
	NONE,                    # No movement in progress
	STONE_BY_STONE_MOVEMENT  # Placing stones one by one
}

# Signals for movement events
signal movement_started(source_position: Vector2i)
signal stone_placed(stone: Stone, position: Vector2i)
signal movement_completed(move_executed: bool)
signal movement_cancelled()
signal movement_state_changed(new_state: MovementState)
signal visual_feedback_requested(position: Vector2i, feedback_type: String)

# Core references
var game_state: GameState
var board_visual: BoardVisual
var logger = TakLogger.get_global()

# Movement state management
var movement_state: MovementState = MovementState.NONE
var selected_source_position: Vector2i = Vector2i(-1, -1)
var stones_in_stack: Array[Stone] = []           # All stones in the selected stack (bottom to top)
var current_stone_index: int = 0                 # Index of stone being placed (0 = bottom stone)
var movement_direction: Vector2i = Vector2i.ZERO # Locked direction after first move (0,0 = not set)
var current_position: Vector2i = Vector2i(-1, -1) # Current position for stone placement
var stones_moved_count: int = 0                   # Number of stones that actually moved positions
var stone_placements: Array[Dictionary] = []      # Track where each stone gets placed

# Visual tracking
var visual_placed_stones: Dictionary = {}         # Track stones placed visually during movement

# Initialise the movement manager
func initialise(p_game_state: GameState, p_board_visual: BoardVisual):
	game_state = p_game_state
	board_visual = p_board_visual

# Check if currently in movement mode
func is_in_movement_mode() -> bool:
	return movement_state == MovementState.STONE_BY_STONE_MOVEMENT

# Reset all movement state
func reset_movement_state():
	movement_state = MovementState.NONE
	selected_source_position = Vector2i(-1, -1)
	stones_in_stack.clear()
	current_stone_index = 0
	movement_direction = Vector2i.ZERO
	current_position = Vector2i(-1, -1)
	stones_moved_count = 0
	stone_placements.clear()
	visual_placed_stones.clear()
	movement_state_changed.emit(MovementState.NONE)

# Begin movement from a source position
func begin_movement(position: Vector2i) -> bool:
	if not game_state or not board_visual:
		logger.error("Cannot begin movement: missing game_state or board_visual"", "MOVEMENT", "MovementManager")
		return false
	
	# Check if we can select this source
	var error = game_state.get_source_selection_error(position)
	if error != "":
		logger.warning("Cannot select source at %s: %s" % [position, error]", "MOVEMENT", "MovementManager")
		visual_feedback_requested.emit(position, "invalid_source")
		return false
	
	# Get the stack at this position
	var square = game_state.board.get_square(position.x, position.y)
	if not square or square.is_empty():
		logger.warning( "No stones at position %s" % position)
		return false
	
	# Store the entire stack
	stones_in_stack = square.get_all_stones()
	if stones_in_stack.is_empty():
		logger.warning( "Empty stack at position %s" % position)
		return false
	
	# Initialise movement state
	selected_source_position = position
	current_position = position
	current_stone_index = 0
	stones_moved_count = 0
	movement_direction = Vector2i.ZERO
	stone_placements.clear()
	visual_placed_stones.clear()
	movement_state = MovementState.STONE_BY_STONE_MOVEMENT
	
	movement_state_changed.emit(MovementState.STONE_BY_STONE_MOVEMENT)
	movement_started.emit(position)
	visual_feedback_requested.emit(position, "source_selected")
	
	logger.info("Beginning movement from %s with %d stones" % [position, stones_in_stack.size()], "MOVEMENT", "MovementManager")
	return true

# Place the current stone at a position
func place_stone_at_position(position: Vector2i) -> bool:
	if movement_state != MovementState.STONE_BY_STONE_MOVEMENT:
		logger.warning( "Cannot place stone: not in movement mode")
		return false
	
	if current_stone_index >= stones_in_stack.size():
		logger.warning( "Cannot place stone: all stones already placed")
		return false
	
	# Determine movement direction if not set
	if movement_direction == Vector2i.ZERO:
		var delta = position - selected_source_position
		if delta.x != 0 and delta.y != 0:
			logger.warning( "Invalid diagonal movement")
			visual_feedback_requested.emit(position, "invalid_diagonal")
			return false
		if delta == Vector2i.ZERO:
			logger.warning( "Cannot place on source position for first move")
			visual_feedback_requested.emit(position, "invalid_same_position")
			return false
		movement_direction = delta.sign()
		logger.info( "Movement direction set to %s" % movement_direction)
	
	# Validate the placement position
	var expected_position = current_position + movement_direction
	if position != expected_position and position != current_position:
		logger.warning( "Invalid position %s, expected %s or %s" % [position, expected_position, current_position])
		visual_feedback_requested.emit(position, "invalid_position")
		return false
	
	# Check if we're actually moving
	var is_moving_forward = (position != current_position)
	
	# Get the current stone
	var stone = stones_in_stack[current_stone_index]
	
	# Check game rules for this placement
	if is_moving_forward:
		var target_square = game_state.board.get_square(position.x, position.y)
		if not target_square:
			logger.warning( "Invalid target position %s" % position)
			return false
		
		# Check if we can place here
		if target_square.has_standing_stone() and stone.type != Stone.Type.CAPSTONE:
			logger.warning( "Cannot place on standing stone at %s" % position)
			visual_feedback_requested.emit(position, "blocked_by_wall")
			return false
		
		# Check carry limit
		var remaining_stones = stones_in_stack.size() - current_stone_index
		var distance_from_source = abs((position - selected_source_position).x + (position - selected_source_position).y)
		var carry_limit = game_state.board.size
		
		if remaining_stones > carry_limit:
			logger.warning( "Exceeds carry limit: %d stones, limit %d" % [remaining_stones, carry_limit])
			visual_feedback_requested.emit(position, "exceeds_carry_limit")
			return false
	
	# Record the placement
	stone_placements.append({
		"stone": stone,
		"position": position,
		"stone_index": current_stone_index
	})
	
	# Track if we actually moved
	if is_moving_forward:
		stones_moved_count += 1
		current_position = position
	
	# Place stone visually
	stone_placed.emit(stone, position)
	
	# Store visual placement for cleanup
	if not visual_placed_stones.has(position):
		visual_placed_stones[position] = []
	visual_placed_stones[position].append(stone)
	
	# Move to next stone
	current_stone_index += 1
	
	logger.info( "Placed stone %d/%d at %s" % [current_stone_index, stones_in_stack.size(), position])
	
	# Check if movement is complete
	if current_stone_index >= stones_in_stack.size():
		complete_movement()
	
	return true

# Complete the current movement
func complete_movement():
	if movement_state != MovementState.STONE_BY_STONE_MOVEMENT:
		logger.warning( "Cannot complete: not in movement mode")
		return
	
	logger.info( "Completing movement with %d stones moved" % stones_moved_count)
	
	# Validate the complete movement
	if not validate_movement():
		cancel_movement()
		return
	
	# Execute the movement
	var success = execute_movement()
	
	if success:
		movement_completed.emit(true)
		logger.info( "Movement completed successfully")
	else:
		logger.error( "Movement execution failed")
		movement_completed.emit(false)
	
	# Clean up state
	reset_movement_state()

# Validate the complete movement
func validate_movement() -> bool:
	if stones_moved_count == 0:
		logger.warning( "No stones were moved")
		return false
	
	if stone_placements.size() != stones_in_stack.size():
		logger.warning( "Not all stones were placed")
		return false
	
	# Additional validation can be added here
	return true

# Execute the validated movement
func execute_movement() -> bool:
	var moves = []
	var previous_position = selected_source_position
	
	# Build movement commands for each unique position
	var positions_visited = {}
	for placement in stone_placements:
		var pos = placement["position"]
		if not positions_visited.has(pos):
			positions_visited[pos] = 0
		positions_visited[pos] += 1
	
	# Create stack movement command
	var drops = []
	for pos in positions_visited:
		if pos != selected_source_position:
			drops.append(positions_visited[pos])
	
	# If no actual movement occurred, return false
	if drops.is_empty():
		return false
	
	# Create and execute the move
	var stack_movement = StackMovement.new(
		game_state.get_current_player(),
		selected_source_position,
		movement_direction,
		drops,
		[]  # No lifting for now
	)
	
	# Execute through game state
	var result = game_state.execute_move(stack_movement)
	
	if result == Move.MoveResult.SUCCESS:
		# Update visual state
		if board_visual:
			board_visual.update_all_squares()
		return true
	else:
		logger.error( "Failed to execute stack movement: %s" % result)
		return false

# Cancel the current movement
func cancel_movement():
	if movement_state == MovementState.NONE:
		return
	
	logger.info( "Cancelling movement")
	
	# Clean up visual state
	for position in visual_placed_stones:
		visual_feedback_requested.emit(position, "cleanup_visual")
	
	movement_cancelled.emit()
	reset_movement_state()

# Check if a position is a valid hover target during movement
func is_valid_hover_target(position: Vector2i) -> bool:
	if movement_state != MovementState.STONE_BY_STONE_MOVEMENT:
		return false
	
	if current_stone_index >= stones_in_stack.size():
		return false
	
	# Can always stay at current position
	if position == current_position:
		return true
	
	# If direction not set, check if it's orthogonal to source
	if movement_direction == Vector2i.ZERO:
		var delta = position - selected_source_position
		return (delta.x == 0) != (delta.y == 0) and abs(delta.x + delta.y) == 1
	
	# Otherwise, must be in the movement direction
	return position == current_position + movement_direction

# Get current movement information for debugging
func get_movement_info() -> Dictionary:
	return {
		"state": movement_state,
		"source": selected_source_position,
		"current_position": current_position,
		"direction": movement_direction,
		"stones_in_stack": stones_in_stack.size(),
		"current_stone_index": current_stone_index,
		"stones_moved": stones_moved_count
	}