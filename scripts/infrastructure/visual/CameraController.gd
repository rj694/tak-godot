# Camera Controller - Handles 3D camera orbit, zoom, and positioning
# Provides smooth camera controls for the Tak game board
class_name CameraController
extends Node

# Camera reference and state
var camera: Camera3D
var target_position: Vector3 = Vector3.ZERO

# Camera positioning state
var camera_distance: float = 10.0
var camera_angle_h: float = 0.0
var camera_angle_v: float = 45.0

# Smooth movement state
var target_camera_distance: float = 10.0
var target_camera_angle_h: float = 0.0
var target_camera_angle_v: float = 45.0

# Rotation velocity and momentum
var rotation_velocity_h: float = 0.0
var rotation_velocity_v: float = 0.0
var zoom_velocity: float = 0.0

# Camera control constants
const MIN_DISTANCE: float = 3.0
const MAX_DISTANCE: float = 20.0
const MIN_VERTICAL_ANGLE: float = 10.0
const MAX_VERTICAL_ANGLE: float = 80.0
const ZOOM_SPEED: float = 1.5
const ROTATION_SPEED: float = 0.008
const SMOOTH_SPEED: float = 12.0

# Smoothing and momentum constants
const ROTATION_SMOOTHING: float = 15.0
const ZOOM_SMOOTHING: float = 10.0
const MOMENTUM_DECAY: float = 0.92
const MIN_VELOCITY_THRESHOLD: float = 0.001

# Configuration
var smooth_camera_enabled: bool = true

# Initialise camera controller
func initialize(p_camera: Camera3D, p_target: Vector3 = Vector3.ZERO):
	camera = p_camera
	target_position = p_target
	initialize_camera_state()

# Initialise camera state from current position
func initialize_camera_state():
	if camera:
		var initial_pos = camera.global_position
		var to_target = target_position - initial_pos
		camera_distance = to_target.length()
		
		camera_angle_h = atan2(to_target.x, to_target.z)
		var horizontal_distance = Vector2(to_target.x, to_target.z).length()
		camera_angle_v = rad_to_deg(atan2(to_target.y, horizontal_distance))
		
		# Initialise target values to current state
		target_camera_distance = camera_distance
		target_camera_angle_h = camera_angle_h
		target_camera_angle_v = camera_angle_v
		
		# Reset velocities
		reset_momentum()
		
		update_camera_position()

# Handle camera zoom from mouse wheel
func handle_zoom(wheel_delta: int):
	var zoom_delta = ZOOM_SPEED
	if wheel_delta > 0:
		zoom_camera(-zoom_delta)  # Wheel up - zoom in (decrease distance)
	else:
		zoom_camera(zoom_delta)  # Wheel down - zoom out (increase distance)

# Handle camera drag for orbiting
func handle_drag(mouse_delta: Vector2):
	orbit_camera(mouse_delta)

# Core camera orbit logic with input smoothing
func orbit_camera(mouse_delta: Vector2):
	# Apply input to velocity for momentum
	rotation_velocity_h += -mouse_delta.x * ROTATION_SPEED
	rotation_velocity_v += mouse_delta.y * ROTATION_SPEED * 57.2958
	
	# Update target positions immediately for responsiveness
	target_camera_angle_h += -mouse_delta.x * ROTATION_SPEED
	target_camera_angle_v = clamp(target_camera_angle_v + mouse_delta.y * ROTATION_SPEED * 57.2958, 
								  MIN_VERTICAL_ANGLE, MAX_VERTICAL_ANGLE)

# Core camera zoom logic with smoothing
func zoom_camera(delta: float):
	# Apply zoom to velocity for smoother feel
	zoom_velocity += delta
	
	# Update target distance immediately
	target_camera_distance = clamp(target_camera_distance + delta, MIN_DISTANCE, MAX_DISTANCE)

# Update camera position based on current angles and distance
func update_camera_position():
	if not camera:
		return
		
	var vertical_angle_rad = deg_to_rad(camera_angle_v)
	var horizontal_distance = camera_distance * cos(vertical_angle_rad)
	var height = camera_distance * sin(vertical_angle_rad)
	
	var new_position = Vector3(
		target_position.x + horizontal_distance * sin(camera_angle_h),
		target_position.y + height,
		target_position.z + horizontal_distance * cos(camera_angle_h)
	)
	
	camera.global_position = new_position
	camera.look_at(target_position, Vector3.UP)

# Smooth camera position update (called from _process)
func update_smooth(delta: float):
	if not camera or not smooth_camera_enabled:
		return
	
	# Apply momentum decay to rotation velocities
	rotation_velocity_h *= MOMENTUM_DECAY
	rotation_velocity_v *= MOMENTUM_DECAY
	zoom_velocity *= MOMENTUM_DECAY
	
	# Stop very small velocities to prevent infinite movement
	if abs(rotation_velocity_h) < MIN_VELOCITY_THRESHOLD:
		rotation_velocity_h = 0.0
	if abs(rotation_velocity_v) < MIN_VELOCITY_THRESHOLD:
		rotation_velocity_v = 0.0
	if abs(zoom_velocity) < MIN_VELOCITY_THRESHOLD:
		zoom_velocity = 0.0
	
	# Apply remaining velocity to targets
	target_camera_angle_h += rotation_velocity_h * delta
	target_camera_angle_v = clamp(target_camera_angle_v + rotation_velocity_v * delta, 
								  MIN_VERTICAL_ANGLE, MAX_VERTICAL_ANGLE)
	target_camera_distance = clamp(target_camera_distance + zoom_velocity * delta, 
								   MIN_DISTANCE, MAX_DISTANCE)
	
	# Smoothly interpolate actual camera state towards targets
	camera_angle_h = lerp(camera_angle_h, target_camera_angle_h, ROTATION_SMOOTHING * delta)
	camera_angle_v = lerp(camera_angle_v, target_camera_angle_v, ROTATION_SMOOTHING * delta)
	camera_distance = lerp(camera_distance, target_camera_distance, ZOOM_SMOOTHING * delta)
	
	# Update camera position based on smoothed values
	var vertical_angle_rad = deg_to_rad(camera_angle_v)
	var horizontal_distance = camera_distance * cos(vertical_angle_rad)
	var height = camera_distance * sin(vertical_angle_rad)
	
	var new_position = Vector3(
		target_position.x + horizontal_distance * sin(camera_angle_h),
		target_position.y + height,
		target_position.z + horizontal_distance * cos(camera_angle_h)
	)
	
	camera.global_position = new_position
	camera.look_at(target_position, Vector3.UP)

# Adjust camera for different board sizes
func adjust_for_board_size(board_size: int):
	# Calculate total scene extent including board and reserves
	var board_extent = (board_size * 1.1) / 2
	var platform_border = 0.5
	var reserve_margin = 2.5
	var reserve_width = 1.0
	
	# Total scene width includes board + margins + reserves on both sides
	var total_scene_width = (board_extent + platform_border + reserve_margin + reserve_width) * 2
	var new_camera_distance = max(10, total_scene_width * 0.8)
	
	# Update camera state to work with smooth system
	camera_distance = new_camera_distance
	target_camera_distance = new_camera_distance
	camera_angle_h = 0.0
	target_camera_angle_h = 0.0
	camera_angle_v = 45.0
	target_camera_angle_v = 45.0
	
	# Reset momentum for clean board size transitions
	reset_momentum()
	
	# Update camera position immediately
	update_camera_position()

# Configuration methods
func set_smooth_enabled(enabled: bool):
	smooth_camera_enabled = enabled

func set_target_position(pos: Vector3):
	target_position = pos

# Reset camera momentum (useful when switching modes or initializing)
func reset_momentum():
	rotation_velocity_h = 0.0
	rotation_velocity_v = 0.0
	zoom_velocity = 0.0

# Get current camera info for debugging
func get_debug_info() -> String:
	return "Camera: dist=%.1f, h=%.1f°, v=%.1f°" % [camera_distance, rad_to_deg(camera_angle_h), camera_angle_v]

# Get current horizontal camera angle in degrees for compass display
func get_horizontal_angle() -> float:
	return rad_to_deg(camera_angle_h)