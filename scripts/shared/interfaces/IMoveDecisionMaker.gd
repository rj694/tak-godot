# Interface for move decision making - separates decision logic from execution
# Enables clean separation between human input handling and game logic
# Follows Strategy Pattern for different decision-making approaches
class_name IMoveDecisionMaker
extends RefCounted

# Decision context containing game state and player information
class DecisionContext:
	var game_state: GameState
	var player: Stone.Player
	var time_limit_ms: float # Optional time limit for decision
	
	func _init(p_game_state: GameState, p_player: Stone.Player, p_time_limit: float = -1.0):
		game_state = p_game_state
		player = p_player
		time_limit_ms = p_time_limit
	
	# Validates that the context is ready for decision making
	func is_valid() -> bool:
		return game_state != null and game_state.get_current_player() == player and not game_state.is_game_over()

# Result of a move decision attempt
class DecisionResult:
	var success: bool
	var selected_move: Move
	var error_message: String
	var decision_time_ms: float
	var confidence: float # Optional confidence score (0.0-1.0)
	
	func _init(p_success: bool = false, p_move: Move = null, p_error: String = "", p_time: float = 0.0, p_confidence: float = 0.0):
		success = p_success
		selected_move = p_move
		error_message = p_error
		decision_time_ms = p_time
		confidence = p_confidence

# Abstract method that must be implemented by concrete decision makers
# Returns the selected move or null if no decision could be made
func make_decision(context: DecisionContext) -> DecisionResult:
	push_error("IMoveDecisionMaker.make_decision() must be implemented by subclass")
	return DecisionResult.new(false, null, "Abstract method not implemented")

# Optional method to check if decision maker is ready to make decisions
# Useful for human input handlers that may be waiting for user interaction
func is_ready_to_decide(context: DecisionContext) -> bool:
	return context.is_valid()

# Optional method to cancel an ongoing decision process
# Useful for interactive decision makers
func cancel_decision() -> void:
	# Default implementation does nothing
	pass

# Optional method to get information about the decision maker
func get_decision_maker_info() -> Dictionary:
	return {
		"type": "Unknown",
		"description": "Generic decision maker"
	}

# Factory method to create appropriate decision maker based on player type
static func create_decision_maker(player_type: String, game_state: GameState, player: Stone.Player, additional_params: Dictionary = {}) -> IMoveDecisionMaker:
	match player_type.to_lower():
		"human":
			return HumanMoveDecisionMaker.new(game_state, player, additional_params)
		_:
			push_error("Unknown player type: %s" % player_type)
			return null

# Utility method to validate a potential move before returning it
static func validate_move_decision(move: Move, context: DecisionContext) -> String:
	if not move:
		return "No move selected"
	
	if move.player != context.player:
		return "Move player mismatch"
	
	return move.validate(context.game_state)
