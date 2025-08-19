# Input Handler - Processes all user input and delegates to appropriate handlers
# Focused single responsibility: input processing and routing
# No game logic - pure input handling and delegation
class_name InputHandler
extends RefCounted

# Input processing signals
signal mouse_clicked(position: Vector2, button: int)
signal mouse_dragged(relative_movement: Vector2)
signal mouse_wheel(direction: int)
signal board_position_selected(board_position: Vector2i)
signal board_position_hovered(board_position: Vector2i)
signal stone_type_toggle_requested()
signal movement_cancelled()
signal selection_cleared()
signal debug_toggle_requested()
signal sidebar_toggle_requested()

# Components for coordinate conversion and UI checking
var camera: Camera3D
var board_visual: BoardVisual
var ui_service: UIService

# Mouse drag tracking
var is_mouse_pressed: bool = false
var mouse_press_position: Vector2
var is_dragging: bool = false
const MIN_DRAG_DISTANCE = TakConstants.MIN_DRAG_DISTANCE

# Constructor
func _init(p_camera: Camera3D, p_board_visual: BoardVisual, p_ui_service: UIService):
	camera = p_camera
	board_visual = p_board_visual
	ui_service = p_ui_service

# Main input processing entry point
func process_input(event: InputEvent):
	if event is InputEventMouseButton:
		handle_mouse_button(event)
	elif event is InputEventMouseMotion:
		handle_mouse_motion(event)
	elif event is InputEventKey and event.pressed:
		handle_keyboard(event)

# Process mouse button events
func handle_mouse_button(event: InputEventMouseButton):
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			handle_left_mouse(event)
		MOUSE_BUTTON_RIGHT:
			if event.pressed:
				stone_type_toggle_requested.emit()
		MOUSE_BUTTON_WHEEL_UP:
			mouse_wheel.emit(1)
		MOUSE_BUTTON_WHEEL_DOWN:
			mouse_wheel.emit(-1)

# Handle left mouse button clicks and drags
func handle_left_mouse(event: InputEventMouseButton):
	if event.pressed:
		is_mouse_pressed = true
		mouse_press_position = event.position
		is_dragging = false
	else:
		is_mouse_pressed = false
		if is_dragging:
			is_dragging = false
		else:
			# This was a click, not a drag
			handle_left_click(event.position)

# Process left mouse clicks
func handle_left_click(click_position: Vector2):
	# Check if UI should handle this input first
	if ui_service and ui_service.is_mouse_over_ui(click_position):
		return
	
	# Try to get board position from click
	var board_position = get_board_position_from_screen(click_position)
	if board_position != Vector2i(-1, -1):
		board_position_selected.emit(board_position)
	else:
		# Click was not on board - might be on reserves or empty space
		mouse_clicked.emit(click_position, MOUSE_BUTTON_LEFT)

# Process mouse motion events
func handle_mouse_motion(event: InputEventMouseMotion):
	# Handle board hover
	var board_position = get_board_position_from_screen(event.position)
	board_position_hovered.emit(board_position)
	
	# Handle camera dragging
	if is_mouse_pressed:
		var drag_distance = event.position.distance_to(mouse_press_position)
		
		if drag_distance > MIN_DRAG_DISTANCE and not is_dragging:
			is_dragging = true
		
		if is_dragging:
			mouse_dragged.emit(event.relative)

# Process keyboard events
func handle_keyboard(event: InputEventKey):
	match event.keycode:
		KEY_ESCAPE:
			handle_escape_key()
		KEY_F1:
			debug_toggle_requested.emit()
		KEY_TAB:
			sidebar_toggle_requested.emit()
		_:
			# Pass other keys as generic input (for debug commands, etc.)
			pass

# Handle escape key context-sensitively
func handle_escape_key():
	# Escape priority: movement > selection > general
	# The actual handlers will determine what to do
	movement_cancelled.emit()
	selection_cleared.emit()

# Convert screen position to board coordinates
func get_board_position_from_screen(screen_pos: Vector2) -> Vector2i:
	if not camera or not board_visual:
		return Vector2i(-1, -1)
	
	var board = board_visual.get_board()
	if not board:
		return Vector2i(-1, -1)
	
	return RaycastUtils.screen_to_board_position(screen_pos, camera, board)

# Check if current input should be processed (not during history viewing, etc.)
func is_input_enabled() -> bool:
	# This will be set by external controllers when input should be disabled
	# For now, always return true
	return true

# Enable or disable input processing
var input_enabled: bool = true
func set_input_enabled(enabled: bool):
	input_enabled = enabled

# Get current input state for debugging
func get_input_state() -> Dictionary:
	return {
		"input_enabled": input_enabled,
		"mouse_pressed": is_mouse_pressed,
		"is_dragging": is_dragging,
		"has_camera": camera != null,
		"has_board_visual": board_visual != null,
		"has_ui_service": ui_service != null
	}