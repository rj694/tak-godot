# Player interface for Tak game - abstracts human players
# Provides unified interface for player interaction and turn execution
# Enables clean separation between player logic and game logic
class_name IPlayer
extends RefCounted

# Player type enumeration
enum PlayerType {
	HUMAN   # Human player with manual input
}

# Player information structure
class PlayerInfo:
	var player_color: Stone.Player
	var player_type: PlayerType
	var display_name: String
	var additional_info: Dictionary # For human preferences, etc.
	
	func _init(p_color: Stone.Player, p_type: PlayerType, p_name: String = "", p_info: Dictionary = {}):
		player_color = p_color
		player_type = p_type
		display_name = p_name if p_name != "" else get_default_name()
		additional_info = p_info
	
	func get_default_name() -> String:
		var color_name = Stone.Player.keys()[player_color]
		var type_name = PlayerType.keys()[player_type]
		return "%s %s" % [color_name, type_name]

# Core player properties
var player_info: PlayerInfo
var game_state: GameState
var decision_maker: IMoveDecisionMaker
var turn_executor = null  # TurnExecutor instance - lazily initialised to avoid circular deps

# Common performance tracking
var moves_made: int = 0
var total_execution_time_ms: float = 0.0

# Constructor - must be called by subclasses
func _init(p_player_info: PlayerInfo, p_game_state: GameState, p_decision_maker: IMoveDecisionMaker = null):
	player_info = p_player_info
	game_state = p_game_state
	decision_maker = p_decision_maker
	# Note: turn_executor is initialised lazily on first use to avoid circular dependencies

# Abstract methods that must be implemented by concrete players

# Make a move for this player - returns execution result
func make_move():
	var start_time = Time.get_ticks_msec()
	
	# Unified implementation for all player types
	# Validate player can make a move
	var validation_error = validate_player_turn()
	if validation_error != "":
		return create_error_result(validation_error, "EXECUTION_FAILED")
	
	# Get decision from decision maker (human input)
	var context = IMoveDecisionMaker.DecisionContext.new(game_state, player_info.player_color)
	
	# Check if decision maker is ready (important for human players)
	if not decision_maker.is_ready_to_decide(context):
		return create_waiting_result("Waiting for player decision")
	
	var decision_result = decision_maker.make_decision(context)
	
	if not decision_result.success or not decision_result.selected_move:
		var error_msg = decision_result.error_message if decision_result.error_message != "" else "No move selected"
		return create_error_result(error_msg, "EXECUTION_FAILED")
	
	# Execute the move using unified turn executor
	var result = execute_move_unified(decision_result.selected_move)
	
	# Track common performance metrics
	var execution_time = Time.get_ticks_msec() - start_time
	total_execution_time_ms += execution_time
	
	if result.success:
		moves_made += 1
	
	return result

# Check if this player can make a move in current game state
func can_make_move() -> bool:
	if not game_state or game_state.is_game_over():
		return false
	return game_state.get_current_player() == player_info.player_color

# Get player information
func get_player_info() -> PlayerInfo:
	return player_info

# Cleanup player resources when game ends or player is removed
func cleanup():
	# Default implementation does nothing - override if needed
	pass

# Optional methods with default implementations

# Update game state reference (useful for game resets)
func set_game_state(new_game_state: GameState):
	game_state = new_game_state
	if decision_maker:
		# Update decision maker's game state if possible
		if decision_maker.has_method("set_game_state"):
			decision_maker.set_game_state(new_game_state)
	
	# Clear turn executor so it will be recreated with new game state
	turn_executor = null

# Get player display name
func get_display_name() -> String:
	return player_info.display_name

# Get player color
func get_player_color() -> Stone.Player:
	return player_info.player_color

# Get player type
func get_player_type() -> PlayerType:
	return player_info.player_type

# Check if this is a human player
func is_human() -> bool:
	return player_info.player_type == PlayerType.HUMAN


# Get statistics about this player's performance (override for specific stats)
func get_statistics() -> Dictionary:
	return {
		"player_name": get_display_name(),
		"player_color": Stone.Player.keys()[player_info.player_color],
		"player_type": PlayerType.keys()[player_info.player_type],
		"can_make_move": can_make_move(),
		"additional_info": player_info.additional_info,
		"performance": {
			"moves_made": moves_made,
			"total_execution_time_ms": total_execution_time_ms,
			"average_execution_time_ms": total_execution_time_ms / max(1, moves_made)
		}
	}

# Reset player statistics (override if tracking performance)
func reset_statistics():
	# Reset common performance tracking
	moves_made = 0
	total_execution_time_ms = 0.0

# Get current status message for UI display (override for player-specific status)
func get_status_message() -> String:
	if not can_make_move():
		if game_state.is_game_over():
			return "Game Over"
		else:
			return "Waiting for turn"
	return "Ready to play"

# Utility methods for subclass convenience

# Validate that this player can act in current game state
func validate_player_turn() -> String:
	if not game_state:
		return "No game state available"
	
	if game_state.is_game_over():
		return "Game is over"
	
	if game_state.get_current_player() != player_info.player_color:
		var current_player_name = Stone.Player.keys()[game_state.get_current_player()]
		return "Not this player's turn (current: %s)" % current_player_name
	
	return "" # No error

# Check if player has a valid decision maker
func has_decision_maker() -> bool:
	return decision_maker != null

# Get decision maker information for debugging
func get_decision_maker_info() -> Dictionary:
	if decision_maker:
		return decision_maker.get_decision_maker_info()
	return {"type": "None", "description": "No decision maker assigned"}

# Static factory methods for creating player info

# Create player info for human player
static func create_human_info(player_color: Stone.Player, display_name: String = "") -> PlayerInfo:
	return PlayerInfo.new(player_color, PlayerType.HUMAN, display_name)


# Utility method for validating player compatibility
static func validate_player_compatibility(player1: IPlayer, player2: IPlayer) -> String:
	if not player1 or not player2:
		return "One or both players are null"
	
	if player1.get_player_color() == player2.get_player_color():
		return "Players cannot have the same color"
	
	# Ensure we have both white and black
	var has_white = false
	var has_black = false
	
	if player1.get_player_color() == Stone.Player.WHITE:
		has_white = true
	if player1.get_player_color() == Stone.Player.BLACK:
		has_black = true
	if player2.get_player_color() == Stone.Player.WHITE:
		has_white = true
	if player2.get_player_color() == Stone.Player.BLACK:
		has_black = true
	
	if not has_white or not has_black:
		return "Must have one white and one black player"
	
	return "" # No error

# Unified move execution - uses direct execution to avoid circular dependencies
func execute_move_unified(move):
	if not move:
		return create_error_result("No move to execute", "EXECUTION_FAILED")
	
	# Validate move first
	var validation_error = move.validate(game_state)
	if validation_error != "":
		return create_error_result(validation_error, "INVALID_MOVE")
	
	# Execute move directly using the game state
	var move_result = move.execute(game_state)
	
	if move_result == 0:  # SUCCESS (assuming 0 = success)
		# End the turn after successful execution
		game_state.end_turn()
		return create_success_result()
	else:
		# Handle execution failure
		var error_msg = "Move execution failed"
		return create_error_result(error_msg, "EXECUTION_FAILED")

# Set custom turn executor (for visual/animated execution)
# This allows external code to provide a TurnExecutor without circular deps
func set_turn_executor(executor):
	turn_executor = executor

# Get the current turn executor (may be null)
func get_turn_executor():
	return turn_executor

# Helper methods to create execution results without complex type dependencies
func create_success_result():
	# Create a simple result object
	var result = RefCounted.new()
	result.set("success", true)
	result.set("move_result", "SUCCESS")
	result.set("error_message", "")
	result.set("execution_time_ms", 0.0)
	return result

func create_error_result(error_msg: String, result_type: String = "EXECUTION_FAILED"):
	var result = RefCounted.new()
	result.set("success", false)
	result.set("move_result", result_type)
	result.set("error_message", error_msg)
	result.set("execution_time_ms", 0.0)
	return result

func create_waiting_result(msg: String):
	var result = RefCounted.new()
	result.set("success", false)
	result.set("move_result", "WAITING_FOR_INPUT")
	result.set("error_message", msg)
	result.set("execution_time_ms", 0.0)
	return result
