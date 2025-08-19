# Base exception class for all Tak game exceptions
# Provides typed error handling with error codes and context
class_name TakException
extends RefCounted

# Error categories
enum Category {
	GAME_RULE,
	PLACEMENT,
	MOVEMENT,
	VALIDATION,
	STATE,
	INVENTORY,
	NETWORK,
	SYSTEM
}

# Standard error codes
enum ErrorCode {
	# Game rule errors (1000-1999)
	INVALID_BOARD_SIZE = 1000,
	GAME_ALREADY_OVER = 1001,
	NOT_YOUR_TURN = 1002,
	OPENING_PHASE_RESTRICTION = 1003,
	
	# Placement errors (2000-2999)
	SQUARE_OCCUPIED = 2000,
	OUT_OF_BOUNDS = 2001,
	NO_STONES_AVAILABLE = 2002,
	INVALID_STONE_TYPE = 2003,
	PLACEMENT_NOT_ALLOWED = 2004,
	
	# Movement errors (3000-3999)
	NO_STONES_TO_MOVE = 3000,
	INVALID_SOURCE = 3001,
	INVALID_DESTINATION = 3002,
	PATH_BLOCKED = 3003,
	CARRY_LIMIT_EXCEEDED = 3004,
	NOT_ORTHOGONAL = 3005,
	NOT_STRAIGHT_LINE = 3006,
	CAPSTONE_REQUIRED = 3007,
	
	# Validation errors (4000-4999)
	INVALID_INPUT = 4000,
	INVALID_POSITION = 4001,
	INVALID_NOTATION = 4002,
	
	# State errors (5000-5999)
	INVALID_STATE = 5000,
	STATE_TRANSITION_ERROR = 5001,
	TURN_TYPE_CONFLICT = 5002,
	
	# Inventory errors (6000-6999)
	INSUFFICIENT_FLATS = 6000,
	INSUFFICIENT_CAPSTONES = 6001,
	INVALID_STACK_INDEX = 6002,
	
	# Network errors (7000-7999)
	CONNECTION_FAILED = 7000,
	TIMEOUT = 7001,
	PROTOCOL_ERROR = 7002,
	
	# System errors (8000-8999)
	FILE_NOT_FOUND = 8000,
	SAVE_FAILED = 8001,
	LOAD_FAILED = 8002,
	INITIALIZATION_ERROR = 8003
}

# Exception properties
var error_code: ErrorCode
var category: Category
var message: String
var context: Dictionary
var stack_trace: Array[String]
var timestamp: float

# Constructor
func _init(p_error_code: ErrorCode, p_message: String = "", p_context: Dictionary = {}):
	error_code = p_error_code
	message = p_message if p_message != "" else _get_default_message(p_error_code)
	context = p_context
	category = _get_category_for_code(p_error_code)
	timestamp = Time.get_ticks_msec() / 1000.0
	stack_trace = _capture_stack_trace()

# Get default message for error code
func _get_default_message(code: ErrorCode) -> String:
	match code:
		ErrorCode.INVALID_BOARD_SIZE:
			return "Invalid board size specified"
		ErrorCode.GAME_ALREADY_OVER:
			return "Game has already ended"
		ErrorCode.NOT_YOUR_TURN:
			return "It is not your turn"
		ErrorCode.OPENING_PHASE_RESTRICTION:
			return "Opening phase restriction violated"
		ErrorCode.SQUARE_OCCUPIED:
			return "Square is already occupied"
		ErrorCode.OUT_OF_BOUNDS:
			return "Position is out of board bounds"
		ErrorCode.NO_STONES_AVAILABLE:
			return "No stones available in inventory"
		ErrorCode.INVALID_STONE_TYPE:
			return "Invalid stone type specified"
		ErrorCode.PLACEMENT_NOT_ALLOWED:
			return "Placement not allowed at this position"
		ErrorCode.NO_STONES_TO_MOVE:
			return "No stones available to move"
		ErrorCode.INVALID_SOURCE:
			return "Invalid source position for movement"
		ErrorCode.INVALID_DESTINATION:
			return "Invalid destination for movement"
		ErrorCode.PATH_BLOCKED:
			return "Movement path is blocked"
		ErrorCode.CARRY_LIMIT_EXCEEDED:
			return "Carry limit exceeded"
		ErrorCode.NOT_ORTHOGONAL:
			return "Movement must be orthogonal"
		ErrorCode.NOT_STRAIGHT_LINE:
			return "Movement must be in a straight line"
		ErrorCode.CAPSTONE_REQUIRED:
			return "Capstone required to flatten wall"
		ErrorCode.INVALID_INPUT:
			return "Invalid input provided"
		ErrorCode.INVALID_POSITION:
			return "Invalid position specified"
		ErrorCode.INVALID_NOTATION:
			return "Invalid notation format"
		ErrorCode.INVALID_STATE:
			return "Invalid game state"
		ErrorCode.STATE_TRANSITION_ERROR:
			return "Invalid state transition"
		ErrorCode.TURN_TYPE_CONFLICT:
			return "Turn type conflict detected"
		ErrorCode.INSUFFICIENT_FLATS:
			return "Insufficient flat stones"
		ErrorCode.INSUFFICIENT_CAPSTONES:
			return "Insufficient capstones"
		ErrorCode.INVALID_STACK_INDEX:
			return "Invalid stack index"
		ErrorCode.CONNECTION_FAILED:
			return "Connection failed"
		ErrorCode.TIMEOUT:
			return "Operation timed out"
		ErrorCode.PROTOCOL_ERROR:
			return "Protocol error"
		ErrorCode.FILE_NOT_FOUND:
			return "File not found"
		ErrorCode.SAVE_FAILED:
			return "Save operation failed"
		ErrorCode.LOAD_FAILED:
			return "Load operation failed"
		ErrorCode.INITIALIZATION_ERROR:
			return "Initialization error"
		_:
			return "Unknown error"

# Get category for error code
func _get_category_for_code(code: ErrorCode) -> Category:
	var code_value = int(code)
	if code_value >= 1000 and code_value < 2000:
		return Category.GAME_RULE
	elif code_value >= 2000 and code_value < 3000:
		return Category.PLACEMENT
	elif code_value >= 3000 and code_value < 4000:
		return Category.MOVEMENT
	elif code_value >= 4000 and code_value < 5000:
		return Category.VALIDATION
	elif code_value >= 5000 and code_value < 6000:
		return Category.STATE
	elif code_value >= 6000 and code_value < 7000:
		return Category.INVENTORY
	elif code_value >= 7000 and code_value < 8000:
		return Category.NETWORK
	elif code_value >= 8000 and code_value < 9000:
		return Category.SYSTEM
	else:
		return Category.SYSTEM

# Capture stack trace
func _capture_stack_trace() -> Array[String]:
	var stack: Array[String] = []
	# In Godot, we can't get a full stack trace easily, 
	# but we can at least record the creation point
	stack.append("Exception created at timestamp: %f" % timestamp)
	return stack

# Get formatted error message
func get_formatted_message() -> String:
	var formatted = "[%s] Error %d: %s" % [
		Category.keys()[category],
		error_code,
		message
	]
	
	if not context.is_empty():
		formatted += "\nContext: %s" % str(context)
	
	return formatted

# Check if error is recoverable
func is_recoverable() -> bool:
	# Most game rule and validation errors are recoverable
	return category in [Category.GAME_RULE, Category.PLACEMENT, 
						Category.MOVEMENT, Category.VALIDATION, 
						Category.INVENTORY]

# Check if error is critical
func is_critical() -> bool:
	# System and some state errors are critical
	return category in [Category.SYSTEM] or error_code == ErrorCode.INITIALIZATION_ERROR

# Create with additional context
func with_context(key: String, value) -> TakException:
	context[key] = value
	return self

# Chain exceptions
func with_cause(cause: TakException) -> TakException:
	context["cause"] = cause
	return self
