# Turn Coordinator - Orchestrates turn execution and validation
# Focused single responsibility: turn execution coordination
class_name TurnCoordinator
extends Node

# Signals for turn events
signal turn_started(player: Stone.Player)
signal turn_completed(player: Stone.Player)
signal move_executed(move: Move)
signal move_failed(error: String)

# Dependencies
var game_state: GameState
var turn_executor: TurnExecutor
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve
var ui_service: UIService

# Initialize the turn coordinator
func initialize(p_game_state: GameState, p_board_visual: BoardVisual, 
                p_white_reserve: StoneReserve, p_black_reserve: StoneReserve,
                p_ui_service: UIService):
	game_state = p_game_state
	board_visual = p_board_visual
	white_reserve = p_white_reserve
	black_reserve = p_black_reserve
	ui_service = p_ui_service
	
	# Setup turn executor
	_setup_turn_executor()

# Setup the turn executor with visual support
func _setup_turn_executor():
	var observable_game_state = ObservableGameState.new(game_state)
	
	turn_executor = TurnExecutor.create_visual_executor(
		observable_game_state,
		board_visual,
		white_reserve,
		black_reserve,
		ui_service
	)

# Execute a placement move
func execute_placement(position: Vector2i, stone_type: Stone.Type, stack_index: int) -> bool:
	# Validate placement
	var error = game_state.get_placement_error(position, stone_type)
	if error != "":
		move_failed.emit(error)
		return false
	
	# Get stone owner
	var stone_owner = game_state.get_placement_stone_owner()
	
	# Create and execute the move
	var placement_move = PlacementMove.new(position, stone_type, game_state.get_current_player())
	
	# Place the stone visually
	var square_visual = board_visual.get_square_visual(position.x, position.y)
	if square_visual:
		var stone = Stone.new(stone_type, stone_owner)
		if not square_visual.place_stone(stone):
			move_failed.emit("Failed to place stone visually")
			return false
	
	# Update game state
	if stone_type == Stone.Type.CAPSTONE:
		game_state.use_specific_capstone(stone_owner, stack_index)
	else:
		game_state.use_specific_flat(stone_owner, stack_index)
	
	# Record the move
	game_state.record_move(placement_move)
	move_executed.emit(placement_move)
	
	# End turn
	_end_turn()
	
	return true

# Execute a stack movement
func execute_stack_movement(movement_data: Dictionary) -> bool:
	# Extract movement data
	var source = movement_data.get("source", Vector2i(-1, -1))
	var path = movement_data.get("path", [])
	var distribution = movement_data.get("distribution", [])
	var stone_count = movement_data.get("stone_count", 0)
	
	if source == Vector2i(-1, -1) or path.is_empty():
		move_failed.emit("Invalid movement data")
		return false
	
	# Create the movement
	var stack_movement = StackMovement.new(
		source,
		path[-1],
		stone_count,
		game_state.get_current_player()
	)
	stack_movement.init_with_path(source, path, distribution, game_state.get_current_player())
	
	# Execute through turn executor if available
	if turn_executor:
		var result = turn_executor.execute_move(stack_movement)
		if not result.success:
			move_failed.emit(result.error)
			return false
	
	# Record the move
	game_state.record_move(stack_movement)
	move_executed.emit(stack_movement)
	
	# End turn
	_end_turn()
	
	return true

# End the current turn
func _end_turn():
	var previous_player = game_state.get_current_player()
	game_state.end_turn()
	
	turn_completed.emit(previous_player)
	
	# Start next turn if game isn't over
	if not game_state.is_game_over():
		turn_started.emit(game_state.get_current_player())

# Get current turn information
func get_turn_info() -> Dictionary:
	return {
		"current_player": game_state.get_current_player(),
		"turn_number": game_state.get_turn_number(),
		"turn_type": game_state.get_turn_type(),
		"is_opening": game_state.is_opening_turn(),
		"is_game_over": game_state.is_game_over()
	}

# Validate a potential move without executing
func validate_move(move: Move) -> String:
	if move is PlacementMove:
		return game_state.get_placement_error(move.position, move.stone_type)
	elif move is StackMovement:
		return game_state.get_source_selection_error(move.source)
	else:
		return "Unknown move type"

# Reset turn state (for cancelled moves)
func reset_turn():
	game_state.reset_turn_type()