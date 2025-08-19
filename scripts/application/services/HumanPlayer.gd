# Human player implementation for Tak game
# Handles human input processing and decision making through UI interactions
# Integrates with existing input systems and provides unified player interface
class_name HumanPlayer
extends IPlayer

# Human-specific properties
var move_validator: MoveValidator
var is_waiting_for_input: bool = true
var last_error_message: String = ""

# Human-specific performance tracking
var input_interactions: int = 0

# Constructor
func _init(p_player_info: IPlayer.PlayerInfo, p_game_state: GameState, p_decision_maker: IMoveDecisionMaker):
	super._init(p_player_info, p_game_state, p_decision_maker)
	
	# Create move validator for human move validation (with suggestions enabled)
	move_validator = MoveValidator.create_validator(game_state, true, true)
	
	# Verify we have a human decision maker
	if not p_decision_maker is HumanMoveDecisionMaker:
		push_error("HumanPlayer requires HumanMoveDecisionMaker, got: %s" % p_decision_maker.get_class())

# Override make_move() to add human-specific state management
func make_move():
	var start_time = Time.get_ticks_msec()
	
	# Check if waiting for input first
	var context = IMoveDecisionMaker.DecisionContext.new(game_state, player_info.player_color)
	if not decision_maker.is_ready_to_decide(context):
		is_waiting_for_input = true
		return create_waiting_result("Waiting for human input")
	
	# Call base class unified implementation (handles common performance tracking)
	var result = super.make_move()
	
	# Handle human-specific state updates
	if result.success:
		is_waiting_for_input = false
		last_error_message = ""
		
		var execution_time = Time.get_ticks_msec() - start_time
		print("HumanPlayer: %s executed move in %.2fms using unified execution" % [
			Stone.Player.keys()[player_info.player_color],
			execution_time
		])
	else:
		last_error_message = result.error_message
	
	return result

func cleanup():
	# Reset state
	is_waiting_for_input = true
	last_error_message = ""
	
	# Cleanup decision maker if it supports it
	if decision_maker and decision_maker.has_method("cleanup"):
		decision_maker.cleanup()

# Override status message to show human-specific state
func get_status_message() -> String:
	if not can_make_move():
		return super.get_status_message()
	
	if is_waiting_for_input:
		if decision_maker is HumanMoveDecisionMaker:
			var human_decision_maker = decision_maker as HumanMoveDecisionMaker
			return human_decision_maker.get_status_message()
		return "Waiting for input"
	
	return "Processing move"

# Override statistics to include human-specific data
func get_statistics() -> Dictionary:
	# Get base player statistics (includes common performance data)
	var stats = super.get_statistics()
	
	# Add human-specific statistics
	stats["human_specific"] = {
		"input_interactions": input_interactions,
		"is_waiting_for_input": is_waiting_for_input,
		"last_error": last_error_message
	}
	
	# Add decision maker stats if available
	if decision_maker and decision_maker.has_method("get_decision_maker_info"):
		stats["decision_maker"] = decision_maker.get_decision_maker_info()
	
	return stats

# Override reset statistics
func reset_statistics():
	# Call parent reset (handles common performance tracking)
	super.reset_statistics()
	
	# Reset human-specific statistics
	input_interactions = 0
	last_error_message = ""
	is_waiting_for_input = true

# Human-specific input handling methods

# Handle stone selection from reserves (delegated to decision maker)
func handle_stone_selection(stone_type: Stone.Type, source_index: int = -1) -> bool:
	input_interactions += 1
	
	if not decision_maker is HumanMoveDecisionMaker:
		last_error_message = "Invalid decision maker for human input"
		return false
	
	var human_decision_maker = decision_maker as HumanMoveDecisionMaker
	var success = human_decision_maker.handle_stone_selection(stone_type, source_index)
	
	if not success and human_decision_maker.pending_error_message != "":
		last_error_message = human_decision_maker.pending_error_message
	
	return success

# Handle board position clicks (delegated to decision maker)
func handle_board_position_click(position: Vector2i) -> bool:
	input_interactions += 1
	
	if not decision_maker is HumanMoveDecisionMaker:
		last_error_message = "Invalid decision maker for human input"
		return false
	
	var human_decision_maker = decision_maker as HumanMoveDecisionMaker
	var success = human_decision_maker.handle_board_position_click(position)
	
	if not success and human_decision_maker.pending_error_message != "":
		last_error_message = human_decision_maker.pending_error_message
	
	return success

# Handle stone type toggle (delegated to decision maker)
func handle_stone_type_toggle() -> bool:
	input_interactions += 1
	
	if not decision_maker is HumanMoveDecisionMaker:
		last_error_message = "Invalid decision maker for human input"
		return false
	
	var human_decision_maker = decision_maker as HumanMoveDecisionMaker
	var success = human_decision_maker.handle_stone_type_toggle()
	
	if not success and human_decision_maker.pending_error_message != "":
		last_error_message = human_decision_maker.pending_error_message
	
	return success

# Handle cancel/escape input
func cancel_current_decision():
	if decision_maker and decision_maker.has_method("cancel_decision"):
		decision_maker.cancel_decision()
	
	is_waiting_for_input = true
	last_error_message = ""

# Check if human has pending input/selection
func has_pending_input() -> bool:
	if decision_maker is HumanMoveDecisionMaker:
		var human_decision_maker = decision_maker as HumanMoveDecisionMaker
		return human_decision_maker.has_pending_input()
	return false

# Get current human decision state information
func get_decision_state_info() -> Dictionary:
	if decision_maker is HumanMoveDecisionMaker:
		var human_decision_maker = decision_maker as HumanMoveDecisionMaker
		return human_decision_maker.get_decision_maker_info()
	return {"type": "Unknown", "state": "No decision maker"}

# Utility methods for game integration

# Update game state and reset input state
func set_game_state(new_game_state: GameState):
	super.set_game_state(new_game_state)
	
	# Update move validator
	if move_validator:
		move_validator = MoveValidator.create_validator(new_game_state, true, true)
	
	# Reset input state for new game
	is_waiting_for_input = true
	last_error_message = ""

# Get last error message for UI display
func get_last_error() -> String:
	return last_error_message

# Check if player is currently waiting for input
func is_waiting_for_user_input() -> bool:
	return is_waiting_for_input and can_make_move()

# Execute move through the game system
func execute_move_through_game_system(move):
	return execute_move_unified(move)

# Static factory method for creating human players
static func create_human_player(player_color: Stone.Player, game_state: GameState, custom_name: String = "") -> HumanPlayer:
	# Create player info
	var player_info = IPlayer.create_human_info(player_color, custom_name)
	
	# Create human decision maker
	var decision_maker = HumanMoveDecisionMaker.create_for_player(game_state, player_color)
	
	# Create and return human player
	return HumanPlayer.new(player_info, game_state, decision_maker)

# Bridge for human player input handling
# Adapts input methods for GameController integration
class HumanInputBridge:
	extends RefCounted
	
	var human_player: HumanPlayer
	
	func _init(p_human_player: HumanPlayer):
		human_player = p_human_player
	
	# Bridge method for reserve interaction
	func handle_reserve_stone_selection(stone_type: Stone.Type, reserve_index: int = -1) -> bool:
		return human_player.handle_stone_selection(stone_type, reserve_index)
	
	# Bridge method for board clicks
	func handle_board_square_click(position: Vector2i) -> bool:
		return human_player.handle_board_position_click(position)
	
	# Bridge method for stone type toggles
	func handle_stone_orientation_toggle() -> bool:
		return human_player.handle_stone_type_toggle()
	
	# Bridge method for cancellation
	func handle_escape_or_cancel():
		human_player.cancel_current_decision()
	
	# Check if ready for move execution
	func is_move_ready() -> bool:
		if not human_player.decision_maker is HumanMoveDecisionMaker:
			return false
		
		var context = IMoveDecisionMaker.DecisionContext.new(human_player.game_state, human_player.player_info.player_color)
		return human_player.decision_maker.is_ready_to_decide(context)
	
	# Get current status for UI display
	func get_input_status() -> String:
		return human_player.get_status_message()
	
	# Get any error messages
	func get_error_message() -> String:
		return human_player.get_last_error()