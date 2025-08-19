# Turn Coordination Service - Unified turn processing pipeline
# Consolidates TurnExecutor, MoveCoordinator, and MoveProcessor functionality
# Handles complete turn lifecycle: validation → execution → visual updates → recording
class_name TurnCoordinationService
extends RefCounted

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

# Turn coordination context - simplified from multiple contexts
class TurnContext:
	var game_state: GameState
	var observable_game_state: ObservableGameState
	var execution_service: MoveExecutionService
	var visual_coordinator: VisualUpdateCoordinator
	var ui_service: UIService
	var ptn_game_record: PTNGameRecord
	var move_validator: MoveValidator
	
	func _init(p_game_state: GameState, p_execution_service: MoveExecutionService):
		game_state = p_game_state
		execution_service = p_execution_service
		observable_game_state = ObservableGameState.new(p_game_state)
	
	func has_visual_components() -> bool:
		return visual_coordinator != null
	
	func has_ui_components() -> bool:
		return ui_service != null
	
	func has_ptn_recording() -> bool:
		return ptn_game_record != null
	
	func is_complete() -> bool:
		return game_state != null and execution_service != null

# Core properties
var context: TurnContext
var logger = TakLogger.get_global()

# Performance tracking (consolidated from multiple services)
var turns_executed: int = 0
var total_execution_time_ms: float = 0.0
var successful_turns: int = 0
var failed_turns: int = 0
var average_turn_time: float = 0.0

# Turn state
var current_turn_in_progress: bool = false
var current_move: Move = null

# Constructor
func _init(p_context: TurnContext):
	context = p_context
	
	# Create move validator if not provided
	if not context.move_validator:
		var enable_suggestions = context.has_ui_components()
		context.move_validator = MoveValidator.create_validator(
			context.game_state,
			enable_suggestions,
			true  # Enable detailed validation
		)

# Execute a complete turn with a move
func execute_turn(move: Move) -> TurnResult:
	if not move or not context or not context.is_complete():
		return TurnResult.new(false, null, "Invalid move or incomplete context")
	
	if current_turn_in_progress:
		return TurnResult.new(false, null, "Turn already in progress")
	
	var start_time = Time.get_ticks_msec()
	current_turn_in_progress = true
	current_move = move
	
	logger.info("Starting turn execution for move: %s" % move, "TURN", "TurnCoordinationService")
	
	# Phase 1: Validation
	var validation_result = validate_turn_move(move)
	if not validation_result.success:
		current_turn_in_progress = false
		current_move = null
		failed_turns += 1
		return validation_result
	
	# Phase 2: Execution
	var execution_result = execute_turn_move(move)
	if not execution_result.success:
		current_turn_in_progress = false
		current_move = null
		failed_turns += 1
		return execution_result
	
	# Phase 3: Visual Updates
	var visual_result = apply_visual_updates(move, execution_result)
	execution_result.visual_updates_applied = visual_result
	
	# Phase 4: Recording
	var recording_result = record_move_in_ptn(move)
	execution_result.ptn_recorded = recording_result
	
	# Phase 5: Turn Advancement
	var advancement_result = advance_turn_state(move)
	execution_result.turn_advanced = advancement_result
	
	# Complete turn
	var final_time = Time.get_ticks_msec() - start_time
	execution_result.execution_time_ms = final_time
	
	current_turn_in_progress = false
	current_move = null
	
	# Update performance tracking
	turns_executed += 1
	total_execution_time_ms += final_time
	if execution_result.success:
		successful_turns += 1
	average_turn_time = total_execution_time_ms / turns_executed
	
	logger.info("Turn execution completed in %.2fms: %s" % [final_time, "SUCCESS" if execution_result.success else "FAILED"], "TURN", "TurnCoordinationService")
	
	return execution_result

# Phase 1: Validate the turn move
func validate_turn_move(move: Move) -> TurnResult:
	if not context.move_validator:
		return TurnResult.new(false, null, "Move validator not available")
	
	# Use the consolidated validation
	var validation_result = context.move_validator.validate_move(move)
	
	if validation_result.is_valid:
		logger.debug("Move validation passed", "TURN", "TurnCoordinationService")
		return TurnResult.new(true, move)
	else:
		var error_msg = "Move validation failed: %s" % validation_result.error_message
		logger.warning(error_msg, "TURN", "TurnCoordinationService")
		
		# Show validation error in UI if available
		if context.has_ui_components():
			context.ui_service.show_error_message(validation_result.error_message)
		
		return TurnResult.new(false, move, error_msg)

# Phase 2: Execute the turn move
func execute_turn_move(move: Move) -> TurnResult:
	# Configure execution service for this move
	var execution_context = context.execution_service.context
	execution_context.game_state = context.game_state
	execution_context.observable_game_state = context.observable_game_state
	execution_context.visual_coordinator = context.visual_coordinator
	execution_context.ui_service = context.ui_service
	
	# Execute the move
	var execution_result = context.execution_service.execute_move(move)
	
	if execution_result.success:
		logger.debug("Move execution successful", "TURN", "TurnCoordinationService")
		var turn_result = TurnResult.new(true, move)
		turn_result.game_state_updated = execution_result.game_state_updated
		return turn_result
	else:
		var error_msg = "Move execution failed: %s" % execution_result.error_message
		logger.error(error_msg, "TURN", "TurnCoordinationService")
		return TurnResult.new(false, move, error_msg)

# Phase 3: Apply visual updates
func apply_visual_updates(move: Move, execution_result: TurnResult) -> bool:
	if not context.has_visual_components():
		logger.debug("No visual components available for updates", "TURN", "TurnCoordinationService")
		return false
	
	try:
		# Update all visual components
		context.visual_coordinator.update_all_visuals()
		
		# Trigger any move-specific animations
		if move is PlacementMove:
			var placement = move as PlacementMove
			context.visual_coordinator.animate_stone_placement(
				Stone.new(placement.player, placement.stone_type), 
				placement.position
			)
		
		logger.debug("Visual updates applied successfully", "TURN", "TurnCoordinationService")
		return true
	except:
		logger.warning("Visual updates failed but turn continues", "TURN", "TurnCoordinationService")
		return false

# Phase 4: Record move in PTN
func record_move_in_ptn(move: Move) -> bool:
	if not context.has_ptn_recording():
		logger.debug("No PTN recording available", "TURN", "TurnCoordinationService")
		return false
	
	try:
		var ptn_notation = PTNNotation.move_to_ptn(move)
		context.ptn_game_record.add_move(ptn_notation)
		
		logger.debug("Move recorded in PTN: %s" % ptn_notation, "TURN", "TurnCoordinationService")
		return true
	except:
		logger.warning("PTN recording failed but turn continues", "TURN", "TurnCoordinationService")
		return false

# Phase 5: Advance turn state
func advance_turn_state(move: Move) -> bool:
	# The move execution should have already called end_turn() on the game state
	# This phase handles any additional turn state management
	
	# Check for game over conditions
	if context.game_state.is_game_over():
		var winner = context.game_state.get_winner()
		var end_condition = context.game_state.get_end_condition()
		logger.info("Game Over! Winner: %s, Condition: %s" % [winner, end_condition], "TURN", "TurnCoordinationService")
		
		# Notify UI if available
		if context.has_ui_components():
			context.ui_service.show_game_over(winner, end_condition)
	
	# Check for TAK conditions (one move away from winning)
	check_for_tak_conditions()
	
	logger.debug("Turn state advanced successfully", "TURN", "TurnCoordinationService")
	return true

# Check for TAK conditions (threatening win)
func check_for_tak_conditions():
	# This is a simplified implementation - would need full TAK detection logic
	var current_player = context.game_state.get_current_player()
	
	# Check if current player is threatening to win
	if is_player_threatening_win(current_player):
		logger.info("TAK! %s threatens victory" % current_player, "TURN", "TurnCoordinationService")
		
		if context.has_ui_components():
			context.ui_service.show_tak_notification(current_player)

# Simplified TAK detection (would need full implementation)
func is_player_threatening_win(player: Stone.Player) -> bool:
	# Check for near-complete roads or overwhelming flat advantage
	# This is a placeholder for the full TAK detection logic
	return false

# Get current turn state
func get_turn_state() -> Dictionary:
	return {
		"turn_in_progress": current_turn_in_progress,
		"current_move": current_move,
		"turns_executed": turns_executed,
		"successful_turns": successful_turns,
		"failed_turns": failed_turns,
		"success_rate": float(successful_turns) / float(turns_executed) if turns_executed > 0 else 0.0,
		"average_turn_time_ms": average_turn_time
	}

# Get performance statistics
func get_performance_stats() -> Dictionary:
	return {
		"turns_executed": turns_executed,
		"successful_turns": successful_turns,
		"failed_turns": failed_turns,
		"total_time_ms": total_execution_time_ms,
		"average_time_ms": average_turn_time,
		"success_rate_percent": (float(successful_turns) / float(turns_executed) * 100.0) if turns_executed > 0 else 0.0
	}

# Reset performance tracking
func reset_performance_stats():
	turns_executed = 0
	total_execution_time_ms = 0.0
	successful_turns = 0
	failed_turns = 0
	average_turn_time = 0.0

# Factory methods for common configurations
static func create_for_human_player(game_state: GameState, visual_coordinator: VisualUpdateCoordinator, ui_service: UIService, ptn_record: PTNGameRecord = null) -> TurnCoordinationService:
	var execution_service = MoveExecutionService.new(MoveExecutionService.ExecutionMode.ANIMATED)
	var context = TurnContext.new(game_state, execution_service)
	
	context.visual_coordinator = visual_coordinator
	context.ui_service = ui_service
	context.ptn_game_record = ptn_record
	
	return TurnCoordinationService.new(context)

static func create_for_ai_player(game_state: GameState, execution_mode: MoveExecutionService.ExecutionMode = MoveExecutionService.ExecutionMode.VALIDATED) -> TurnCoordinationService:
	var execution_service = MoveExecutionService.new(execution_mode)
	var context = TurnContext.new(game_state, execution_service)
	
	return TurnCoordinationService.new(context)

static func create_for_batch_analysis(game_state: GameState) -> TurnCoordinationService:
	var execution_service = MoveExecutionService.new(MoveExecutionService.ExecutionMode.BATCH)
	var context = TurnContext.new(game_state, execution_service)
	
	return TurnCoordinationService.new(context)