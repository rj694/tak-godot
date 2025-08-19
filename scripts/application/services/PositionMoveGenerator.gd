# Fast legal move generation from TakPosition for AI search
# Generates Move objects directly without GameState dependency
# Optimised for performance with move ordering for better alpha-beta pruning
class_name PositionMoveGenerator
extends RefCounted

# Move generation configuration
class GeneratorConfig:
	var max_placement_moves: int = 40  # Limit placement moves for performance
	var max_movement_moves: int = 60   # Limit movement moves for performance
	var enable_move_ordering: bool = true
	var prioritise_centre: bool = true
	var prioritize_capstones: bool = true
	
	# Factory methods for different search depths
	static func for_shallow_search() -> GeneratorConfig:
		var config = GeneratorConfig.new()
		config.max_placement_moves = 20
		config.max_movement_moves = 30
		return config
	
	static func for_deep_search() -> GeneratorConfig:
		var config = GeneratorConfig.new()
		config.max_placement_moves = 60
		config.max_movement_moves = 80
		return config
	
	static func for_endgame() -> GeneratorConfig:
		var config = GeneratorConfig.new()
		config.max_placement_moves = 10  # Fewer options in endgame
		config.max_movement_moves = 40
		config.prioritize_capstones = true
		return config

# Scored move for ordering
class ScoredMove:
	var move: Dictionary  # Lightweight move data structure
	var score: float
	
	func _init(m: Dictionary, s: float):
		move = m
		score = s

# Generate all legal moves for current player in position
static func generate_legal_moves(position: TakPosition, config: GeneratorConfig = null) -> Array[Dictionary]:
	if config == null:
		config = GeneratorConfig.new()
	
	var moves: Array[Dictionary] = []
	var player = position.current_player
	
	# Generate placement moves
	var placement_moves = _generate_placement_moves(position, player, config)
	moves.append_array(placement_moves)
	
	# Generate movement moves (only in normal phase)
	if not position.is_opening_phase:
		var movement_moves = _generate_movement_moves(position, player, config)
		moves.append_array(movement_moves)
	
	# Apply move ordering if enabled
	if config.enable_move_ordering:
		moves = _order_moves(position, moves, player, config)
	
	return moves

# Generate all legal placement moves
static func _generate_placement_moves(position: TakPosition, player: Stone.Player, config: GeneratorConfig) -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	var scored_moves: Array[ScoredMove] = []
	
	# Get empty squares directly from position
	var empty_squares = _get_empty_squares(position)
	if empty_squares.is_empty():
		return moves
	
	# Determine which stones can be placed using TakRules
	var stone_types_to_try = _get_placeable_stone_types(position, player)
	
	# Generate moves for each empty square and stone type
	for pos in empty_squares:
		for stone_type in stone_types_to_try:
			# Validate using TakRules
			var validation = TakRules.validate_placement(position, pos, stone_type, player)
			if not validation.is_valid:
				continue
			
			# Create move data structure (lightweight)
			var move_data = {
				"type": "placement",
				"position": pos,
				"stone_type": stone_type,
				"player": TakRules.get_placement_stone_owner(position)
			}
			
			# Score the move for ordering
			var score = _score_placement_move(position, pos, stone_type, player, config)
			scored_moves.append(ScoredMove.new(move_data, score))
	
	# Sort and limit moves
	scored_moves.sort_custom(func(a, b): return a.score > b.score)
	
	var move_limit = min(scored_moves.size(), config.max_placement_moves)
	for i in range(move_limit):
		moves.append(scored_moves[i].move)
	
	return moves

# Generate all legal movement moves
static func _generate_movement_moves(position: TakPosition, player: Stone.Player, config: GeneratorConfig) -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	var scored_moves: Array[ScoredMove] = []
	
	# Get all squares controlled by player
	var controlled_squares = _get_controlled_squares(position, player)
	
	for source_pos in controlled_squares:
		# Get possible movement destinations
		var movement_targets = _get_movement_targets(position, source_pos)
		
		for target_pos in movement_targets:
			# Generate moves for different stone counts
			var max_stones = TakRules.get_max_moveable_stones(position, source_pos)
			
			# Limit stone count options for performance (try 1-3 stones typically)
			var stone_counts_to_try = _get_stone_counts_to_try(max_stones)
			
			for stone_count in stone_counts_to_try:
				# Validate using TakRules
				var validation = TakRules.validate_movement(position, source_pos, target_pos, stone_count)
				if not validation.is_valid:
					continue
				
				# Create move data structure (lightweight)
				var move_data = {
					"type": "stack_movement",
					"from_position": source_pos,
					"to_position": target_pos,
					"stone_count": stone_count,
					"player": player
				}
				
				# Score the move for ordering
				var score = _score_movement_move(position, source_pos, target_pos, stone_count, player, config)
				scored_moves.append(ScoredMove.new(move_data, score))
	
	# Sort and limit moves
	scored_moves.sort_custom(func(a, b): return a.score > b.score)
	
	var move_limit = min(scored_moves.size(), config.max_movement_moves)
	for i in range(move_limit):
		moves.append(scored_moves[i].move)
	
	return moves

# Determine which stone types can be placed
static func _get_placeable_stone_types(position: TakPosition, player: Stone.Player) -> Array[Stone.Type]:
	var stone_types: Array[Stone.Type] = []
	# Get the actual owner of stones being placed (opponent in opening, self in normal)
	var stone_owner = TakRules.get_placement_stone_owner(position)
	
	if position.is_opening_phase:
		# Opening phase: only flat stones from opponent's inventory
		if position.get_stone_count(stone_owner, Stone.Type.FLAT) > 0:
			stone_types.append(Stone.Type.FLAT)
	else:
		# Normal phase: all available types from current player's inventory
		if position.get_stone_count(stone_owner, Stone.Type.FLAT) > 0:
			stone_types.append(Stone.Type.FLAT)
			# Standing stones use flat stone inventory
			stone_types.append(Stone.Type.STANDING)
		if position.get_stone_count(stone_owner, Stone.Type.CAPSTONE) > 0:
			stone_types.append(Stone.Type.CAPSTONE)
	
	return stone_types


# Get valid movement targets from a source position
static func _get_movement_targets(position: TakPosition, source_pos: Vector2i) -> Array[Vector2i]:
	var targets: Array[Vector2i] = []
	
	# Try all four orthogonal directions
	var directions = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]  # N, S, W, E
	for direction in directions:
		var target_pos = source_pos + direction
		
		# Check if target is valid and can be entered
		if position.is_valid_position(target_pos.x, target_pos.y):
			if _can_enter_square(position, target_pos):
				targets.append(target_pos)
	
	return targets

# Get all empty squares on the board
static func _get_empty_squares(position: TakPosition) -> Array[Vector2i]:
	var empty_squares: Array[Vector2i] = []
	
	for y in range(position.size):
		for x in range(position.size):
			if position.is_empty(x, y):
				empty_squares.append(Vector2i(x, y))
	
	return empty_squares

# Get all squares controlled by a specific player
static func _get_controlled_squares(position: TakPosition, player: Stone.Player) -> Array[Vector2i]:
	var controlled_squares: Array[Vector2i] = []
	
	for y in range(position.size):
		for x in range(position.size):
			if position.get_controlling_player(x, y) == player:
				controlled_squares.append(Vector2i(x, y))
	
	return controlled_squares

# Check if a square can be entered during movement
static func _can_enter_square(position: TakPosition, pos: Vector2i) -> bool:
	if position.is_empty(pos.x, pos.y):
		return true
	
	var top_stone_encoded = position.get_top_stone(pos.x, pos.y)
	var top_stone = TakPosition.decode_stone(top_stone_encoded)
	
	# Cannot enter squares with capstones
	if top_stone.type == Stone.Type.CAPSTONE:
		return false
	
	# Can enter squares with flat or standing stones
	return true

# Determine which stone counts to try for movement
static func _get_stone_counts_to_try(max_stones: int) -> Array[int]:
	var stone_counts: Array[int] = []
	
	# For performance, limit to reasonable stone counts
	# Most tactical moves involve 1-3 stones
	for count in range(1, min(max_stones + 1, 4)):
		stone_counts.append(count)
	
	# Also try moving the entire stack if it's not too large
	if max_stones > 3 and max_stones <= 6:
		stone_counts.append(max_stones)
	
	return stone_counts

# Score a placement move for ordering
static func _score_placement_move(position: TakPosition, pos: Vector2i, stone_type: Stone.Type, player: Stone.Player, config: GeneratorConfig) -> float:
	var score = 0.0
	
	# Positional scoring
	if config.prioritize_center and _is_center_area(pos, position.size):
		score += 3.0
	elif _is_edge_position(pos, position.size):
		score += 1.0  # Edge positions can be valuable for roads
	
	# Stone type scoring
	if config.prioritize_capstones and stone_type == Stone.Type.CAPSTONE:
		score += 5.0
	elif stone_type == Stone.Type.STANDING:
		score += 2.0  # Standing stones for blocking
	else:
		score += 1.0  # Flat stones
	
	# Distance from centre (closer is generally better)
	var center_distance = _distance_from_center(pos, position.size)
	score += (position.size - center_distance) * 0.1
	
	# Add small random factor to break ties
	score += randf() * 0.01
	
	return score

# Score a movement move for ordering
static func _score_movement_move(position: TakPosition, source_pos: Vector2i, target_pos: Vector2i, stone_count: int, player: Stone.Player, config: GeneratorConfig) -> float:
	var score = 0.0
	
	# Prefer moving towards centre
	var source_center_dist = _distance_from_center(source_pos, position.size)
	var target_center_dist = _distance_from_center(target_pos, position.size)
	
	if target_center_dist < source_center_dist:
		score += 2.0  # Moving towards center
	elif target_center_dist > source_center_dist:
		score += 0.5  # Moving away might still be tactical
	
	# Prefer moving more stones (usually more impactful)
	score += stone_count * 0.3
	
	# Bonus for moving to edge positions (road potential)
	if _is_edge_position(target_pos, position.size):
		score += 1.5
	
	# Bonus for stack movements (more tactical complexity)
	if stone_count > 1:
		score += 1.0
	
	# Add small random factor to break ties
	score += randf() * 0.01
	
	return score

# POSITION UTILITY METHODS (replacing PositionUtils dependency)

# Check if position is in center area of board
static func _is_center_area(pos: Vector2i, board_size: int) -> bool:
	var center = float(board_size - 1) / 2.0
	var distance_from_center = abs(pos.x - center) + abs(pos.y - center)
	return distance_from_center <= 1.0  # Within 1 square of center

# Check if position is on board edge
static func _is_edge_position(pos: Vector2i, board_size: int) -> bool:
	return pos.x == 0 or pos.x == board_size - 1 or pos.y == 0 or pos.y == board_size - 1

# Calculate Manhattan distance from center
static func _distance_from_center(pos: Vector2i, board_size: int) -> float:
	var center = float(board_size - 1) / 2.0
	return abs(pos.x - center) + abs(pos.y - center)

# Apply move ordering to a list of moves
static func _order_moves(position: TakPosition, moves: Array[Dictionary], player: Stone.Player, config: GeneratorConfig) -> Array[Dictionary]:
	if moves.size() <= 1:
		return moves
	
	var scored_moves: Array[ScoredMove] = []
	
	for move in moves:
		var score = 0.0
		
		if move.type == "placement":
			score = _score_placement_move(position, move.position, move.stone_type, player, config)
		elif move.type == "stack_movement":
			score = _score_movement_move(position, move.from_position, move.to_position, move.stone_count, player, config)
		
		scored_moves.append(ScoredMove.new(move, score))
	
	# Sort by score (highest first)
	scored_moves.sort_custom(func(a, b): return a.score > b.score)
	
	# Extract ordered moves
	var ordered_moves: Array[Dictionary] = []
	for scored_move in scored_moves:
		ordered_moves.append(scored_move.move)
	
	return ordered_moves

# Generate moves specifically for opening phase
static func generate_opening_moves(position: TakPosition, player: Stone.Player) -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	
	if not position.is_opening_phase:
		return moves
	
	# In opening, can only place opponent's flat stones
	var opponent = Stone.Player.BLACK if player == Stone.Player.WHITE else Stone.Player.WHITE
	if position.get_stone_count(opponent, Stone.Type.FLAT) <= 0:
		return moves
	
	# Get empty squares and prioritise centre
	var empty_squares = _get_empty_squares(position)
	var scored_positions: Array[ScoredMove] = []
	
	for pos in empty_squares:
		var move_data = {
			"type": "placement",
			"position": pos,
			"stone_type": Stone.Type.FLAT,
			"player": opponent  # Place opponent's stones in opening
		}
		var score = _score_placement_move(position, pos, Stone.Type.FLAT, player, GeneratorConfig.new())
		scored_positions.append(ScoredMove.new(move_data, score))
	
	# Sort and return top moves
	scored_positions.sort_custom(func(a, b): return a.score > b.score)
	
	for scored_pos in scored_positions:
		moves.append(scored_pos.move)
	
	return moves

# Generate moves for endgame positions
static func generate_endgame_moves(position: TakPosition, player: Stone.Player) -> Array[Dictionary]:
	var config = GeneratorConfig.for_endgame()
	return generate_legal_moves(position, config)

# Generate a limited set of high-priority moves for deep search
static func generate_priority_moves(position: TakPosition, player: Stone.Player, max_moves: int = 15) -> Array[Dictionary]:
	var config = GeneratorConfig.for_shallow_search()
	config.max_placement_moves = max_moves / 2
	config.max_movement_moves = max_moves / 2
	
	var all_moves = generate_legal_moves(position, config)
	
	# Return only the top-priority moves
	if all_moves.size() <= max_moves:
		return all_moves
	
	var priority_moves: Array[Dictionary] = []
	for i in range(max_moves):
		priority_moves.append(all_moves[i])
	
	return priority_moves

# Validate that generated moves are actually legal (for testing)
static func validate_generated_moves(position: TakPosition, moves: Array[Dictionary]) -> Dictionary:
	var validation_result = {
		"total_moves": moves.size(),
		"valid_moves": 0,
		"invalid_moves": 0,
		"invalid_details": []
	}
	
	for move in moves:
		var is_valid = true
		var validation: TakRules.RuleResult
		
		if move.type == "placement":
			validation = TakRules.validate_placement(position, move.position, move.stone_type, move.player)
			if not validation.is_valid:
				is_valid = false
				validation_result.invalid_details.append("Placement: " + validation.error_message)
		elif move.type == "stack_movement":
			validation = TakRules.validate_movement(position, move.from_position, move.to_position, move.stone_count)
			if not validation.is_valid:
				is_valid = false
				validation_result.invalid_details.append("Movement: " + validation.error_message)
		else:
			is_valid = false
			validation_result.invalid_details.append("Unknown move type: " + str(move.type))
		
		if is_valid:
			validation_result.valid_moves += 1
		else:
			validation_result.invalid_moves += 1
	
	return validation_result

# Performance measurement helper
static func benchmark_move_generation(position: TakPosition, iterations: int = 100) -> Dictionary:
	var start_time = Time.get_ticks_msec()
	var total_moves = 0
	
	for i in range(iterations):
		var moves = generate_legal_moves(position)
		total_moves += moves.size()
	
	var elapsed_time = Time.get_ticks_msec() - start_time
	
	return {
		"iterations": iterations,
		"total_time_ms": elapsed_time,
		"average_time_ms": float(elapsed_time) / iterations,
		"average_moves_per_position": float(total_moves) / iterations,
		"moves_per_second": (total_moves * 1000) / max(elapsed_time, 1)
	}