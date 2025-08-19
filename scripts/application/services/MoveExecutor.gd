# Pure logical move executor - executes moves without visual dependencies
# Enables fast batch operations and game analysis
# Follows Command Pattern for consistent move execution interface
class_name MoveExecutor
extends RefCounted

# Execution modes for different game scenarios
enum ExecutionMode {
	IMMEDIATE,    # Execute instantly without any delays
	VALIDATED,    # Execute with validation but no visuals
	DRY_RUN      # Validate only, don't execute
}

# Execution result with detailed feedback
class ExecutionResult:
	var success: bool
	var move_result: Move.MoveResult
	var error_message: String
	var execution_time_ms: float
	var affected_positions: Array[Vector2i]
	
	func _init(p_success: bool, p_move_result: Move.MoveResult, p_error: String = "", p_time: float = 0.0, p_positions: Array[Vector2i] = []):
		success = p_success
		move_result = p_move_result
		error_message = p_error
		execution_time_ms = p_time
		affected_positions = p_positions

# Core properties
var game_state: GameState
var execution_mode: ExecutionMode
var move_history: Array[Move] = []
var enable_logging: bool = false

# Performance tracking
var total_moves_executed: int = 0
var total_execution_time_ms: float = 0.0

# Constructor
func _init(p_game_state: GameState, p_mode: ExecutionMode = ExecutionMode.VALIDATED):
	game_state = p_game_state
	execution_mode = p_mode

# Main execution method - executes a single move
func execute_move(move: Move) -> ExecutionResult:
	if not move or not game_state:
		return ExecutionResult.new(false, Move.MoveResult.EXECUTION_FAILED, "Invalid move or game state")
	
	var start_time = Time.get_ticks_msec()
	
	# Dry run mode - validation only
	if execution_mode == ExecutionMode.DRY_RUN:
		var validation_error = move.validate(game_state)
		var is_valid = validation_error == ""
		var result_type = Move.MoveResult.SUCCESS if is_valid else Move.MoveResult.VALIDATION_FAILED
		return ExecutionResult.new(is_valid, result_type, validation_error, 0.0, move.get_affected_positions())
	
	# Execute the move
	var move_result = move.execute(game_state)
	var success = move_result == Move.MoveResult.SUCCESS
	var error_message = ""
	
	if not success:
		match move_result:
			Move.MoveResult.VALIDATION_FAILED:
				error_message = move.validate(game_state)
			Move.MoveResult.EXECUTION_FAILED:
				error_message = "Move execution failed"
			_:
				error_message = "Unknown execution error"
	
	# Track performance
	var execution_time = Time.get_ticks_msec() - start_time
	total_execution_time_ms += execution_time
	
	if success:
		total_moves_executed += 1
		move_history.append(move)
		
		# Log move if enabled
		if enable_logging:
			print("MoveExecutor: Executed %s in %.2fms" % [move.get_description(), execution_time])
	
	return ExecutionResult.new(success, move_result, error_message, execution_time, move.get_affected_positions())

# Executes multiple moves in sequence
func execute_move_sequence(moves: Array[Move]) -> Array[ExecutionResult]:
	var results: Array[ExecutionResult] = []
	
	for move in moves:
		var result = execute_move(move)
		results.append(result)
		
		# Stop on first failure unless in dry run mode
		if not result.success and execution_mode != ExecutionMode.DRY_RUN:
			break
	
	return results

# Executes a move and automatically ends the turn
func execute_move_and_end_turn(move: Move) -> ExecutionResult:
	var result = execute_move(move)
	
	if result.success and execution_mode != ExecutionMode.DRY_RUN:
		game_state.end_turn()
		
		if enable_logging:
			print("MoveExecutor: Turn ended, now %s's turn" % Stone.Player.keys()[game_state.get_current_player()])
	
	return result

# Undoes the last executed move
func undo_last_move() -> ExecutionResult:
	if move_history.is_empty():
		return ExecutionResult.new(false, Move.MoveResult.UNDO_FAILED, "No moves to undo")
	
	var last_move = move_history.pop_back()
	var start_time = Time.get_ticks_msec()
	
	var undo_result = last_move.undo(game_state)
	var success = undo_result == Move.MoveResult.SUCCESS
	var error_message = "Undo failed" if not success else ""
	
	var execution_time = Time.get_ticks_msec() - start_time
	
	if success and enable_logging:
		print("MoveExecutor: Undid %s in %.2fms" % [last_move.get_description(), execution_time])
	
	return ExecutionResult.new(success, undo_result, error_message, execution_time, last_move.get_affected_positions())

# Undoes multiple moves in reverse order
func undo_moves(count: int) -> Array[ExecutionResult]:
	var results: Array[ExecutionResult] = []
	
	for i in range(count):
		var result = undo_last_move()
		results.append(result)
		
		if not result.success:
			break
	
	return results

# Validates a move without executing it
func validate_move(move: Move) -> String:
	if not move:
		return "Invalid move"
	
	return move.validate(game_state)

# Validates multiple moves
func validate_move_sequence(moves: Array[Move]) -> Array[String]:
	var errors: Array[String] = []
	
	# Create a temporary executor in dry run mode
	var temp_executor = MoveExecutor.new(game_state, ExecutionMode.DRY_RUN)
	
	for move in moves:
		var result = temp_executor.execute_move(move)
		errors.append(result.error_message)
	
	return errors

# Simulates a move sequence without modifying game state
func simulate_moves(moves: Array[Move]) -> Array[ExecutionResult]:
	# Create a deep copy of game state for simulation
	# Note: This would require implementing game state serialization/deserialization
	# For now, we use dry run mode on the original state
	var temp_executor = MoveExecutor.new(game_state, ExecutionMode.DRY_RUN)
	return temp_executor.execute_move_sequence(moves)

# Gets all legal moves for the current player
func get_legal_moves() -> Array[Move]:
	var legal_moves: Array[Move] = []
	var current_player = game_state.get_current_player()
	
	# Get all legal placement moves
	var placement_moves = get_legal_placements(current_player)
	legal_moves.append_array(placement_moves)
	
	# Get all legal movement moves (if not in opening phase)
	if not game_state.is_opening_turn():
		var movement_moves = get_legal_movements(current_player)
		legal_moves.append_array(movement_moves)
	
	return legal_moves

# Gets all legal placement moves for a player
func get_legal_placements(player: Stone.Player) -> Array[Move]:
	var placements: Array[Move] = []
	
	# Test all stone types the player can use
	var stone_types: Array[Stone.Type] = []
	
	if game_state.can_use_stone(player, Stone.Type.FLAT):
		stone_types.append(Stone.Type.FLAT)
		# Only add standing stones if not in opening phase
		if not game_state.is_opening_turn():
			stone_types.append(Stone.Type.STANDING)
	
	if game_state.can_use_stone(player, Stone.Type.CAPSTONE) and not game_state.is_opening_turn():
		stone_types.append(Stone.Type.CAPSTONE)
	
	# Test each position and stone type combination
	for stone_type in stone_types:
		var valid_positions = PlacementMove.get_valid_placements(game_state, player, stone_type)
		for position in valid_positions:
			placements.append(PlacementMove.new(position, stone_type, player))
	
	return placements

# Gets all legal movement moves for a player
func get_legal_movements(player: Stone.Player) -> Array[Move]:
	var movements: Array[Move] = []
	var board = game_state.board
	
	# Find all squares controlled by this player
	for y in range(board.size):
		for x in range(board.size):
			var source_pos = Vector2i(x, y)
			var source_square = board.get_square(x, y)
			
			if source_square.is_empty() or source_square.get_controlling_player() != player:
				continue
			
			# Get all valid movements from this source
			var source_movements = StackMovement.get_valid_movements(game_state, source_pos, player)
			movements.append_array(source_movements)
	
	return movements

# Performance and statistics methods

# Gets execution statistics
func get_statistics() -> Dictionary:
	return {
		"total_moves_executed": total_moves_executed,
		"total_execution_time_ms": total_execution_time_ms,
		"average_execution_time_ms": total_execution_time_ms / max(1, total_moves_executed),
		"moves_in_history": move_history.size(),
		"current_player": Stone.Player.keys()[game_state.get_current_player()],
		"turn_number": game_state.get_turn_number(),
		"game_over": game_state.is_game_over()
	}

# Resets performance tracking
func reset_statistics():
	total_moves_executed = 0
	total_execution_time_ms = 0.0

# Clears move history
func clear_history():
	move_history.clear()

# Configuration methods

# Sets execution mode
func set_execution_mode(mode: ExecutionMode):
	execution_mode = mode

# Enables/disables move logging
func set_logging_enabled(enabled: bool):
	enable_logging = enabled

# Gets current execution mode
func get_execution_mode() -> ExecutionMode:
	return execution_mode

# Factory methods for different execution scenarios

# Creates an executor for batch operations (immediate execution)
static func create_for_cpu_game(game_state: GameState) -> MoveExecutor:
	var executor = MoveExecutor.new(game_state, ExecutionMode.IMMEDIATE)
	executor.set_logging_enabled(true)
	return executor

# Creates an executor for move validation only
static func create_validator(game_state: GameState) -> MoveExecutor:
	return MoveExecutor.new(game_state, ExecutionMode.DRY_RUN)

# Creates an executor for analysis and testing
static func create_for_analysis(game_state: GameState) -> MoveExecutor:
	var executor = MoveExecutor.new(game_state, ExecutionMode.VALIDATED)
	executor.set_logging_enabled(true)
	return executor

# Utility methods for common operations

# Executes a placement move by position and stone type
func execute_placement(position: Vector2i, stone_type: Stone.Type) -> ExecutionResult:
	var move = PlacementMove.new(position, stone_type, game_state.get_current_player())
	return execute_move_and_end_turn(move)

# Executes a simple movement by source and target
func execute_movement(source: Vector2i, target: Vector2i, stone_count: int = 1) -> ExecutionResult:
	var move = StackMovement.new(source, target, stone_count, game_state.get_current_player())
	return execute_move_and_end_turn(move)

# Checks if a move is legal
func is_move_legal(move: Move) -> bool:
	return validate_move(move) == ""

# Gets the number of legal moves available
func get_legal_move_count() -> int:
	return get_legal_moves().size()

# Checks if the current player has any legal moves
func has_legal_moves() -> bool:
	return get_legal_move_count() > 0