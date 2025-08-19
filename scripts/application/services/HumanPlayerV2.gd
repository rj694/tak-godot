# Human Player V2 - Updated for Phase 3 standardisation
# Handles human input processing without interface dependencies
# Simplified following Godot-native patterns with direct class usage
class_name HumanPlayerV2
extends RefCounted

# Player information (simplified from interface)
class PlayerInfo:
	var player_color: Stone.Player
	var player_name: String
	var time_limit_seconds: int
	
	func _init(p_color: Stone.Player, p_name: String = "", p_time_limit: int = 0):
		player_color = p_color
		player_name = p_name if p_name != "" else ("White" if p_color == Stone.Player.WHITE else "Black")
		time_limit_seconds = p_time_limit

# Move result (simplified from interface)
class MoveResult:
	var success: bool
	var move: Move
	var error_message: String
	var execution_time_ms: float
	var is_waiting: bool
	
	func _init(p_success: bool, p_move: Move = null, p_error: String = "", p_time: float = 0.0, p_waiting: bool = false):
		success = p_success
		move = p_move
		error_message = p_error
		execution_time_ms = p_time
		is_waiting = p_waiting

# Core player properties
var player_info: PlayerInfo
var game_state: GameState
var decision_maker: HumanMoveDecisionMaker
var move_validator: MoveValidator

# Human-specific state
var is_waiting_for_input: bool = true
var last_error_message: String = ""
var input_interactions: int = 0

# Performance tracking
var moves_made: int = 0
var total_move_time_ms: float = 0.0
var average_move_time_ms: float = 0.0

# Constructor (direct classes only - no interfaces)
func _init(p_player_info: PlayerInfo, p_game_state: GameState, p_decision_maker: HumanMoveDecisionMaker = null):
	player_info = p_player_info
	game_state = p_game_state
	
	# Create decision maker if not provided
	decision_maker = p_decision_maker if p_decision_maker else HumanMoveDecisionMaker.new()
	
	# Create move validator for human move validation (with suggestions enabled)
	move_validator = MoveValidator.create_validator(game_state, true, true)
	
	print("HumanPlayerV2: Created %s player" % player_info.player_name)

# Make a move (simplified logic)
func make_move() -> MoveResult:
	var start_time = Time.get_ticks_msec()
	
	# Check if we're waiting for input
	if not decision_maker or is_waiting_for_input:
		return create_waiting_result("Waiting for human input")
	
	# Get decision from decision maker (concrete class method)
	var decision_context = create_decision_context()
	var decision_result = decision_maker.make_decision(decision_context)
	
	if not decision_result or not decision_result.success:
		var error = decision_result.error_message if decision_result else "Decision making failed"
		return create_error_result(error)
	
	# Validate the move
	if move_validator:
		var validation_result = move_validator.validate_move(decision_result.move)
		if not validation_result.is_valid:
			return create_error_result("Invalid move: %s" % validation_result.error_message)
	
	# Update performance tracking
	var execution_time = Time.get_ticks_msec() - start_time
	moves_made += 1
	total_move_time_ms += execution_time
	average_move_time_ms = total_move_time_ms / moves_made
	
	# Reset waiting state
	is_waiting_for_input = false
	last_error_message = ""
	
	print("HumanPlayerV2: %s made move in %.2fms" % [player_info.player_name, execution_time])
	
	return MoveResult.new(true, decision_result.move, "", execution_time)

# Create decision context (simplified from interface)
func create_decision_context() -> Dictionary:
	return {
		"game_state": game_state,
		"player": player_info.player_color,
		"turn_number": game_state.get_turn_number(),
		"is_opening": game_state.is_opening_turn()
	}

# Handle input interaction (for UI integration)
func handle_input_interaction(interaction_type: String, data: Dictionary = {}):
	input_interactions += 1
	
	# Delegate to decision maker if it supports input handling
	if decision_maker and decision_maker.has_method("handle_input"):
		decision_maker.handle_input(interaction_type, data)
	
	# Update waiting state based on decision maker readiness
	update_waiting_state()

# Update waiting for input state
func update_waiting_state():
	if decision_maker and decision_maker.has_method("is_ready_to_decide"):
		var context = create_decision_context()
		is_waiting_for_input = not decision_maker.is_ready_to_decide(context)
	else:
		# Default to waiting if we can't check readiness
		is_waiting_for_input = true

# Get current player state
func get_player_state() -> Dictionary:
	return {
		"player_name": player_info.player_name,
		"player_color": player_info.player_color,
		"is_waiting": is_waiting_for_input,
		"moves_made": moves_made,
		"average_move_time": average_move_time_ms,
		"input_interactions": input_interactions,
		"last_error": last_error_message
	}

# Reset player state (for new game)
func reset():
	is_waiting_for_input = true
	last_error_message = ""
	input_interactions = 0
	moves_made = 0
	total_move_time_ms = 0.0
	average_move_time_ms = 0.0
	
	# Reset decision maker if it supports reset
	if decision_maker and decision_maker.has_method("reset"):
		decision_maker.reset()
	
	print("HumanPlayerV2: %s player state reset" % player_info.player_name)

# Set error message
func set_error_message(message: String):
	last_error_message = message
	print("HumanPlayerV2: Error for %s - %s" % [player_info.player_name, message])

# Check if player is ready to make a move
func is_ready_to_move() -> bool:
	return not is_waiting_for_input and decision_maker != null

# Get player performance statistics
func get_performance_stats() -> Dictionary:
	return {
		"moves_made": moves_made,
		"total_move_time_ms": total_move_time_ms,
		"average_move_time_ms": average_move_time_ms,
		"input_interactions": input_interactions,
		"success_rate": 1.0  # Human players don't fail moves, they just make invalid ones
	}

# Create result helper methods
func create_waiting_result(message: String) -> MoveResult:
	return MoveResult.new(false, null, message, 0.0, true)

func create_error_result(error_message: String) -> MoveResult:
	last_error_message = error_message
	return MoveResult.new(false, null, error_message)

func create_success_result(move: Move, execution_time: float) -> MoveResult:
	return MoveResult.new(true, move, "", execution_time)

# Factory method for easy creation
static func create_human_player(player_color: Stone.Player, game_state: GameState, player_name: String = "") -> HumanPlayerV2:
	var player_info = PlayerInfo.new(player_color, player_name)
	var decision_maker = HumanMoveDecisionMaker.new()
	
	return HumanPlayerV2.new(player_info, game_state, decision_maker)

# Get player color
func get_player_color() -> Stone.Player:
	return player_info.player_color

# Get player name
func get_player_name() -> String:
	return player_info.player_name

# Check if this is a human player (always true for this class)
func is_human() -> bool:
	return true