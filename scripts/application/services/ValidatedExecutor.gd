# Validated execution strategy - executes moves with validation and minimal visuals
# Balances performance with visual feedback for intermediate scenarios
# Suitable for semi-automated gameplay and testing with visual confirmation
class_name ValidatedExecutor
extends IExecutionStrategy

# Performance tracking
var moves_executed: int = 0
var validation_time_ms: float = 0.0
var execution_time_ms: float = 0.0

# Constructor
func _init(p_context: ExecutionContext):
	super(ExecutionMode.VALIDATED, p_context)

# Executes a move with validation and minimal visual updates
func execute_move(move: Move) -> ExecutionResult:
	var start_time = Time.get_ticks_msec()
	
	# Validate context requirements (visual components optional)
	var context_error = validate_context_requirements(false, false)
	if context_error != "":
		return create_error_result(context_error)
	
	# Validate execution capability
	var validation_start = Time.get_ticks_msec()
	var capability_error = validate_execution_capability(move)
	validation_time_ms += Time.get_ticks_msec() - validation_start
	
	if capability_error != "":
		return create_error_result(capability_error, Move.MoveResult.VALIDATION_FAILED)
	
	# Execute the move using observable game state if available
	var execution_start = Time.get_ticks_msec()
	var move_result: Move.MoveResult
	if context.observable_game_state:
		# Use observable game state which handles notifications automatically
		move_result = context.observable_game_state.execute_move(move)
	else:
		# Use direct game state with manual visual updates
		move_result = move.execute(context.game_state)
		if move_result == Move.MoveResult.SUCCESS:
			# Update visuals if available
			var affected_positions = move.get_affected_positions()
			if context.has_visual_components():
				update_visuals_if_available(affected_positions)
			
			# Update UI if available
			update_ui_if_available(move.get_description())
			
			# End turn
			context.game_state.end_turn()
	
	execution_time_ms += Time.get_ticks_msec() - execution_start
	var total_time = Time.get_ticks_msec() - start_time
	
	if move_result == Move.MoveResult.SUCCESS:
		moves_executed += 1
		var affected_positions = move.get_affected_positions()
		return create_success_result(total_time, affected_positions, false)
	else:
		var error_message = get_move_error_message(move, move_result)
		return create_error_result(error_message, move_result)

# Executes multiple moves with validation and optional visual updates
func execute_move_sequence(moves: Array[Move]) -> Array[ExecutionResult]:
	var results: Array[ExecutionResult] = []
	
	for move in moves:
		var result = execute_move(move)
		results.append(result)
		
		# Stop on first failure
		if not result.success:
			break
	
	return results

# Validates execution capability
func validate_execution_capability(move: Move) -> String:
	if not move:
		return "Invalid move object"
	
	if not context or not context.game_state:
		return "Game state required"
	
	return move.validate(context.game_state)

# Gets execution capabilities
func get_capabilities() -> Dictionary:
	return {
		"mode": "VALIDATED",
		"supports_animation": false,
		"supports_batch": true,
		"requires_visuals": false,
		"performance_optimized": true,
		"visual_feedback": true,
		"validation_comprehensive": true
	}

# Gets detailed error message for move execution failure
func get_move_error_message(move: Move, move_result: Move.MoveResult) -> String:
	match move_result:
		Move.MoveResult.VALIDATION_FAILED:
			return "Validation failed: " + move.validate(context.game_state)
		Move.MoveResult.EXECUTION_FAILED:
			return "Execution failed: " + move.get_description()
		Move.MoveResult.UNDO_FAILED:
			return "Undo failed: " + move.get_description()
		_:
			return "Unknown execution error"

# Performance statistics
func get_performance_stats() -> Dictionary:
	return {
		"moves_executed": moves_executed,
		"total_validation_time_ms": validation_time_ms,
		"total_execution_time_ms": execution_time_ms,
		"average_validation_time_ms": validation_time_ms / max(1, moves_executed),
		"average_execution_time_ms": execution_time_ms / max(1, moves_executed)
	}

# Reset performance tracking
func reset_performance_stats():
	moves_executed = 0
	validation_time_ms = 0.0
	execution_time_ms = 0.0

# Cleanup
func cleanup():
	reset_performance_stats()

# Static factory methods
static func create_for_game(game_state: GameState) -> ValidatedExecutor:
	var context = IExecutionStrategy.create_logic_context(game_state)
	return ValidatedExecutor.new(context)

static func create_with_visuals(context: ExecutionContext) -> ValidatedExecutor:
	return ValidatedExecutor.new(context)