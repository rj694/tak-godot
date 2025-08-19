# Movement-specific exception for stack movement errors
class_name MovementException
extends TakException

# Movement-specific context
var source: Vector2i
var destination: Vector2i
var stone_count: int
var path: Array[Vector2i]

# Constructor
func _init(p_error_code: ErrorCode, p_source: Vector2i, 
           p_destination: Vector2i = Vector2i(-1, -1),
           p_stone_count: int = 0,
           p_message: String = "") -> void:
	source = p_source
	destination = p_destination
	stone_count = p_stone_count
	
	# Build context
	var movement_context = {
		"source": p_source,
		"source_notation": Board.coordinate_to_alphanumeric(p_source.x, p_source.y)
	}
	
	if p_destination != Vector2i(-1, -1):
		movement_context["destination"] = p_destination
		movement_context["destination_notation"] = Board.coordinate_to_alphanumeric(p_destination.x, p_destination.y)
	
	if p_stone_count > 0:
		movement_context["stone_count"] = p_stone_count
	
	super(p_error_code, p_message, movement_context)

# Factory methods for common movement errors
static func no_stones_to_move(pos: Vector2i) -> MovementException:
	return MovementException.new(
		ErrorCode.NO_STONES_TO_MOVE,
		pos,
		Vector2i(-1, -1),
		0,
		"No stones to move at %s" % Board.coordinate_to_alphanumeric(pos.x, pos.y)
	)

static func invalid_source(pos: Vector2i, reason: String = "") -> MovementException:
	var msg = "Invalid source position %s" % Board.coordinate_to_alphanumeric(pos.x, pos.y)
	if reason != "":
		msg += ": " + reason
	return MovementException.new(
		ErrorCode.INVALID_SOURCE,
		pos,
		Vector2i(-1, -1),
		0,
		msg
	)

static func invalid_destination(src: Vector2i, dest: Vector2i, reason: String = "") -> MovementException:
	var msg = "Cannot move from %s to %s" % [
		Board.coordinate_to_alphanumeric(src.x, src.y),
		Board.coordinate_to_alphanumeric(dest.x, dest.y)
	]
	if reason != "":
		msg += ": " + reason
	return MovementException.new(
		ErrorCode.INVALID_DESTINATION,
		src,
		dest,
		0,
		msg
	)

static func path_blocked(src: Vector2i, dest: Vector2i) -> MovementException:
	return MovementException.new(
		ErrorCode.PATH_BLOCKED,
		src,
		dest,
		0,
		"Path from %s to %s is blocked by standing stone" % [
			Board.coordinate_to_alphanumeric(src.x, src.y),
			Board.coordinate_to_alphanumeric(dest.x, dest.y)
		]
	)

static func carry_limit_exceeded(pos: Vector2i, requested: int, limit: int) -> MovementException:
	var exc = MovementException.new(
		ErrorCode.CARRY_LIMIT_EXCEEDED,
		pos,
		Vector2i(-1, -1),
		requested,
		"Cannot carry %d stones (limit: %d)" % [requested, limit]
	)
	exc.context["carry_limit"] = limit
	return exc

static func not_orthogonal(src: Vector2i, dest: Vector2i) -> MovementException:
	return MovementException.new(
		ErrorCode.NOT_ORTHOGONAL,
		src,
		dest,
		0,
		"Movement from %s to %s is not orthogonal" % [
			Board.coordinate_to_alphanumeric(src.x, src.y),
			Board.coordinate_to_alphanumeric(dest.x, dest.y)
		]
	)

static func not_straight_line(src: Vector2i, positions: Array[Vector2i]) -> MovementException:
	var exc = MovementException.new(
		ErrorCode.NOT_STRAIGHT_LINE,
		src,
		positions[-1] if positions.size() > 0 else Vector2i(-1, -1),
		0,
		"Movement path does not form a straight line"
	)
	exc.path = positions
	exc.context["path"] = positions
	return exc

static func capstone_required(src: Vector2i, dest: Vector2i) -> MovementException:
	return MovementException.new(
		ErrorCode.CAPSTONE_REQUIRED,
		src,
		dest,
		0,
		"Capstone required to flatten wall at %s" % Board.coordinate_to_alphanumeric(dest.x, dest.y)
	)