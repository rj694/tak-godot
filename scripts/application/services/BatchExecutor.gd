# Batch execution strategy - optimised for executing multiple moves efficiently
# Combines performance benefits of immediate execution with optional visual updates
# Ideal for game analysis, AI training, and replay functionality
class_name BatchExecutor
extends IExecutionStrategy

# Batch execution modes
enum BatchMode {
	IMMEDIATE_ALL,     # Execute all moves immediately without visual updates
	IMMEDIATE_FINAL,   # Execute all moves immediately, update visuals only at the end
	DELAYED_VISUAL,    # Execute moves immediately, batch visual updates
	STEPPED           # Execute moves with controllable stepping
}

# Batch configuration
var batch_mode: BatchMode = BatchMode.IMMEDIATE_FINAL
var visual_update_interval: int = 5  # Update visuals every N moves
var max_batch_size: int = 1000       # Maximum moves per batch
var enable_progress_callbacks: bool = false

# Batch state tracking
var current_batch_size: int = 0
var total_moves_in_batch: int = 0
var successful_moves: int = 0
var failed_moves: int = 0
var batch_start_time: float = 0.0

# Progress tracking
var progress_callback: Callable
var completion_callback: Callable

# Constructor
func _init(p_context: ExecutionContext, p_batch_mode: BatchMode = BatchMode.IMMEDIATE_FINAL):
	super(ExecutionMode.BATCH, p_context)
	batch_mode = p_batch_mode

# Executes a single move (delegates to optimised batch execution)
func execute_move(move: Move) -> ExecutionResult:
	return execute_move_sequence([move])[0]

# Optimised batch execution with configurable visual updates
func execute_move_sequence(moves: Array[Move]) -> Array[ExecutionResult]:
	if moves.is_empty():
		return []
	
	# Validate batch size
	if moves.size() > max_batch_size:
		var error_result = create_error_result("Batch size exceeds maximum (%d > %d)" % [moves.size(), max_batch_size])
		return [error_result]
	
	# Initialise batch state
	initialize_batch(moves.size())
	
	# Execute based on batch mode
	var results: Array[ExecutionResult] = []
	match batch_mode:
		BatchMode.IMMEDIATE_ALL:
			results = execute_immediate_all(moves)
		BatchMode.IMMEDIATE_FINAL:
			results = execute_immediate_final(moves)
		BatchMode.DELAYED_VISUAL:
			results = execute_delayed_visual(moves)
		BatchMode.STEPPED:
			results = execute_stepped(moves)
		_:
			results = execute_immediate_final(moves)  # Default fallback
	
	# Finalize batch
	finalize_batch(results)
	
	return results

# Execute all moves immediately without any visual updates
func execute_immediate_all(moves: Array[Move]) -> Array[ExecutionResult]:
	var results: Array[ExecutionResult] = []
	var immediate_executor = ImmediateExecutor.create_for_analysis(context.game_state)
	
	for i in range(moves.size()):
		var move = moves[i]
		var result = immediate_executor.execute_move(move)
		results.append(result)
		
		# Update progress
		update_batch_progress(i + 1, result.success)
		
		# Stop on failure
		if not result.success:
			break
	
	return results

# Execute all moves immediately, update visuals only at the end
func execute_immediate_final(moves: Array[Move]) -> Array[ExecutionResult]:
	var results: Array[ExecutionResult] = []
	var immediate_executor = ImmediateExecutor.create_for_analysis(context.game_state)
	var all_affected_positions: Array[Vector2i] = []
	
	for i in range(moves.size()):
		var move = moves[i]
		var result = immediate_executor.execute_move(move)
		results.append(result)
		
		if result.success:
			# Collect affected positions for final visual update
			all_affected_positions.append_array(result.affected_positions)
		
		# Update progress
		update_batch_progress(i + 1, result.success)
		
		# Stop on failure
		if not result.success:
			break
	
	# Update visuals once at the end
	if successful_moves > 0 and context.has_visual_components():
		update_visuals_batch(all_affected_positions)
		update_ui_if_available("Batch executed %d moves" % successful_moves)
	
	return results

# Execute moves immediately with periodic visual updates
func execute_delayed_visual(moves: Array[Move]) -> Array[ExecutionResult]:
	var results: Array[ExecutionResult] = []
	var immediate_executor = ImmediateExecutor.create_for_analysis(context.game_state)
	var pending_visual_updates: Array[Vector2i] = []
	
	for i in range(moves.size()):
		var move = moves[i]
		var result = immediate_executor.execute_move(move)
		results.append(result)
		
		if result.success:
			pending_visual_updates.append_array(result.affected_positions)
			
			# Update visuals periodically
			if (i + 1) % visual_update_interval == 0 or i == moves.size() - 1:
				if context.has_visual_components():
					update_visuals_batch(pending_visual_updates)
					pending_visual_updates.clear()
		
		# Update progress
		update_batch_progress(i + 1, result.success)
		
		# Stop on failure
		if not result.success:
			break
	
	return results

# Execute moves with controllable stepping (for debugging/analysis)
func execute_stepped(moves: Array[Move]) -> Array[ExecutionResult]:
	var results: Array[ExecutionResult] = []
	var immediate_executor = ImmediateExecutor.create_for_analysis(context.game_state)
	
	for i in range(moves.size()):
		var move = moves[i]
		
		# Allow step-by-step execution control
		if enable_progress_callbacks and progress_callback.is_valid():
			var should_continue = progress_callback.call(i, move, results)
			if not should_continue:
				break
		
		var result = immediate_executor.execute_move(move)
		results.append(result)
		
		# Update visuals after each move in stepped mode
		if result.success and context.has_visual_components():
			update_visuals_if_available(result.affected_positions)
		
		# Update progress
		update_batch_progress(i + 1, result.success)
		
		# Stop on failure
		if not result.success:
			break
	
	return results

# Batch visual update optimization
func update_visuals_batch(affected_positions: Array[Vector2i]):
	if not context.has_visual_components():
		return
	
	# Remove duplicates for efficiency
	var unique_positions = remove_duplicate_positions(affected_positions)
	
	# Update visuals for all affected positions
	for position in unique_positions:
		var square_visual = context.board_visual.get_square_visual(position.x, position.y)
		if square_visual:
			square_visual.rebuild_visuals_from_board_data()
	
	# Update reserves
	update_reserves_if_available()

# Remove duplicate positions for optimization
func remove_duplicate_positions(positions: Array[Vector2i]) -> Array[Vector2i]:
	var unique: Array[Vector2i] = []
	var seen: Dictionary = {}
	
	for pos in positions:
		var key = "%d,%d" % [pos.x, pos.y]
		if not seen.has(key):
			seen[key] = true
			unique.append(pos)
	
	return unique

# Batch state management
func initialize_batch(move_count: int):
	current_batch_size = move_count
	total_moves_in_batch = move_count
	successful_moves = 0
	failed_moves = 0
	batch_start_time = Time.get_ticks_msec()
	
	print("BatchExecutor: Starting batch of %d moves (mode: %s)" % [move_count, BatchMode.keys()[batch_mode]])

func update_batch_progress(moves_processed: int, last_move_success: bool):
	if last_move_success:
		successful_moves += 1
	else:
		failed_moves += 1
	
	# Call progress callback if enabled
	if enable_progress_callbacks and progress_callback.is_valid():
		var progress_data = {
			"moves_processed": moves_processed,
			"total_moves": total_moves_in_batch,
			"successful_moves": successful_moves,
			"failed_moves": failed_moves,
			"progress_percent": (moves_processed * 100.0) / total_moves_in_batch
		}
		progress_callback.call(progress_data)

func finalize_batch(results: Array[ExecutionResult]):
	var batch_time = Time.get_ticks_msec() - batch_start_time
	var avg_time_per_move = batch_time / max(1, successful_moves)
	
	print("BatchExecutor: Completed batch - %d/%d successful in %.2fms (avg: %.2fms per move)" % [
		successful_moves,
		total_moves_in_batch,
		batch_time,
		avg_time_per_move
	])
	
	# Call completion callback if enabled
	if enable_progress_callbacks and completion_callback.is_valid():
		var completion_data = {
			"total_moves": total_moves_in_batch,
			"successful_moves": successful_moves,
			"failed_moves": failed_moves,
			"total_time_ms": batch_time,
			"average_time_per_move_ms": avg_time_per_move,
			"moves_per_second": successful_moves / max(0.001, batch_time / 1000.0)
		}
		completion_callback.call(completion_data)

# Validates execution capability
func validate_execution_capability(move: Move) -> String:
	if not move:
		return "Invalid move object"
	
	# Batch executor requirements depend on batch mode
	match batch_mode:
		BatchMode.IMMEDIATE_ALL:
			# Only needs game state
			if not context or not context.game_state:
				return "Game state required"
		BatchMode.STEPPED, BatchMode.DELAYED_VISUAL, BatchMode.IMMEDIATE_FINAL:
			# May need visual components
			if context.has_visual_components():
				return validate_context_requirements(true, false)
			else:
				return validate_context_requirements(false, false)
	
	return move.validate(context.game_state)

# Gets execution capabilities
func get_capabilities() -> Dictionary:
	return {
		"mode": "BATCH",
		"supports_animation": false,
		"supports_batch": true,
		"requires_visuals": batch_mode != BatchMode.IMMEDIATE_ALL,
		"performance_optimized": true,
		"batch_mode": BatchMode.keys()[batch_mode],
		"max_batch_size": max_batch_size,
		"visual_update_interval": visual_update_interval
	}

# Configuration methods
func set_batch_mode(mode: BatchMode):
	batch_mode = mode

func set_visual_update_interval(interval: int):
	visual_update_interval = max(1, interval)

func set_max_batch_size(size: int):
	max_batch_size = max(1, size)

func set_progress_callback(callback: Callable):
	progress_callback = callback
	enable_progress_callbacks = callback.is_valid()

func set_completion_callback(callback: Callable):
	completion_callback = callback

# Cleanup
func cleanup():
	progress_callback = Callable()
	completion_callback = Callable()
	enable_progress_callbacks = false

# Specialized batch operations

# Execute all legal moves for analysis
func execute_all_legal_moves() -> Array[ExecutionResult]:
	var immediate_executor = ImmediateExecutor.create_for_analysis(context.game_state)
	var legal_moves = immediate_executor.get_all_legal_moves()
	
	print("BatchExecutor: Executing all %d legal moves for analysis" % legal_moves.size())
	return execute_move_sequence(legal_moves)

# Execute move sequence from string notation (for replay)
func execute_move_sequence_from_notation(move_notation: Array[String]) -> Array[ExecutionResult]:
	# This would parse move notation and convert to Move objects
	# For now, return empty result
	print("BatchExecutor: Move notation parsing not yet implemented")
	return []

# Execute moves with undo capability (for analysis)
func execute_moves_with_undo(moves: Array[Move]) -> Dictionary:
	var results = execute_move_sequence(moves)
	var undo_results: Array[ExecutionResult] = []
	
	# Undo all successful moves in reverse order
	var successful_moves_to_undo: Array[Move] = []
	for i in range(results.size()):
		if results[i].success:
			successful_moves_to_undo.append(moves[i])
	
	# Undo in reverse order
	successful_moves_to_undo.reverse()
	for move in successful_moves_to_undo:
		var undo_result = move.undo(context.game_state)
		var execution_result = ExecutionResult.new(
			undo_result == Move.MoveResult.SUCCESS,
			undo_result,
			"",
			0.0,
			"BATCH_UNDO"
		)
		undo_results.append(execution_result)
	
	return {
		"execution_results": results,
		"undo_results": undo_results,
		"net_changes": results.size() - undo_results.size()
	}

# Static factory methods

# Creates batch executor for game analysis
static func create_for_analysis(game_state: GameState, mode: BatchMode = BatchMode.IMMEDIATE_ALL) -> BatchExecutor:
	var context = IExecutionStrategy.create_logic_context(game_state)
	return BatchExecutor.new(context, mode)

# Creates batch executor with visual updates
static func create_with_visuals(context: ExecutionContext, mode: BatchMode = BatchMode.IMMEDIATE_FINAL) -> BatchExecutor:
	return BatchExecutor.new(context, mode)

# Creates batch executor for testing with progress tracking
static func create_for_testing(game_state: GameState, progress_callback: Callable = Callable()) -> BatchExecutor:
	var context = IExecutionStrategy.create_logic_context(game_state)
	var executor = BatchExecutor.new(context, BatchMode.STEPPED)
	if progress_callback.is_valid():
		executor.set_progress_callback(progress_callback)
	return executor