# Input Manager - Handles all user input processing
# Extracted from GameController to follow Single Responsibility Principle
# Manages mouse input, keyboard shortcuts, and input state
class_name InputManager
extends RefCounted

# Input events
signal board_position_clicked(position: Vector2i)
signal reserve_stone_clicked(player: Stone.Player, stone_type: Stone.Type, item_index: int)
signal camera_drag_started(start_position: Vector2)
signal camera_drag_updated(delta: Vector2)
signal camera_drag_ended()
signal camera_zoom_requested(zoom_delta: float)
signal stone_type_toggle_requested()
signal cancel_action_requested()
signal debug_toggle_requested()

# Core references
var camera: Camera3D
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve
var logger = TakLogger.get_global()

# Input state for drag detection
var is_mouse_pressed: bool = false
var mouse_press_position: Vector2
var is_dragging_camera: bool = false
var mouse_press_started_over_ui: bool = false
const MIN_DRAG_DISTANCE: float = TakConstants.MIN_DRAG_DISTANCE

# Input enabled state
var is_input_enabled: bool = true
var is_camera_control_enabled: bool = true

# Initialise the input manager
func initialise(p_camera: Camera3D, p_board_visual: BoardVisual, p_white_reserve: StoneReserve, p_black_reserve: StoneReserve):
	camera = p_camera
	board_visual = p_board_visual
	white_reserve = p_white_reserve
	black_reserve = p_black_reserve

# Enable or disable input processing
func set_input_enabled(enabled: bool):
	is_input_enabled = enabled
	logger.info("InputManager", "Input enabled: %s" % enabled)

# Enable or disable camera controls specifically
func set_camera_control_enabled(enabled: bool):
	is_camera_control_enabled = enabled
	logger.info("InputManager", "Camera control enabled: %s" % enabled)

# Process input event
func handle_input(event: InputEvent):
	# Handle debug toggle regardless of input state
	if event.is_action_pressed("toggle_debug_ui"):
		debug_toggle_requested.emit()
		return
	
	# Check if input is enabled
	if not is_input_enabled:
		return
	
	# Handle keyboard shortcuts
	if handle_keyboard_input(event):
		return
	
	# Handle mouse input
	handle_mouse_input(event)

# Handle keyboard input
func handle_keyboard_input(event: InputEvent) -> bool:
	# Cancel action (Escape key)
	if event.is_action_pressed("ui_cancel"):
		cancel_action_requested.emit()
		return true
	
	# Camera zoom with keyboard
	if is_camera_control_enabled:
		if event.is_action_pressed("zoom_in"):
			camera_zoom_requested.emit(-0.1)
			return true
		elif event.is_action_pressed("zoom_out"):
			camera_zoom_requested.emit(0.1)
			return true
	
	return false

# Handle mouse input
func handle_mouse_input(event: InputEvent):
	# Mouse button press
	if event is InputEventMouseButton:
		handle_mouse_button(event)
	
	# Mouse motion
	elif event is InputEventMouseMotion:
		handle_mouse_motion(event)

# Handle mouse button events
func handle_mouse_button(event: InputEventMouseButton):
	# Left click handling
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			handle_mouse_press(event.position)
		else:
			handle_mouse_release(event.position)
	
	# Right click for camera rotation (if enabled)
	elif is_camera_control_enabled and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			camera_drag_started.emit(event.position)
		else:
			camera_drag_ended.emit()
	
	# Mouse wheel for zoom (if enabled)
	elif is_camera_control_enabled and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		var zoom_delta = 0.1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -0.1
		camera_zoom_requested.emit(zoom_delta)

# Handle mouse press
func handle_mouse_press(position: Vector2):
	is_mouse_pressed = true
	mouse_press_position = position
	is_dragging_camera = false
	
	# Check if we're clicking on UI
	mouse_press_started_over_ui = is_position_over_ui(position)
	
	logger.debug("InputManager", "Mouse pressed at %s (over UI: %s)" % [position, mouse_press_started_over_ui])

# Handle mouse release
func handle_mouse_release(position: Vector2):
	if not is_mouse_pressed:
		return
	
	is_mouse_pressed = false
	
	# If we were dragging the camera, just end the drag
	if is_dragging_camera:
		camera_drag_ended.emit()
		is_dragging_camera = false
		return
	
	# If the press started over UI, ignore the click
	if mouse_press_started_over_ui:
		logger.debug("InputManager", "Ignoring click that started over UI")
		return
	
	# Check if this is a click (not a drag)
	var distance = position.distance_to(mouse_press_position)
	if distance < MIN_DRAG_DISTANCE:
		handle_click_at_position(position)

# Handle mouse motion
func handle_mouse_motion(event: InputEventMouseMotion):
	if not is_mouse_pressed:
		return
	
	# Check if we should start dragging the camera
	if not is_dragging_camera and is_camera_control_enabled and not mouse_press_started_over_ui:
		var distance = event.position.distance_to(mouse_press_position)
		if distance >= MIN_DRAG_DISTANCE:
			is_dragging_camera = true
			camera_drag_started.emit(mouse_press_position)
	
	# Update camera drag
	if is_dragging_camera:
		var delta = event.position - mouse_press_position
		camera_drag_updated.emit(delta)
		mouse_press_position = event.position

# Handle click at screen position
func handle_click_at_position(screen_position: Vector2):
	# Try to get board position from screen position
	var board_position = get_board_position_from_screen(screen_position)
	
	if board_position != Vector2i(-1, -1):
		logger.info("InputManager", "Board position clicked: %s" % board_position)
		board_position_clicked.emit(board_position)
		return
	
	# Check if we clicked on a reserve stone
	var reserve_info = get_reserve_stone_from_screen(screen_position)
	if reserve_info:
		logger.info("InputManager", "Reserve stone clicked: %s" % reserve_info)
		reserve_stone_clicked.emit(reserve_info.player, reserve_info.stone_type, reserve_info.item_index)

# Get board position from screen coordinates
func get_board_position_from_screen(screen_pos: Vector2) -> Vector2i:
	if not camera or not board_visual:
		return Vector2i(-1, -1)
	
	# Cast ray from camera
	var from = camera.project_ray_origin(screen_pos)
	var to = from + camera.project_ray_normal(screen_pos) * 1000
	
	# Get physics space state
	var space_state = camera.get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true
	query.collision_mask = 1  # Assuming board squares are on layer 1
	
	var result = space_state.intersect_ray(query)
	
	if result and result.collider:
		# Check if it's a board square
		if result.collider.has_method("get_board_position"):
			return result.collider.get_board_position()
	
	return Vector2i(-1, -1)

# Get reserve stone from screen coordinates
func get_reserve_stone_from_screen(screen_pos: Vector2) -> Dictionary:
	if not camera:
		return {}
	
	# Cast ray from camera
	var from = camera.project_ray_origin(screen_pos)
	var to = from + camera.project_ray_normal(screen_pos) * 1000
	
	# Get physics space state
	var space_state = camera.get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true
	query.collision_mask = 2  # Assuming reserves are on layer 2
	
	var result = space_state.intersect_ray(query)
	
	if result and result.collider:
		# Check if it's a reserve stone
		if result.collider.has_method("get_reserve_info"):
			return result.collider.get_reserve_info()
	
	return {}

# Check if a screen position is over UI
func is_position_over_ui(screen_pos: Vector2) -> bool:
	# This is a simplified check - in practice, you'd check against actual UI elements
	# For now, we'll consider the right side of the screen as UI area
	var viewport_size = camera.get_viewport().get_visible_rect().size
	return screen_pos.x > viewport_size.x * 0.8  # Right 20% is UI

# Get current input state for debugging
func get_input_state() -> Dictionary:
	return {
		"input_enabled": is_input_enabled,
		"camera_control_enabled": is_camera_control_enabled,
		"mouse_pressed": is_mouse_pressed,
		"dragging_camera": is_dragging_camera,
		"press_started_over_ui": mouse_press_started_over_ui
	}