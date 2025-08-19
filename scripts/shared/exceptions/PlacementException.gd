# Placement-specific exception for stone placement errors
class_name PlacementException
extends TakException

# Placement-specific context
var position: Vector2i
var stone_type: Stone.Type
var player: Stone.Player

# Constructor
func _init(p_error_code: ErrorCode, p_position: Vector2i, 
           p_stone_type: Stone.Type = Stone.Type.FLAT, 
           p_message: String = "") -> void:
	position = p_position
	stone_type = p_stone_type
	
	# Build context
	var placement_context = {
		"position": p_position,
		"position_notation": Board.coordinate_to_alphanumeric(p_position.x, p_position.y),
		"stone_type": Stone.Type.keys()[p_stone_type]
	}
	
	super(p_error_code, p_message, placement_context)

# Factory methods for common placement errors
static func square_occupied(pos: Vector2i) -> PlacementException:
	return PlacementException.new(
		ErrorCode.SQUARE_OCCUPIED,
		pos,
		Stone.Type.FLAT,
		"Cannot place stone on occupied square at %s" % Board.coordinate_to_alphanumeric(pos.x, pos.y)
	)

static func out_of_bounds(pos: Vector2i) -> PlacementException:
	return PlacementException.new(
		ErrorCode.OUT_OF_BOUNDS,
		pos,
		Stone.Type.FLAT,
		"Position [%d,%d] is out of board bounds" % [pos.x, pos.y]
	)

static func no_stones_available(pos: Vector2i, type: Stone.Type) -> PlacementException:
	var stone_name = Stone.Type.keys()[type]
	return PlacementException.new(
		ErrorCode.NO_STONES_AVAILABLE,
		pos,
		type,
		"No %s stones available in inventory" % stone_name.to_lower()
	)

static func opening_restriction(pos: Vector2i, type: Stone.Type) -> PlacementException:
	return PlacementException.new(
		ErrorCode.OPENING_PHASE_RESTRICTION,
		pos,
		type,
		"Only flat stones allowed during opening phase"
	)

static func placement_not_allowed(pos: Vector2i, type: Stone.Type, reason: String = "") -> PlacementException:
	var msg = "Cannot place %s at %s" % [
		Stone.Type.keys()[type].to_lower(),
		Board.coordinate_to_alphanumeric(pos.x, pos.y)
	]
	if reason != "":
		msg += ": " + reason
	return PlacementException.new(
		ErrorCode.PLACEMENT_NOT_ALLOWED,
		pos,
		type,
		msg
	)