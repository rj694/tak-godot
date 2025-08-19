# Game Flow Controller V2 - Updated to use consolidated services
# Uses new TurnCoordinationService and MoveExecutionService
# Focuses on high-level game orchestration rather than detailed execution
class_name GameFlowControllerV2
extends RefCounted

# Game flow events
signal turn_started(player: Stone.Player, turn_number: int)
signal turn_ended(player: Stone.Player)
signal game_phase_changed(new_phase: String)
signal game_over(winner: Stone.Player, end_condition: GameState.EndCondition)
signal tak_detected(threatening_player: Stone.Player)
signal move_executed(move: Move)
signal game_restarted()

# Consolidated services
var turn_coordinator: TurnCoordinationService
var move_execution_service: MoveExecutionService
var visual_coordinator: VisualUpdateCoordinator

# Core references
var game_state: GameState
var ui_service: UIService
var ptn_game_record: PTNGameRecord
var logger = TakLogger.get_global()

# Game settings
var show_tak_notifications: bool = true
var auto_end_turn: bool = true
var execution_mode: MoveExecutionService.ExecutionMode = MoveExecutionService.ExecutionMode.ANIMATED

# Turn state (simplified - most logic moved to TurnCoordinationService)
var turn_in_progress: bool = false
var current_turn_number: int = 0

# Initialise the updated game flow controller
func initialise(p_game_state: GameState, p_visual_coordinator: VisualUpdateCoordinator, p_ui_service: UIService, p_show_tak_notifications: bool = true):
	game_state = p_game_state
	visual_coordinator = p_visual_coordinator
	ui_service = p_ui_service
	show_tak_notifications = p_show_tak_notifications
	
	# Create PTN game record
	ptn_game_record = PTNGameRecord.new()
	ptn_game_record.set_board_size(game_state.board.size)
	
	# Create consolidated services
	setup_consolidated_services()
	
	logger.info("GameFlowControllerV2 initialised with consolidated services", "FLOW", "GameFlowControllerV2")

# Setup the new consolidated services
func setup_consolidated_services():
	# Create move execution service with appropriate mode
	move_execution_service = MoveExecutionService.new(execution_mode)
	
	# Configure execution context
	var execution_context = MoveExecutionService.ExecutionContext.new(game_state)
	execution_context.visual_coordinator = visual_coordinator
	execution_context.ui_service = ui_service
	execution_context.ptn_game_record = ptn_game_record
	move_execution_service.set_context(execution_context)
	
	# Create turn coordination service
	var turn_context = TurnCoordinationService.TurnContext.new(game_state, move_execution_service)
	turn_context.visual_coordinator = visual_coordinator
	turn_context.ui_service = ui_service
	turn_context.ptn_game_record = ptn_game_record
	
	turn_coordinator = TurnCoordinationService.new(turn_context)
	
	logger.info("Consolidated services created and configured", "FLOW", "GameFlowControllerV2")

# Start a new turn (simplified)
func start_turn():
	if turn_in_progress:
		logger.warning("Turn already in progress", "FLOW", "GameFlowControllerV2")
		return
	
	turn_in_progress = true
	current_turn_number = game_state.get_turn_number()
	
	var player = game_state.get_current_player()
	
	logger.info("Starting turn %d for %s" % [current_turn_number, _get_player_name(player)], "FLOW", "GameFlowControllerV2")
	
	turn_started.emit(player, current_turn_number)
	
	# Check game phase
	if game_state.is_opening_turn():
		game_phase_changed.emit("opening")
	else:
		game_phase_changed.emit("normal")

# Execute a placement move (using consolidated services)
func execute_placement(stone_type: Stone.Type, position: Vector2i) -> bool:
	if not turn_in_progress:
		logger.warning("Cannot place stone: no turn in progress", "FLOW", "GameFlowControllerV2")
		return false
	
	# Determine which player's stone to place
	var placing_player = game_state.get_current_player()
	if game_state.is_opening_turn():
		# During opening, place opponent's stone
		placing_player = Stone.Player.BLACK if placing_player == Stone.Player.WHITE else Stone.Player.WHITE
	
	# Create placement move
	var placement = PlacementMove.new(placing_player, stone_type, position)
	
	logger.info("Attempting placement: %s %s at %s" % [_get_player_name(placing_player), stone_type, position], "FLOW", "GameFlowControllerV2")
	
	# Execute through consolidated turn coordinator
	var turn_result = turn_coordinator.execute_turn(placement)
	
	if turn_result.success:
		move_executed.emit(placement)
		logger.info("Placement executed successfully", "FLOW", "GameFlowControllerV2")
		
		# Check for TAK after successful move
		check_for_tak()
		
		# Auto end turn if enabled
		if auto_end_turn:
			end_turn()
		
		return true
	else:
		logger.error("Placement execution failed: %s" % turn_result.error_message, "FLOW", "GameFlowControllerV2")
		return false

# Execute a stack movement (using consolidated services)
func execute_stack_movement(movement: StackMovement) -> bool:
	if not turn_in_progress:
		logger.warning("Cannot execute movement: no turn in progress", "FLOW", "GameFlowControllerV2")
		return false
	
	logger.info("Attempting stack movement from %s" % movement.source, "FLOW", "GameFlowControllerV2")
	
	# Execute through consolidated turn coordinator
	var turn_result = turn_coordinator.execute_turn(movement)
	
	if turn_result.success:
		move_executed.emit(movement)
		logger.info("Stack movement executed successfully", "FLOW", "GameFlowControllerV2")
		
		# Check for TAK after successful move
		check_for_tak()
		
		# Auto end turn if enabled
		if auto_end_turn:
			end_turn()
		
		return true
	else:
		logger.error("Stack movement execution failed: %s" % turn_result.error_message, "FLOW", "GameFlowControllerV2")
		return false

# End the current turn (simplified)
func end_turn():
	if not turn_in_progress:
		logger.warning("Cannot end turn: no turn in progress", "FLOW", "GameFlowControllerV2")
		return
	
	var ending_player = game_state.get_current_player()
	
	turn_in_progress = false
	
	logger.info("Turn ended for %s" % _get_player_name(ending_player), "FLOW", "GameFlowControllerV2")
	turn_ended.emit(ending_player)
	
	# Check for game over
	if game_state.is_game_over():
		handle_game_over()
	else:
		# Start next turn automatically
		start_turn()

# Check for TAK (delegated to TurnCoordinationService, but we can add game-level TAK detection here)
func check_for_tak():
	if not show_tak_notifications:
		return
	
	# Check if either player has a threatening position
	for player in [Stone.Player.WHITE, Stone.Player.BLACK]:
		if _is_player_threatening_win(player):
			logger.info("TAK! %s threatens victory" % _get_player_name(player), "FLOW", "GameFlowControllerV2")
			tak_detected.emit(player)

# Simplified TAK detection (placeholder for full implementation)
func _is_player_threatening_win(player: Stone.Player) -> bool:
	# This would implement full TAK detection logic
	# For now, just check if player has a near-complete road
	var board = game_state.board
	var controlled_edges = 0
	
	# Check north-south edges
	for x in range(board.size):
		if _is_square_controlled_by(Vector2i(x, 0), player):
			controlled_edges += 1
			break
	
	for x in range(board.size):
		if _is_square_controlled_by(Vector2i(x, board.size - 1), player):
			controlled_edges += 1
			break
	
	# Simple heuristic: controlling 2+ edges might indicate TAK
	return controlled_edges >= 2

# Check if a square is controlled by a player
func _is_square_controlled_by(position: Vector2i, player: Stone.Player) -> bool:
	var square = game_state.board.get_square(position.x, position.y)
	if not square or square.is_empty():
		return false
	
	var top_stone = square.get_top_stone()
	return top_stone.player == player and top_stone.type != Stone.Type.STANDING

# Handle game over state
func handle_game_over():
	var winner = game_state.get_winner()
	var end_condition = game_state.get_end_condition()
	
	logger.info("Game Over! Winner: %s, Condition: %s" % [_get_player_name(winner), end_condition], "FLOW", "GameFlowControllerV2")
	
	game_over.emit(winner, end_condition)
	
	# Show game over in UI
	if ui_service:
		ui_service.show_game_over(winner, end_condition)
	
	# Save final PTN with result
	if ptn_game_record:
		ptn_game_record.set_result(_get_game_result_string(winner, end_condition))
		logger.info("Final PTN saved", "FLOW", "GameFlowControllerV2")

# Restart the game
func restart_game():
	logger.info("Restarting game", "FLOW", "GameFlowControllerV2")
	
	# Reset game state
	game_state.reset()
	
	# Reset controller state
	turn_in_progress = false
	current_turn_number = 0
	
	# Reset services
	turn_coordinator.reset_performance_stats()
	move_execution_service.reset_performance_stats()
	
	# Create new PTN record
	ptn_game_record = PTNGameRecord.new()
	ptn_game_record.set_board_size(game_state.board.size)
	
	# Update service contexts with new PTN record
	move_execution_service.context.ptn_game_record = ptn_game_record
	turn_coordinator.context.ptn_game_record = ptn_game_record
	
	game_restarted.emit()
	
	# Start first turn
	start_turn()

# Configuration methods
func set_execution_mode(mode: MoveExecutionService.ExecutionMode):
	execution_mode = mode
	if move_execution_service:
		move_execution_service.execution_mode = mode

func set_auto_end_turn(enabled: bool):
	auto_end_turn = enabled

func set_tak_notifications(enabled: bool):
	show_tak_notifications = enabled

# Get current game flow state
func get_flow_state() -> Dictionary:
	var base_state = {
		"turn_in_progress": turn_in_progress,
		"current_turn_number": current_turn_number,
		"execution_mode": execution_mode,
		"auto_end_turn": auto_end_turn,
		"show_tak_notifications": show_tak_notifications
	}
	
	# Add game state info if available
	if game_state:
		base_state.merge({
			"current_player": game_state.get_current_player(),
			"is_opening": game_state.is_opening_turn(),
			"is_game_over": game_state.is_game_over()
		})
	
	return base_state

# Get performance statistics from consolidated services
func get_performance_stats() -> Dictionary:
	var stats = {
		"flow_controller": get_flow_state()
	}
	
	if turn_coordinator:
		stats["turn_coordination"] = turn_coordinator.get_performance_stats()
	
	if move_execution_service:
		stats["move_execution"] = move_execution_service.get_performance_stats()
	
	return stats

# Utility: Get player name as string
func _get_player_name(player: Stone.Player) -> String:
	return "White" if player == Stone.Player.WHITE else "Black"

# Utility: Get game result string for PTN
func _get_game_result_string(winner: Stone.Player, end_condition: GameState.EndCondition) -> String:
	match end_condition:
		GameState.EndCondition.ROAD_WIN:
			return "R-0" if winner == Stone.Player.WHITE else "0-R"
		GameState.EndCondition.FLAT_WIN:
			return "F-0" if winner == Stone.Player.WHITE else "0-F"
		GameState.EndCondition.DRAW:
			return "1/2-1/2"
		_:
			return ""