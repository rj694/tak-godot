# State exception for game state and transition errors
class_name StateException
extends TakException

# State-specific context
var current_state: String
var attempted_transition: String
var expected_state: String

# Constructor
func _init(p_error_code: ErrorCode, p_current_state: String = "", 
           p_attempted_transition: String = "", p_message: String = "") -> void:
	current_state = p_current_state
	attempted_transition = p_attempted_transition
	
	# Build context
	var state_context = {}
	if p_current_state != "":
		state_context["current_state"] = p_current_state
	if p_attempted_transition != "":
		state_context["attempted_transition"] = p_attempted_transition
	
	super(p_error_code, p_message, state_context)

# Factory methods for common state errors
static func invalid_state(current: String, expected: String) -> StateException:
	var exc = StateException.new(
		ErrorCode.INVALID_STATE,
		current,
		"",
		"Invalid state: %s (expected: %s)" % [current, expected]
	)
	exc.expected_state = expected
	exc.context["expected_state"] = expected
	return exc

static func transition_error(from_state: String, to_state: String, reason: String = "") -> StateException:
	var msg = "Cannot transition from %s to %s" % [from_state, to_state]
	if reason != "":
		msg += ": " + reason
	return StateException.new(
		ErrorCode.STATE_TRANSITION_ERROR,
		from_state,
		to_state,
		msg
	)

static func turn_type_conflict(current_type: GameState.TurnType, attempted_action: String) -> StateException:
	var exc = StateException.new(
		ErrorCode.TURN_TYPE_CONFLICT,
		GameState.TurnType.keys()[current_type],
		attempted_action,
		"Cannot %s - turn type is already %s" % [attempted_action, GameState.TurnType.keys()[current_type]]
	)
	exc.context["turn_type"] = GameState.TurnType.keys()[current_type]
	exc.context["attempted_action"] = attempted_action
	return exc

static func game_already_over(winning_player: Stone.Player, end_condition: GameState.EndCondition) -> StateException:
	var exc = StateException.new(
		ErrorCode.GAME_ALREADY_OVER,
		"GAME_OVER",
		"",
		"Game has already ended - %s wins by %s" % [
			Stone.Player.keys()[winning_player],
			GameState.EndCondition.keys()[end_condition]
		]
	)
	exc.context["winner"] = Stone.Player.keys()[winning_player]
	exc.context["end_condition"] = GameState.EndCondition.keys()[end_condition]
	return exc

static func not_your_turn(current_player: Stone.Player, attempting_player: Stone.Player) -> StateException:
	var exc = StateException.new(
		ErrorCode.NOT_YOUR_TURN,
		Stone.Player.keys()[current_player],
		Stone.Player.keys()[attempting_player],
		"It is %s's turn, not %s's" % [
			Stone.Player.keys()[current_player],
			Stone.Player.keys()[attempting_player]
		]
	)
	exc.context["current_player"] = Stone.Player.keys()[current_player]
	exc.context["attempting_player"] = Stone.Player.keys()[attempting_player]
	return exc