# State Manager - Manages game state coordination and transitions
# Focused single responsibility: state management and validation
class_name StateManager
extends Node

# Signals for state changes
signal state_changed(new_state: String)
signal turn_ended(player: Stone.Player)
signal game_over(winner: Stone.Player, end_condition: GameState.EndCondition)
signal movement_state_changed(new_state: MovementState)

# Movement states
enum MovementState {
	NONE,
	STONE_BY_STONE_MOVEMENT
}

# Core references
var game_state: GameState
var observable_game_state: ObservableGameState

# Current movement state
var movement_state: MovementState = MovementState.NONE
var selected_source_position: Vector2i = Vector2i(-1, -1)
var stones_in_stack: Array[Stone] = []
var current_stone_index: int = 0
var movement_direction: Vector2i = Vector2i.ZERO
var current_position: Vector2i = Vector2i(-1, -1)
var stones_moved_count: int = 0
var stone_placements: Array[Dictionary] = []

# Initialize the state manager
func initialize(p_game_state: GameState):
	game_state = p_game_state
	observable_game_state = ObservableGameState.new(game_state)

# Get current game state info
func get_current_state_info() -> Dictionary:
	return {
		"current_player": game_state.get_current_player(),
		"turn_number": game_state.get_turn_number(),
		"is_opening": game_state.is_opening_turn(),
		"is_game_over": game_state.is_game_over(),
		"movement_state": movement_state,
		"has_source_selected": selected_source_position != Vector2i(-1, -1)
	}

# Start movement from source position
func begin_movement(position: Vector2i) -> String:
	var error = game_state.get_source_selection_error(position)
	if error != "":
		return error
	
	var max_stones = game_state.get_max_moveable_stones(position)
	if max_stones <= 0:
		return "No stones can be moved from this position"
	
	# Get stones from source
	var source_square = game_state.board.get_square(position.x, position.y)
	var all_stones = source_square.stack.duplicate()
	
	# Limit to carry limit
	var stones_to_select = min(all_stones.size(), max_stones)
	stones_in_stack.clear()
	for i in range(stones_to_select):
		stones_in_stack.append(all_stones[-(i+1)])
	stones_in_stack.reverse()
	
	# Initialize movement state
	movement_state = MovementState.STONE_BY_STONE_MOVEMENT
	selected_source_position = position
	current_position = position
	current_stone_index = 0
	movement_direction = Vector2i.ZERO
	stones_moved_count = 0
	stone_placements.clear()
	
	game_state.set_turn_type(GameState.TurnType.MOVE)
	movement_state_changed.emit(movement_state)
	
	return ""

# Place current stone at position during movement
func place_stone_at_position(position: Vector2i) -> Dictionary:
	if movement_state != MovementState.STONE_BY_STONE_MOVEMENT:
		return {"success": false, "error": "Not in movement mode"}
	
	if current_stone_index >= stones_in_stack.size():
		return {"success": false, "error": "No more stones to place"}
	
	var current_stone = stones_in_stack[current_stone_index]
	var is_staying_in_place = (position == current_position)
	
	if is_staying_in_place:
		# Stone stays in current position
		var moved_from_source = (current_position != selected_source_position)
		var placement = {
			"stone_index": current_stone_index,
			"stone": current_stone,
			"position": current_position,
			"moved": moved_from_source
		}
		stone_placements.append(placement)
		
		if moved_from_source:
			stones_moved_count += 1
	else:
		# Validate movement
		if not game_state.is_adjacent_orthogonal(current_position, position):
			return {"success": false, "error": "Can only move to adjacent square"}
		
		# Check direction locking
		if movement_direction != Vector2i.ZERO:
			var required_direction = position - current_position
			if required_direction != movement_direction:
				return {"success": false, "error": "Must continue in same direction"}
		else:
			movement_direction = position - current_position
		
		# Validate placement
		if not game_state.can_place_stone_stone_by_stone(position, current_position, current_stone):
			return {"success": false, "error": "Cannot place stone at destination"}
		
		# Record placement
		var placement = {
			"stone_index": current_stone_index,
			"stone": current_stone,
			"position": position,
			"moved": true
		}
		stone_placements.append(placement)
		stones_moved_count += 1
		current_position = position
	
	current_stone_index += 1
	
	# Check if movement is complete
	if current_stone_index >= stones_in_stack.size():
		return {"success": true, "complete": true}
	
	return {"success": true, "complete": false}

# Complete the current movement
func complete_movement() -> bool:
	if movement_state != MovementState.STONE_BY_STONE_MOVEMENT:
		return false
	
	if stones_moved_count == 0:
		# No stones moved - cancel
		reset_movement_state()
		game_state.reset_turn_type()
		return false
	
	# Execute the movement
	if not execute_stone_by_stone_movement():
		reset_movement_state()
		game_state.reset_turn_type()
		return false
	
	# Record the move
	if stones_moved_count > 0:
		var movement_path: Array[Vector2i] = []
		var distribution: Array[int] = []
		
		for placement in stone_placements:
			if placement["moved"]:
				var pos = placement["position"]
				if pos not in movement_path:
					movement_path.append(pos)
					distribution.append(1)
				else:
					var idx = movement_path.find(pos)
					distribution[idx] += 1
		
		if not movement_path.is_empty():
			var stack_movement = StackMovement.new(
				selected_source_position,
				movement_path[-1],
				stones_in_stack.size(),
				game_state.get_current_player()
			)
			stack_movement.init_with_path(selected_source_position, movement_path, distribution, game_state.get_current_player())
			game_state.record_move(stack_movement)
	
	# End turn
	game_state.end_turn()
	turn_ended.emit(game_state.get_current_player())
	
	# Check for game over
	if game_state.is_game_over():
		game_over.emit(game_state.get_winning_player(), game_state.get_end_condition())
	
	reset_movement_state()
	return true

# Execute the stone-by-stone movement
func execute_stone_by_stone_movement() -> bool:
	# Validate movement
	if not validate_stone_by_stone_movement():
		return false
	
	# Group stones by position
	var stones_by_position: Dictionary = {}
	for placement in stone_placements:
		var pos = placement["position"]
		var pos_key = "%d,%d" % [pos.x, pos.y]
		if not stones_by_position.has(pos_key):
			stones_by_position[pos_key] = []
		stones_by_position[pos_key].append(placement)
	
	# Remove stones from source
	var source_square = game_state.board.get_square(selected_source_position.x, selected_source_position.y)
	var removed_stones = source_square.remove_top_stones(stones_in_stack.size())
	
	if removed_stones.size() != stones_in_stack.size():
		source_square.add_stones(removed_stones)
		return false
	
	# Place stones at destinations
	for pos_key in stones_by_position.keys():
		var placements_at_pos = stones_by_position[pos_key]
		var position_parts = pos_key.split(",")
		var dest_x = int(position_parts[0])
		var dest_y = int(position_parts[1])
		var dest_square = game_state.board.get_square(dest_x, dest_y)
		
		# Handle capstone flattening
		if not dest_square.is_empty():
			var dest_top = dest_square.get_top_stone()
			if dest_top.type == Stone.Type.STANDING:
				for placement in placements_at_pos:
					if placement["stone"].type == Stone.Type.CAPSTONE:
						dest_top.flatten_to_flat()
						break
		
		# Add stones in order
		placements_at_pos.sort_custom(func(a, b): return a["stone_index"] < b["stone_index"])
		var stones_to_add: Array[Stone] = []
		for placement in placements_at_pos:
			stones_to_add.append(placement["stone"])
		
		if not dest_square.add_stones(stones_to_add):
			source_square.add_stones(removed_stones)
			return false
	
	return true

# Validate stone-by-stone movement
func validate_stone_by_stone_movement() -> bool:
	var moved_positions: Array[Vector2i] = []
	
	for placement in stone_placements:
		if placement["moved"]:
			var pos = placement["position"]
			if pos not in moved_positions:
				moved_positions.append(pos)
	
	if moved_positions.is_empty():
		return true
	
	# Check path validity
	moved_positions.sort_custom(func(a, b): 
		var dist_a = abs(a.x - selected_source_position.x) + abs(a.y - selected_source_position.y)
		var dist_b = abs(b.x - selected_source_position.x) + abs(b.y - selected_source_position.y)
		return dist_a < dist_b
	)
	
	var current_pos = selected_source_position
	for moved_pos in moved_positions:
		if not game_state.is_adjacent_orthogonal(current_pos, moved_pos):
			return false
		current_pos = moved_pos
	
	# Check straight line
	if moved_positions.size() > 1:
		var direction = moved_positions[0] - selected_source_position
		for i in range(1, moved_positions.size()):
			var step_direction = moved_positions[i] - moved_positions[i-1]
			if step_direction != direction:
				return false
	
	return true

# Cancel current movement
func cancel_movement():
	if movement_state == MovementState.NONE:
		return
	
	game_state.reset_turn_type()
	reset_movement_state()

# Reset movement state
func reset_movement_state():
	movement_state = MovementState.NONE
	selected_source_position = Vector2i(-1, -1)
	stones_in_stack.clear()
	current_stone_index = 0
	movement_direction = Vector2i.ZERO
	current_position = Vector2i(-1, -1)
	stones_moved_count = 0
	stone_placements.clear()
	movement_state_changed.emit(movement_state)

# Check if in movement mode
func is_in_movement_mode() -> bool:
	return movement_state != MovementState.NONE

# Get movement info for UI
func get_movement_info() -> Dictionary:
	if movement_state == MovementState.NONE:
		return {}
	
	return {
		"source": selected_source_position,
		"current": current_position,
		"stone_index": current_stone_index,
		"total_stones": stones_in_stack.size(),
		"stones_moved": stones_moved_count,
		"direction_locked": movement_direction != Vector2i.ZERO,
		"direction": movement_direction
	}