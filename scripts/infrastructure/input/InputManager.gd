# Input Manager - Handles all input events and coordinates with appropriate systems
# Separates input handling from game logic following Single Responsibility Principle
# Provides clean abstraction layer for different input types and sources
class_name InputManager
extends Node

# Input handling delegates
var game_flow_controller: GameFlowController
var camera_controller: CameraController
var reserve_interaction: ReserveInteraction
var move_coordinator: MoveCoordinator
var ui_service: UIService  # Optional - for professional UI input separation

# Input state tracking
var is_mouse_pressed: bool = false
var mouse_press_position: Vector2
var is_dragging_camera: bool = false
var mouse_enabled: bool = true
var input_locked: bool = false

# Input configuration
const MIN_DRAG_DISTANCE: float = TakConstants.MIN_DRAG_DISTANCE
const DOUBLE_CLICK_TIME: float = 0.5
const MOUSE_BUTTON_LEFT: int = 1
const MOUSE_BUTTON_RIGHT: int = 2

# Input events for coordination
signal stone_type_toggle_requested()
signal menu_return_requested()
signal debug_action_requested(action: String)
signal camera_movement_started()
signal camera_movement_ended()

# Constructor
func _init():
	set_process_unhandled_input(true)

# Initialise with component references
func initialize(p_game_flow: GameFlowController, p_camera: CameraController, p_reserve: ReserveInteraction, p_move_coord: MoveCoordinator, p_ui_service: UIService = null):
	game_flow_controller = p_game_flow
	camera_controller = p_camera
	reserve_interaction = p_reserve
	move_coordinator = p_move_coord
	ui_service = p_ui_service
	
	var ui_status = "with UI service" if ui_service else "without UI service"
	print("InputManager: Initialized with component references (%s)" % ui_status)

# Main input handling entry point
func _unhandled_input(event):
	if not mouse_enabled or input_locked:
		return
	
	# Handle different input types
	if event is InputEventKey:
		handle_keyboard_input(event)
	elif event is InputEventMouseButton:
		handle_mouse_button_input(event)
	elif event is InputEventMouseMotion:
		handle_mouse_motion_input(event)

# Keyboard input handling
func handle_keyboard_input(event: InputEventKey):
	if not event.pressed:
		return
	
	match event.keycode:
		KEY_ESCAPE:
			# Return to menu or cancel action
			if event.is_action_pressed("cancel_selection"):
				menu_return_requested.emit()
		
		KEY_F1:
			# Debug actions
			debug_action_requested.emit("toggle_debug_info")
		
		KEY_F2:
			debug_action_requested.emit("test_adjacency")
		
		KEY_F3:
			debug_action_requested.emit("test_edges")
		
		KEY_F4:
			debug_action_requested.emit("test_road_detection")
		
		KEY_R:
			if event.ctrl_pressed:
				debug_action_requested.emit("reset_game")

# Mouse button input handling
func handle_mouse_button_input(event: InputEventMouseButton):
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			handle_left_mouse_button(event)
		MOUSE_BUTTON_RIGHT:
			handle_right_mouse_button(event)

# Left mouse button handling
func handle_left_mouse_button(event: InputEventMouseButton):
	if event.pressed:
		# Mouse press start
		is_mouse_pressed = true
		mouse_press_position = event.position
		is_dragging_camera = false
		
		# Professional UI input separation - check if UI should handle this first
		if ui_service and ui_service.is_mouse_over_ui(event.position):
			print("InputManager: UI is handling input, skipping game input processing")
			return
		
		# Check if clicking on reserve area
		if reserve_interaction and reserve_interaction.is_mouse_over_reserves(event.position):
			handle_reserve_click(event.position)
		else:
			# Potential board interaction - will be handled on release if not dragging
			pass
	
	else:
		# Mouse release
		if is_mouse_pressed:
			# Professional UI input separation - check UI bounds for release events too
			if ui_service and ui_service.is_mouse_over_ui(event.position):
				print("InputManager: UI is handling input release, skipping game input processing")
				is_mouse_pressed = false
				is_dragging_camera = false
				return
			
			var drag_distance = event.position.distance_to(mouse_press_position)
			
			if is_dragging_camera:
				# End camera drag
				handle_camera_drag_end()
			elif drag_distance < MIN_DRAG_DISTANCE:
				# Click without drag - handle board interaction
				handle_board_click(event.position)
			
			is_mouse_pressed = false
			is_dragging_camera = false

# Right mouse button handling
func handle_right_mouse_button(event: InputEventMouseButton):
	if event.pressed:
		# Right click actions (context menu, cancel, etc.)
		if move_coordinator:
			move_coordinator.cancel_current_action()
	else:
		# Right click release actions
		pass

# Mouse motion handling
func handle_mouse_motion_input(event: InputEventMouseMotion):
	if is_mouse_pressed and not is_dragging_camera:
		var drag_distance = event.position.distance_to(mouse_press_position)
		
		if drag_distance >= MIN_DRAG_DISTANCE:
			# Start camera drag
			is_dragging_camera = true
			camera_movement_started.emit()
			
			if camera_controller:
				camera_controller.start_mouse_orbit(mouse_press_position)
	
	if is_dragging_camera and camera_controller:
		# Continue camera drag
		camera_controller.update_mouse_orbit(event.position)
	
	# Always update hover for board squares
	handle_mouse_hover(event.position)

# Handle clicks on reserve areas
func handle_reserve_click(mouse_position: Vector2):
	if not reserve_interaction:
		return
	
	var selection_result = reserve_interaction.handle_mouse_click(mouse_position)
	
	if selection_result.has("player") and selection_result.has("stone_type"):
		# Stone selected from reserve
		var player = selection_result.player
		var stone_type = selection_result.stone_type
		
		if move_coordinator:
			move_coordinator.handle_reserve_selection(player, stone_type)

# Handle clicks on board area
func handle_board_click(mouse_position: Vector2):
	if not camera_controller:
		return
	
	# Raycast to find board position
	var raycast_result = camera_controller.raycast_to_board(mouse_position)
	
	if raycast_result.has("position"):
		var board_position = raycast_result.position
		
		if move_coordinator:
			move_coordinator.handle_board_click(board_position)

# Handle mouse hover over board
func handle_mouse_hover(mouse_position: Vector2):
	if not camera_controller:
		return
	
	var raycast_result = camera_controller.raycast_to_board(mouse_position)
	
	if raycast_result.has("position"):
		var board_position = raycast_result.position
		
		if move_coordinator:
			move_coordinator.handle_board_hover(board_position)

# Handle end of camera drag
func handle_camera_drag_end():
	if camera_controller:
		camera_controller.end_mouse_orbit()
	
	camera_movement_ended.emit()

# Input state management

# Lock input during animations or CPU turns
func lock_input():
	input_locked = true
	print("InputManager: Input locked")

# Unlock input after animations or CPU turns
func unlock_input():
	input_locked = false
	print("InputManager: Input unlocked")

# Enable/disable mouse input
func set_mouse_enabled(enabled: bool):
	mouse_enabled = enabled
	
	if not enabled:
		# Reset mouse state when disabled
		is_mouse_pressed = false
		is_dragging_camera = false

# Check if input is currently enabled
func is_input_enabled() -> bool:
	return mouse_enabled and not input_locked

# Input validation

# Check if position is valid for interaction
func is_valid_interaction_position(position: Vector2i) -> bool:
	if not game_flow_controller:
		return false
	
	return game_flow_controller.is_valid_board_position(position)

# Check if current player can make input
func can_current_player_input() -> bool:
	if not game_flow_controller:
		return false
	
	return game_flow_controller.can_current_player_act()

# Input feedback and debugging

# Provide visual feedback for input actions
func provide_input_feedback(action: String, success: bool):
	var feedback_message = "%s: %s" % [action, "Success" if success else "Failed"]
	print("InputManager: %s" % feedback_message)

# Get current input state for debugging
func get_input_state() -> Dictionary:
	return {
		"mouse_enabled": mouse_enabled,
		"input_locked": input_locked,
		"is_mouse_pressed": is_mouse_pressed,
		"is_dragging_camera": is_dragging_camera,
		"mouse_position": get_viewport().get_mouse_position() if get_viewport() else Vector2.ZERO
	}

# Configuration methods

# Set drag sensitivity
func set_drag_sensitivity(sensitivity: float):
	# Could modify MIN_DRAG_DISTANCE based on sensitivity
	pass

# Set double-click timing
func set_double_click_time(time: float):
	# Could implement double-click detection with custom timing
	pass

# Cleanup
func cleanup():
	# Disconnect any remaining signals
	if is_connected("stone_type_toggle_requested", Callable()):
		disconnect("stone_type_toggle_requested", Callable())
	
	# Reset state
	is_mouse_pressed = false
	is_dragging_camera = false
	input_locked = false
	mouse_enabled = true
	
	print("InputManager: Cleaned up")

# Factory methods

# Create input manager for game mode
static func create_for_game(game_flow: GameFlowController, camera: CameraController, reserve: ReserveInteraction, move_coord: MoveCoordinator, ui_service: UIService = null) -> InputManager:
	var input_manager = InputManager.new()
	input_manager.initialize(game_flow, camera, reserve, move_coord, ui_service)
	return input_manager

# Create input manager for testing/demo mode
static func create_for_testing() -> InputManager:
	var input_manager = InputManager.new()
	# Initialise with null components for isolated testing
	return input_manager