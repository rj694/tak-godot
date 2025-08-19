# Move Processor - Unified move execution service
# Replaces 7+ overengineered executors with single focused service
# Coordinates between domain entities for clean move processing
class_name MoveProcessor
extends RefCounted

# Domain entities
var core_game_state: CoreGameState
var game_inventory: GameInventory
var game_history: GameHistory
var rule_validator: RuleValidator
var win_condition_checker: WinConditionChecker
var board: Board

# Move processing results
class MoveResult:
	var success: bool
	var error_message: String
	var move_executed: Move
	var game_ended: bool
	var winning_player: Stone.Player
	var end_condition: CoreGameState.EndCondition
	var execution_time_ms: float
	
	func _init(p_success: bool = false, p_error: String = ""):
		success = p_success
		error_message = p_error
		move_executed = null
		game_ended = false
		winning_player = Stone.Player.WHITE
		end_condition = CoreGameState.EndCondition.NONE
		execution_time_ms = 0.0

# Constructor - requires all domain entities
func _init(p_core_state: CoreGameState, p_inventory: GameInventory, p_history: GameHistory, p_validator: RuleValidator, p_win_checker: WinConditionChecker, p_board: Board):
	core_game_state = p_core_state
	game_inventory = p_inventory
	game_history = p_history
	rule_validator = p_validator
	win_condition_checker = p_win_checker
	board = p_board

# Main move processing entry point
func process_move(move: Move) -> MoveResult:
	var start_time = Time.get_ticks_msec()
	
	# Validate move
	var validation_error = rule_validator.validate_move_with_context(move, core_game_state, game_inventory)
	if validation_error != "":
		var result = MoveResult.new(false, validation_error)
		result.execution_time_ms = Time.get_ticks_msec() - start_time
		return result
	
	# Execute move
	var execution_success = execute_move_internal(move)
	if not execution_success:
		var result = MoveResult.new(false, "Move execution failed")
		result.execution_time_ms = Time.get_ticks_msec() - start_time
		return result
	
	# Record move in history
	game_history.record_move(move)
	
	# Update game state and check for win conditions
	core_game_state.end_turn()
	var win_result = check_and_handle_win_conditions()
	
	# Update tracking systems
	update_tracking_systems()
	
	# Create success result
	var result = MoveResult.new(true, "")
	result.move_executed = move
	result.game_ended = win_result.has_winner
	result.winning_player = win_result.winner
	result.end_condition = win_result.condition
	result.execution_time_ms = Time.get_ticks_msec() - start_time
	
	return result

# Process stone placement
func process_placement(position: Vector2i, stone_type: Stone.Type) -> MoveResult:
	# Create placement move
	var stone_owner = core_game_state.get_placement_stone_owner()
	var placement_move = PlacementMove.new(position, stone_type, core_game_state.get_current_player())
	
	return process_move(placement_move)

# Process stack movement
func process_movement(source_position: Vector2i, movement_data: Dictionary) -> MoveResult:
	# Create stack movement from data
	var stack_movement = create_stack_movement_from_data(source_position, movement_data)
	
	return process_move(stack_movement)

# Execute move against board and update inventories
func execute_move_internal(move: Move) -> bool:
	# Set turn type
	match move.move_type:
		Move.MoveType.PLACEMENT:
			core_game_state.set_turn_type(CoreGameState.TurnType.PLACE)
		Move.MoveType.MOVEMENT:
			core_game_state.set_turn_type(CoreGameState.TurnType.MOVE)
	
	# Execute based on move type
	if move is PlacementMove:
		return execute_placement_move(move as PlacementMove)
	elif move is StackMovement:
		return execute_stack_movement(move as StackMovement)
	
	return false

# Execute placement move
func execute_placement_move(placement: PlacementMove) -> bool:
	# Get board square and place stone
	var board_square = board.get_square(placement.position.x, placement.position.y)
	if not board_square:
		return false
	
	# Create stone with correct owner
	var stone_owner = core_game_state.get_placement_stone_owner()
	var stone = Stone.new(placement.stone_type, stone_owner)
	
	# Place stone on board
	if not board_square.place_stone(stone):
		return false
	
	# Update inventory
	match placement.stone_type:
		Stone.Type.FLAT, Stone.Type.STANDING:
			return game_inventory.use_flat_stone(stone_owner)
		Stone.Type.CAPSTONE:
			return game_inventory.use_capstone(stone_owner)
	
	return false

# Execute stack movement
func execute_stack_movement(movement: StackMovement) -> bool:
	var source_pos = movement.source_position
	var source_square = board.get_square(source_pos.x, source_pos.y)
	
	if not source_square:
		return false
	
	# Remove stones from source
	var stones_to_move = min(movement.stone_count, source_square.get_stack_height())
	var moved_stones = source_square.remove_top_stones(stones_to_move)
	
	if moved_stones.size() != stones_to_move:
		return false
	
	# Place stones along path
	var success = place_stones_along_path(movement.path, movement.distribution, moved_stones)
	
	if not success:
		# Rollback: restore stones to source
		source_square.add_stones(moved_stones)
		return false
	
	return true

# Place stones along movement path
func place_stones_along_path(path: Array[Vector2i], distribution: Array[int], stones: Array[Stone]) -> bool:
	var stone_index = 0
	
	for i in range(path.size()):
		var position = path[i]
		var stone_count = distribution[i]
		var dest_square = board.get_square(position.x, position.y)
		
		if not dest_square:
			return false
		
		# Handle capstone flattening
		if not dest_square.is_empty():
			var dest_top = dest_square.get_top_stone()
			if dest_top.type == Stone.Type.STANDING:
				for j in range(stone_count):
					if stone_index < stones.size() and stones[stone_index].type == Stone.Type.CAPSTONE:
						dest_top.flatten_to_flat()
						break
		
		# Place stones at this position
		var stones_for_position: Array[Stone] = []
		for j in range(stone_count):
			if stone_index < stones.size():
				stones_for_position.append(stones[stone_index])
				stone_index += 1
		
		if not dest_square.add_stones(stones_for_position):
			return false
	
	return true

# Check win conditions and update game state
func check_and_handle_win_conditions() -> Dictionary:
	var win_result = win_condition_checker.check_win_conditions()
	
	if win_result.has_winner:
		core_game_state.end_game(
			win_result.condition,
			win_result.winner,
			win_result.dragon_clause
		)
	
	return win_result

# Update tracking systems after move
func update_tracking_systems():
	# Update road threats
	win_condition_checker.update_road_threats()
	
	# Add TPS snapshot
	game_history.add_tps_snapshot(
		board,
		core_game_state.get_current_player(),
		core_game_state.get_turn_number()
	)
	
	# Clear pending move from history
	game_history.clear_pending_move()

# Create stack movement from movement controller data
func create_stack_movement_from_data(source: Vector2i, movement_data: Dictionary) -> StackMovement:
	var stone_placements = movement_data.get("stone_placements", [])
	
	# Build path and distribution
	var path: Array[Vector2i] = []
	var distribution: Array[int] = []
	
	for placement in stone_placements:
		if placement.get("moved", false):
			var pos = placement["position"]
			if pos not in path:
				path.append(pos)
				distribution.append(1)
			else:
				var idx = path.find(pos)
				distribution[idx] += 1
	
	# Create stack movement
	var destination = path[-1] if path.size() > 0 else source
	var total_stones = movement_data.get("stones_moved_count", 0)
	
	var stack_movement = StackMovement.new(source, destination, total_stones, core_game_state.get_current_player())
	stack_movement.init_with_path(source, path, distribution, core_game_state.get_current_player())
	
	return stack_movement

# Get current game status
func get_game_status() -> Dictionary:
	return {
		"core_state": core_game_state.get_game_status(),
		"inventory": game_inventory.get_inventory_info(),
		"history": game_history.get_history_info(),
		"has_road_threats": {
			"white": win_condition_checker.has_road_threats(Stone.Player.WHITE),
			"black": win_condition_checker.has_road_threats(Stone.Player.BLACK)
		}
	}