# Tak Error Manager - Unified Godot-native error handling
# Replaces complex exception hierarchy with simple error management
# Uses Godot's built-in error handling patterns for better integration
class_name TakErrorManager
extends RefCounted

# Simple error types (consolidated from 5 exception classes)
enum ErrorType {
	GAME_RULE,     # Game logic violations
	PLACEMENT,     # Stone placement issues  
	MOVEMENT,      # Stack movement problems
	VALIDATION,    # Input validation failures
	STATE,         # Game state inconsistencies
	SYSTEM         # System/technical errors
}

# Error severity levels
enum Severity {
	INFO,          # Informational messages
	WARNING,       # Non-critical issues
	ERROR,         # Critical errors that stop execution
	FATAL          # Unrecoverable system errors
}

# Simple error result structure
class ErrorResult:
	var success: bool
	var error_type: ErrorType
	var message: String
	var severity: Severity
	var context: Dictionary
	
	func _init(p_success: bool = true, p_error_type: ErrorType = ErrorType.SYSTEM, p_message: String = "", p_severity: Severity = Severity.INFO, p_context: Dictionary = {}):
		success = p_success
		error_type = p_error_type
		message = p_message
		severity = p_severity
		context = p_context
	
	# Factory methods for common results
	static func ok() -> ErrorResult:
		return ErrorResult.new(true)
	
	static func error(type: ErrorType, message: String, severity: Severity = Severity.ERROR, context: Dictionary = {}) -> ErrorResult:
		return ErrorResult.new(false, type, message, severity, context)

# Singleton instance for global error management
static var _instance: TakErrorManager = null

# Error logging and tracking
var errors_logged: int = 0
var warnings_logged: int = 0
var error_history: Array[Dictionary] = []
var max_history_size: int = 100

# Get singleton instance
static func get_instance() -> TakErrorManager:
	if not _instance:
		_instance = TakErrorManager.new()
	return _instance

# Log error with Godot's native error system
func log_error(error_type: ErrorType, message: String, severity: Severity = Severity.ERROR, context: Dictionary = {}) -> ErrorResult:
	var timestamp = Time.get_ticks_msec()
	
	# Use Godot's native error reporting
	match severity:
		Severity.INFO:
			print("[INFO] %s: %s" % [ErrorType.keys()[error_type], message])
		Severity.WARNING:
			push_warning("[%s] %s" % [ErrorType.keys()[error_type], message])
			warnings_logged += 1
		Severity.ERROR:
			push_error("[%s] %s" % [ErrorType.keys()[error_type], message])
			errors_logged += 1
		Severity.FATAL:
			push_error("[FATAL %s] %s" % [ErrorType.keys()[error_type], message])
			errors_logged += 1
			# Could trigger crash reporter or emergency save here
	
	# Track in history (limited size)
	var error_record = {
		"timestamp": timestamp,
		"type": error_type,
		"message": message,
		"severity": severity,
		"context": context
	}
	
	error_history.append(error_record)
	if error_history.size() > max_history_size:
		error_history.pop_front()
	
	return ErrorResult.new(false, error_type, message, severity, context)

# Validate placement with unified error handling
func validate_placement(stone_type: Stone.Type, position: Vector2i, game_state: GameState) -> ErrorResult:
	if not game_state:
		return log_error(ErrorType.SYSTEM, "Game state is null", Severity.ERROR)
	
	# Check bounds
	if position.x < 0 or position.x >= game_state.board.size or position.y < 0 or position.y >= game_state.board.size:
		return log_error(ErrorType.PLACEMENT, "Position out of bounds: %s" % position, Severity.WARNING, {"position": position})
	
	# Check if square is available
	var square = game_state.board.get_square(position.x, position.y)
	if square and square.has_standing_stone():
		return log_error(ErrorType.PLACEMENT, "Cannot place on standing stone at %s" % position, Severity.WARNING, {"position": position})
	
	# Check inventory
	var player = game_state.get_current_player()
	var inventory = game_state.get_inventory(player)
	
	if stone_type == Stone.Type.FLAT and inventory.flats <= 0:
		return log_error(ErrorType.PLACEMENT, "No flat stones remaining", Severity.WARNING, {"player": player})
	elif stone_type == Stone.Type.CAPSTONE and inventory.capstones <= 0:
		return log_error(ErrorType.PLACEMENT, "No capstones remaining", Severity.WARNING, {"player": player})
	
	# Opening phase restrictions
	if game_state.is_opening_turn() and stone_type != Stone.Type.FLAT:
		return log_error(ErrorType.GAME_RULE, "Only flat stones allowed in opening phase", Severity.WARNING)
	
	return ErrorResult.ok()

# Validate movement with unified error handling
func validate_movement(source: Vector2i, direction: Vector2i, drops: Array[int], game_state: GameState) -> ErrorResult:
	if not game_state:
		return log_error(ErrorType.SYSTEM, "Game state is null", Severity.ERROR)
	
	# Check source bounds
	if source.x < 0 or source.x >= game_state.board.size or source.y < 0 or source.y >= game_state.board.size:
		return log_error(ErrorType.MOVEMENT, "Source position out of bounds: %s" % source, Severity.WARNING, {"source": source})
	
	# Check if there are stones to move
	var source_square = game_state.board.get_square(source.x, source.y)
	if not source_square or source_square.is_empty():
		return log_error(ErrorType.MOVEMENT, "No stones at source position %s" % source, Severity.WARNING, {"source": source})
	
	# Check direction (must be orthogonal)
	if direction.x != 0 and direction.y != 0:
		return log_error(ErrorType.MOVEMENT, "Movement must be orthogonal", Severity.WARNING, {"direction": direction})
	
	if direction == Vector2i.ZERO:
		return log_error(ErrorType.MOVEMENT, "Movement direction cannot be zero", Severity.WARNING)
	
	# Check carry limit
	var total_stones = 0
	for drop in drops:
		total_stones += drop
	
	if total_stones > game_state.board.size:
		return log_error(ErrorType.MOVEMENT, "Carry limit exceeded: %d stones, limit %d" % [total_stones, game_state.board.size], Severity.WARNING, {"stones": total_stones, "limit": game_state.board.size})
	
	# Check destination squares
	var current_pos = source
	for drop in drops:
		current_pos += direction
		
		# Check bounds
		if current_pos.x < 0 or current_pos.x >= game_state.board.size or current_pos.y < 0 or current_pos.y >= game_state.board.size:
			return log_error(ErrorType.MOVEMENT, "Movement path goes out of bounds at %s" % current_pos, Severity.WARNING, {"position": current_pos})
		
		# Check for walls (except capstone can flatten)
		var dest_square = game_state.board.get_square(current_pos.x, current_pos.y)
		if dest_square and dest_square.has_standing_stone():
			# Check if we have a capstone to flatten it
			var stones_in_stack = source_square.get_all_stones()
			var has_capstone = false
			for stone in stones_in_stack:
				if stone.type == Stone.Type.CAPSTONE:
					has_capstone = true
					break
			
			if not has_capstone:
				return log_error(ErrorType.MOVEMENT, "Cannot move onto standing stone without capstone at %s" % current_pos, Severity.WARNING, {"position": current_pos})
	
	return ErrorResult.ok()

# Validate general game state
func validate_game_state(game_state: GameState) -> ErrorResult:
	if not game_state:
		return log_error(ErrorType.SYSTEM, "Game state is null", Severity.FATAL)
	
	if not game_state.board:
		return log_error(ErrorType.STATE, "Game board is null", Severity.ERROR)
	
	if game_state.board.size < 3 or game_state.board.size > 8:
		return log_error(ErrorType.GAME_RULE, "Invalid board size: %d" % game_state.board.size, Severity.ERROR, {"board_size": game_state.board.size})
	
	# Check turn consistency
	if game_state.get_turn_number() < 1:
		return log_error(ErrorType.STATE, "Invalid turn number: %d" % game_state.get_turn_number(), Severity.ERROR, {"turn_number": game_state.get_turn_number()})
	
	return ErrorResult.ok()

# Get error statistics
func get_error_stats() -> Dictionary:
	return {
		"errors_logged": errors_logged,
		"warnings_logged": warnings_logged,
		"total_logged": errors_logged + warnings_logged,
		"history_size": error_history.size(),
		"recent_errors": error_history.slice(-5) if error_history.size() > 5 else error_history.duplicate()
	}

# Clear error history
func clear_history():
	error_history.clear()
	errors_logged = 0
	warnings_logged = 0

# Factory methods for common error scenarios
static func placement_error(message: String, context: Dictionary = {}) -> ErrorResult:
	return get_instance().log_error(ErrorType.PLACEMENT, message, Severity.WARNING, context)

static func movement_error(message: String, context: Dictionary = {}) -> ErrorResult:
	return get_instance().log_error(ErrorType.MOVEMENT, message, Severity.WARNING, context)

static func game_rule_error(message: String, context: Dictionary = {}) -> ErrorResult:
	return get_instance().log_error(ErrorType.GAME_RULE, message, Severity.WARNING, context)

static func validation_error(message: String, context: Dictionary = {}) -> ErrorResult:
	return get_instance().log_error(ErrorType.VALIDATION, message, Severity.WARNING, context)

static func state_error(message: String, context: Dictionary = {}) -> ErrorResult:
	return get_instance().log_error(ErrorType.STATE, message, Severity.ERROR, context)

static func system_error(message: String, context: Dictionary = {}) -> ErrorResult:
	return get_instance().log_error(ErrorType.SYSTEM, message, Severity.ERROR, context)