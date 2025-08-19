# Game Controller - Lightweight coordinator for game components
# Orchestrates game flow and coordinates between focused components
class_name GameController
extends Node

# Core services
var ui_service: UIService
var debug_service: DebugService
var debug_ui_manager: DebugUIManager

# Logging
var logger = TakLogger.get_global()

# Focused components
var camera_controller: CameraController
var reserve_interaction: ReserveInteraction
var history_viewer: HistoryViewer

# PTN display connection state tracking
var ptn_connections_established: bool = false

# Unified turn execution system
var turn_executor: TurnExecutor = null

# Game components
var game_state: GameState
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve
var camera: Camera3D

# Game settings
var show_tak_notifications: bool = true

# Input state for drag detection
var is_mouse_pressed: bool = false
var mouse_press_position: Vector2
var is_dragging_camera: bool = false
var mouse_press_started_over_ui: bool = false  # Track if current drag session started over UI
const MIN_DRAG_DISTANCE: float = TakConstants.MIN_DRAG_DISTANCE

# Stone-by-stone movement state management
enum MovementState {
	NONE,                    # No movement in progress
	STONE_BY_STONE_MOVEMENT  # Placing stones one by one
}

var movement_state: MovementState = MovementState.NONE
var selected_source_position: Vector2i = Vector2i(-1, -1)
var stones_in_stack: Array[Stone] = []           # All stones in the selected stack (bottom to top)
var current_stone_index: int = 0                 # Index of stone being placed (0 = bottom stone)
var movement_direction: Vector2i = Vector2i.ZERO # Locked direction after first move (0,0 = not set)
var current_position: Vector2i = Vector2i(-1, -1) # Current position for stone placement
var stones_moved_count: int = 0                   # Number of stones that actually moved positions
var stone_placements: Array[Dictionary] = []      # Track where each stone gets placed

# Floating stack visual management
var floating_stack_visual: FloatingStackVisual = null

# Track stones placed visually during movement (position -> array of stones)
var visual_placed_stones: Dictionary = {}

# Signals for external communication
signal test_event_occurred(event_type: String, message: String)
signal return_to_menu_requested()
signal game_restart_requested()

# Initialise the orchestrator with all components
func initialize(p_game_state: GameState, p_board_visual: BoardVisual, p_white_reserve: StoneReserve, p_black_reserve: StoneReserve, p_camera: Camera3D, p_ui_root: Control, p_show_tak_notifications: bool = true):
	# Store references
	game_state = p_game_state
	board_visual = p_board_visual
	white_reserve = p_white_reserve
	black_reserve = p_black_reserve
	camera = p_camera
	show_tak_notifications = p_show_tak_notifications
	
	# Create and initialise test services
	setup_test_services(p_ui_root)
	
	# Create and initialise game services
	setup_game_services()
	
	
	# Connect all signals
	setup_signal_connections()
	
	# Defer initialisation until UI components are confirmed ready
	call_deferred("finalize_initialization")
	
	# Enable input processing for toggle functionality
	set_process_unhandled_input(true)

# Handle unhandled input events (prevents double-processing)
func _unhandled_input(event):
	handle_input(event)

# Create and initialise test-specific services
func setup_test_services(ui_root: Control):
	# Create debug UI manager
	debug_ui_manager = DebugUIManager.new()
	add_child(debug_ui_manager)
	debug_ui_manager.initialize(true)
	
	# Create test UI service
	ui_service = UIService.new()
	add_child(ui_service)
	ui_service.initialize(ui_root, debug_ui_manager)
	
	# Create test control service
	debug_service = DebugService.new()
	add_child(debug_service)
	debug_service.initialize(game_state, board_visual, white_reserve, black_reserve)

# Create and initialise game services
func setup_game_services():
	# Create camera controller
	camera_controller = CameraController.new()
	add_child(camera_controller)
	camera_controller.initialize(camera, Vector3.ZERO)
	
	# Position camera for current board size
	camera_controller.adjust_for_board_size(game_state.board.size)
	
	# Create reserve interaction component
	reserve_interaction = ReserveInteraction.new()
	add_child(reserve_interaction)
	reserve_interaction.initialize(game_state, camera, white_reserve, black_reserve)
	
	# Update reserve interaction for current board size  
	reserve_interaction.update_board_size(game_state.board.size)
	
	# Initialise unified turn execution system (must be called after ui_service is created)
	setup_turn_executor()
	
	# Create history viewer component (needs to be after ui_service is created)
	# Will be initialised in setup_signal_connections after PTNDisplay is available

# Initialise the unified turn execution system
func setup_turn_executor():
	# Create ObservableGameState wrapper
	var observable_game_state = ObservableGameState.new(game_state)
	
	# Create TurnExecutor with visual components
	turn_executor = TurnExecutor.create_visual_executor(
		observable_game_state,
		board_visual,
		white_reserve,
		black_reserve,
		ui_service
	)
	
	logger.info("TurnExecutor initialised with visual support", "SYSTEM", "GameController")










# Connect all service signals
func setup_signal_connections():
	# Test control service signals
	if debug_service:
		debug_service.test_feedback.connect(_on_test_feedback)
		debug_service.adjacency_test_requested.connect(_on_adjacency_test_requested)
		debug_service.edge_highlight_requested.connect(_on_edge_highlight_requested)
		debug_service.road_highlight_requested.connect(_on_road_highlight_requested)
	
	# Reserve interaction signals
	if reserve_interaction:
		reserve_interaction.stone_selected.connect(_on_reserve_stone_selected)
	
	# Board visual signals (reduced to essential only)
	if board_visual:
		board_visual.square_selected.connect(_on_square_selected)
	
	# UI service signals for game over overlay
	if ui_service:
		ui_service.play_again_requested.connect(_on_play_again_requested)
		ui_service.return_to_menu_requested.connect(_on_return_to_menu_requested)

# Create and initialise history viewer component
func setup_history_viewer():
	logger.info("Setting up history viewer", "SYSTEM", "GameController")
	
	# Validate prerequisites
	if not ui_service:
		push_error("GameController: Cannot setup history viewer - ui_service is null")
		return
	
	if not game_state:
		push_error("GameController: Cannot setup history viewer - game_state is null")
		return
	
	# Clean up any existing history viewer
	if history_viewer:
		logger.debug("Cleaning up existing history viewer", "SYSTEM", "GameController")
		history_viewer.queue_free()
		history_viewer = null
	
	# Create history viewer component
	history_viewer = HistoryViewer.new()
	add_child(history_viewer)
	logger.info("History viewer instance created", "SYSTEM", "GameController")
	
	# Initialize history viewer with basic components (PTN display will be connected later)
	history_viewer.initialize(game_state, board_visual, white_reserve, black_reserve, null)
	logger.info("History viewer initialized with basic components", "SYSTEM", "GameController")
	
	# Connect history viewer signals
	if history_viewer.has_signal("history_mode_changed"):
		history_viewer.history_mode_changed.connect(_on_history_mode_changed)
		logger.debug("History mode changed signal connected", "SYSTEM", "GameController")
	
	if history_viewer.has_signal("viewing_position_changed"):
		history_viewer.viewing_position_changed.connect(_on_viewing_position_changed)
		logger.debug("Viewing position changed signal connected", "SYSTEM", "GameController")
	
	if history_viewer.has_signal("navigation_state_changed"):
		history_viewer.navigation_state_changed.connect(_on_navigation_state_changed)
		logger.debug("Navigation state changed signal connected", "SYSTEM", "GameController")
	
	# Connect MediaControlNavigation signals if available
	if ui_service.game_sidebar:
		var media_control = ui_service.game_sidebar.get_media_control_navigation()
		if media_control:
			media_control.navigate_to_initial_requested.connect(_on_navigate_to_initial_requested)
			media_control.navigate_to_previous_requested.connect(_on_navigate_to_previous_requested)
			media_control.navigate_to_next_requested.connect(_on_navigate_to_next_requested)
			media_control.navigate_to_present_requested.connect(_on_navigate_to_present_requested)
			logger.debug("MediaControlNavigation signals connected", "SYSTEM", "GameController")
		else:
			logger.warn("MediaControlNavigation not available in sidebar", "SYSTEM", "GameController")
	
	# Update DebugService with HistoryViewer reference for history mode awareness
	if debug_service:
		debug_service.set_history_viewer(history_viewer)
		logger.debug("DebugService updated with HistoryViewer reference", "SYSTEM", "GameController")
	
	logger.info("History viewer setup completed - PTN connections will be established when PTN display is ready", "SYSTEM", "GameController")

# Handle PTN entry selection from display
func _on_ptn_entry_selected(move_number: int, is_white: bool, ptn_notation: String):
	if history_viewer:
		logger.debug("PTN entry selected - Move %d, %s: %s" % [move_number, "White" if is_white else "Black", ptn_notation], "NAVIGATION", "GameController")
		history_viewer.debug_print_mapping()
		history_viewer.on_ptn_entry_selected(move_number, is_white, ptn_notation)

# Handle history viewing mode changes
func _on_history_mode_changed(is_in_history: bool):
	logger.debug("History mode changed: %s" % ("ON" if is_in_history else "OFF"), "NAVIGATION", "GameController")
	
	# Block/unblock gameplay input during history viewing
	set_gameplay_input_enabled(not is_in_history)

# Handle viewing position changes
func _on_viewing_position_changed(move_number: int, is_white: bool):
	logger.debug("Viewing position changed: Move %d, %s" % [move_number, "White" if is_white else "Black"], "NAVIGATION", "GameController")

# Handle navigation state changes from HistoryViewer
func _on_navigation_state_changed(can_initial: bool, can_previous: bool, can_next: bool, can_present: bool):
	logger.debug("Navigation state changed: Initial=%s, Previous=%s, Next=%s, Present=%s" % [can_initial, can_previous, can_next, can_present], "NAVIGATION", "GameController")
	
	# Update MediaControlNavigation button states
	if ui_service and ui_service.game_sidebar:
		ui_service.game_sidebar.update_navigation_state(can_initial, can_previous, can_next, can_present)

# Handle navigation requests from MediaControlNavigation
func _on_navigate_to_initial_requested():
	logger.debug("Navigate to initial requested", "NAVIGATION", "GameController")
	if history_viewer:
		history_viewer.navigate_to_initial()

func _on_navigate_to_previous_requested():
	logger.debug("Navigate to previous requested", "NAVIGATION", "GameController")
	if history_viewer:
		history_viewer.navigate_to_previous()

func _on_navigate_to_next_requested():
	logger.debug("Navigate to next requested", "NAVIGATION", "GameController")
	if history_viewer:
		history_viewer.navigate_to_next()

func _on_navigate_to_present_requested():
	logger.debug("Navigate to present requested", "NAVIGATION", "GameController")
	if history_viewer:
		history_viewer.navigate_to_present()

# Enable or disable gameplay input (reserves, board interaction, etc.)
func set_gameplay_input_enabled(enabled: bool):
	logger.debug("Setting gameplay input enabled: %s" % enabled, "UI", "GameController")
	
	# Control reserve interaction
	if reserve_interaction:
		reserve_interaction.set_mouse_enabled(enabled)
	
	# Control board visual interaction  
	if board_visual:
		# Set processing of input events for board squares
		board_visual.set_process_unhandled_input(enabled)
		
		# Clear any selections when disabling
		if not enabled:
			board_visual.select_square(null)
			board_visual.set_hovered_square(null)
	
	# Control reserve visual states
	if white_reserve:
		white_reserve.set_all_interactive(enabled)
		if not enabled:
			white_reserve.clear_all_selections()
	
	if black_reserve:
		black_reserve.set_all_interactive(enabled)
		if not enabled:
			black_reserve.clear_all_selections()
	

# Handle test feedback from control service
func _on_test_feedback(message: String):
	ui_service.update_info_label(message)
	test_event_occurred.emit("test_feedback", message)

# Handle adjacency test requests
func _on_adjacency_test_requested(squares: Array[BoardSquare]):
	board_visual.highlight_squares(squares, true)
	
	# Clear highlighting after 2 seconds
	get_tree().create_timer(2.0).timeout.connect(func():
		board_visual.highlight_squares(squares, false)
	)

# Handle edge highlight requests
func _on_edge_highlight_requested(squares: Array[BoardSquare]):
	board_visual.highlight_squares(squares, true)
	
	# Clear highlighting after 3 seconds
	get_tree().create_timer(3.0).timeout.connect(func():
		board_visual.highlight_squares(squares, false)
	)

# Handle road highlight requests
func _on_road_highlight_requested(positions: Array[Vector2i]):
	board_visual.highlight_road(positions, true)
	
	# Clear highlighting after 3 seconds
	get_tree().create_timer(3.0).timeout.connect(func():
		board_visual.highlight_road(positions, false)
	)

# Handle board square selection from board visual
func _on_square_selected(square: BoardSquareVisual):
	if square:
		var board_square = square.get_board_square()
		ui_service.update_coord_label("Selected: [%d,%d]" % [board_square.x, board_square.y])
		ui_service.update_info_label(square.get_display_string())
		
		# Update adjacency info
		update_adjacency_info(board_square.x, board_square.y)
		update_all_displays()
	else:
		ui_service.update_coord_label("No selection")
		ui_service.update_info_label("")

# Handle board square selection from board visual
func _on_board_square_selected(position: Vector2i):
	if position == Vector2i(-1, -1):
		return
	
	# Handle movement mode first
	if is_in_movement_mode():
		if movement_state == MovementState.STONE_BY_STONE_MOVEMENT:
			# Check if position is valid for current stone placement
			if is_valid_hover_target(position):
				# Place current stone at this destination
				place_current_stone_at_position(position)
			else:
				# Show helpful feedback without interrupting movement
				show_movement_click_feedback(position)
		return
	
	# Check if we have a stone selected for placement
	if reserve_interaction.get_has_stone_selected():
		# Attempt to place the selected stone
		var stone_type = reserve_interaction.get_selected_stone_type()
		logger.info("Attempting to place %s stone at [%d,%d] (%s)" % [Stone.Type.keys()[stone_type], position.x, position.y, Board.coordinate_to_alphanumeric(position.x, position.y)], "GAME", "GameController")
		place_stone_at_position(stone_type, position)
		return
	
	# No stone selected for placement - check if this square can be source for movement
	var source_error = game_state.get_source_selection_error(position)
	if source_error == "":
		# Valid source for movement - start movement
		begin_movement_from_source(position)
		return
	
	# Forward board selection to the visual selection system
	if position != Vector2i(-1, -1):
		var square_visual = board_visual.get_square_visual(position.x, position.y)
		if square_visual:
			board_visual.select_square(square_visual)
	else:
		board_visual.select_square(null)

# Handle board square hover
func _on_board_square_hovered(position: Vector2i):
	# Only show hover indicator if position is valid for current action
	if position != Vector2i(-1, -1) and is_valid_hover_target(position):
		var square_visual = board_visual.get_square_visual(position.x, position.y)
		if square_visual:
			board_visual.set_hovered_square(square_visual)
		else:
			board_visual.set_hovered_square(null)
	else:
		board_visual.set_hovered_square(null)

# Handle reserve stone selection from reserve interaction
func _on_reserve_stone_selected(player: Stone.Player, stone_type: Stone.Type, item_index: int):
	var stone_type_name = Stone.Type.keys()[stone_type]
	var player_name = Stone.Player.keys()[player]
	var item_type = "capstone" if stone_type == Stone.Type.CAPSTONE else "stack"
	
	logger.info("Reserve selection - Player: %s, Stone type: %s, %s index: %d" % [player_name, stone_type_name, item_type, item_index], "UI", "GameController")
	
	var info_text = "Selected: %s %s from %s %d (click board to place)" % [player_name, stone_type_name, item_type, item_index]
	ui_service.update_info_label(info_text)
	test_event_occurred.emit("stone_selected", info_text)

# Place stone at specific position (for reserve selection → board click flow)
func place_stone_at_position(type: Stone.Type, position: Vector2i):
	# Check if placement is valid using GameState validation
	var error = game_state.get_placement_error(position, type)
	if error != "":
		# For occupied squares from reserves, just ignore the click (don't clear selection)
		if error == "Cannot place from reserves on occupied square":
			return  # Keep piece selected, do nothing
		else:
			# For other errors, show message and clear selection as before
			ui_service.update_info_label("Cannot place: " + error)
			reserve_interaction.clear_selection()
			return
	
	# Get the board square and its visual representation
	var board = board_visual.get_board()
	var board_square = board.get_square(position.x, position.y)
	var square_visual = board_visual.get_square_visual(position.x, position.y)
	
	if board_square and square_visual:
		# Place the stone with correct owner
		var stone_owner = game_state.get_placement_stone_owner()
		var stone = Stone.new(type, stone_owner)
		
		if square_visual.place_stone(stone):
			# Update game state - deduct from the stone owner's inventory using specific stack/capstone
			var selected_index = reserve_interaction.get_selected_stack_index()
			
			if type == Stone.Type.CAPSTONE:
				game_state.use_specific_capstone(stone_owner, selected_index)
			else:  # FLAT or STANDING both use flat inventory
				game_state.use_specific_flat(stone_owner, selected_index)
			
			# Record the move for PTN notation
			var placement_move = PlacementMove.new(position, type, game_state.get_current_player())
			game_state.record_move(placement_move)
			
			game_state.end_turn()
			
			# Confirm the floating stone removal before clearing selection
			var reserve = white_reserve if stone_owner == Stone.Player.WHITE else black_reserve
			if reserve:
				reserve.confirm_floating_removal()
			
			var success_text = "Previous turn: Placed %s at [%d,%d]" % [stone.get_display_string(), position.x, position.y]
			ui_service.update_info_label(success_text)
			update_all_displays()
			
			# Clear hover state after human placement
			board_visual.set_hovered_square(null)
			
			# Clear the stone selection after successful placement
			reserve_interaction.clear_selection()
			logger.info("Successfully placed stone and cleared selection", "GAME", "GameController")
		else:
			ui_service.update_info_label("Placement failed unexpectedly")
			reserve_interaction.clear_selection()
	else:
		ui_service.update_info_label("Invalid board position")
		reserve_interaction.clear_selection()

# Handle right-click stone type toggle
func handle_stone_type_toggle():
	# Only allow toggle if we have a stone selected
	if not reserve_interaction.get_has_stone_selected():
		ui_service.update_info_label("Select a stone first")
		return
	
	# Check opening phase restrictions
	if game_state.is_opening_turn():
		ui_service.update_info_label("Only flat stones allowed in opening phase")
		return
	
	# Delegate to reserve interaction component
	if reserve_interaction.handle_stone_type_toggle():
		var stone_type = reserve_interaction.get_selected_stone_type()
		var selected_player = reserve_interaction.get_selected_player()
		
		# Update the floating stone to reflect the new type
		var reserve = white_reserve if selected_player == Stone.Player.WHITE else black_reserve
		if reserve:
			reserve.update_floating_stone_type(stone_type)
		
		var type_name = Stone.Type.keys()[stone_type]
		var toggle_hint = "STANDING" if stone_type == Stone.Type.FLAT else "FLAT"
		ui_service.update_info_label("Stone type: %s (Right-click for %s)" % [type_name, toggle_hint])
	else:
		ui_service.update_info_label("Cannot change capstone orientation")


# Update adjacency info
func update_adjacency_info(x: int, y: int):
	var board = board_visual.get_board()
	var adjacent = board.get_adjacent_squares(x, y)
	var adj_info = "Adjacent squares: "
	for sq in adjacent:
		adj_info += "[%d,%d] " % [sq.x, sq.y]
	ui_service.update_board_info_label(adj_info)

# Update all displays
func update_all_displays():
	update_board_info()
	update_reserves()
	update_ptn_display()
	update_sidebar_turn_highlighting()
	
	# Check if game just ended and show overlay
	if game_state and game_state.is_game_over():
		ui_service.show_game_over(game_state)
	else:
		# Check for Tak notifications only if game is still in progress
		check_and_show_tak_notification()
	handle_victory_state()
	

# Update board info display
func update_board_info():
	var board_info = debug_service.get_board_info()
	ui_service.update_board_info_label(board_info)


# Update reserves
func update_reserves():
	debug_service.update_reserves()

# Update PTN display with current game moves
func update_ptn_display():
	if not ui_service or not game_state:
		return
	
	# Skip PTN updates if UI service is in cleanup mode
	if ui_service.is_cleaning_up:
		return
	
	# Get move data from game state
	var ptn_record = game_state.get_ptn_record()
	if not ptn_record:
		return
	
	var moves = ptn_record.moves
	if not moves is Array:
		logger.warn("PTN moves is not an Array", "GAME", "GameController")
		return
	
	var incomplete_move = ptn_record.current_half_move
	var current_move_number = ptn_record.current_move_number
	
	# Establish PTN connections if not already done (lazy connection pattern)
	if not ptn_connections_established:
		establish_ptn_connections()
	
	# Update the display through UIService
	ui_service.update_ptn_display(moves, incomplete_move, current_move_number)
	
	# Update history viewer cache with new moves
	if history_viewer:
		history_viewer.update_cache()

# Update sidebar turn highlighting based on current player
func update_sidebar_turn_highlighting():
	if not ui_service or not game_state:
		return
	
	var game_sidebar = ui_service.get_game_sidebar()
	if not game_sidebar:
		return
	
	var current_player = game_state.get_current_player()
	game_sidebar.update_current_player(current_player)

# Establish PTN display connections when PTN display is confirmed ready
func establish_ptn_connections():
	logger.info("Establishing PTN connections (lazy connection pattern)", "SYSTEM", "GameController")
	
	# Validate prerequisites
	if not ui_service:
		logger.error("Cannot establish PTN connections - ui_service is null", "SYSTEM", "GameController")
		return
	
	if not history_viewer:
		logger.error("Cannot establish PTN connections - history_viewer is null", "SYSTEM", "GameController")
		return
	
	# Get and validate PTN display (now guaranteed to be ready since we're in update cycle)
	var ptn_display = ui_service.get_ptn_display()
	if not ptn_display:
		logger.debug("PTN display still not available - deferring connection", "SYSTEM", "GameController")
		return
	
	logger.info("PTN display validated and ready, establishing connections", "SYSTEM", "GameController")
	
	# Update history viewer with PTN display reference
	history_viewer.set_ptn_display(ptn_display)
	logger.debug("History viewer updated with PTN display reference", "SYSTEM", "GameController")
	
	# Connect PTN display signals to GameController with validation
	if ptn_display.has_signal("ptn_entry_selected"):
		# Check if already connected to avoid duplicate connections
		if not ptn_display.is_connected("ptn_entry_selected", _on_ptn_entry_selected):
			ptn_display.ptn_entry_selected.connect(_on_ptn_entry_selected)
			logger.debug("PTN entry selected signal connected successfully", "SYSTEM", "GameController")
		else:
			logger.debug("PTN entry selected signal already connected", "SYSTEM", "GameController")
	else:
		logger.warn("PTN display missing ptn_entry_selected signal", "SYSTEM", "GameController")
		return
	
	# Mark connections as established
	ptn_connections_established = true
	logger.info("PTN connections established successfully - PTN clicking should now work", "SYSTEM", "GameController")

# Handle victory state when game ends
func handle_victory_state():
	if not game_state.is_game_over():
		return
	
	# Immediately hide tak notification when game ends
	if ui_service:
		ui_service.hide_tak_notification()
	
	# Disable reserve interaction
	if reserve_interaction:
		reserve_interaction.set_mouse_enabled(false)
	
	# Highlight winning road if it's a road win
	if game_state.get_end_condition() == GameState.EndCondition.ROAD_WIN:
		var winning_player = game_state.get_winning_player()
		var road_positions = game_state.get_road_squares(winning_player)
		if board_visual and road_positions.size() > 0:
			board_visual.highlight_road(road_positions, true)

# Handle input events
func handle_input(event):
	if not board_visual:
		return
	
	
	# Handle right-click for stone type toggle
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			handle_stone_type_toggle()
			return
	
	# Handle keyboard shortcuts
	if event is InputEventKey and event.pressed:
		# Handle escape key to clear stone selection or cancel movement
		if event.keycode == KEY_ESCAPE:
			if is_in_movement_mode():
				cancel_movement()
			elif reserve_interaction.get_has_stone_selected():
				reserve_interaction.clear_selection()
				ui_service.update_info_label("Stone selection cleared")
			return
		
		# Handle arrow keys (keyboard navigation removed with SelectionService)
		if event.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			# Arrow key navigation was part of SelectionService - removed in consolidation
			return
		
		# Handle F1 key to toggle debug UI
		if event.keycode == KEY_F1:
			if debug_ui_manager:
				debug_ui_manager.toggle_debug_ui()
		
		# Handle TAB key to toggle sidebar
		if event.keycode == KEY_TAB:
			if ui_service:
				var sidebar = ui_service.get_game_sidebar()
				if sidebar:
					sidebar.toggle_sidebar()
				var status = "enabled" if debug_ui_manager.is_debug_visible() else "disabled"
				ui_service.update_info_label("Debug UI " + status)
			return
		
		# Handle debug keys
		var selected = board_visual.get_selected_square()
		var feedback = debug_service.handle_debug_command(event.keycode, selected)
		if feedback:
			ui_service.update_info_label(feedback)
			update_all_displays()
		return
	
	# Handle camera and wheel input only
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				is_mouse_pressed = true
				mouse_press_position = event.position
				is_dragging_camera = false
				# Track if this mouse press started over UI to prevent UI drags from affecting camera
				mouse_press_started_over_ui = ui_service and ui_service.is_mouse_over_ui(event.position)
			else:
				is_mouse_pressed = false
				mouse_press_started_over_ui = false  # Reset UI session tracking
				if is_dragging_camera:
					is_dragging_camera = false
				else:
					# Was a click, not a drag - check if UI should handle this first
					logger.debug("Left click at %s" % event.position, "UI", "GameController")
					
					# Professional UI input separation - check if UI is capturing this input
					if ui_service and ui_service.is_mouse_over_ui(event.position):
						logger.debug("UI is handling input, skipping game input processing", "UI", "GameController")
						return
					
					# Try board selection first
					var board_position = get_board_position_from_screen(event.position)
					if board_position != Vector2i(-1, -1):
						logger.debug("Board selection at [%d,%d] (%s)" % [board_position.x, board_position.y, Board.coordinate_to_alphanumeric(board_position.x, board_position.y)], "UI", "GameController")
						_on_board_square_selected(board_position)
					else:
						# Try reserve selection
						logger.debug("Trying reserve selection", "UI", "GameController")
						reserve_interaction.handle_selection(event.position)
		
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_controller.handle_zoom(1)
		
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_controller.handle_zoom(-1)
	
	elif event is InputEventMouseMotion:
		# Handle board hover
		var board_position = get_board_position_from_screen(event.position)
		_on_board_square_hovered(board_position)
		
		if is_mouse_pressed and not mouse_press_started_over_ui:
			var drag_distance = event.position.distance_to(mouse_press_position)
			
			if drag_distance > MIN_DRAG_DISTANCE and not is_dragging_camera:
				is_dragging_camera = true
			
			if is_dragging_camera:
				camera_controller.handle_drag(event.relative)

# Handle smooth camera movement
func handle_process(delta):
	if camera_controller:
		camera_controller.update_smooth(delta)


# Helper function to convert BoardSquare arrays to Vector2i arrays
func board_squares_to_positions(squares: Array[BoardSquare]) -> Array[Vector2i]:
	var positions: Array[Vector2i] = []
	for square in squares:
		positions.append(Vector2i(square.x, square.y))
	return positions

# Convert screen position to board coordinates using centralised RaycastUtils
func get_board_position_from_screen(screen_pos: Vector2) -> Vector2i:
	if not camera or not board_visual:
		return Vector2i(-1, -1)
	
	var board = board_visual.get_board()
	if not board:
		return Vector2i(-1, -1)
	
	return RaycastUtils.screen_to_board_position(screen_pos, camera, board)

# ===== MOVEMENT STATE MANAGEMENT =====

# Resets movement state to initial state
func reset_movement_state():
	movement_state = MovementState.NONE
	selected_source_position = Vector2i(-1, -1)
	stones_in_stack.clear()
	current_stone_index = 0
	movement_direction = Vector2i.ZERO
	current_position = Vector2i(-1, -1)
	stones_moved_count = 0
	stone_placements.clear()
	visual_placed_stones.clear()
	
	# Clean up floating stack visual
	cleanup_floating_stack()

# Starts stone-by-stone movement by selecting a source stack
func begin_movement_from_source(position: Vector2i) -> bool:
	# Validate source selection
	var error = game_state.get_source_selection_error(position)
	if error != "":
		ui_service.update_info_label("Cannot select source: " + error)
		return false
	
	# Get the maximum stones that can be moved (up to carry limit)
	var max_stones = game_state.get_max_moveable_stones(position)
	if max_stones <= 0:
		ui_service.update_info_label("No stones can be moved from this position")
		return false
	
	# Get all stones in the stack (entire stack selected)
	var source_square = game_state.board.get_square(position.x, position.y)
	var all_stones = source_square.stack.duplicate()  # Get copy of all stones in stack
	
	# Limit to carry limit (take from top)
	var stones_to_select = min(all_stones.size(), max_stones)
	stones_in_stack.clear()
	for i in range(stones_to_select):
		stones_in_stack.append(all_stones[-(i+1)])  # Add from top to bottom
	stones_in_stack.reverse()  # Now bottom to top order for placement
	
	# Initialise stone-by-stone movement state
	movement_state = MovementState.STONE_BY_STONE_MOVEMENT
	selected_source_position = position
	current_position = position
	current_stone_index = 0
	movement_direction = Vector2i.ZERO
	stones_moved_count = 0
	stone_placements.clear()
	
	# Set turn type to MOVE
	game_state.set_turn_type(GameState.TurnType.MOVE)
	
	# Create floating stack visual
	create_floating_stack(stones_in_stack, position)
	
	# Show current stone info with movement hints
	var current_stone = stones_in_stack[current_stone_index]
	var info_text = "Stone-by-stone movement: %d stones selected at [%d,%d]. Placing stone %d/%d (%s). Click current square to keep here, or adjacent square to move." % [
		stones_in_stack.size(), position.x, position.y,
		current_stone_index + 1, stones_in_stack.size(),
		current_stone.get_display_string()
	]
	ui_service.update_info_label(info_text)
	
	logger.info("Selected source [%d,%d] (%s) with %d stones for stone-by-stone placement" % [position.x, position.y, Board.coordinate_to_alphanumeric(position.x, position.y), stones_in_stack.size()], "MOVEMENT", "GameController")
	return true

# Places the current stone at the specified position (stone-by-stone workflow)
func place_current_stone_at_position(position: Vector2i) -> bool:
	if movement_state != MovementState.STONE_BY_STONE_MOVEMENT:
		return false
	
	if current_stone_index >= stones_in_stack.size():
		ui_service.update_info_label("No more stones to place")
		return false
	
	var current_stone = stones_in_stack[current_stone_index]
	
	# Check if placing at current cursor position (stone stays at current position)
	var is_staying_in_place = (position == current_position)
	
	if is_staying_in_place:
		# Stone stays in current position
		# But for PTN purposes, "moved" means "not at original source"
		var moved_from_source = (current_position != selected_source_position)
		var placement = {
			"stone_index": current_stone_index,
			"stone": current_stone,
			"position": current_position,
			"moved": moved_from_source
		}
		stone_placements.append(placement)
		
		# Update moved count if stone actually moved from source
		if moved_from_source:
			stones_moved_count += 1
			
		# Debug logging to track stone placement calls
		logger.debug("Stone #%d stays at [%d,%d] (moved from source: %s) - Total moved stones so far: %d/%d" % [
			current_stone_index + 1, current_position.x, current_position.y, moved_from_source, stones_moved_count, stones_in_stack.size()
		], "MOVEMENT", "GameController")
		
		# If stone stays at source, show the hidden stone. Otherwise place visually.
		if position == selected_source_position:
			# Calculate which visual stone index this corresponds to
			# stones_in_stack contains stones in bottom-to-top placement order
			# They correspond to the top N stones from the original stack
			var source_square = game_state.board.get_square(selected_source_position.x, selected_source_position.y)
			var visual_stone_index = source_square.get_stack_height() - stones_in_stack.size() + current_stone_index
			
			# Show the specific hidden stone
			var square_visual = board_visual.get_square_visual(selected_source_position.x, selected_source_position.y)
			if square_visual and square_visual.has_method("show_stone_at_index"):
				square_visual.show_stone_at_index(visual_stone_index)
				logger.debug("Showing hidden stone at visual index %d for movement stone %d staying at source" % [visual_stone_index, current_stone_index + 1], "VISUAL", "GameController")
		else:
			# Stone stays at non-source position - place visually as normal
			place_stone_visually_during_movement(current_stone, current_position)
		
		logger.debug("Stone %d stays at [%d,%d] (moved from source: %s)" % [current_stone_index + 1, current_position.x, current_position.y, moved_from_source], "MOVEMENT", "GameController")
	else:
		# Stone moves to new position - validate movement
		
		# Check if position is adjacent to current position
		if not game_state.is_adjacent_orthogonal(current_position, position):
			ui_service.update_info_label("Can only move to adjacent square")
			return false
		
		# Check direction locking
		if movement_direction != Vector2i.ZERO:
			var required_direction = position - current_position
			if required_direction != movement_direction:
				ui_service.update_info_label("Must continue in same direction: [%d,%d]" % [movement_direction.x, movement_direction.y])
				return false
		else:
			# First move - lock the direction
			movement_direction = position - current_position
			logger.debug("Direction locked to [%d,%d]" % [movement_direction.x, movement_direction.y], "MOVEMENT", "GameController")
		
		# Validate that the stone can be placed at the destination
		if not game_state.can_place_stone_stone_by_stone(position, current_position, current_stone):
			ui_service.update_info_label("Cannot place stone at destination [%d,%d]" % [position.x, position.y])
			return false
		
		# Stone moves to new position
		var placement = {
			"stone_index": current_stone_index,
			"stone": current_stone,
			"position": position,
			"moved": true
		}
		stone_placements.append(placement)
		stones_moved_count += 1
		
		# Debug logging to track stone placement calls
		logger.debug("Stone #%d placed at [%d,%d] - Total moved stones so far: %d/%d" % [
			current_stone_index + 1, position.x, position.y, stones_moved_count, stones_in_stack.size()
		], "MOVEMENT", "GameController")
		
		# Immediately place the stone visually at the destination
		place_stone_visually_during_movement(current_stone, position)
		
		# Update current position for next stone
		current_position = position
		
		logger.debug("Stone %d moves to [%d,%d] (%s)" % [current_stone_index + 1, position.x, position.y, Board.coordinate_to_alphanumeric(position.x, position.y)], "MOVEMENT", "GameController")
	
	# Move to next stone
	current_stone_index += 1
	
	# Update floating stack visual (remove placed stone and reposition)
	if not is_staying_in_place:
		update_floating_stack_for_placement(position)
	else:
		# Even if staying in place, we need to update the floating stack
		# to remove the stone that was just "placed" (kept in position)
		if floating_stack_visual:
			floating_stack_visual.remove_bottom_stone()
			if floating_stack_visual.is_empty():
				cleanup_floating_stack()
	
	# Check if all stones have been placed
	logger.debug("Stone placement check - current_stone_index: %d, total_stones: %d" % [current_stone_index, stones_in_stack.size()], "MOVEMENT", "GameController")
	if current_stone_index >= stones_in_stack.size():
		logger.debug("All stones placed - completing movement", "MOVEMENT", "GameController")
		complete_stone_by_stone_movement()
		return true
	
	# Show info for next stone with direction guidance
	var next_stone = stones_in_stack[current_stone_index]
	var direction_info = ""
	if movement_direction != Vector2i.ZERO:
		var next_pos = current_position + movement_direction
		direction_info = " Direction locked - click [%d,%d] to continue or [%d,%d] to stay." % [
			next_pos.x, next_pos.y, current_position.x, current_position.y
		]
	else:
		direction_info = " Click current square [%d,%d] to stay, or adjacent square to move." % [
			current_position.x, current_position.y
		]
	
	var info_text = "Placing stone %d/%d (%s).%s" % [
		current_stone_index + 1, stones_in_stack.size(),
		next_stone.get_display_string(),
		direction_info
	]
	ui_service.update_info_label(info_text)
	
	return true

# Completes the stone-by-stone movement and updates game state
func complete_stone_by_stone_movement():
	logger.debug("Starting complete_stone_by_stone_movement() - stones_in_stack: %d, stone_placements: %d, moved stones: %d" % [stones_in_stack.size(), stone_placements.size(), stone_placements.filter(func(p): return p.get("moved", false)).size()], "MOVEMENT", "GameController")
	if movement_state != MovementState.STONE_BY_STONE_MOVEMENT:
		return
	
	logger.info("Completing stone-by-stone movement - %d stones placed, %d actually moved" % [stone_placements.size(), stones_moved_count], "MOVEMENT", "GameController")
	
	# Check if any stones actually moved positions
	if stones_moved_count == 0:
		# No stones moved - cancel the movement without consuming the turn
		ui_service.update_info_label("No stones moved - movement cancelled, turn preserved")
		game_state.reset_turn_type()  # Reset turn type since no move was made
		
		# Show the source stones again since movement was cancelled (same as cancel_movement)
		if selected_source_position != Vector2i(-1, -1):
			show_all_stones(selected_source_position)
		
		reset_movement_state()
		logger.info("No stones moved, turn preserved", "MOVEMENT", "GameController")
		return
	
	# Clean up visual stones placed during movement BEFORE execution
	# This is critical: temporary visual stones must be removed from board data
	# before movement validation occurs, or validation will fail on occupied squares
	cleanup_visual_placed_stones()
	
	# Execute the stone-by-stone movement
	var success = execute_stone_by_stone_movement()
	
	if success:
		var completion_text = "Movement completed: %d stones processed (%d moved, %d stayed) from [%d,%d]. Turn ended." % [
			stone_placements.size(), stones_moved_count, 
			stone_placements.size() - stones_moved_count,
			selected_source_position.x, selected_source_position.y
		]
		ui_service.update_info_label(completion_text)
		
		# Update visual representations
		update_board_visuals_after_movement()
		
		# Record the movement for PTN notation
		var movement_path_for_ptn: Array[Vector2i] = []
		var distribution_for_ptn: Array[int] = []
		
		# Build the path and distribution from stone_placements
		var current_pos = selected_source_position
		for placement in stone_placements:
			if placement["moved"]:
				var pos = placement["position"]
				if pos not in movement_path_for_ptn:
					movement_path_for_ptn.append(pos)
					distribution_for_ptn.append(1)
				else:
					# Multiple stones at same position
					var idx = movement_path_for_ptn.find(pos)
					distribution_for_ptn[idx] += 1
		
		# Create and record the movement
		if not movement_path_for_ptn.is_empty():
			# Defensive validation: Check for stone tracking bugs
			var expected_stone_count = stones_in_stack.size()
			var calculated_stone_count = 0
			for count in distribution_for_ptn:
				calculated_stone_count += count
			
			if expected_stone_count != calculated_stone_count:
				push_warning("GameController: Stone tracking mismatch detected! Expected %d stones (from stack), but distribution shows %d stones. This indicates a UI interaction bug." % [expected_stone_count, calculated_stone_count])
				logger.debug("Stone tracking debug - Selected: %d, Path: %s, Distribution: %s, Moved placements: %d" % [expected_stone_count, movement_path_for_ptn, distribution_for_ptn, stone_placements.filter(func(p): return p.get("moved", false)).size()], "MOVEMENT", "GameController")
			
			var stack_movement = StackMovement.new(selected_source_position, movement_path_for_ptn[-1], expected_stone_count, game_state.get_current_player())
			stack_movement.init_with_path(selected_source_position, movement_path_for_ptn, distribution_for_ptn, game_state.get_current_player())
			game_state.record_move(stack_movement)
		
		# End the turn
		game_state.end_turn()
		update_all_displays()
		
		# Clear hover state after human movement
		board_visual.set_hovered_square(null)
		
		# Reset movement state
		reset_movement_state()
	else:
		# Movement execution failed - show error and reset
		ui_service.update_info_label("Movement execution failed")
		logger.error("Movement execution failed, resetting movement state", "MOVEMENT", "GameController")
		game_state.reset_turn_type()
		reset_movement_state()

# Validates that the stone-by-stone movement follows Tak rules
func validate_stone_by_stone_movement() -> bool:
	# Check that stones that moved form a valid path
	var moved_positions: Array[Vector2i] = []
	
	# Collect positions where stones actually moved to (not stayed in place)
	for placement in stone_placements:
		if placement["moved"]:
			var pos = placement["position"]
			if pos not in moved_positions:
				moved_positions.append(pos)
	
	# If no stones moved, that's valid (no-op movement)
	if moved_positions.is_empty():
		return true
	
	# Check that moved positions form a valid straight line from source
	moved_positions.sort_custom(func(a, b): 
		var dist_a = abs(a.x - selected_source_position.x) + abs(a.y - selected_source_position.y)
		var dist_b = abs(b.x - selected_source_position.x) + abs(b.y - selected_source_position.y)
		return dist_a < dist_b
	)
	
	# Verify each position in the path
	var current_pos = selected_source_position
	for moved_pos in moved_positions:
		if not game_state.is_adjacent_orthogonal(current_pos, moved_pos):
			logger.warn("Invalid movement: [%d,%d] to [%d,%d] not adjacent" % [current_pos.x, current_pos.y, moved_pos.x, moved_pos.y], "MOVEMENT", "GameController")
			return false
		current_pos = moved_pos
	
	# Check that the path is a straight line (all moves in same direction)
	if moved_positions.size() > 1:
		var direction = moved_positions[0] - selected_source_position
		for i in range(1, moved_positions.size()):
			var step_direction = moved_positions[i] - moved_positions[i-1]
			if step_direction != direction:
				logger.warn("Invalid movement: path is not a straight line", "MOVEMENT", "GameController")
				return false
	
	return true

# Executes the stone-by-stone movement based on stone placements
func execute_stone_by_stone_movement() -> bool:
	# Validate that the movement follows Tak rules
	if not validate_stone_by_stone_movement():
		logger.warn("Stone-by-stone movement validation failed", "MOVEMENT", "GameController")
		return false
	
	# Build movement data for execution
	var stones_by_position: Dictionary = {}  # position -> array of stones
	
	# Group stones by their final positions
	for placement in stone_placements:
		var pos = placement["position"]
		var pos_key = "%d,%d" % [pos.x, pos.y]
		
		if not stones_by_position.has(pos_key):
			stones_by_position[pos_key] = []
		stones_by_position[pos_key].append(placement)
	
	# Remove stones from source (all stones that were selected)
	var source_square = game_state.board.get_square(selected_source_position.x, selected_source_position.y)
	var stones_count = stones_in_stack.size()
	var removed_stones = source_square.remove_top_stones(stones_count)
	
	if removed_stones.size() != stones_count:
		logger.error("Failed to remove stones from source", "MOVEMENT", "GameController")
		# Try to restore stones
		source_square.add_stones(removed_stones)
		return false
	
	# Place stones at their destinations
	for pos_key in stones_by_position.keys():
		var placements_at_pos = stones_by_position[pos_key]
		var position_parts = pos_key.split(",")
		var dest_x = int(position_parts[0])
		var dest_y = int(position_parts[1])
		var dest_square = game_state.board.get_square(dest_x, dest_y)
		
		# Handle capstone flattening if needed
		if not dest_square.is_empty():
			var dest_top = dest_square.get_top_stone()
			if dest_top.type == Stone.Type.STANDING:
				# Check if any stone being placed is a capstone
				for placement in placements_at_pos:
					if placement["stone"].type == Stone.Type.CAPSTONE:
						dest_top.flatten_to_flat()
						break
		
		# Add stones to destination (in correct order - bottom to top by original stack index)
		# Sort placements by their original stone_index to maintain proper stacking order
		placements_at_pos.sort_custom(func(a, b): return a["stone_index"] < b["stone_index"])
		
		var stones_to_add: Array[Stone] = []
		for placement in placements_at_pos:
			stones_to_add.append(placement["stone"])
		
		if not dest_square.add_stones(stones_to_add):
			logger.error("Failed to place stones at destination [%d,%d]" % [dest_x, dest_y], "MOVEMENT", "GameController")
			# Rollback: restore all stones to source
			source_square.add_stones(removed_stones)
			return false
	
	logger.info("Stone-by-stone movement executed successfully", "MOVEMENT", "GameController")
	return true

# Updates visual representations after movement execution
func update_board_visuals_after_movement():
	if not board_visual:
		return
	
	# Collect all affected positions from stone placements
	var affected_positions: Array[Vector2i] = [selected_source_position]
	
	for placement in stone_placements:
		var pos = placement["position"]
		if pos not in affected_positions:
			affected_positions.append(pos)
	
	for pos in affected_positions:
		var square_visual = board_visual.get_square_visual(pos.x, pos.y)
		if square_visual:
			# Rebuild visuals from board data to handle stone additions/removals
			square_visual.rebuild_visuals_from_board_data()
	
	logger.debug("Updated visuals for %d affected squares" % affected_positions.size(), "VISUAL", "GameController")

# Cancels current movement and resets state
func cancel_movement():
	if movement_state == MovementState.NONE:
		return
	
	logger.info("Cancelled movement", "MOVEMENT", "GameController")
	ui_service.update_info_label("Movement cancelled")
	
	# Reset game state turn type if we were in the middle of a move
	if movement_state == MovementState.STONE_BY_STONE_MOVEMENT:
		game_state.reset_turn_type()
		
		# Clean up any visual stones placed during movement
		cleanup_visual_placed_stones()
		
		# Show the source stones again since movement was cancelled
		if selected_source_position != Vector2i(-1, -1):
			show_all_stones(selected_source_position)
	
	reset_movement_state()

# Checks if currently in movement mode
func is_in_movement_mode() -> bool:
	return movement_state != MovementState.NONE

# Checks if the given position is a valid hover target for the current game state
# Returns true if hover indicator should be shown, false otherwise
func is_valid_hover_target(position: Vector2i) -> bool:
	# No hover indicators when no action is selected
	if not reserve_interaction.get_has_stone_selected() and not is_in_movement_mode():
		return false
	
	# Check for stone placement validation
	if reserve_interaction.get_has_stone_selected():
		var stone_type = reserve_interaction.get_selected_stone_type()
		var placement_error = game_state.get_placement_error(position, stone_type)
		return placement_error == ""  # Valid if no error
	
	# Check for movement validation
	if is_in_movement_mode():
		# In stone-by-stone movement, check if position is valid for current stone placement
		if movement_state == MovementState.STONE_BY_STONE_MOVEMENT:
			if current_stone_index >= stones_in_stack.size():
				return false
			
			var current_stone = stones_in_stack[current_stone_index]
			
			# Check if placing on current position (stone stays) - always valid
			if position == current_position:
				return true
			
			# Check if position is adjacent to current position
			if not game_state.is_adjacent_orthogonal(current_position, position):
				return false
			
			# Check direction locking
			if movement_direction != Vector2i.ZERO:
				var required_direction = position - current_position
				if required_direction != movement_direction:
					return false
			
			# Check if the stone can be placed at the destination
			return game_state.can_place_stone_stone_by_stone(position, current_position, current_stone)
	
	return false

# Gets current movement state for debugging
func get_movement_state_string() -> String:
	match movement_state:
		MovementState.NONE:
			return "None"
		MovementState.STONE_BY_STONE_MOVEMENT:
			return "Stone-by-Stone Movement"
		_:
			return "Unknown"

# Get debug information
func get_debug_info() -> String:
	var info = "=== GameController Debug ===\n"
	info += "UI Service: %s\n" % ("Available" if ui_service else "None")
	info += "Debug Service: %s\n" % ("Available" if debug_service else "None")
	info += "Board Visual: %s\n" % ("Available" if board_visual else "None")
	info += "Camera Controller: %s\n" % ("Available" if camera_controller else "None")
	info += "Reserve Interaction: %s\n" % ("Available" if reserve_interaction else "None")
	if reserve_interaction:
		info += "Stone Selected: %s\n" % ("Yes" if reserve_interaction.get_has_stone_selected() else "No")
	info += "Movement State: %s\n" % get_movement_state_string()
	if is_in_movement_mode():
		info += "Source Position: [%d,%d]\n" % [selected_source_position.x, selected_source_position.y]
		info += "Current Position: [%d,%d]\n" % [current_position.x, current_position.y]
		info += "Current Stone: %d/%d\n" % [current_stone_index + 1, stones_in_stack.size()]
		info += "Stones Moved: %d\n" % stones_moved_count
		info += "Direction Locked: %s\n" % ("Yes" if movement_direction != Vector2i.ZERO else "No")
	info += "============================"
	return info

# Shows helpful feedback for invalid movement clicks without interrupting flow
func show_movement_click_feedback(position: Vector2i):
	if movement_state != MovementState.STONE_BY_STONE_MOVEMENT:
		return
	
	if current_stone_index >= stones_in_stack.size():
		return
	
	var current_stone = stones_in_stack[current_stone_index]
	
	# Check what kind of invalid click this is
	# First check if it's off the board
	var board = game_state.board
	if position.x < 0 or position.x >= board.size or position.y < 0 or position.y >= board.size:
		ui_service.update_info_label("Click on a valid board square. Currently placing stone %d/%d." % [
			current_stone_index + 1, stones_in_stack.size()
		])
		return
	
	# Check if it's not adjacent (and not current position)
	if position != current_position and not game_state.is_adjacent_orthogonal(current_position, position):
		ui_service.update_info_label("Must click adjacent square or current square [%d,%d]. Stone %d/%d." % [
			current_position.x, current_position.y,
			current_stone_index + 1, stones_in_stack.size()
		])
		return
	
	# Check direction locking
	if movement_direction != Vector2i.ZERO and position != current_position:
		var required_direction = position - current_position
		if required_direction != movement_direction:
			var next_pos = current_position + movement_direction
			ui_service.update_info_label("Must continue in direction [%d,%d] to [%d,%d] or stay at [%d,%d]. Stone %d/%d." % [
				movement_direction.x, movement_direction.y,
				next_pos.x, next_pos.y,
				current_position.x, current_position.y,
				current_stone_index + 1, stones_in_stack.size()
			])
			return
	
	# Check if the destination is blocked
	if position != current_position:
		var dest_square = board.get_square(position.x, position.y)
		if dest_square and not dest_square.is_empty():
			var top_stone = dest_square.get_top_stone()
			if top_stone.type == Stone.Type.STANDING and current_stone.type != Stone.Type.CAPSTONE:
				ui_service.update_info_label("Cannot place on standing stone (wall). Stone %d/%d." % [
					current_stone_index + 1, stones_in_stack.size()
				])
				return
			elif top_stone.type == Stone.Type.CAPSTONE:
				ui_service.update_info_label("Cannot place on capstone. Stone %d/%d." % [
					current_stone_index + 1, stones_in_stack.size()
				])
				return
	
	# Generic message if we couldn't determine specific reason
	ui_service.update_info_label("Cannot place stone at [%d,%d]. Stone %d/%d." % [
		position.x, position.y,
		current_stone_index + 1, stones_in_stack.size()
	])

# ===== FLOATING STACK VISUAL MANAGEMENT =====

# Creates the floating stack visual for selected stones
func create_floating_stack(stones: Array[Stone], position: Vector2i):
	# Clean up any existing floating stack
	cleanup_floating_stack()
	
	# Get the square visual and its world position
	var square_visual = board_visual.get_square_visual(position.x, position.y)
	if not square_visual:
		return
	
	# Calculate base height (height of stones remaining on the square)
	var source_square = game_state.board.get_square(position.x, position.y)
	var remaining_stones_count = source_square.get_stack_height() - stones.size()
	var base_height = calculate_stack_height_for_count(source_square, remaining_stones_count)
	
	# Create the floating stack visual
	floating_stack_visual = FloatingStackVisual.new()
	add_child(floating_stack_visual)
	
	# Initialise at the source position
	var world_pos = square_visual.global_position
	floating_stack_visual.initialize(stones, world_pos, base_height)
	
	# Hide the actual stone visuals that are now floating
	hide_source_stones(position, stones.size())

# Updates the floating stack position and removes deposited stone
func update_floating_stack_for_placement(new_position: Vector2i):
	if not floating_stack_visual:
		return
	
	# Remove the bottom stone from floating stack (it was just placed)
	floating_stack_visual.remove_bottom_stone()
	
	# If floating stack is empty, clean it up
	if floating_stack_visual.is_empty():
		cleanup_floating_stack()
		return
	
	# Get the new position's square visual
	var square_visual = board_visual.get_square_visual(new_position.x, new_position.y)
	if not square_visual:
		return
	
	# Calculate new base height (including the just-placed stone)
	var target_square = game_state.board.get_square(new_position.x, new_position.y)
	var base_height = calculate_current_stack_height(target_square)
	
	# Update floating stack position
	var world_pos = square_visual.global_position
	floating_stack_visual.move_to_position(world_pos, base_height)

# Cleans up the floating stack visual
func cleanup_floating_stack():
	if floating_stack_visual:
		floating_stack_visual.cleanup()
		floating_stack_visual = null

# Calculates the visual height of a stack with specific number of stones
func calculate_stack_height_for_count(square: BoardSquare, stone_count: int) -> float:
	if stone_count <= 0:
		return BoardSquareVisual.BASE_HEIGHT
	
	var height = BoardSquareVisual.BASE_HEIGHT
	for i in range(stone_count):
		if i < square.stack.size():
			var stone = square.stack[i]
			# Add stone height based on type
			match stone.type:
				Stone.Type.FLAT:
					height += 0.1
				Stone.Type.STANDING:
					height += 0.8
				Stone.Type.CAPSTONE:
					height += 0.3
			
			# Add spacing if not the last stone
			if i < stone_count - 1:
				height += TakConstants.STONE_VERTICAL_SPACING
	
	return height

# Calculates the current visual height of a square's stack
func calculate_current_stack_height(square: BoardSquare) -> float:
	return calculate_stack_height_for_count(square, square.get_stack_height())

# Hides the source square's top stones that are being moved
func hide_source_stones(position: Vector2i, count: int):
	var square_visual = board_visual.get_square_visual(position.x, position.y)
	if square_visual and square_visual.has_method("hide_top_stones"):
		square_visual.hide_top_stones(count)

# Shows all stones on a square (used when canceling or completing movement)
func show_all_stones(position: Vector2i):
	var square_visual = board_visual.get_square_visual(position.x, position.y)
	if square_visual and square_visual.has_method("show_all_stones"):
		square_visual.show_all_stones()

# Places a stone visually during movement (immediate visual feedback)
func place_stone_visually_during_movement(stone: Stone, position: Vector2i):
	var square_visual = board_visual.get_square_visual(position.x, position.y)
	if not square_visual:
		return
	
	# Get the board square for proper data management
	var board_square = game_state.board.get_square(position.x, position.y)
	if not board_square:
		return
	
	# Track this stone placement for cleanup later
	var pos_key = "%d,%d" % [position.x, position.y]
	if not visual_placed_stones.has(pos_key):
		visual_placed_stones[pos_key] = []
	visual_placed_stones[pos_key].append(stone)
	
	# Temporarily add to board data for proper visual positioning
	board_square.stack.append(stone)
	
	# Create visual representation (this will show immediately at correct height)
	square_visual.add_stone_visual(stone)
	square_visual.update_all_stone_visuals()
	square_visual.update_stack_visual()
	
	logger.debug("Visually placed %s at [%d,%d]" % [stone.get_display_string(), position.x, position.y], "VISUAL", "GameController")

# Cleans up visual stones placed during movement
func cleanup_visual_placed_stones():
	for pos_key in visual_placed_stones.keys():
		var position_parts = pos_key.split(",")
		var pos_x = int(position_parts[0])
		var pos_y = int(position_parts[1])
		var square_visual = board_visual.get_square_visual(pos_x, pos_y)
		var board_square = game_state.board.get_square(pos_x, pos_y)
		
		if square_visual and board_square:
			var stones_to_remove = visual_placed_stones[pos_key].size()
			
			# Remove the temporary stones from board data
			for i in range(stones_to_remove):
				if board_square.stack.size() > 0:
					board_square.stack.pop_back()
			
			# Remove the visual stones we added during movement
			for i in range(stones_to_remove):
				if square_visual.stone_visuals.size() > 0:
					var stone_visual = square_visual.stone_visuals.pop_back()
					if stone_visual:
						stone_visual.queue_free()
			
			# Update positioning of remaining stones
			square_visual.update_stack_visual()
	
	visual_placed_stones.clear()
	logger.debug("Cleaned up visual stones placed during movement", "VISUAL", "GameController")

# Handle play again request from game over overlay
func _on_play_again_requested():
	logger.info("Play Again requested - signaling Main.gd for unified restart", "UI", "GameController")
	# Signal Main.gd to restart using the same path as main menu
	game_restart_requested.emit()

# Handle return to menu request from game over overlay
func _on_return_to_menu_requested():
	logger.info("Return to Menu requested", "UI", "GameController")
	# Clean up everything before returning to menu
	cleanup_game_state()
	
	# Signal Main.gd to handle return to menu properly
	return_to_menu_requested.emit()

# Comprehensive cleanup for game state and resources
func cleanup_game_state():
	logger.info("Starting comprehensive game cleanup", "SYSTEM", "GameController")
	
	# Clean up visual states
	cleanup_visual_state()
	
	# Clean up UI states
	cleanup_ui_state()
	
	# Clean up any active timers (this is tricky since get_tree().create_timer() 
	# creates anonymous timers, but we can at least document this limitation)
	logger.debug("Note - active highlight timers may persist until completion", "SYSTEM", "GameController")
	
	# Clean up history viewer and its connections
	if history_viewer:
		logger.debug("Cleaning up history viewer during cleanup", "SYSTEM", "GameController")
		history_viewer.queue_free()
		history_viewer = null
	
	# Reset PTN connection state for next game
	ptn_connections_established = false
	logger.debug("PTN connection state reset", "SYSTEM", "GameController")
	
	# Reset movement and interaction states
	reset_movement_state()
	if reserve_interaction:
		reserve_interaction.clear_selection()
		reserve_interaction.set_mouse_enabled(true)
	
	logger.info("Game cleanup completed", "SYSTEM", "GameController")

# Clean up all visual states across all components
func cleanup_visual_state():
	# Clean up board visual states
	if board_visual:
		board_visual.cleanup_visual_state()
	
	# Clean up reserve visual states  
	if white_reserve:
		white_reserve.cleanup_visual_state()
	if black_reserve:
		black_reserve.cleanup_visual_state()

# Clean up all UI states
func cleanup_ui_state():
	if ui_service:
		ui_service.cleanup_ui_state()
	
	if debug_ui_manager:
		debug_ui_manager.cleanup()
		debug_ui_manager = null

# Check for road threats and show/hide Tak notification based on threat state
func check_and_show_tak_notification():
	# Only manage notifications if enabled and game is active
	if not show_tak_notifications or not game_state or game_state.is_game_over():
		ui_service.hide_tak_notification()
		return
	
	# Get the current player and check if their opponent has threats
	var current_player = game_state.get_current_player()
	var opponent = game_state.get_opponent()
	
	# Only show notification if the opponent (not current player) is threatening
	if game_state.has_road_threats(opponent):
		# Show notification that opponent threatens victory
		ui_service.show_tak_notification(opponent)
	else:
		# No threat against current player - hide notification
		ui_service.hide_tak_notification()

# Finalise initialisation after UI components are confirmed ready
func finalize_initialization():
	logger.info("Finalizing initialization", "SYSTEM", "GameController")
	
	# Verify critical UI components are available
	if not ui_service:
		push_error("GameController: ui_service is null during finalization")
		return
	
	# Verify GameSidebar is properly created
	var game_sidebar = ui_service.get_game_sidebar()
	if not game_sidebar:
		push_error("GameController: GameSidebar not available during finalization")
		return
	
	# Verify PTN display is accessible
	var ptn_display = ui_service.get_ptn_display()
	if not ptn_display:
		logger.warn("PTN display not available during finalization, but continuing", "SYSTEM", "GameController")
	
	logger.info("UI components verified, setting up history viewer", "SYSTEM", "GameController")
	
	# Setup history viewer now that UI components are confirmed ready
	setup_history_viewer()
	
	logger.info("History viewer setup completed, initializing displays", "SYSTEM", "GameController")
	
	# Now it's safe to update all displays
	update_all_displays()
	
	logger.info("Initialization completed successfully", "SYSTEM", "GameController")
