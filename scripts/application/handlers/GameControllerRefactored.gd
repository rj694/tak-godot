# Refactored Game Controller - Lightweight coordinator using focused managers
# Significantly reduced complexity by delegating responsibilities to specialised managers
class_name GameControllerRefactored
extends Node

# Manager components - each handles a focused responsibility
var movement_manager: MovementManager
var input_manager: InputManager
var visual_coordinator: VisualUpdateCoordinator
var game_flow_controller: GameFlowController

# Core services (retained)
var ui_service: UIService
var debug_service: DebugService
var debug_ui_manager: DebugUIManager
var camera_controller: CameraController
var reserve_interaction: ReserveInteraction
var history_viewer: HistoryViewer

# Game components
var game_state: GameState
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve
var camera: Camera3D

# Settings
var show_tak_notifications: bool = true

# State tracking
var ptn_connections_established: bool = false

# Logging
var logger = TakLogger.get_global()

# Signals for external communication
signal test_event_occurred(event_type: String, message: String)
signal return_to_menu_requested()
signal game_restart_requested()

# Initialise the refactored controller
func initialize(p_game_state: GameState, p_board_visual: BoardVisual, p_white_reserve: StoneReserve, p_black_reserve: StoneReserve, p_camera: Camera3D, p_ui_root: Control, p_show_tak_notifications: bool = true):
	# Store references
	game_state = p_game_state
	board_visual = p_board_visual
	white_reserve = p_white_reserve
	black_reserve = p_black_reserve
	camera = p_camera
	show_tak_notifications = p_show_tak_notifications
	
	logger.info("GameControllerRefactored", "Starting initialisation")
	
	# Create core services first
	setup_core_services(p_ui_root)
	
	# Create and initialise managers
	setup_managers()
	
	# Connect all signals
	setup_signal_connections()
	
	# Defer final initialisation
	call_deferred("finalize_initialization")
	
	# Enable input processing
	set_process_unhandled_input(true)
	
	logger.info("GameControllerRefactored", "Initialisation complete")

# Create core services
func setup_core_services(ui_root: Control):
	# Debug UI manager
	debug_ui_manager = DebugUIManager.new()
	add_child(debug_ui_manager)
	debug_ui_manager.initialize(true)
	
	# UI service
	ui_service = UIService.new()
	add_child(ui_service)
	ui_service.initialize(ui_root, debug_ui_manager)
	
	# Debug service
	debug_service = DebugService.new()
	add_child(debug_service)
	debug_service.initialize(game_state, board_visual, white_reserve, black_reserve)
	
	# Camera controller
	camera_controller = CameraController.new()
	add_child(camera_controller)
	camera_controller.initialize(camera, Vector3.ZERO)
	camera_controller.adjust_for_board_size(game_state.board.size)
	
	# Reserve interaction
	reserve_interaction = ReserveInteraction.new()
	add_child(reserve_interaction)
	reserve_interaction.initialize(game_state, camera, white_reserve, black_reserve)
	reserve_interaction.update_board_size(game_state.board.size)

# Create and initialise the new managers
func setup_managers():
	logger.info("GameControllerRefactored", "Setting up managers")
	
	# Movement Manager - handles all movement logic
	movement_manager = MovementManager.new()
	movement_manager.initialise(game_state, board_visual)
	
	# Input Manager - processes all input
	input_manager = InputManager.new()
	input_manager.initialise(camera, board_visual, white_reserve, black_reserve)
	
	# Visual Update Coordinator - manages all visual updates
	visual_coordinator = VisualUpdateCoordinator.new()
	visual_coordinator.initialise(game_state, board_visual, white_reserve, black_reserve, ui_service, camera_controller)
	
	# Game Flow Controller - orchestrates game flow
	game_flow_controller = GameFlowController.new()
	game_flow_controller.initialise(game_state, ui_service, show_tak_notifications)
	
	logger.info("GameControllerRefactored", "All managers initialised")

# Connect all signals between components
func setup_signal_connections():
	logger.info("GameControllerRefactored", "Setting up signal connections")
	
	# Debug service signals
	if debug_service:
		debug_service.test_feedback.connect(_on_test_feedback)
		debug_service.adjacency_test_requested.connect(_on_adjacency_test_requested)
		debug_service.edge_highlight_requested.connect(_on_edge_highlight_requested)
		debug_service.road_highlight_requested.connect(_on_road_highlight_requested)
	
	# Reserve interaction signals
	if reserve_interaction:
		reserve_interaction.stone_selected.connect(_on_reserve_stone_selected)
	
	# Board visual signals
	if board_visual:
		board_visual.square_selected.connect(_on_square_selected)
	
	# UI service signals
	if ui_service:
		ui_service.play_again_requested.connect(_on_play_again_requested)
		ui_service.return_to_menu_requested.connect(_on_return_to_menu_requested)
	
	# Input Manager signals
	if input_manager:
		input_manager.board_position_clicked.connect(_on_board_position_clicked)
		input_manager.reserve_stone_clicked.connect(_on_reserve_stone_clicked)
		input_manager.camera_drag_started.connect(_on_camera_drag_started)
		input_manager.camera_drag_updated.connect(_on_camera_drag_updated)
		input_manager.camera_drag_ended.connect(_on_camera_drag_ended)
		input_manager.camera_zoom_requested.connect(_on_camera_zoom_requested)
		input_manager.stone_type_toggle_requested.connect(_on_stone_type_toggle_requested)
		input_manager.cancel_action_requested.connect(_on_cancel_action_requested)
		input_manager.debug_toggle_requested.connect(_on_debug_toggle_requested)
	
	# Movement Manager signals
	if movement_manager:
		movement_manager.movement_started.connect(_on_movement_started)
		movement_manager.stone_placed.connect(_on_stone_placed)
		movement_manager.movement_completed.connect(_on_movement_completed)
		movement_manager.movement_cancelled.connect(_on_movement_cancelled)
		movement_manager.visual_feedback_requested.connect(_on_visual_feedback_requested)
	
	# Game Flow Controller signals
	if game_flow_controller:
		game_flow_controller.turn_started.connect(_on_turn_started)
		game_flow_controller.turn_ended.connect(_on_turn_ended)
		game_flow_controller.game_over.connect(_on_game_over)
		game_flow_controller.tak_detected.connect(_on_tak_detected)
		game_flow_controller.move_executed.connect(_on_move_executed)
	
	# Visual Coordinator signals
	if visual_coordinator:
		visual_coordinator.visual_update_completed.connect(_on_visual_update_completed)

# Handle input events by delegating to InputManager
func _unhandled_input(event):
	if input_manager:
		input_manager.handle_input(event)

# Setup history viewer (called after UI is ready)
func setup_history_viewer():
	if not ui_service:
		logger.error("GameControllerRefactored", "Cannot setup history viewer: UI service not available")
		return
	
	var ptn_display = ui_service.get_ptn_display()
	if not ptn_display:
		logger.warning("GameControllerRefactored", "PTN display not available yet")
		return
	
	# Create history viewer
	history_viewer = HistoryViewer.new()
	add_child(history_viewer)
	history_viewer.initialize(game_state, ptn_display)
	
	# Connect history signals
	ptn_display.entry_selected.connect(_on_ptn_entry_selected)
	history_viewer.history_mode_changed.connect(_on_history_mode_changed)
	history_viewer.viewing_position_changed.connect(_on_viewing_position_changed)
	history_viewer.navigation_state_changed.connect(_on_navigation_state_changed)
	
	ptn_connections_established = true
	logger.info("GameControllerRefactored", "History viewer and PTN connections established")

# Enable or disable gameplay input
func set_gameplay_input_enabled(enabled: bool):
	if input_manager:
		input_manager.set_input_enabled(enabled)
	
	# Also update reserve interaction
	if reserve_interaction:
		if enabled:
			reserve_interaction.resume_selection()
		else:
			reserve_interaction.pause_selection()

# Update all displays
func update_all_displays():
	if visual_coordinator:
		visual_coordinator.update_all_visuals()

# Finalise initialisation once UI is ready
func finalize_initialization():
	# Setup history viewer if not already done
	if not ptn_connections_established:
		setup_history_viewer()
	
	# Start the game
	if game_flow_controller:
		game_flow_controller.start_turn()
	
	# Initial visual update
	update_all_displays()
	
	logger.info("GameControllerRefactored", "Finalisation complete")

# === Signal Handlers ===

# Debug service signals
func _on_test_feedback(message: String):
	test_event_occurred.emit("test_feedback", message)

func _on_adjacency_test_requested(squares: Array[BoardSquare]):
	test_event_occurred.emit("adjacency_test", "Adjacency test requested")

func _on_edge_highlight_requested(squares: Array[BoardSquare]):
	test_event_occurred.emit("edge_highlight", "Edge highlight requested")

func _on_road_highlight_requested(positions: Array[Vector2i]):
	test_event_occurred.emit("road_highlight", "Road highlight requested")

# Reserve signals (for compatibility)
func _on_reserve_stone_selected(player: Stone.Player, stone_type: Stone.Type, item_index: int):
	_on_reserve_stone_clicked(player, stone_type, item_index)

func _on_square_selected(square: BoardSquareVisual):
	var position = square.get_board_position()
	_on_board_position_clicked(position)

# Input Manager signal handlers
func _on_board_position_clicked(position: Vector2i):
	# If in movement mode, try to place stone
	if movement_manager and movement_manager.is_in_movement_mode():
		movement_manager.place_stone_at_position(position)
	else:
		# Try to start movement from this position
		if movement_manager:
			movement_manager.begin_movement(position)

func _on_reserve_stone_clicked(player: Stone.Player, stone_type: Stone.Type, item_index: int):
	# Handle stone placement through game flow controller
	if game_flow_controller:
		var placing_position = Vector2i(0, 0)  # Would need proper placement logic here
		game_flow_controller.execute_placement(stone_type, placing_position)

func _on_camera_drag_started(start_position: Vector2):
	# Delegate to camera controller
	pass

func _on_camera_drag_updated(delta: Vector2):
	if camera_controller:
		camera_controller.handle_orbit_input(delta)

func _on_camera_drag_ended():
	# End camera drag
	pass

func _on_camera_zoom_requested(zoom_delta: float):
	if camera_controller:
		camera_controller.handle_zoom_input(zoom_delta)

func _on_stone_type_toggle_requested():
	if reserve_interaction:
		reserve_interaction.handle_toggle_input()

func _on_cancel_action_requested():
	if movement_manager and movement_manager.is_in_movement_mode():
		movement_manager.cancel_movement()

func _on_debug_toggle_requested():
	if debug_ui_manager:
		debug_ui_manager.toggle_ui()

# Movement Manager signal handlers
func _on_movement_started(source_position: Vector2i):
	logger.info("GameControllerRefactored", "Movement started from %s" % source_position)
	if visual_coordinator:
		visual_coordinator.show_movement_feedback(source_position, "source_selected")

func _on_stone_placed(stone: Stone, position: Vector2i):
	logger.info("GameControllerRefactored", "Stone placed at %s" % position)
	if visual_coordinator:
		visual_coordinator.place_stone_visually(stone, position)

func _on_movement_completed(move_executed: bool):
	logger.info("GameControllerRefactored", "Movement completed: %s" % move_executed)
	if visual_coordinator:
		visual_coordinator.update_all_visuals()

func _on_movement_cancelled():
	logger.info("GameControllerRefactored", "Movement cancelled")
	if visual_coordinator:
		visual_coordinator.update_all_visuals()

func _on_visual_feedback_requested(position: Vector2i, feedback_type: String):
	if visual_coordinator:
		visual_coordinator.show_movement_feedback(position, feedback_type)

# Game Flow signal handlers
func _on_turn_started(player: Stone.Player, turn_number: int):
	logger.info("GameControllerRefactored", "Turn %d started for %s" % [turn_number, player])
	if visual_coordinator:
		visual_coordinator.update_turn_indicators()

func _on_turn_ended(player: Stone.Player):
	logger.info("GameControllerRefactored", "Turn ended for %s" % player)
	if visual_coordinator:
		visual_coordinator.update_all_visuals()

func _on_game_over(winner: Stone.Player, end_condition: GameState.EndCondition):
	logger.info("GameControllerRefactored", "Game over: %s wins by %s" % [winner, end_condition])
	if visual_coordinator:
		visual_coordinator.show_victory_animation(winner)

func _on_tak_detected(threatening_player: Stone.Player):
	logger.info("GameControllerRefactored", "TAK! %s threatens victory" % threatening_player)

func _on_move_executed(move: Move):
	logger.info("GameControllerRefactored", "Move executed: %s" % move)
	if visual_coordinator:
		visual_coordinator.update_all_visuals()

# Visual coordinator signal handlers
func _on_visual_update_completed():
	# Visual updates are complete
	pass

# UI signal handlers
func _on_play_again_requested():
	logger.info("GameControllerRefactored", "Play again requested")
	if game_flow_controller:
		game_flow_controller.restart_game()
	game_restart_requested.emit()

func _on_return_to_menu_requested():
	logger.info("GameControllerRefactored", "Return to menu requested")
	return_to_menu_requested.emit()

# History viewer signal handlers
func _on_ptn_entry_selected(move_number: int, is_white: bool, ptn_notation: String):
	if history_viewer:
		history_viewer.navigate_to_move(move_number, is_white)

func _on_history_mode_changed(is_in_history: bool):
	set_gameplay_input_enabled(not is_in_history)

func _on_viewing_position_changed(move_number: int, is_white: bool):
	# Update display for history viewing
	pass

func _on_navigation_state_changed(can_initial: bool, can_previous: bool, can_next: bool, can_present: bool):
	# Update navigation buttons
	pass

# Get debug information
func get_debug_info() -> String:
	var debug_info = []
	
	if movement_manager:
		debug_info.append("Movement: %s" % movement_manager.get_movement_info())
	
	if input_manager:
		debug_info.append("Input: %s" % input_manager.get_input_state())
	
	if game_flow_controller:
		debug_info.append("Flow: %s" % game_flow_controller.get_flow_state())
	
	if visual_coordinator:
		debug_info.append("Visual: %s" % visual_coordinator.get_coordinator_state())
	
	return "\n".join(debug_info)