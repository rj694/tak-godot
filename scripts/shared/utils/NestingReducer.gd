# Nesting Reducer - Utility patterns for reducing code nesting
# Demonstrates best practices for flattening nested code
class_name NestingReducer
extends RefCounted

# Example: Refactored movement validation with early returns
static func validate_movement_simplified(params: MoveParams, context: ValidationContext) -> TakException:
	# Early return guards
	if not params:
		return ValidationException.invalid_input("params", null, "Move parameters required")
	
	if not context:
		return ValidationException.invalid_input("context", null, "Validation context required")
	
	if context.is_game_over:
		return StateException.game_already_over(context.current_player, GameState.EndCondition.NONE)
	
	# Extract to method for complex validation
	var position_error = _validate_position(params.position, context.board_size)
	if position_error:
		return position_error
	
	# Use match for type-specific validation
	match params.move_type:
		MoveParams.MoveType.PLACEMENT:
			return _validate_placement_move(params, context)
		MoveParams.MoveType.STACK_MOVEMENT:
			return _validate_stack_movement(params, context)
		_:
			return ValidationException.invalid_input("move_type", params.move_type)
	
# Extract complex conditions to named methods
static func _validate_position(pos: Vector2i, board_size: int) -> TakException:
	if not GuardClauses.validate_position(pos, board_size):
		return ValidationException.invalid_position(pos, board_size)
	return null

static func _validate_placement_move(params: MoveParams, context: ValidationContext) -> TakException:
	# Early returns for each validation
	if not context.has_stones_available(params.player, params.stone_type):
		return PlacementException.no_stones_available(params.position, params.stone_type)
	
	if context.is_opening_phase and params.stone_type != Stone.Type.FLAT:
		return PlacementException.opening_restriction(params.position, params.stone_type)
	
	return null

static func _validate_stack_movement(params: MoveParams, context: ValidationContext) -> TakException:
	# Early returns for movement validation
	if params.stone_count <= 0:
		return MovementException.invalid_source(params.source, "No stones to move")
	
	if params.stone_count > context.carry_limit:
		return MovementException.carry_limit_exceeded(params.source, params.stone_count, context.carry_limit)
	
	if not _is_orthogonal_movement(params.source, params.destination):
		return MovementException.not_orthogonal(params.source, params.destination)
	
	return null

static func _is_orthogonal_movement(from: Vector2i, to: Vector2i) -> bool:
	var diff = to - from
	return (diff.x == 0) != (diff.y == 0)  # XOR - either x or y is 0, but not both

# Pattern: Extract nested loops to separate methods
static func process_board_positions_flat(board: Board, processor: Callable):
	for x in range(board.size):
		for y in range(board.size):
			_process_single_position(board, Vector2i(x, y), processor)

static func _process_single_position(board: Board, pos: Vector2i, processor: Callable):
	var square = board.get_square(pos.x, pos.y)
	if not square:
		return
	processor.call(square, pos)

# Pattern: Replace nested if-else with lookup table
static func get_stone_height_optimized(stone_type: Stone.Type) -> float:
	const HEIGHT_LOOKUP = {
		Stone.Type.FLAT: 0.1,
		Stone.Type.STANDING: 0.8,
		Stone.Type.CAPSTONE: 0.3
	}
	return HEIGHT_LOOKUP.get(stone_type, 0.1)

# Pattern: Use guard clauses for complex validation
static func can_place_stone_flat(board: Board, pos: Vector2i, stone: Stone) -> bool:
	# Guard clauses instead of nested ifs
	if not board:
		return false
	
	if not GuardClauses.validate_position(pos, board.size):
		return false
	
	var square = board.get_square(pos.x, pos.y)
	if not square:
		return false
	
	if square.is_empty():
		return true
	
	var top_stone = square.get_top_stone()
	if not top_stone:
		return false
	
	# Final validation
	return _can_stack_on_top(stone, top_stone)

static func _can_stack_on_top(placing: Stone, existing: Stone) -> bool:
	# Simple conditions without nesting
	if existing.type == Stone.Type.CAPSTONE:
		return false
	
	if existing.type == Stone.Type.STANDING:
		return placing.type == Stone.Type.CAPSTONE
	
	return true

# Pattern: Chain operations with error handling
static func execute_move_chain(moves: Array[Move], game_state: GameState) -> TakException:
	for move in moves:
		var error = _execute_single_move(move, game_state)
		if error:
			return error
	return null

static func _execute_single_move(move: Move, game_state: GameState) -> TakException:
	# Validate first
	var validation_error = move.validate(game_state)
	if validation_error:
		return validation_error
	
	# Execute
	var execution_error = move.execute(game_state)
	if execution_error:
		return execution_error
	
	return null

# Pattern: Extract complex boolean expressions
static func is_valid_game_state(game_state: GameState) -> bool:
	return _has_valid_board(game_state) and \
	       _has_valid_players(game_state) and \
	       _has_valid_inventory(game_state)

static func _has_valid_board(game_state: GameState) -> bool:
	return game_state.board != null and game_state.board.size >= 3

static func _has_valid_players(game_state: GameState) -> bool:
	return game_state.get_current_player() >= 0

static func _has_valid_inventory(game_state: GameState) -> bool:
	var white_inv = game_state.get_inventory(Stone.Player.WHITE)
	var black_inv = game_state.get_inventory(Stone.Player.BLACK)
	return white_inv["flats"] >= 0 and black_inv["flats"] >= 0