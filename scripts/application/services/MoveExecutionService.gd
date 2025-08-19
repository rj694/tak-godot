# Move Execution Service - Unified service replacing multiple execution strategies
# Consolidates AnimatedExecutor, BatchExecutor, ImmediateExecutor, and ValidatedExecutor
# Provides configurable execution modes with consistent interface
class_name MoveExecutionService
extends RefCounted

# Execution modes - simplified from multiple strategies
enum ExecutionMode {
	IMMEDIATE,    # Fast execution without visuals (replaces ImmediateExecutor)
	VALIDATED,    # Execution with validation and minimal visuals (replaces ValidatedExecutor)
	ANIMATED,     # Execution with full animations (replaces AnimatedExecutor)
	BATCH         # Optimised batch execution (replaces BatchExecutor)
}

# Execution result with comprehensive feedback
class ExecutionResult:
	var success: bool
	var move_result: Move.MoveResult
	var error_message: String
	var execution_time_ms: float
	var affected_positions: Array[Vector2i]
	var visual_updates_applied: bool
	var game_state_updated: bool
	
	func _init(p_success: bool, p_move_result: Move.MoveResult, p_error: String = "", p_time: float = 0.0, p_positions: Array[Vector2i] = [], p_visual_updates: bool = false, p_game_updated: bool = false):
		success = p_success
		move_result = p_move_result
		error_message = p_error
		execution_time_ms = p_time
		affected_positions = p_positions
		visual_updates_applied = p_visual_updates
		game_state_updated = p_game_updated

# Execution context - consolidated from multiple contexts
class ExecutionContext:
	var game_state: GameState
	var observable_game_state: ObservableGameState
	var board_visual: BoardVisual
	var white_reserve: StoneReserve
	var black_reserve: StoneReserve
	var ui_service: UIService
	var ptn_game_record: PTNGameRecord
	var visual_coordinator: VisualUpdateCoordinator
	
	func _init(p_game_state: GameState = null, p_observable_state: ObservableGameState = null):
		game_state = p_game_state
		observable_game_state = p_observable_state
	
	func has_visual_components() -> bool:
		return board_visual != null and white_reserve != null and black_reserve != null
	
	func has_ui_components() -> bool:
		return ui_service != null
	
	func is_complete() -> bool:
		return game_state != null and has_visual_components() and has_ui_components()

# Core properties
var execution_mode: ExecutionMode
var context: ExecutionContext
var logger = TakLogger.get_global()

# Performance tracking (consolidated from all strategies)
var total_moves_executed: int = 0
var total_execution_time_ms: float = 0.0
var batch_operations: int = 0
var average_execution_time: float = 0.0

# Animation settings (from AnimatedExecutor)
var animation_enabled: bool = true
var animation_speed: float = 1.0

# Batch settings (from BatchExecutor)
var batch_visual_updates: bool = true
var batch_size_limit: int = 50

# Constructor
func _init(p_mode: ExecutionMode = ExecutionMode.IMMEDIATE, p_context: ExecutionContext = null):
	execution_mode = p_mode
	context = p_context if p_context else ExecutionContext.new()

# Set execution context
func set_context(p_context: ExecutionContext):
	context = p_context

# Main execution method - unified interface for all modes
func execute_move(move: Move) -> ExecutionResult:
	if not move or not context or not context.game_state:
		return ExecutionResult.new(false, Move.MoveResult.EXECUTION_FAILED, "Invalid move or context")
	
	var start_time = Time.get_ticks_msec()
	
	# Validate based on execution mode
	var validation_error = validate_move_for_mode(move)
	if validation_error != "":
		return ExecutionResult.new(false, Move.MoveResult.VALIDATION_FAILED, validation_error)
	
	# Execute based on mode
	var result: ExecutionResult
	match execution_mode:
		ExecutionMode.IMMEDIATE:
			result = execute_immediate(move, start_time)
		ExecutionMode.VALIDATED:
			result = execute_validated(move, start_time)
		ExecutionMode.ANIMATED:
			result = execute_animated(move, start_time)
		ExecutionMode.BATCH:
			result = execute_batch(move, start_time)
		_:
			result = ExecutionResult.new(false, Move.MoveResult.EXECUTION_FAILED, "Unknown execution mode")
	
	# Update performance tracking
	if result.success:
		total_moves_executed += 1
		total_execution_time_ms += result.execution_time_ms
		average_execution_time = total_execution_time_ms / total_moves_executed
		logger.debug("Move executed successfully in %.2fms" % result.execution_time_ms, "EXECUTION", "MoveExecutionService")
	else:
		logger.warning("Move execution failed: %s" % result.error_message, "EXECUTION", "MoveExecutionService")
	
	return result

# Execute multiple moves in sequence
func execute_moves(moves: Array[Move]) -> Array[ExecutionResult]:
	var results: Array[ExecutionResult] = []
	
	# Use batch mode for multiple moves if not already in batch
	var original_mode = execution_mode
	if execution_mode != ExecutionMode.BATCH and moves.size() > 3:
		execution_mode = ExecutionMode.BATCH
		batch_operations += 1
	
	for move in moves:
		results.append(execute_move(move))
	
	# Restore original mode
	execution_mode = original_mode
	
	# Batch visual update if enabled
	if batch_visual_updates and context.visual_coordinator:
		context.visual_coordinator.update_all_visuals()
	
	return results

# Immediate execution - fastest mode, no visuals
func execute_immediate(move: Move, start_time: int) -> ExecutionResult:
	# Execute directly through game state
	var move_result = move.execute(context.game_state)
	
	if move_result == Move.MoveResult.SUCCESS:
		context.game_state.end_turn()
		
		var execution_time = Time.get_ticks_msec() - start_time
		var affected_positions = move.get_affected_positions()
		
		return ExecutionResult.new(true, move_result, "", execution_time, affected_positions, false, true)
	else:
		var execution_time = Time.get_ticks_msec() - start_time
		return ExecutionResult.new(false, move_result, "Move execution failed", execution_time)

# Validated execution - includes validation and minimal visual updates
func execute_validated(move: Move, start_time: int) -> ExecutionResult:
	# Execute through observable game state if available
	var move_result: Move.MoveResult
	
	if context.observable_game_state:
		move_result = context.observable_game_state.execute_move(move)
	else:
		move_result = move.execute(context.game_state)
		if move_result == Move.MoveResult.SUCCESS:
			context.game_state.end_turn()
	
	var execution_time = Time.get_ticks_msec() - start_time
	
	if move_result == Move.MoveResult.SUCCESS:
		# Apply minimal visual updates
		var visual_updates_applied = false
		if context.has_visual_components():
			context.board_visual.update_all_squares()
			visual_updates_applied = true
		
		var affected_positions = move.get_affected_positions()
		return ExecutionResult.new(true, move_result, "", execution_time, affected_positions, visual_updates_applied, true)
	else:
		return ExecutionResult.new(false, move_result, "Validated execution failed", execution_time)

# Animated execution - full visual updates with animations
func execute_animated(move: Move, start_time: int) -> ExecutionResult:
	# Execute move
	var move_result: Move.MoveResult
	
	if context.observable_game_state:
		move_result = context.observable_game_state.execute_move(move)
	else:
		move_result = move.execute(context.game_state)
		if move_result == Move.MoveResult.SUCCESS:
			context.game_state.end_turn()
	
	if move_result == Move.MoveResult.SUCCESS:
		# Apply full visual updates with animations
		var visual_updates_applied = false
		if context.visual_coordinator and animation_enabled:
			# Animate the move execution
			animate_move_execution(move)
			context.visual_coordinator.update_all_visuals()
			visual_updates_applied = true
		elif context.has_visual_components():
			# Fall back to basic visual updates
			context.board_visual.update_all_squares()
			visual_updates_applied = true
		
		var execution_time = Time.get_ticks_msec() - start_time
		var affected_positions = move.get_affected_positions()
		
		return ExecutionResult.new(true, move_result, "", execution_time, affected_positions, visual_updates_applied, true)
	else:
		var execution_time = Time.get_ticks_msec() - start_time
		return ExecutionResult.new(false, move_result, "Animated execution failed", execution_time)

# Batch execution - optimised for multiple moves
func execute_batch(move: Move, start_time: int) -> ExecutionResult:
	# Execute without individual visual updates
	var move_result = move.execute(context.game_state)
	
	if move_result == Move.MoveResult.SUCCESS:
		context.game_state.end_turn()
		
		var execution_time = Time.get_ticks_msec() - start_time
		var affected_positions = move.get_affected_positions()
		
		# Visual updates will be batched externally
		return ExecutionResult.new(true, move_result, "", execution_time, affected_positions, false, true)
	else:
		var execution_time = Time.get_ticks_msec() - start_time
		return ExecutionResult.new(false, move_result, "Batch execution failed", execution_time)

# Validate move based on execution mode
func validate_move_for_mode(move: Move) -> String:
	# Basic move validation
	if not move:
		return "Move is null"
	
	# Context validation based on mode
	match execution_mode:
		ExecutionMode.IMMEDIATE:
			if not context.game_state:
				return "Game state required for immediate execution"
		
		ExecutionMode.VALIDATED, ExecutionMode.ANIMATED:
			if not context.game_state:
				return "Game state required for validated/animated execution"
			if execution_mode == ExecutionMode.ANIMATED and not context.has_visual_components():
				return "Visual components required for animated execution"
		
		ExecutionMode.BATCH:
			if not context.game_state:
				return "Game state required for batch execution"
	
	return ""

# Animate move execution (placeholder - would integrate with VisualUpdateCoordinator)
func animate_move_execution(move: Move):
	if not context.visual_coordinator:
		return
	
	# Example animation based on move type
	if move is PlacementMove:
		var placement = move as PlacementMove
		context.visual_coordinator.animate_stone_placement(Stone.new(placement.player, placement.stone_type), placement.position)
	elif move is StackMovement:
		# Would animate stack movement
		pass

# Get performance statistics
func get_performance_stats() -> Dictionary:
	return {
		"total_moves": total_moves_executed,
		"total_time_ms": total_execution_time_ms,
		"average_time_ms": average_execution_time,
		"batch_operations": batch_operations,
		"execution_mode": execution_mode
	}

# Reset performance tracking
func reset_performance_stats():
	total_moves_executed = 0
	total_execution_time_ms = 0.0
	batch_operations = 0
	average_execution_time = 0.0

# Configuration methods
func set_animation_enabled(enabled: bool):
	animation_enabled = enabled

func set_animation_speed(speed: float):
	animation_speed = clamp(speed, 0.1, 5.0)

func set_batch_visual_updates(enabled: bool):
	batch_visual_updates = enabled