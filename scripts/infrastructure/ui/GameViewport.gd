# Game Viewport - Wrapper for 3D game content using SubViewport
# Manages 3D scene rendering within a responsive container
class_name GameViewport
extends Control

# 3D Scene components
var sub_viewport: SubViewport
var camera_3d: Camera3D
var directional_light: DirectionalLight3D

# Game scene references (will be populated by game controller)
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve

# Signals
signal viewport_ready()
signal viewport_resized(new_size: Vector2)

func _ready():
	setup_viewport()

# Set up the SubViewport and 3D scene
func setup_viewport():
	# Fill the available space
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	# Create SubViewport
	sub_viewport = SubViewport.new()
	sub_viewport.name = "SubViewport"
	sub_viewport.size = size  # Set initial size to match container
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub_viewport)
	
	# Setup 3D scene
	setup_3d_scene()
	
	# Connect resize signal
	resized.connect(_on_viewport_resized)
	
	# Emit ready signal
	call_deferred("emit_signal", "viewport_ready")

# Set up the 3D scene inside the SubViewport
func setup_3d_scene():
	# Create Camera3D
	camera_3d = Camera3D.new()
	camera_3d.name = "Camera3D"
	sub_viewport.add_child(camera_3d)
	
	# Create DirectionalLight3D with the same transform as in Main.tscn
	directional_light = DirectionalLight3D.new()
	directional_light.name = "DirectionalLight3D"
	# Build Transform3D using proper constructor with Basis and Vector3
	var basis = Basis(
		Vector3(0.707107, -0.5, 0.5),
		Vector3(0, 0.707107, 0.707107),
		Vector3(-0.707107, -0.5, 0.5)
	)
	var origin = Vector3(0, 5, 0)
	directional_light.transform = Transform3D(basis, origin)
	sub_viewport.add_child(directional_light)

# Add 3D game content to the viewport
func add_3d_content(content: Node3D):
	if sub_viewport and content:
		sub_viewport.add_child(content)

# Remove 3D content from the viewport
func remove_3d_content(content: Node3D):
	if sub_viewport and content and content.get_parent() == sub_viewport:
		sub_viewport.remove_child(content)

# Get the SubViewport for direct access
func get_sub_viewport() -> SubViewport:
	return sub_viewport

# Get the 3D camera
func get_camera_3d() -> Camera3D:
	return camera_3d

# Get the directional light
func get_directional_light() -> DirectionalLight3D:
	return directional_light

# Get current viewport size
func get_viewport_size() -> Vector2:
	return size

# Set the game scene references for management
func set_game_scene_references(board: BoardVisual, white: StoneReserve, black: StoneReserve):
	board_visual = board
	white_reserve = white
	black_reserve = black

# Handle viewport resize
func _on_viewport_resized():
	# Update SubViewport size to match container
	if sub_viewport:
		sub_viewport.size = size
		viewport_resized.emit(size)

# Handle input events and forward them to the 3D scene
func _gui_input(event):
	# Forward input events to the SubViewport for 3D interaction
	if sub_viewport:
		# Transform the event coordinates to viewport space
		if event is InputEventMouse:
			var mouse_event = event.duplicate()
			# The coordinates should already be relative to this control
			sub_viewport.push_input(mouse_event)
		else:
			sub_viewport.push_input(event)

# Get aspect ratio for camera calculations
func get_aspect_ratio() -> float:
	if size.y > 0:
		return size.x / size.y
	return 1.0

# Cleanup for scene transitions
func cleanup():
	if board_visual and board_visual.get_parent() == sub_viewport:
		sub_viewport.remove_child(board_visual)
	if white_reserve and white_reserve.get_parent() == sub_viewport:
		sub_viewport.remove_child(white_reserve)
	if black_reserve and black_reserve.get_parent() == sub_viewport:
		sub_viewport.remove_child(black_reserve)
