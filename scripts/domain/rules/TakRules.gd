# Pure Tak rule validation and enforcement
# Zero dependencies on visual, audio, or UI systems
# Operates on TakPosition for maximum AI search performance
class_name TakRules
extends RefCounted

# Rule validation result structure
class RuleResult:
	var is_valid: bool
	var error_message: String
	
	func _init(valid: bool, message: String = ""):
		is_valid = valid
		error_message = message
	
	static func valid() -> RuleResult:
		return RuleResult.new(true)
	
	static func invalid(message: String) -> RuleResult:
		return RuleResult.new(false, message)

# PLACEMENT RULE VALIDATION

# Validate stone placement according to all Tak rules
static func validate_placement(position: TakPosition, pos: Vector2i, stone_type: Stone.Type, player: Stone.Player) -> RuleResult:
	# Basic position validation
	if not position.is_valid_position(pos.x, pos.y):
		return RuleResult.invalid("Invalid board position")
	
	# Opening phase restrictions
	if position.is_opening_phase:
		var opening_result = _validate_opening_placement(position, stone_type, player)
		if not opening_result.is_valid:
			return opening_result
	
	# Inventory validation
	var inventory_result = _validate_inventory_availability(position, stone_type, player)
	if not inventory_result.is_valid:
		return inventory_result
	
	# Board square validation
	var board_result = _validate_board_placement(position, pos, stone_type)
	if not board_result.is_valid:
		return board_result
	
	return RuleResult.valid()

# Validate opening phase placement rules
static func _validate_opening_placement(position: TakPosition, stone_type: Stone.Type, player: Stone.Player) -> RuleResult:
	# Only flat stones allowed in opening
	if stone_type != Stone.Type.FLAT:
		return RuleResult.invalid("Only flat stones allowed in opening phase")
	
	# Must place opponent's stones in opening
	var opponent = position.get_opponent()
	var placing_player = opponent if position.is_opening_phase else player
	
	# Check if opponent has stones available
	if position.get_stone_count(placing_player, Stone.Type.FLAT) <= 0:
		return RuleResult.invalid("Opponent has no flat stones remaining")
	
	return RuleResult.valid()

# Validate inventory availability
static func _validate_inventory_availability(position: TakPosition, stone_type: Stone.Type, player: Stone.Player) -> RuleResult:
	var placing_player = position.get_opponent() if position.is_opening_phase else player
	
	if stone_type == Stone.Type.CAPSTONE:
		if position.get_stone_count(placing_player, Stone.Type.CAPSTONE) <= 0:
			return RuleResult.invalid("No capstones remaining")
	else:
		# Both flat and standing stones use flat inventory
		if position.get_stone_count(placing_player, Stone.Type.FLAT) <= 0:
			return RuleResult.invalid("No flat stones remaining")
	
	return RuleResult.valid()

# Validate board square placement rules
static func _validate_board_placement(position: TakPosition, pos: Vector2i, stone_type: Stone.Type) -> RuleResult:
	# Target square must be empty for placement from reserves
	if not position.is_empty(pos.x, pos.y):
		return RuleResult.invalid("Cannot place from reserves on occupied square")
	
	return RuleResult.valid()

# MOVEMENT RULE VALIDATION

# Validate stack movement according to all Tak rules
static func validate_movement(position: TakPosition, from_pos: Vector2i, to_pos: Vector2i, stone_count: int) -> RuleResult:
	# Opening phase restriction
	if position.is_opening_phase:
		return RuleResult.invalid("Cannot move during opening phase")
	
	# Source validation
	var source_result = _validate_movement_source(position, from_pos, stone_count)
	if not source_result.is_valid:
		return source_result
	
	# Distance and direction validation
	var distance_result = _validate_movement_distance(from_pos, to_pos)
	if not distance_result.is_valid:
		return distance_result
	
	# Destination validation
	var dest_result = _validate_movement_destination(position, from_pos, to_pos, stone_count)
	if not dest_result.is_valid:
		return dest_result
	
	return RuleResult.valid()

# Validate movement source
static func _validate_movement_source(position: TakPosition, from_pos: Vector2i, stone_count: int) -> RuleResult:
	if not position.is_valid_position(from_pos.x, from_pos.y):
		return RuleResult.invalid("Invalid source position")
	
	if position.is_empty(from_pos.x, from_pos.y):
		return RuleResult.invalid("No stack to move")
	
	# Check player control
	var controlling_player = position.get_controlling_player(from_pos.x, from_pos.y)
	if controlling_player != position.current_player:
		return RuleResult.invalid("You don't control this stack")
	
	# Check stone count validity
	var stack_height = position.get_stack_height(from_pos.x, from_pos.y)
	if stone_count <= 0 or stone_count > stack_height:
		return RuleResult.invalid("Invalid stone count for stack")
	
	# Check carry limit
	var carry_limit = position.size  # Carry limit equals board size
	if stone_count > carry_limit:
		return RuleResult.invalid("Exceeds carry limit of %d" % carry_limit)
	
	return RuleResult.valid()

# Validate movement distance and direction
static func _validate_movement_distance(from_pos: Vector2i, to_pos: Vector2i) -> RuleResult:
	var diff = to_pos - from_pos
	var distance = abs(diff.x) + abs(diff.y)
	
	# Must be exactly one square orthogonal
	if distance != 1:
		return RuleResult.invalid("Can only move one square orthogonally")
	
	# Must be purely orthogonal (not diagonal)
	if diff.x != 0 and diff.y != 0:
		return RuleResult.invalid("Movement must be orthogonal")
	
	return RuleResult.valid()

# Validate movement destination
static func _validate_movement_destination(position: TakPosition, from_pos: Vector2i, to_pos: Vector2i, stone_count: int) -> RuleResult:
	if not position.is_valid_position(to_pos.x, to_pos.y):
		return RuleResult.invalid("Invalid destination position")
	
	# Empty destinations are always valid
	if position.is_empty(to_pos.x, to_pos.y):
		return RuleResult.valid()
	
	# Check destination stack compatibility
	var dest_top_encoded = position.get_top_stone(to_pos.x, to_pos.y)
	var dest_top = TakPosition.decode_stone(dest_top_encoded)
	
	# Cannot move onto capstones
	if dest_top.type == Stone.Type.CAPSTONE:
		return RuleResult.invalid("Cannot move onto capstone")
	
	# Can move onto flat stones
	if dest_top.type == Stone.Type.FLAT:
		return RuleResult.valid()
	
	# Can only move onto standing stones with capstones (for flattening)
	if dest_top.type == Stone.Type.STANDING:
		var source_stack = position.get_position_stack(from_pos.x, from_pos.y)
		var moving_top_encoded = source_stack[-1]  # Top stone being moved
		var moving_top = TakPosition.decode_stone(moving_top_encoded)
		
		if moving_top.type != Stone.Type.CAPSTONE:
			return RuleResult.invalid("Only capstones can move onto standing stones")
	
	return RuleResult.valid()

# GAME STATE RULE VALIDATION

# Validate turn progression rules
static func validate_turn_progression(position: TakPosition) -> RuleResult:
	if position.is_game_over():
		return RuleResult.invalid("Game is over")
	
	# Check if current player has any stones remaining
	if not _player_has_stones(position, position.current_player):
		# This might trigger end game, but for rule validation it's still legal
		pass
	
	return RuleResult.valid()

# Check if player has any stones remaining
static func _player_has_stones(position: TakPosition, player: Stone.Player) -> bool:
	return (position.get_stone_count(player, Stone.Type.FLAT) > 0 or 
			position.get_stone_count(player, Stone.Type.CAPSTONE) > 0)

# WIN CONDITION DETECTION

# Determine game result according to Tak rules
static func determine_game_result(position: TakPosition) -> Dictionary:
	var result = {
		"is_game_over": false,
		"winner": -1,
		"win_type": "",
		"reason": ""
	}
	
	# Check for road wins first (highest priority)
	var road_result = _check_road_wins(position)
	if road_result.is_game_over:
		return road_result
	
	# Check for flat wins (board full or no stones)
	var flat_result = _check_flat_wins(position)
	if flat_result.is_game_over:
		return flat_result
	
	# Game continues
	return result

# Check for road win conditions
static func _check_road_wins(position: TakPosition) -> Dictionary:
	var white_has_road = position._has_road_for_player(Stone.Player.WHITE)
	var black_has_road = position._has_road_for_player(Stone.Player.BLACK)
	
	if white_has_road and black_has_road:
		# Dragon Clause: Both players have roads simultaneously
		# The player who just moved (opponent of current player) wins
		var winner = position.get_opponent()
		return {
			"is_game_over": true,
			"winner": winner,
			"win_type": "road",
			"reason": "Dragon Clause - both players have roads, last player wins"
		}
	elif white_has_road:
		return {
			"is_game_over": true,
			"winner": Stone.Player.WHITE,
			"win_type": "road",
			"reason": "White completed a connecting road"
		}
	elif black_has_road:
		return {
			"is_game_over": true,
			"winner": Stone.Player.BLACK,
			"win_type": "road", 
			"reason": "Black completed a connecting road"
		}
	
	return {"is_game_over": false}

# Check for flat win conditions
static func _check_flat_wins(position: TakPosition) -> Dictionary:
	var board_full = position.is_board_full()
	var white_has_stones = _player_has_stones(position, Stone.Player.WHITE)
	var black_has_stones = _player_has_stones(position, Stone.Player.BLACK)
	
	# Board is full OR both players out of stones
	if board_full or (not white_has_stones and not black_has_stones):
		var white_flats = position._count_controlled_flats(Stone.Player.WHITE)
		var black_flats = position._count_controlled_flats(Stone.Player.BLACK)
		
		var winner: Stone.Player
		var reason: String
		
		if white_flats > black_flats:
			winner = Stone.Player.WHITE
			reason = "White controls more flat stones (%d vs %d)" % [white_flats, black_flats]
		elif black_flats > white_flats:
			winner = Stone.Player.BLACK
			reason = "Black controls more flat stones (%d vs %d)" % [black_flats, white_flats]
		else:
			# Tie: last player to move wins (opponent of current player)
			winner = position.get_opponent()
			reason = "Equal flat stones (%d each), last player wins" % white_flats
		
		return {
			"is_game_over": true,
			"winner": winner,
			"win_type": "flat",
			"reason": reason
		}
	
	return {"is_game_over": false}

# RULE ENFORCEMENT UTILITIES

# Get the actual stone owner for placement (handles opening phase)
static func get_placement_stone_owner(position: TakPosition) -> Stone.Player:
	if position.is_opening_phase:
		return position.get_opponent()  # Place opponent's stones
	else:
		return position.current_player   # Place own stones

# Check if a specific stone type can be placed by player
static func can_place_stone_type(position: TakPosition, player: Stone.Player, stone_type: Stone.Type) -> bool:
	var placing_player = get_placement_stone_owner(position)
	
	if stone_type == Stone.Type.CAPSTONE:
		return position.get_stone_count(placing_player, Stone.Type.CAPSTONE) > 0
	else:
		# Both flat and standing stones use flat inventory
		return position.get_stone_count(placing_player, Stone.Type.FLAT) > 0

# Get maximum stones that can be moved from a position
static func get_max_moveable_stones(position: TakPosition, from_pos: Vector2i) -> int:
	if not position.is_valid_position(from_pos.x, from_pos.y):
		return 0
	
	if position.is_empty(from_pos.x, from_pos.y):
		return 0
	
	var stack_height = position.get_stack_height(from_pos.x, from_pos.y)
	var carry_limit = position.size
	
	return min(stack_height, carry_limit)

# Validate complete turn (placement OR movement, not both)
static func validate_turn_action(position: TakPosition, has_placed: bool, has_moved: bool) -> RuleResult:
	if has_placed and has_moved:
		return RuleResult.invalid("Cannot place and move in the same turn")
	
	if not has_placed and not has_moved:
		return RuleResult.invalid("Must take an action (place or move)")
	
	return RuleResult.valid()

# STONE TYPE UTILITIES

# Get readable stone type name for error messages
static func get_stone_type_name(stone_type: Stone.Type) -> String:
	match stone_type:
		Stone.Type.FLAT:
			return "flat stone"
		Stone.Type.STANDING:
			return "standing stone" 
		Stone.Type.CAPSTONE:
			return "capstone"
		_:
			return "unknown stone"

# Check if stone type is valid
static func is_valid_stone_type(stone_type: Stone.Type) -> bool:
	return stone_type in [Stone.Type.FLAT, Stone.Type.STANDING, Stone.Type.CAPSTONE]