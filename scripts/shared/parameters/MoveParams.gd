# Parameter object for move validation and execution
# Replaces multiple parameters in movement-related methods
class_name MoveParams
extends RefCounted

# Move type enumeration
enum MoveType {
	PLACEMENT,
	STACK_MOVEMENT
}

# Core move parameters
var move_type: MoveType
var player: Stone.Player
var position: Vector2i

# Placement-specific parameters
var stone_type: Stone.Type = Stone.Type.FLAT
var stack_index: int = -1

# Movement-specific parameters
var source: Vector2i
var destination: Vector2i
var stone_count: int = 0
var path: Array[Vector2i] = []
var distribution: Array[int] = []
var direction: Vector2i = Vector2i.ZERO

# Validation context
var is_opening_phase: bool = false
var carry_limit: int = 0
var board_size: int = 5

# Constructor for placement
static func create_placement(pos: Vector2i, type: Stone.Type, p_player: Stone.Player, p_stack_index: int = -1) -> MoveParams:
	var params = MoveParams.new()
	params.move_type = MoveType.PLACEMENT
	params.position = pos
	params.stone_type = type
	params.player = p_player
	params.stack_index = p_stack_index
	return params

# Constructor for movement
static func create_movement(src: Vector2i, dest: Vector2i, count: int, p_player: Stone.Player) -> MoveParams:
	var params = MoveParams.new()
	params.move_type = MoveType.STACK_MOVEMENT
	params.source = src
	params.destination = dest
	params.stone_count = count
	params.player = p_player
	params.position = src  # For consistency
	return params

# Constructor for stone-by-stone movement
static func create_stone_by_stone(src: Vector2i, p_path: Array[Vector2i], p_distribution: Array[int], p_player: Stone.Player) -> MoveParams:
	var params = MoveParams.new()
	params.move_type = MoveType.STACK_MOVEMENT
	params.source = src
	params.path = p_path
	params.distribution = p_distribution
	params.player = p_player
	params.position = src
	if p_path.size() > 0:
		params.destination = p_path[-1]
	
	# Calculate total stone count
	params.stone_count = 0
	for count in p_distribution:
		params.stone_count += count
	
	return params

# Add validation context
func with_validation_context(opening: bool, limit: int, size: int) -> MoveParams:
	is_opening_phase = opening
	carry_limit = limit
	board_size = size
	return self

# Check if this is a placement move
func is_placement() -> bool:
	return move_type == MoveType.PLACEMENT

# Check if this is a movement
func is_movement() -> bool:
	return move_type == MoveType.STACK_MOVEMENT

# Check if this is a stone-by-stone movement
func is_stone_by_stone() -> bool:
	return is_movement() and path.size() > 0 and distribution.size() > 0

# Get the final destination for any move type
func get_final_position() -> Vector2i:
	if is_placement():
		return position
	elif is_stone_by_stone() and path.size() > 0:
		return path[-1]
	else:
		return destination

# Validate basic parameters
func validate() -> String:
	if player < 0 or player >= Stone.Player.size():
		return "Invalid player"
	
	if is_placement():
		if position.x < 0 or position.y < 0:
			return "Invalid placement position"
		if stone_type < 0 or stone_type >= Stone.Type.size():
			return "Invalid stone type"
	elif is_movement():
		if source.x < 0 or source.y < 0:
			return "Invalid source position"
		if stone_count <= 0:
			return "Invalid stone count"
		if is_stone_by_stone():
			if path.is_empty() or distribution.is_empty():
				return "Invalid path or distribution"
			if path.size() != distribution.size():
				return "Path and distribution size mismatch"
	else:
		return "Unknown move type"
	
	return ""

# Convert to string for debugging
func format_for_debug() -> String:
	if is_placement():
		return "Place %s %s at %s" % [
			Stone.Player.keys()[player],
			Stone.Type.keys()[stone_type],
			Board.coordinate_to_alphanumeric(position.x, position.y)
		]
	elif is_movement():
		if is_stone_by_stone():
			return "Move %d stones from %s via path %s" % [
				stone_count,
				Board.coordinate_to_alphanumeric(source.x, source.y),
				path
			]
		else:
			return "Move %d stones from %s to %s" % [
				stone_count,
				Board.coordinate_to_alphanumeric(source.x, source.y),
				Board.coordinate_to_alphanumeric(destination.x, destination.y)
			]
	else:
		return "Unknown move"