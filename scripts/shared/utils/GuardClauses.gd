# Guard Clauses - Utility class for early returns and validation
# Reduces nesting by providing early exit patterns
class_name GuardClauses
extends RefCounted

# Validation guard - returns early if validation fails
static func validate_not_null(value, error_message: String = "Value cannot be null") -> bool:
	if value == null:
		push_error(error_message)
		return false
	return true

# Range guard - validates value is within range
static func validate_range(value: float, min_val: float, max_val: float, error_message: String = "") -> bool:
	if value < min_val or value > max_val:
		var msg = error_message if error_message != "" else "Value %f out of range [%f, %f]" % [value, min_val, max_val]
		push_error(msg)
		return false
	return true

# Position guard - validates board position
static func validate_position(pos: Vector2i, board_size: int) -> bool:
	if pos.x < 0 or pos.x >= board_size or pos.y < 0 or pos.y >= board_size:
		return false
	return true

# State guard - validates game state
static func validate_game_active(game_state: GameState) -> bool:
	if not game_state:
		return false
	if game_state.is_game_over():
		return false
	return true

# Collection guard - validates collection is not empty
static func validate_not_empty(collection: Array, error_message: String = "Collection cannot be empty") -> bool:
	if collection.is_empty():
		push_error(error_message)
		return false
	return true

# Type guard - validates object type
static func validate_type(obj, expected_type, error_message: String = "") -> bool:
	if not obj is expected_type:
		var msg = error_message if error_message != "" else "Expected type %s" % expected_type
		push_error(msg)
		return false
	return true

# Enum guard - validates enum value
static func validate_enum(value: int, enum_size: int, error_message: String = "") -> bool:
	if value < 0 or value >= enum_size:
		var msg = error_message if error_message != "" else "Invalid enum value: %d" % value
		push_error(msg)
		return false
	return true

# String guard - validates string is not empty
static func validate_string_not_empty(value: String, error_message: String = "String cannot be empty") -> bool:
	if value.is_empty():
		push_error(error_message)
		return false
	return true

# Path guard - validates file path exists
static func validate_path_exists(path: String) -> bool:
	return FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)

# Combined guard - runs multiple validations
static func validate_all(validations: Array[Callable]) -> bool:
	for validation in validations:
		if not validation.call():
			return false
	return true

# Early return helper - executes function if condition is true
static func return_if(condition: bool, return_value = null):
	if condition:
		return return_value
	return null

# Early continue helper - for loop iterations
static func continue_if(condition: bool) -> bool:
	return condition

# Early break helper - for loop termination
static func break_if(condition: bool) -> bool:
	return condition