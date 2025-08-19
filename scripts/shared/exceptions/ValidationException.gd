# Validation exception for input and data validation errors
class_name ValidationException
extends TakException

# Validation-specific context
var field_name: String
var invalid_value: Variant
var expected_format: String

# Constructor
func _init(p_error_code: ErrorCode, p_field_name: String = "", 
           p_invalid_value: Variant = null, p_message: String = "") -> void:
	field_name = p_field_name
	invalid_value = p_invalid_value
	
	# Build context
	var validation_context = {}
	if p_field_name != "":
		validation_context["field"] = p_field_name
	if p_invalid_value != null:
		validation_context["invalid_value"] = str(p_invalid_value)
	
	super(p_error_code, p_message, validation_context)

# Factory methods for common validation errors
static func invalid_position(pos: Vector2i, board_size: int) -> ValidationException:
	var exc = ValidationException.new(
		ErrorCode.INVALID_POSITION,
		"position",
		pos,
		"Position [%d,%d] is invalid for board size %dx%d" % [pos.x, pos.y, board_size, board_size]
	)
	exc.context["board_size"] = board_size
	return exc

static func invalid_notation(notation: String, expected: String = "") -> ValidationException:
	var exc = ValidationException.new(
		ErrorCode.INVALID_NOTATION,
		"notation",
		notation,
		"Invalid notation: '%s'" % notation
	)
	if expected != "":
		exc.expected_format = expected
		exc.context["expected_format"] = expected
		exc.message += " (expected format: %s)" % expected
	return exc

static func invalid_input(field: String, value: Variant, reason: String = "") -> ValidationException:
	var msg = "Invalid input for %s: %s" % [field, str(value)]
	if reason != "":
		msg += " - " + reason
	return ValidationException.new(
		ErrorCode.INVALID_INPUT,
		field,
		value,
		msg
	)