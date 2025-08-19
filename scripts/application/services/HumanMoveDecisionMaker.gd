# Human move decision maker - handles user input and interaction for move selection
# Manages the flow from user interactions to Move object creation
# Decouples human input handling from game execution logic
class_name HumanMoveDecisionMaker
extends IMoveDecisionMaker

# Human-specific decision state
enum DecisionState {
	WAITING_FOR_INPUT,    # Waiting for user to select a stone or board position
	STONE_SELECTED,       # User has selected a stone from reserves
	SOURCE_SELECTED,      # User has selected a stack to move
	AWAITING_DESTINATION, # In movement mode, waiting for destination
	DECISION_READY        # Move is ready to be returned
}

# Properties for human decision management
var game_state: GameState
var player: Stone.Player
var current_state: DecisionState = DecisionState.WAITING_FOR_INPUT
var decision_ready: bool = false
var selected_move: Move = null

# Human input state
var selected_stone_type: Stone.Type = Stone.Type.FLAT
var selected_source_position: Vector2i = Vector2i(-1, -1)
var pending_error_message: String = ""

# Constructor
func _init(p_game_state: GameState, p_player: Stone.Player, additional_params: Dictionary = {}):
	game_state = p_game_state
	player = p_player
	reset_decision_state()

# Implementation of abstract method
func make_decision(context: DecisionContext) -> DecisionResult:
	var start_time = Time.get_ticks_msec()
	
	# Update internal context
	game_state = context.game_state
	player = context.player
	
	# Check if we have a decision ready
	if current_state == DecisionState.DECISION_READY and selected_move:
		var result = DecisionResult.new(true, selected_move, "", Time.get_ticks_msec() - start_time)
		reset_decision_state() # Reset for next decision
		return result
	
	# Check for any pending errors
	if pending_error_message != "":
		var error_result = DecisionResult.new(false, null, pending_error_message, Time.get_ticks_msec() - start_time)
		pending_error_message = "" # Clear error after reporting
		return error_result
	
	# Still waiting for human input
	return DecisionResult.new(false, null, "Waiting for human input", Time.get_ticks_msec() - start_time)

# Check if ready to make a decision (has move selected)
func is_ready_to_decide(context: DecisionContext) -> bool:
	return current_state == DecisionState.DECISION_READY and selected_move != null

# Handle stone selection from reserves
func handle_stone_selection(stone_type: Stone.Type, source_index: int = -1) -> bool:
	if current_state != DecisionState.WAITING_FOR_INPUT:
		pending_error_message = "Cannot select stone in current state"
		return false
	
	# Validate stone availability
	if not game_state.can_use_stone(player, stone_type):
		pending_error_message = "Stone type not available: %s" % Stone.Type.keys()[stone_type]
		return false
	
	# Check opening phase restrictions
	if game_state.is_opening_turn() and stone_type != Stone.Type.FLAT:
		pending_error_message = "Only flat stones allowed in opening phase"
		return false
	
	selected_stone_type = stone_type
	current_state = DecisionState.STONE_SELECTED
	return true

# Handle board position click for placement or movement
func handle_board_position_click(position: Vector2i) -> bool:
	match current_state:
		DecisionState.STONE_SELECTED:
			return handle_placement_attempt(position)
		DecisionState.WAITING_FOR_INPUT:
			return handle_movement_source_selection(position)
		DecisionState.SOURCE_SELECTED, DecisionState.AWAITING_DESTINATION:
			return handle_movement_destination_selection(position)
		_:
			pending_error_message = "Cannot handle board click in current state"
			return false

# Handle stone type toggle (flat <-> standing)
func handle_stone_type_toggle() -> bool:
	if current_state != DecisionState.STONE_SELECTED:
		pending_error_message = "No stone selected for type toggle"
		return false
	
	# Check opening phase restrictions
	if game_state.is_opening_turn():
		pending_error_message = "Cannot change stone type in opening phase"
		return false
	
	# Toggle between FLAT and STANDING (capstones can't be toggled)
	if selected_stone_type == Stone.Type.FLAT:
		selected_stone_type = Stone.Type.STANDING
		return true
	elif selected_stone_type == Stone.Type.STANDING:
		selected_stone_type = Stone.Type.FLAT
		return true
	else:
		pending_error_message = "Cannot toggle capstone orientation"
		return false

# Handle escape key or cancel action
func cancel_decision() -> void:
	reset_decision_state()

# Reset decision state to initial
func reset_decision_state():
	current_state = DecisionState.WAITING_FOR_INPUT
	decision_ready = false
	selected_move = null
	selected_stone_type = Stone.Type.FLAT
	selected_source_position = Vector2i(-1, -1)
	pending_error_message = ""

# Get current decision info for UI display
func get_decision_maker_info() -> Dictionary:
	return {
		"type": "Human",
		"description": "Human player input handler",
		"current_state": DecisionState.keys()[current_state],
		"selected_stone_type": Stone.Type.keys()[selected_stone_type] if current_state == DecisionState.STONE_SELECTED else "None",
		"selected_source": selected_source_position if selected_source_position != Vector2i(-1, -1) else "None"
	}

# Get user-friendly status message for UI
func get_status_message() -> String:
	match current_state:
		DecisionState.WAITING_FOR_INPUT:
			return "Select a stone from reserves or click a stack to move"
		DecisionState.STONE_SELECTED:
			var stone_name = Stone.Type.keys()[selected_stone_type]
			return "Selected %s stone - click board to place" % stone_name
		DecisionState.SOURCE_SELECTED, DecisionState.AWAITING_DESTINATION:
			var coord = Board.coordinate_to_alphanumeric(selected_source_position.x, selected_source_position.y)
			return "Selected stack at %s - click destination to move" % coord
		DecisionState.DECISION_READY:
			return "Move ready for execution"
		_:
			return "Unknown state"

# Check if the decision maker has any user input to offer
func has_pending_input() -> bool:
	return current_state != DecisionState.WAITING_FOR_INPUT

# Private methods for handling specific input types

func handle_placement_attempt(position: Vector2i) -> bool:
	# Create potential placement move
	var placement = PlacementMove.new(position, selected_stone_type, player)
	
	# Validate the placement
	var validation_error = placement.validate(game_state)
	if validation_error != "":
		# For occupied squares from reserves, just ignore the click (keep selection)
		if validation_error.begins_with("Cannot place from reserves on occupied"):
			return false # Keep stone selected, do nothing
		else:
			pending_error_message = "Cannot place: " + validation_error
			reset_decision_state()
			return false
	
	# Valid placement - set as selected move
	selected_move = placement
	current_state = DecisionState.DECISION_READY
	return true

func handle_movement_source_selection(position: Vector2i) -> bool:
	# Check if this position can be a movement source
	var source_error = game_state.get_source_selection_error(position)
	if source_error != "":
		# Check if it's a valid placement opportunity instead
		if current_state == DecisionState.WAITING_FOR_INPUT:
			pending_error_message = source_error
		return false
	
	selected_source_position = position
	current_state = DecisionState.SOURCE_SELECTED
	return true

func handle_movement_destination_selection(position: Vector2i) -> bool:
	if selected_source_position == Vector2i(-1, -1):
		pending_error_message = "No source position selected"
		return false
	
	# Create simple single-square movement
	# TODO: In future phases, this could handle complex multi-square movements
	var max_stones = game_state.get_max_moveable_stones(selected_source_position)
	var stone_count = 1 # Default to moving 1 stone for simplicity
	
	# Create potential movement
	var movement = StackMovement.new(selected_source_position, position, stone_count, player)
	
	# Validate the movement
	var validation_error = movement.validate(game_state)
	if validation_error != "":
		pending_error_message = "Cannot move: " + validation_error
		return false
	
	# Valid movement - set as selected move
	selected_move = movement
	current_state = DecisionState.DECISION_READY
	return true

# Static factory method
static func create_for_player(game_state: GameState, player: Stone.Player) -> HumanMoveDecisionMaker:
	return HumanMoveDecisionMaker.new(game_state, player)