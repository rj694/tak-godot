# Unified Turn Executor - handles all post-decision move processing
# Provides single execution pipeline for human players
# Integrates validation, execution, animation, UI updates, and game state management
class_name TurnExecutor
extends RefCounted

# Logging
var logger = TakLogger.get_global()

# Turn execution result with comprehensive feedback
class TurnResult:
	var success: bool
	var move_executed: Move
	var error_message: String
	var execution_time_ms: float
	var visual_updates_applied: bool
	var game_state_updated: bool
	var ptn_recorded: bool
	var turn_advanced: bool
	
	func _init(p_success: bool = false, p_move: Move = null, p_error: String = "", p_time: float = 0.0):
		success = p_success
		move_executed = p_move
		error_message = p_error
		execution_time_ms = p_time
		visual_updates_applied = false
		game_state_updated = false
		ptn_recorded = false
		turn_advanced = false

# Turn execution context - contains all necessary components
class TurnExecutionContext:
	var observable_game_state: ObservableGameState
	var execution_strategy: IExecutionStrategy
	var board_visual: BoardVisual
	var white_reserve: StoneReserve
	var black_reserve: StoneReserve
	var ui_service: UIService
	var ptn_game_record: PTNGameRecord
	
	func _init(p_obs_state: ObservableGameState, p_execution_strategy: IExecutionStrategy, p_board_visual: BoardVisual = null, p_white_reserve: StoneReserve = null, p_black_reserve: StoneReserve = null, p_ui_service: UIService = null, p_ptn_record: PTNGameRecord = null):
		observable_game_state = p_obs_state
		execution_strategy = p_execution_strategy
		board_visual = p_board_visual
		white_reserve = p_white_reserve
		black_reserve = p_black_reserve
		ui_service = p_ui_service
		ptn_game_record = p_ptn_record
	
	func has_visual_components() -> bool:
		return board_visual != null and white_reserve != null and black_reserve != null
	
	func has_ui_components() -> bool:
		return ui_service != null
	
	func has_ptn_recording() -> bool:
		return ptn_game_record != null
	

# Core properties
var context: TurnExecutionContext
var move_validator: MoveValidator

# Performance tracking
var turns_executed: int = 0
var total_execution_time_ms: float = 0.0
var successful_turns: int = 0

# Constructor
func _init(p_context: TurnExecutionContext):
	context = p_context
	
	# Create move validator with appropriate settings
	var enable_suggestions = context.has_ui_components()
	var enable_detailed_validation = true
	move_validator = MoveValidator.create_validator(
		context.observable_game_state.get_game_state(), 
		enable_suggestions, 
		enable_detailed_validation
	)

# Main turn execution method - unified for all player types
func execute_turn(move: Move, player: IPlayer) -> TurnResult:
	if not move:
		return TurnResult.new(false, null, "No move provided")
	
	var start_time = Time.get_ticks_msec()
	var result = TurnResult.new(false, move)
	
	logger.info("Executing turn for %s player: %s" % [
		Stone.Player.keys()[move.player],
		move.get_description()
	], "GAME", "TurnExecutor")
	
	# Validate move
	var validation_result = validate_move(move)
	if not validation_result.success:
		result.error_message = validation_result.error_message
		result.execution_time_ms = Time.get_ticks_msec() - start_time
		return result
	
	# Execute move using strategy pattern
	var execution_result = execute_move_with_strategy(move)
	if not execution_result.success:
		result.error_message = execution_result.error_message
		result.execution_time_ms = Time.get_ticks_msec() - start_time
		return result
	
	result.game_state_updated = true
	
	# Update visual components
	if context.has_visual_components():
		update_visual_components(move, execution_result)
		result.visual_updates_applied = true
	
	# Update UI feedback
	if context.has_ui_components():
		update_ui_feedback(move, player)
	
	# Record move in PTN
	if context.has_ptn_recording():
		record_move_in_ptn(move)
		result.ptn_recorded = true
	
	# Handle post-move processing (win detection, turn advancement)
	handle_post_move_processing(move)
	result.turn_advanced = true
	
	# Final result
	result.success = true
	result.execution_time_ms = Time.get_ticks_msec() - start_time
	
	# Update statistics
	turns_executed += 1
	total_execution_time_ms += result.execution_time_ms
	successful_turns += 1
	
	logger.info("Turn executed successfully in %.2fms" % result.execution_time_ms, "GAME", "TurnExecutor")
	return result

# Validation step
func validate_move(move: Move) -> IExecutionStrategy.ExecutionResult:
	# Use existing move validation system
	var validation_error = move.validate(context.observable_game_state.get_game_state())
	
	if validation_error != "":
		return IExecutionStrategy.ExecutionResult.new(
			false, Move.MoveResult.INVALID_MOVE, validation_error
		)
	
	# Additional validator checks if available
	if move is PlacementMove:
		var placement_result = move_validator.validate_placement_move(move as PlacementMove)
		if not placement_result.is_valid:
			return IExecutionStrategy.ExecutionResult.new(
				false, Move.MoveResult.INVALID_MOVE, placement_result.error_message
			)
	elif move is StackMovement:
		var movement_result = move_validator.validate_movement_move(move as StackMovement)
		if not movement_result.is_valid:
			return IExecutionStrategy.ExecutionResult.new(
				false, Move.MoveResult.INVALID_MOVE, movement_result.error_message
			)
	
	return IExecutionStrategy.ExecutionResult.new(true, Move.MoveResult.SUCCESS, "")

# Execute move using the configured execution strategy
func execute_move_with_strategy(move: Move) -> IExecutionStrategy.ExecutionResult:
	if not context.execution_strategy:
		return IExecutionStrategy.ExecutionResult.new(
			false, Move.MoveResult.EXECUTION_FAILED, "No execution strategy available"
		)
	
	# Execute using the strategy pattern
	return context.execution_strategy.execute_move(move)

# Update visual components after successful execution
func update_visual_components(move: Move, execution_result: IExecutionStrategy.ExecutionResult):
	# Update affected board squares
	if execution_result.affected_positions and not execution_result.affected_positions.is_empty():
		for position in execution_result.affected_positions:
			if context.board_visual:
				var square_visual = context.board_visual.get_square_visual(position.x, position.y)
				if square_visual:
					square_visual.rebuild_visuals_from_board_data()
	else:
		# Fallback: update positions based on move type
		var positions_to_update: Array[Vector2i] = []
		
		if move is PlacementMove:
			var placement = move as PlacementMove
			positions_to_update.append(placement.position)
		elif move is StackMovement:
			var movement = move as StackMovement
			positions_to_update.append(movement.source_position)
			positions_to_update.append(movement.target_position)
		
		for position in positions_to_update:
			if context.board_visual:
				var square_visual = context.board_visual.get_square_visual(position.x, position.y)
				if square_visual:
					square_visual.rebuild_visuals_from_board_data()
	
	# Update reserves to reflect inventory changes
	update_reserve_visuals()
	
	# Clear any board highlights
	if context.board_visual:
		context.board_visual.clear_all_highlights()

# Update reserve visuals to reflect inventory changes
func update_reserve_visuals():
	var game_state = context.observable_game_state.get_game_state()
	
	if context.white_reserve:
		# Update white reserve inventory display
		context.white_reserve.update_inventory_from_game_state(game_state)
	
	if context.black_reserve:
		# Update black reserve inventory display  
		context.black_reserve.update_inventory_from_game_state(game_state)

# Update UI with move feedback
func update_ui_feedback(move: Move, player: IPlayer):
	if not context.ui_service:
		return
	
	var player_name = player.get_display_name() if player else Stone.Player.keys()[move.player]
	var move_description = move.get_description()
	
	# Create user-friendly move description
	var feedback_message = "%s: %s" % [player_name, move_description]
	
	# Add coordinate information for better readability
	if move is PlacementMove:
		var placement = move as PlacementMove
		var coord = Board.coordinate_to_alphanumeric(placement.position.x, placement.position.y)
		var stone_name = get_stone_display_name(placement.stone_type)
		feedback_message = "%s placed %s at %s" % [player_name, stone_name, coord]
	elif move is StackMovement:
		var movement = move as StackMovement
		var source_coord = Board.coordinate_to_alphanumeric(movement.source_position.x, movement.source_position.y)
		var target_coord = Board.coordinate_to_alphanumeric(movement.target_position.x, movement.target_position.y)
		feedback_message = "%s moved %d stone(s) from %s to %s" % [
			player_name, movement.stone_count, source_coord, target_coord
		]
	
	context.ui_service.update_info_label(feedback_message)

# Record move in PTN notation
func record_move_in_ptn(move: Move):
	if not context.ptn_game_record:
		return
	
	# Use existing PTN system to record the move
	var ptn_notation = PTNNotation.move_to_ptn(move)
	if ptn_notation != "":
		context.ptn_game_record.add_move(ptn_notation)
		logger.info("Recorded move in PTN: %s" % ptn_notation, "GAME", "TurnExecutor")
	else:
		logger.warn("Failed to record move in PTN - continuing execution", "GAME", "TurnExecutor")

# Handle post-move processing (win detection, turn advancement)
func handle_post_move_processing(move: Move):
	var game_state = context.observable_game_state.get_game_state()
	
	# The game state has already been updated by the execution strategy
	# Now we need to handle turn advancement and win detection
	
	# Check for game end conditions
	if game_state.is_game_over():
		handle_game_end()
	else:
		# Advance to next turn
		advance_turn()

# Handle game end conditions
func handle_game_end():
	var game_state = context.observable_game_state.get_game_state()
	var winner = game_state.get_winning_player()
	var end_condition = game_state.get_end_condition()
	
	if context.has_ui_components():
		var winner_name = Stone.Player.keys()[winner]
		var condition_name = GameState.EndCondition.keys()[end_condition]
		var end_message = "Game Over - Winner: %s (%s)" % [winner_name, condition_name]
		context.ui_service.update_info_label(end_message)
	
	logger.info("Game ended - Winner: %s, Condition: %s" % [
		Stone.Player.keys()[winner], GameState.EndCondition.keys()[end_condition]
	], "GAME", "TurnExecutor")

# Advance to the next turn
func advance_turn():
	var game_state = context.observable_game_state.get_game_state()
	
	# The turn advancement logic should be handled by the game state itself
	# or by a higher-level controller - TurnExecutor focuses on move execution
	logger.info("Turn completed, next player: %s" % Stone.Player.keys()[game_state.get_current_player()], "GAME", "TurnExecutor")




# Utility methods

# Get user-friendly stone display name
func get_stone_display_name(stone_type: Stone.Type) -> String:
	match stone_type:
		Stone.Type.FLAT:
			return "flat stone"
		Stone.Type.STANDING:
			return "standing stone"
		Stone.Type.CAPSTONE:
			return "capstone"
		_:
			return "stone"

# Change execution strategy at runtime
func set_execution_strategy(strategy: IExecutionStrategy):
	context.execution_strategy = strategy
	logger.info("Changed execution strategy to %s" % strategy.get_capabilities().mode, "SYSTEM", "TurnExecutor")

# Get performance statistics
func get_statistics() -> Dictionary:
	return {
		"turns_executed": turns_executed,
		"successful_turns": successful_turns,
		"failed_turns": turns_executed - successful_turns,
		"success_rate": (successful_turns / float(max(1, turns_executed))) * 100.0,
		"total_execution_time_ms": total_execution_time_ms,
		"average_execution_time_ms": total_execution_time_ms / max(1, turns_executed),
		"has_visual_components": context.has_visual_components(),
		"has_ui_components": context.has_ui_components(),
		"has_ptn_recording": context.has_ptn_recording()
	}

# Reset performance statistics
func reset_statistics():
	turns_executed = 0
	total_execution_time_ms = 0.0
	successful_turns = 0

# Cleanup resources
func cleanup():
	reset_statistics()
	if move_validator:
		move_validator = null
	logger.info("Cleaned up resources", "SYSTEM", "TurnExecutor")

# Static factory methods

# Create TurnExecutor for immediate execution (testing)
static func create_immediate_executor(observable_game_state: ObservableGameState) -> TurnExecutor:
	var execution_context = IExecutionStrategy.create_logic_context(observable_game_state.get_game_state())
	var execution_strategy = ImmediateExecutor.new(execution_context)
	
	var turn_context = TurnExecutionContext.new(
		observable_game_state,
		execution_strategy
	)
	
	return TurnExecutor.new(turn_context)

# Create TurnExecutor with full visual components (Human vs Human)
static func create_visual_executor(
	observable_game_state: ObservableGameState,
	board_visual: BoardVisual,
	white_reserve: StoneReserve,
	black_reserve: StoneReserve,
	ui_service: UIService,
	execution_mode: IExecutionStrategy.ExecutionMode = IExecutionStrategy.ExecutionMode.VALIDATED
) -> TurnExecutor:
	
	var execution_context = IExecutionStrategy.create_full_context(
		observable_game_state.get_game_state(),
		board_visual,
		white_reserve,
		black_reserve,
		null,  # camera
		ui_service,
		null   # game_controller
	)
	
	var execution_strategy = IExecutionStrategy.create_strategy(execution_mode, execution_context)
	
	var turn_context = TurnExecutionContext.new(
		observable_game_state,
		execution_strategy,
		board_visual,
		white_reserve,
		black_reserve,
		ui_service
	)
	
	return TurnExecutor.new(turn_context)

# Create TurnExecutor with observable pattern integration
static func create_observable_executor(
	observable_game_state: ObservableGameState,
	board_visual: BoardVisual,
	white_reserve: StoneReserve,
	black_reserve: StoneReserve,
	ui_service: UIService,
	execution_mode: IExecutionStrategy.ExecutionMode = IExecutionStrategy.ExecutionMode.IMMEDIATE
) -> TurnExecutor:
	
	var execution_context = IExecutionStrategy.create_observable_context(
		observable_game_state,
		board_visual,
		white_reserve,
		black_reserve,
		null,  # camera
		ui_service
	)
	
	var execution_strategy = IExecutionStrategy.create_strategy(execution_mode, execution_context)
	
	var turn_context = TurnExecutionContext.new(
		observable_game_state,
		execution_strategy,
		board_visual,
		white_reserve,
		black_reserve,
		ui_service
	)
	
	return TurnExecutor.new(turn_context)
