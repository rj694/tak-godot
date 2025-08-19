# Movement Controller - Handles stone-by-stone movement logic
# Focused single responsibility: manage complex stack movement workflows
# Coordinates with GameState for validation and BoardVisual for feedback
class_name MovementController
extends RefCounted

# Movement state tracking
enum MovementState {
	NONE,
	STONE_BY_STONE_MOVEMENT
}

var movement_state: MovementState = MovementState.NONE
var selected_source_position: Vector2i = Vector2i(-1, -1)
var stones_in_stack: Array[Stone] = []
var current_stone_index: int = 0
var movement_direction: Vector2i = Vector2i.ZERO
var current_position: Vector2i = Vector2i(-1, -1)
var stones_moved_count: int = 0
var stone_placements: Array[Dictionary] = []

# Components
var game_state: GameState
var board_visual: BoardVisual

# Movement signals
signal movement_started(source_position: Vector2i, stone_count: int)
signal stone_placed(stone: Stone, position: Vector2i, stone_index: int, total_stones: int)
signal movement_completed(movement_data: Dictionary)
signal movement_cancelled()
signal movement_feedback(message: String)

# Constructor
func _init(p_game_state: GameState, p_board_visual: BoardVisual):
	game_state = p_game_state
	board_visual = p_board_visual

# Start stone-by-stone movement from source position
func begin_movement(source_position: Vector2i) -> bool:
	# Validate source selection
	var error = game_state.get_source_selection_error(source_position)
	if error != "":
		movement_feedback.emit("Cannot select source: " + error)
		return false
	
	# Get stones that can be moved
	var max_stones = game_state.get_max_moveable_stones(source_position)
	if max_stones <= 0:
		movement_feedback.emit("No stones can be moved from this position")
		return false
	
	# Initialise movement state
	setup_movement_state(source_position, max_stones)
	
	# Set game state to movement mode
	game_state.set_turn_type(GameState.TurnType.MOVE)
	
	# Emit movement started signal
	movement_started.emit(source_position, stones_in_stack.size())
	
	var current_stone = stones_in_stack[current_stone_index]
	var feedback = "Stone-by-stone movement: %d stones selected. Placing stone 1/%d (%s)" % [
		stones_in_stack.size(), stones_in_stack.size(), current_stone.get_display_string()
	]
	movement_feedback.emit(feedback)
	
	return true

# Place current stone at specified position
func place_stone_at_position(position: Vector2i) -> bool:
	if movement_state != MovementState.STONE_BY_STONE_MOVEMENT:
		return false
	
	if current_stone_index >= stones_in_stack.size():
		return false
	
	var current_stone = stones_in_stack[current_stone_index]
	var is_staying = (position == current_position)
	var moved_from_source = (current_position != selected_source_position) if is_staying else true
	
	# Validate movement if stone is moving to new position
	if not is_staying:
		if not validate_stone_movement(position):
			return false
		
		# Update current position and lock direction
		if movement_direction == Vector2i.ZERO:
			movement_direction = position - current_position
		current_position = position
	
	# Record stone placement
	record_stone_placement(current_stone, position, moved_from_source)
	
	# Emit placement signal
	stone_placed.emit(current_stone, position, current_stone_index + 1, stones_in_stack.size())
	
	# Advance to next stone
	current_stone_index += 1
	
	# Check if movement is complete
	if current_stone_index >= stones_in_stack.size():
		complete_movement()
		return true
	
	# Provide feedback for next stone
	var next_stone = stones_in_stack[current_stone_index]
	var feedback = "Placing stone %d/%d (%s)" % [
		current_stone_index + 1, stones_in_stack.size(), next_stone.get_display_string()
	]
	movement_feedback.emit(feedback)
	
	return true

# Cancel current movement
func cancel_movement():
	if movement_state == MovementState.NONE:
		return
	
	# Reset game state
	game_state.reset_turn_type()
	
	# Clear movement state
	reset_movement_state()
	
	movement_cancelled.emit()
	movement_feedback.emit("Movement cancelled")

# Check if currently in movement mode
func is_in_movement_mode() -> bool:
	return movement_state != MovementState.NONE

# Check if position is valid for current stone placement
func is_valid_placement_target(position: Vector2i) -> bool:
	if movement_state != MovementState.STONE_BY_STONE_MOVEMENT:
		return false
	
	if current_stone_index >= stones_in_stack.size():
		return false
	
	var current_stone = stones_in_stack[current_stone_index]
	
	# Always valid to stay in current position
	if position == current_position:
		return true
	
	# Check adjacency
	if not game_state.is_adjacent_orthogonal(current_position, position):
		return false
	
	# Check direction locking
	if movement_direction != Vector2i.ZERO:
		var required_direction = position - current_position
		if required_direction != movement_direction:
			return false
	
	# Check destination validity
	return game_state.can_place_stone_stone_by_stone(position, current_position, current_stone)

# Get current movement status info
func get_movement_status() -> Dictionary:
	if movement_state == MovementState.NONE:
		return {"active": false}
	
	return {
		"active": true,
		"source_position": selected_source_position,
		"current_position": current_position,
		"current_stone_index": current_stone_index,
		"total_stones": stones_in_stack.size(),
		"stones_moved": stones_moved_count,
		"direction_locked": movement_direction != Vector2i.ZERO,
		"movement_direction": movement_direction
	}

# Private helper methods

func setup_movement_state(source_position: Vector2i, max_stones: int):
	# Get stones from source stack
	var source_square = game_state.board.get_square(source_position.x, source_position.y)
	var all_stones = source_square.stack.duplicate()
	
	# Select top stones up to carry limit
	var stones_to_select = min(all_stones.size(), max_stones)
	stones_in_stack.clear()
	for i in range(stones_to_select):
		stones_in_stack.append(all_stones[-(i+1)])
	stones_in_stack.reverse()  # Bottom to top order
	
	# Initialise state
	movement_state = MovementState.STONE_BY_STONE_MOVEMENT
	selected_source_position = source_position
	current_position = source_position
	current_stone_index = 0
	movement_direction = Vector2i.ZERO
	stones_moved_count = 0
	stone_placements.clear()

func validate_stone_movement(position: Vector2i) -> bool:
	# Check adjacency
	if not game_state.is_adjacent_orthogonal(current_position, position):
		movement_feedback.emit("Can only move to adjacent square")
		return false
	
	# Check direction locking
	if movement_direction != Vector2i.ZERO:
		var required_direction = position - current_position
		if required_direction != movement_direction:
			movement_feedback.emit("Must continue in same direction")
			return false
	
	# Check destination validity
	var current_stone = stones_in_stack[current_stone_index]
	if not game_state.can_place_stone_stone_by_stone(position, current_position, current_stone):
		movement_feedback.emit("Cannot place stone at destination")
		return false
	
	return true

func record_stone_placement(stone: Stone, position: Vector2i, moved: bool):
	var placement = {
		"stone_index": current_stone_index,
		"stone": stone,
		"position": position,
		"moved": moved
	}
	stone_placements.append(placement)
	
	if moved:
		stones_moved_count += 1

func complete_movement():
	# Check if any stones actually moved
	if stones_moved_count == 0:
		movement_feedback.emit("No stones moved - movement cancelled")
		game_state.reset_turn_type()
		reset_movement_state()
		return
	
	# Create movement data for execution
	var movement_data = {
		"source_position": selected_source_position,
		"stone_placements": stone_placements,
		"stones_moved_count": stones_moved_count,
		"movement_direction": movement_direction
	}
	
	# Emit completion signal
	movement_completed.emit(movement_data)
	
	# Reset state
	reset_movement_state()

func reset_movement_state():
	movement_state = MovementState.NONE
	selected_source_position = Vector2i(-1, -1)
	stones_in_stack.clear()
	current_stone_index = 0
	movement_direction = Vector2i.ZERO
	current_position = Vector2i(-1, -1)
	stones_moved_count = 0
	stone_placements.clear()