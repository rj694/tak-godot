# Game Orchestrator - Core game flow coordination
# Handles high-level game operations: turns, state transitions, game lifecycle
# Focused single responsibility: orchestrate game flow without UI or input concerns
class_name GameOrchestrator
extends RefCounted

# Game components
var game_state: GameState
var turn_executor: TurnExecutor

# Game flow signals
signal game_ended(winner: Stone.Player, condition: GameState.EndCondition)
signal turn_completed(player: Stone.Player, move_result: Dictionary)
signal game_reset_completed()

# Constructor
func _init(p_game_state: GameState):
	game_state = p_game_state

# Initialise the orchestrator with turn execution system
func initialize(p_turn_executor: TurnExecutor):
	turn_executor = p_turn_executor

# Execute a stone placement move
func execute_placement(position: Vector2i, stone_type: Stone.Type) -> Dictionary:
	# Validate placement
	var error = game_state.get_placement_error(position, stone_type)
	if error != "":
		return create_error_result(error)
	
	# Create and execute placement move
	var stone_owner = game_state.get_placement_stone_owner()
	var placement_move = PlacementMove.new(position, stone_type, game_state.get_current_player())
	
	# Record the move and end turn
	game_state.record_move(placement_move)
	game_state.end_turn()
	
	# Check for game end conditions
	check_and_handle_game_end()
	
	# Emit completion signal
	var result = create_success_result()
	turn_completed.emit(game_state.get_previous_player(), result)
	
	return result

# Execute a stack movement
func execute_movement(movement_data: Dictionary) -> Dictionary:
	# Validate movement data
	if not validate_movement_data(movement_data):
		return create_error_result("Invalid movement data")
	
	# Create stack movement from data
	var stack_movement = create_stack_movement(movement_data)
	
	# Record the move and end turn
	game_state.record_move(stack_movement)
	game_state.end_turn()
	
	# Check for game end conditions
	check_and_handle_game_end()
	
	# Emit completion signal
	var result = create_success_result()
	turn_completed.emit(game_state.get_previous_player(), result)
	
	return result

# Check for game end conditions and handle appropriately
func check_and_handle_game_end():
	if game_state.is_game_over():
		var winner = game_state.get_winning_player()
		var condition = game_state.get_end_condition()
		game_ended.emit(winner, condition)

# Reset game to initial state
func reset_game(board_size: int):
	# Create new board and game state
	var new_board = Board.new(board_size)
	game_state = GameState.new(new_board)
	
	# Reinitialise turn executor with new game state
	if turn_executor:
		# Reinitialise turn executor (implementation depends on TurnExecutor structure)
		pass
	
	game_reset_completed.emit()

# Get current game status information
func get_game_status() -> Dictionary:
	return {
		"current_player": game_state.get_current_player(),
		"turn_number": game_state.turn_number,
		"game_phase": game_state.game_phase,
		"is_game_over": game_state.is_game_over(),
		"end_condition": game_state.get_end_condition() if game_state.is_game_over() else GameState.EndCondition.NONE,
		"winning_player": game_state.get_winning_player() if game_state.is_game_over() else null
	}

# Private helper methods

func validate_movement_data(data: Dictionary) -> bool:
	return data.has("source_position") and data.has("stone_placements") and data.has("stones_moved_count")

func create_stack_movement(movement_data: Dictionary) -> StackMovement:
	var source_pos = movement_data["source_position"]
	var stone_placements = movement_data["stone_placements"]
	
	# Build path and distribution from placements
	var path: Array[Vector2i] = []
	var distribution: Array[int] = []
	
	# Extract movement path from stone placements
	for placement in stone_placements:
		if placement["moved"]:
			var pos = placement["position"]
			if pos not in path:
				path.append(pos)
				distribution.append(1)
			else:
				var idx = path.find(pos)
				distribution[idx] += 1
	
	# Create stack movement
	var destination = path[-1] if path.size() > 0 else source_pos
	var total_stones = movement_data["stones_moved_count"]
	
	var stack_movement = StackMovement.new(source_pos, destination, total_stones, game_state.get_current_player())
	stack_movement.init_with_path(source_pos, path, distribution, game_state.get_current_player())
	
	return stack_movement

func create_success_result() -> Dictionary:
	return {
		"success": true,
		"error": ""
	}

func create_error_result(error_message: String) -> Dictionary:
	return {
		"success": false,
		"error": error_message
	}