# Move Coordinator - Orchestrates move execution using the command and strategy patterns
# Handles move validation, execution, and visual feedback coordination
# Bridges between input events and the execution strategy system
class_name MoveCoordinator
extends Node

# Core components
var observable_game_state: ObservableGameState
var game_flow_controller: GameFlowController
var execution_context: IExecutionStrategy.ExecutionContext
var current_executor: IExecutionStrategy

# Move state management
enum MoveState {
	IDLE,                    # No move in progress
	STONE_SELECTED,          # Stone selected from reserve
	SOURCE_SELECTED,         # Source position selected for movement
	EXECUTING_MOVE,          # Move being executed
	ANIMATING               # Animation in progress
}

var current_state: MoveState = MoveState.IDLE
var selected_stone_type: Stone.Type = Stone.Type.FLAT
var selected_player: Stone.Player = Stone.Player.WHITE
var selected_source_position: Vector2i = Vector2i(-1, -1)
var pending_move: Move = null

# Visual feedback management
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve
var ui_service: UIService

# Move validation
var move_validator: MoveValidator

# Performance tracking
var moves_executed: int = 0
var total_execution_time_ms: float = 0.0

# Signals for coordination
signal move_started(move: Move)
signal move_completed(move: Move, success: bool)
signal move_failed(move: Move, error: String)
signal state_changed(old_state: MoveState, new_state: MoveState)

# Constructor
func _init():
	pass

# Initialise with required components
func initialize(p_observable_state: ObservableGameState, p_game_flow: GameFlowController, p_context: IExecutionStrategy.ExecutionContext):
	observable_game_state = p_observable_state
	game_flow_controller = p_game_flow
	execution_context = p_context
	
	# Extract visual components from context
	board_visual = p_context.board_visual
	white_reserve = p_context.white_reserve
	black_reserve = p_context.black_reserve
	ui_service = p_context.ui_service
	
	# Create move validator
	move_validator = MoveValidator.create_validator(observable_game_state.get_game_state(), true, true)
	
	# Set default execution strategy
	set_execution_strategy(IExecutionStrategy.ExecutionMode.IMMEDIATE)
	
	print("MoveCoordinator: Initialized with execution context")

# Move execution strategies

# Set the execution strategy mode
func set_execution_strategy(mode: IExecutionStrategy.ExecutionMode):
	current_executor = IExecutionStrategy.create_strategy(mode, execution_context)
	
	if current_executor:
		print("MoveCoordinator: Using %s execution strategy" % IExecutionStrategy.ExecutionMode.keys()[mode])
	else:
		print("MoveCoordinator: Failed to create execution strategy, using immediate fallback")
		current_executor = ImmediateExecutor.new(execution_context)

# Execute move using current strategy
func execute_move(move: Move) -> IExecutionStrategy.ExecutionResult:
	if not move or not current_executor:
		return create_error_result("Invalid move or executor")
	
	var start_time = Time.get_ticks_msec()
	
	# Change state to executing
	change_state(MoveState.EXECUTING_MOVE)
	
	# Notify observers
	move_started.emit(move)
	
	# Execute using current strategy
	var result = current_executor.execute_move(move)
	
	# Track performance
	var execution_time = Time.get_ticks_msec() - start_time
	total_execution_time_ms += execution_time
	
	if result.success:
		moves_executed += 1
		move_completed.emit(move, true)
		
		# Update visual feedback
		update_visual_feedback("Move executed successfully", true)
		
		# Reset state
		reset_move_state()
	else:
		move_failed.emit(move, result.error_message)
		
		# Update visual feedback
		update_visual_feedback("Move failed: " + result.error_message, false)
		
		# Return to previous state
		change_state(MoveState.IDLE)
	
	return result

# Input handling methods

# Handle stone selection from reserve
func handle_reserve_selection(player: Stone.Player, stone_type: Stone.Type):
	if not can_select_from_reserve(player, stone_type):
		update_visual_feedback("Cannot select " + get_stone_type_name(stone_type), false)
		return
	
	selected_player = player
	selected_stone_type = stone_type
	change_state(MoveState.STONE_SELECTED)
	
	update_visual_feedback("Selected " + get_stone_type_name(stone_type) + " for placement", true)
	highlight_valid_placement_positions()

# Handle board click for placement or movement
func handle_board_click(position: Vector2i):
	match current_state:
		MoveState.STONE_SELECTED:
			# Attempt stone placement
			attempt_stone_placement(position)
		
		MoveState.IDLE:
			# Check if clicking on occupied square for movement
			attempt_source_selection(position)
		
		MoveState.SOURCE_SELECTED:
			# Attempt stack movement
			attempt_stack_movement(position)
		
		_:
			# Invalid state for board click
			update_visual_feedback("Cannot interact with board in current state", false)

# Handle board hover for visual feedback
func handle_board_hover(position: Vector2i):
	match current_state:
		MoveState.STONE_SELECTED:
			# Show placement preview
			show_placement_preview(position)
		
		MoveState.SOURCE_SELECTED:
			# Show movement preview
			show_movement_preview(position)

# Cancel current action
func cancel_current_action():
	match current_state:
		MoveState.STONE_SELECTED:
			clear_reserve_selection()
		
		MoveState.SOURCE_SELECTED:
			clear_source_selection()
		
		MoveState.EXECUTING_MOVE, MoveState.ANIMATING:
			# Cannot cancel during execution
			update_visual_feedback("Cannot cancel during move execution", false)
			return
	
	reset_move_state()
	update_visual_feedback("Action cancelled", true)

# Move attempt methods

# Attempt to place stone at position
func attempt_stone_placement(position: Vector2i):
	var placement_move = PlacementMove.new(position, selected_stone_type, selected_player)
	
	# Validate move
	var validation_result = move_validator.validate_placement(placement_move)
	if not validation_result.is_valid:
		update_visual_feedback(validation_result.error_message, false)
		return
	
	# Execute move
	var result = execute_move(placement_move)
	
	if result.success:
		# End turn if move succeeded
		game_flow_controller.end_turn()

# Attempt to select source position for movement
func attempt_source_selection(position: Vector2i):
	var square = observable_game_state.get_game_state().board.get_square(position.x, position.y)
	
	if square.get_stack_height() == 0:
		update_visual_feedback("No stones to move", false)
		return
	
	if square.get_controlling_player() != game_flow_controller.get_current_player():
		update_visual_feedback("Can only move your own stones", false)
		return
	
	selected_source_position = position
	change_state(MoveState.SOURCE_SELECTED)
	
	update_visual_feedback("Source selected, choose destination", true)
	highlight_valid_movement_positions(position)

# Attempt to move stack to position
func attempt_stack_movement(target_position: Vector2i):
	# Implement simple single-stone movement
	# TODO: Implement multi-stone movement with path selection
	
	var movement = StackMovement.new(selected_source_position, target_position, 1, game_flow_controller.get_current_player())
	
	# Validate move
	var validation_result = move_validator.validate_movement(movement)
	if not validation_result.is_valid:
		update_visual_feedback(validation_result.error_message, false)
		return
	
	# Execute move
	var result = execute_move(movement)
	
	if result.success:
		# End turn if move succeeded
		game_flow_controller.end_turn()

# Validation methods

# Check if player can select from reserve
func can_select_from_reserve(player: Stone.Player, stone_type: Stone.Type) -> bool:
	# Must be current player's turn
	if player != game_flow_controller.get_current_player():
		return false
	
	# Must be able to act
	if not game_flow_controller.can_current_player_act():
		return false
	
	# Must have stones available
	return observable_game_state.get_stone_count(player, stone_type) > 0

# Visual feedback methods

# Update UI with feedback message
func update_visual_feedback(message: String, success: bool):
	if ui_service:
		ui_service.update_info_label(message)
	
	print("MoveCoordinator: %s" % message)

# Highlight valid placement positions
func highlight_valid_placement_positions():
	if not board_visual:
		return
	
	# Clear existing highlights
	board_visual.clear_all_highlights()
	
	# Highlight valid positions for current stone type
	for x in range(observable_game_state.get_game_state().board.size):
		for y in range(observable_game_state.get_game_state().board.size):
			var position = Vector2i(x, y)
			var test_move = PlacementMove.new(position, selected_stone_type, selected_player)
			
			if move_validator.validate_placement(test_move).is_valid:
				board_visual.highlight_square(x, y, TakConstants.HIGHLIGHT_VALID)

# Highlight valid movement positions
func highlight_valid_movement_positions(source: Vector2i):
	if not board_visual:
		return
	
	# Clear existing highlights
	board_visual.clear_all_highlights()
	
	# Highlight source
	board_visual.highlight_square(source.x, source.y, TakConstants.HIGHLIGHT_SOURCE)
	
	# Highlight valid destinations
	for x in range(observable_game_state.get_game_state().board.size):
		for y in range(observable_game_state.get_game_state().board.size):
			var target = Vector2i(x, y)
			if target == source:
				continue
			
			var test_move = StackMovement.new(source, target, 1, game_flow_controller.get_current_player())
			
			if move_validator.validate_movement(test_move).is_valid:
				board_visual.highlight_square(x, y, TakConstants.HIGHLIGHT_VALID)

# Show placement preview
func show_placement_preview(position: Vector2i):
	if not board_visual:
		return
	
	var test_move = PlacementMove.new(position, selected_stone_type, selected_player)
	var is_valid = move_validator.validate_placement(test_move).is_valid
	
	var highlight_type = TakConstants.HIGHLIGHT_VALID if is_valid else TakConstants.HIGHLIGHT_INVALID
	board_visual.highlight_square(position.x, position.y, highlight_type)

# Show movement preview
func show_movement_preview(position: Vector2i):
	if not board_visual:
		return
	
	var test_move = StackMovement.new(selected_source_position, position, 1, game_flow_controller.get_current_player())
	var is_valid = move_validator.validate_movement(test_move).is_valid
	
	var highlight_type = TakConstants.HIGHLIGHT_VALID if is_valid else TakConstants.HIGHLIGHT_INVALID
	board_visual.highlight_square(position.x, position.y, highlight_type)

# State management

# Change move state and notify observers
func change_state(new_state: MoveState):
	var old_state = current_state
	current_state = new_state
	
	state_changed.emit(old_state, new_state)
	
	print("MoveCoordinator: State changed from %s to %s" % [
		MoveState.keys()[old_state],
		MoveState.keys()[new_state]
	])

# Reset move state to idle
func reset_move_state():
	clear_reserve_selection()
	clear_source_selection()
	clear_visual_highlights()
	change_state(MoveState.IDLE)

# Clear reserve selection
func clear_reserve_selection():
	selected_stone_type = Stone.Type.FLAT
	selected_player = Stone.Player.WHITE

# Clear source selection
func clear_source_selection():
	selected_source_position = Vector2i(-1, -1)

# Clear visual highlights
func clear_visual_highlights():
	if board_visual:
		board_visual.clear_all_highlights()

# Utility methods

# Get readable stone type name
func get_stone_type_name(stone_type: Stone.Type) -> String:
	match stone_type:
		Stone.Type.FLAT:
			return "flat stone"
		Stone.Type.STANDING:
			return "standing stone"
		Stone.Type.CAPSTONE:
			return "capstone"
		_:
			return "unknown stone"

# Create error result
func create_error_result(message: String) -> IExecutionStrategy.ExecutionResult:
	return IExecutionStrategy.ExecutionResult.new(
		false,
		Move.MoveResult.EXECUTION_FAILED,
		message,
		0.0,
		"MOVE_COORDINATOR"
	)

# Statistics and debugging

# Get move coordinator statistics
func get_statistics() -> Dictionary:
	return {
		"current_state": MoveState.keys()[current_state],
		"moves_executed": moves_executed,
		"total_execution_time_ms": total_execution_time_ms,
		"average_execution_time_ms": total_execution_time_ms / max(1, moves_executed),
		"selected_stone_type": Stone.Type.keys()[selected_stone_type],
		"selected_player": Stone.Player.keys()[selected_player]
	}

# Reset statistics
func reset_statistics():
	moves_executed = 0
	total_execution_time_ms = 0.0

# Cleanup
func cleanup():
	reset_move_state()
	reset_statistics()
	
	if move_validator:
		move_validator = null
	
	print("MoveCoordinator: Cleaned up")

# Factory methods

# Create move coordinator for game
static func create_for_game(observable_state: ObservableGameState, game_flow: GameFlowController, context: IExecutionStrategy.ExecutionContext) -> MoveCoordinator:
	var coordinator = MoveCoordinator.new()
	coordinator.initialize(observable_state, game_flow, context)
	return coordinator

# Create move coordinator for testing
static func create_for_testing(observable_state: ObservableGameState) -> MoveCoordinator:
	var game_flow = GameFlowController.create_for_testing(observable_state)
	var context = IExecutionStrategy.create_logic_context(observable_state.get_game_state())
	
	var coordinator = MoveCoordinator.new()
	coordinator.initialize(observable_state, game_flow, context)
	return coordinator