# Utility functions for TakPosition manipulation and analysis
# Provides fast operations optimised for AI search performance
# All methods are static for maximum performance and easy testing
class_name PositionUtils
extends RefCounted

# Direction vectors for movement generation
const DIRECTIONS = [
	Vector2i(0, 1),   # North
	Vector2i(1, 0),   # East  
	Vector2i(0, -1),  # South
	Vector2i(-1, 0)   # West
]

# Board analysis and evaluation helpers

# Count total stones on board for a player
static func count_stones_on_board(position: TakPosition, player: Stone.Player) -> Dictionary:
	var counts = {"flats": 0, "standing": 0, "capstones": 0, "total": 0}
	
	for y in range(position.size):
		for x in range(position.size):
			var stack = position.get_position_stack(x, y)
			for encoded_stone in stack:
				var decoded = TakPosition.decode_stone(encoded_stone)
				if decoded.player == player:
					counts.total += 1
					match decoded.type:
						Stone.Type.FLAT:
							counts.flats += 1
						Stone.Type.STANDING:
							counts.standing += 1
						Stone.Type.CAPSTONE:
							counts.capstones += 1
	
	return counts

# Count controlled squares for a player (squares where they have the top stone)
static func count_controlled_squares(position: TakPosition, player: Stone.Player) -> int:
	var controlled = 0
	
	for y in range(position.size):
		for x in range(position.size):
			if position.get_controlling_player(x, y) == player:
				controlled += 1
	
	return controlled

# Get all empty squares on the board
static func get_empty_squares(position: TakPosition) -> Array[Vector2i]:
	var empty_squares: Array[Vector2i] = []
	
	for y in range(position.size):
		for x in range(position.size):
			if position.is_empty(x, y):
				empty_squares.append(Vector2i(x, y))
	
	return empty_squares

# Get all squares controlled by a player
static func get_controlled_squares(position: TakPosition, player: Stone.Player) -> Array[Vector2i]:
	var controlled: Array[Vector2i] = []
	
	for y in range(position.size):
		for x in range(position.size):
			if position.get_controlling_player(x, y) == player:
				controlled.append(Vector2i(x, y))
	
	return controlled

# Check if a position is at board edge
static func is_edge_position(pos: Vector2i, board_size: int) -> bool:
	return pos.x == 0 or pos.x == board_size - 1 or pos.y == 0 or pos.y == board_size - 1

# Check if a position is in centre area of board
static func is_center_area(pos: Vector2i, board_size: int) -> bool:
	var center = board_size / 2
	var distance = abs(pos.x - center) + abs(pos.y - center)
	return distance <= 1

# Get distance from centre of board
static func distance_from_center(pos: Vector2i, board_size: int) -> int:
	var center = board_size / 2
	return abs(pos.x - center) + abs(pos.y - center)

# Move validation helpers

# Check if basic placement is legal (stone count and type)
static func can_place_stone_basic(position: TakPosition, player: Stone.Player, stone_type: Stone.Type) -> bool:
	# Check if player has stones of this type
	var available = position.get_stone_count(player, stone_type)
	if available <= 0:
		return false
	
	# Handle opening phase restrictions
	if position.is_opening_phase:
		# Can only place flat stones in opening
		if stone_type != Stone.Type.FLAT:
			return false
		# Must place opponent's stone in opening  
		var opponent = Stone.Player.BLACK if player == Stone.Player.WHITE else Stone.Player.WHITE
		return position.get_stone_count(opponent, Stone.Type.FLAT) > 0
	
	return true

# Check if movement from a position is possible
static func can_move_from_position(position: TakPosition, pos: Vector2i, player: Stone.Player) -> bool:
	if not position.is_valid_position(pos.x, pos.y):
		return false
	
	# Can't move in opening phase
	if position.is_opening_phase:
		return false
	
	# Must have stones to move
	if position.get_stack_height(pos.x, pos.y) == 0:
		return false
	
	# Must control the stack
	return position.get_controlling_player(pos.x, pos.y) == player

# Get maximum stones that can be moved from a position (carry limit)
static func get_max_moveable_stones(position: TakPosition, pos: Vector2i) -> int:
	var stack_height = position.get_stack_height(pos.x, pos.y)
	return min(stack_height, position.size)  # Carry limit = board size

# Path analysis for stack movements

# Check if movement path is valid (orthogonal, no obstacles)
static func is_valid_movement_path(position: TakPosition, from_pos: Vector2i, to_pos: Vector2i) -> bool:
	# Must be orthogonal movement
	var delta = to_pos - from_pos
	if delta.x != 0 and delta.y != 0:
		return false
	
	# Must be adjacent (for simple moves)
	var distance = abs(delta.x) + abs(delta.y)
	if distance != 1:
		return false
	
	# Check if target square can be entered
	return can_enter_square(position, to_pos)

# Check if a square can be entered during movement
static func can_enter_square(position: TakPosition, pos: Vector2i) -> bool:
	if not position.is_valid_position(pos.x, pos.y):
		return false
	
	# Empty squares can always be entered
	if position.is_empty(pos.x, pos.y):
		return true
	
	# Check top stone type
	var top_stone = position.get_top_stone(pos.x, pos.y)
	var decoded = TakPosition.decode_stone(top_stone)
	
	# Cannot enter squares with standing stones or capstones
	return decoded.type == Stone.Type.FLAT

# Board state analysis

# Simple road detection - check if player has potential for road
static func has_road_potential(position: TakPosition, player: Stone.Player) -> bool:
	# This is a simplified heuristic for road potential
	# Count controlled squares on opposite edges
	
	var north_edge = 0
	var south_edge = 0
	var west_edge = 0
	var east_edge = 0
	
	for i in range(position.size):
		# North edge (y=0)
		if position.get_controlling_player(i, 0) == player:
			north_edge += 1
		# South edge (y=size-1) 
		if position.get_controlling_player(i, position.size - 1) == player:
			south_edge += 1
		# West edge (x=0)
		if position.get_controlling_player(0, i) == player:
			west_edge += 1
		# East edge (x=size-1)
		if position.get_controlling_player(position.size - 1, i) == player:
			east_edge += 1
	
	# Has potential if controlling squares on opposite edges
	return (north_edge > 0 and south_edge > 0) or (west_edge > 0 and east_edge > 0)

# Check if board is nearly full (for endgame evaluation)
static func is_board_nearly_full(position: TakPosition) -> bool:
	var empty_count = 0
	for y in range(position.size):
		for x in range(position.size):
			if position.is_empty(x, y):
				empty_count += 1
	
	var total_squares = position.size * position.size
	return empty_count < (total_squares * 0.2)  # Less than 20% empty

# Performance utilities

# Fast position comparison (using hashes)
static func positions_equal(pos1: TakPosition, pos2: TakPosition) -> bool:
	if pos1.size != pos2.size:
		return false
	return pos1.compute_hash() == pos2.compute_hash()

# Create lightweight position copy for simulation
static func create_simulation_copy(position: TakPosition) -> TakPosition:
	return position.copy()

# Position analysis for evaluation

# Get material advantage for a player
static func get_material_advantage(position: TakPosition, player: Stone.Player) -> float:
	var opponent = Stone.Player.BLACK if player == Stone.Player.WHITE else Stone.Player.WHITE
	
	var player_stones = count_stones_on_board(position, player)
	var opponent_stones = count_stones_on_board(position, opponent)
	
	var player_value = player_stones.flats + player_stones.standing * 2 + player_stones.capstones * 3
	var opponent_value = opponent_stones.flats + opponent_stones.standing * 2 + opponent_stones.capstones * 3
	
	return player_value - opponent_value

# Get positional advantage (centre control, etc.)
static func get_positional_advantage(position: TakPosition, player: Stone.Player) -> float:
	var score = 0.0
	var center = position.size / 2
	
	for y in range(position.size):
		for x in range(position.size):
			if position.get_controlling_player(x, y) == player:
				var distance_from_center = abs(x - center) + abs(y - center)
				# Closer to centre = higher value
				score += (position.size - distance_from_center) * 0.1
	
	return score

# Stack analysis helpers

# Get stack composition at position
static func get_stack_composition(position: TakPosition, pos: Vector2i) -> Dictionary:
	var composition = {"flats": 0, "standing": 0, "capstones": 0, "height": 0}
	
	if not position.is_valid_position(pos.x, pos.y):
		return composition
	
	var stack = position.get_position_stack(pos.x, pos.y)
	composition.height = stack.size()
	
	for encoded_stone in stack:
		var decoded = TakPosition.decode_stone(encoded_stone)
		match decoded.type:
			Stone.Type.FLAT:
				composition.flats += 1
			Stone.Type.STANDING:
				composition.standing += 1
			Stone.Type.CAPSTONE:
				composition.capstones += 1
	
	return composition

# Check if stack is stable (no standing stones except possibly on top)
static func is_stack_stable(position: TakPosition, pos: Vector2i) -> bool:
	var stack = position.get_position_stack(pos.x, pos.y)
	if stack.size() <= 1:
		return true
	
	# Check all stones except the top one
	for i in range(stack.size() - 1):
		var decoded = TakPosition.decode_stone(stack[i])
		if decoded.type == Stone.Type.STANDING:
			return false  # Standing stone buried in stack
	
	return true

# Mobility analysis

# Count legal placement moves for a player
static func count_legal_placements(position: TakPosition, player: Stone.Player) -> int:
	if position.is_opening_phase:
		# In opening, can only place opponent's flats
		var opponent = Stone.Player.BLACK if player == Stone.Player.WHITE else Stone.Player.WHITE
		if position.get_stone_count(opponent, Stone.Type.FLAT) <= 0:
			return 0
	else:
		# In normal phase, check own stone availability
		if position.get_stone_count(player, Stone.Type.FLAT) <= 0 and position.get_stone_count(player, Stone.Type.CAPSTONE) <= 0:
			return 0
	
	# Count empty squares
	return get_empty_squares(position).size()

# Count legal movement moves for a player  
static func count_legal_movements(position: TakPosition, player: Stone.Player) -> int:
	if position.is_opening_phase:
		return 0  # No movements in opening
	
	var move_count = 0
	var controlled = get_controlled_squares(position, player)
	
	for source in controlled:
		# Check each direction
		for direction in DIRECTIONS:
			var target = source + direction
			if is_valid_movement_path(position, source, target):
				# Count different stone counts that can be moved
				var max_stones = get_max_moveable_stones(position, source)
				move_count += max_stones  # Simplified - each stone count is a different move
	
	return move_count

# Debug and validation utilities

# Validate position integrity
static func validate_position_integrity(position: TakPosition) -> bool:
	# Check board bounds
	if position.size < 3 or position.size > 8:
		return false
	
	# Check that inventories are non-negative
	if position.white_flats < 0 or position.white_capstones < 0:
		return false
	if position.black_flats < 0 or position.black_capstones < 0:
		return false
	
	# Check that all stacks are valid (no empty stones in middle)
	for y in range(position.size):
		for x in range(position.size):
			var stack = position.get_position_stack(x, y)
			for encoded_stone in stack:
				if encoded_stone == TakPosition.StoneEncoding.EMPTY:
					return false  # Empty stone in stack is invalid
	
	return true

# Get position statistics for debugging
static func get_position_statistics(position: TakPosition) -> Dictionary:
	var stats = {
		"size": position.size,
		"current_player": position.current_player,
		"turn_number": position.turn_number,
		"is_opening": position.is_opening_phase,
		"empty_squares": get_empty_squares(position).size(),
		"white_controlled": count_controlled_squares(position, Stone.Player.WHITE),
		"black_controlled": count_controlled_squares(position, Stone.Player.BLACK),
		"white_stones": count_stones_on_board(position, Stone.Player.WHITE),
		"black_stones": count_stones_on_board(position, Stone.Player.BLACK),
		"inventories": {
			"white_flats": position.white_flats,
			"white_capstones": position.white_capstones,
			"black_flats": position.black_flats,
			"black_capstones": position.black_capstones
		}
	}
	return stats