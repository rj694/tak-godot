# Immediate execution strategy - executes moves instantly without visual animation
# Optimised for batch operations and high-performance scenarios
# Completely decoupled from visual system for maximum speed
class_name ImmediateExecutor
extends IExecutionStrategy

# Performance tracking
var moves_executed: int = 0
var total_execution_time_ms: float = 0.0

# Constructor
func _init(p_context: ExecutionContext):
	super(ExecutionMode.IMMEDIATE, p_context)

# Executes a move immediately without any visual updates
func execute_move(move: Move) -> ExecutionResult:
	var start_time = Time.get_ticks_msec()
	
	# Validate context requirements (minimal - only needs game state)
	var context_error = validate_context_requirements(false, false)
	if context_error != "":
		return create_error_result(context_error)
	
	# Validate execution capability
	var capability_error = validate_execution_capability(move)
	if capability_error != "":
		return create_error_result(capability_error)
	
	# Execute the move using observable game state if available, otherwise pure game logic
	var move_result: Move.MoveResult
	if context.observable_game_state:
		# Use observable game state which handles notifications automatically
		move_result = context.observable_game_state.execute_move(move)
	else:
		# Use direct game state
		move_result = move.execute(context.game_state)
		if move_result == Move.MoveResult.SUCCESS:
			context.game_state.end_turn()
	
	var execution_time = Time.get_ticks_msec() - start_time
	
	# Track performance
	total_execution_time_ms += execution_time
	
	if move_result == Move.MoveResult.SUCCESS:
		moves_executed += 1
		
		# Create success result with affected positions for potential visual updates
		var affected_positions = move.get_affected_positions()
		return create_success_result(execution_time, affected_positions, true)
	else:
		# Handle execution failure
		var error_message = get_move_error_message(move, move_result)
		return create_error_result(error_message, move_result)

# Optimised batch execution for multiple moves
func execute_move_sequence(moves: Array[Move]) -> Array[ExecutionResult]:
	var results: Array[ExecutionResult] = []
	var batch_start_time = Time.get_ticks_msec()
	
	# Validate all moves first in batch mode for efficiency
	var validation_errors = validate_move_batch(moves)
	if validation_errors.size() > 0:
		# Return early validation results
		for i in range(moves.size()):
			var error = validation_errors[i] if i < validation_errors.size() else ""
			if error != "":
				results.append(create_error_result(error, Move.MoveResult.VALIDATION_FAILED))
			else:
				results.append(create_success_result(0.0))
		return results
	
	# Execute all moves in sequence
	var successful_moves = 0
	for move in moves:
		var result = execute_move(move)
		results.append(result)
		
		if result.success:
			successful_moves += 1
		else:
			# Stop on first failure in batch mode
			break
	
	var total_batch_time = Time.get_ticks_msec() - batch_start_time
	
	print("ImmediateExecutor: Batch executed %d/%d moves in %.2fms (avg: %.2fms per move)" % [
		successful_moves,
		moves.size(),
		total_batch_time,
		total_batch_time / max(1, successful_moves)
	])
	
	return results

# Validates that this strategy can execute the given move
func validate_execution_capability(move: Move) -> String:
	if not move:
		return "Invalid move object"
	
	# Immediate execution only requires game state - no visual dependencies
	if not context or not context.game_state:
		return "Game state required for immediate execution"
	
	# Check if move can be validated (uses existing game logic)
	var validation_error = move.validate(context.game_state)
	return validation_error

# Gets execution capabilities
func get_capabilities() -> Dictionary:
	return {
		"mode": "IMMEDIATE",
		"supports_animation": false,
		"supports_batch": true,
		"requires_visuals": false,
		"performance_optimized": true,
		"max_throughput": true,
		"cpu_friendly": true
	}

# Batch validation for efficiency
func validate_move_batch(moves: Array[Move]) -> Array[String]:
	var errors: Array[String] = []
	
	for move in moves:
		var error = validate_execution_capability(move)
		errors.append(error)
	
	return errors

# Gets detailed error message for move execution failure
func get_move_error_message(move: Move, move_result: Move.MoveResult) -> String:
	match move_result:
		Move.MoveResult.VALIDATION_FAILED:
			return "Move validation failed: " + move.validate(context.game_state)
		Move.MoveResult.EXECUTION_FAILED:
			return "Move execution failed: " + move.get_description()
		Move.MoveResult.UNDO_FAILED:
			return "Move undo failed: " + move.get_description()
		_:
			return "Unknown move execution error"

# Performance monitoring
func get_performance_stats() -> Dictionary:
	return {
		"moves_executed": moves_executed,
		"total_execution_time_ms": total_execution_time_ms,
		"average_execution_time_ms": total_execution_time_ms / max(1, moves_executed),
		"moves_per_second": moves_executed / max(0.001, total_execution_time_ms / 1000.0)
	}

# Reset performance tracking
func reset_performance_stats():
	moves_executed = 0
	total_execution_time_ms = 0.0

# Cleanup - immediate executor has minimal cleanup needs
func cleanup():
	reset_performance_stats()

# Utility methods for batch operations

# Executes a placement move immediately
func execute_placement_immediate(position: Vector2i, stone_type: Stone.Type, player: Stone.Player) -> ExecutionResult:
	var placement = PlacementMove.new(position, stone_type, player)
	return execute_move(placement)

# Executes a movement move immediately
func execute_movement_immediate(source: Vector2i, target: Vector2i, stone_count: int, player: Stone.Player) -> ExecutionResult:
	var movement = StackMovement.new(source, target, stone_count, player)
	return execute_move(movement)

# Executes all legal moves for analysis (useful for AI)
func execute_all_legal_moves() -> Array[ExecutionResult]:
	var legal_moves = get_all_legal_moves()
	return execute_move_sequence(legal_moves)

# Gets all legal moves for current player
func get_all_legal_moves() -> Array[Move]:
	var moves: Array[Move] = []
	var current_player = context.game_state.get_current_player()
	
	# Get placement moves
	var placement_moves = get_legal_placements(current_player)
	moves.append_array(placement_moves)
	
	# Get movement moves (if not in opening phase)
	if not context.game_state.is_opening_turn():
		var movement_moves = get_legal_movements(current_player)
		moves.append_array(movement_moves)
	
	return moves

# Gets all legal placement moves
func get_legal_placements(player: Stone.Player) -> Array[Move]:
	var placements: Array[Move] = []
	var board = context.game_state.board
	
	# Available stone types
	var stone_types: Array[Stone.Type] = []
	if context.game_state.can_use_stone(player, Stone.Type.FLAT):
		stone_types.append(Stone.Type.FLAT)
		if not context.game_state.is_opening_turn():
			stone_types.append(Stone.Type.STANDING)
	
	if context.game_state.can_use_stone(player, Stone.Type.CAPSTONE) and not context.game_state.is_opening_turn():
		stone_types.append(Stone.Type.CAPSTONE)
	
	# Test each position and stone type
	for y in range(board.size):
		for x in range(board.size):
			var position = Vector2i(x, y)
			for stone_type in stone_types:
				var placement = PlacementMove.new(position, stone_type, player)
				if placement.validate(context.game_state) == "":
					placements.append(placement)
	
	return placements

# Gets all legal movement moves
func get_legal_movements(player: Stone.Player) -> Array[Move]:
	var movements: Array[Move] = []
	var board = context.game_state.board
	
	# Find controlled squares
	for y in range(board.size):
		for x in range(board.size):
			var source_pos = Vector2i(x, y)
			var source_square = board.get_square(x, y)
			
			if source_square.is_empty() or source_square.get_controlling_player() != player:
				continue
			
			# Test different stone counts and directions
			var max_stones = context.game_state.get_max_moveable_stones(source_pos)
			var directions = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
			
			for stone_count in range(1, max_stones + 1):
				for direction in directions:
					var target_pos = source_pos + direction
					if board.is_valid_position(target_pos.x, target_pos.y):
						var movement = StackMovement.new(source_pos, target_pos, stone_count, player)
						if movement.validate(context.game_state) == "":
							movements.append(movement)
	
	return movements

# Batch operation utilities

# Executes a random legal move (for testing/analysis)
func execute_random_legal_move() -> ExecutionResult:
	var legal_moves = get_all_legal_moves()
	
	if legal_moves.is_empty():
		return create_error_result("No legal moves available")
	
	var random_move = legal_moves[randi() % legal_moves.size()]
	return execute_move(random_move)

# Simulates a move without actually executing it (dry run)
func simulate_move(move: Move) -> ExecutionResult:
	# For immediate executor, we use the existing validation
	var validation_error = move.validate(context.game_state)
	
	if validation_error == "":
		return create_success_result(0.0, move.get_affected_positions())
	else:
		return create_error_result(validation_error, Move.MoveResult.VALIDATION_FAILED)

# Static factory methods

# Creates immediate executor for batch operations
static func create_for_cpu_game(game_state: GameState) -> ImmediateExecutor:
	var context = IExecutionStrategy.create_logic_context(game_state)
	return ImmediateExecutor.new(context)

# Creates immediate executor for game analysis
static func create_for_analysis(game_state: GameState) -> ImmediateExecutor:
	var context = IExecutionStrategy.create_logic_context(game_state)
	return ImmediateExecutor.new(context)

# Creates immediate executor for testing
static func create_for_testing(game_state: GameState) -> ImmediateExecutor:
	var context = IExecutionStrategy.create_logic_context(game_state)
	var executor = ImmediateExecutor.new(context)
	executor.reset_performance_stats()  # Start with clean stats for testing
	return executor