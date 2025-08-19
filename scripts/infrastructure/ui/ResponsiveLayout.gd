# Responsive Layout - Main container managing sidebar and game viewport layout
# Uses HSplitContainer for responsive design with smooth transitions
class_name ResponsiveLayout
extends Control

# Layout components
var main_split_container: HSplitContainer
var sidebar_panel: SidebarPanel
var game_viewport: GameViewport

# Layout constants
const SIDEBAR_WIDTH: float = 280.0
const TRANSITION_DURATION: float = 0.3

# State
var is_sidebar_open: bool = true
var active_tween: Tween

# Camera controller for responsive updates
var camera_controller: CameraController

# Signals
signal sidebar_state_changed(is_open: bool)
signal viewport_resized(new_size: Vector2)

func _ready():
	setup_layout()

# Set up the main layout structure
func setup_layout():
	# Fill the entire screen
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	# Create main split container
	main_split_container = HSplitContainer.new()
	main_split_container.name = "MainSplitContainer"
	main_split_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main_split_container.split_offset = int(SIDEBAR_WIDTH)
	add_child(main_split_container)
	
	# Create sidebar panel (left side)
	sidebar_panel = SidebarPanel.new()
	sidebar_panel.name = "SidebarPanel"
	sidebar_panel.set_responsive_layout(self)
	main_split_container.add_child(sidebar_panel)
	
	# Create game viewport (right side)
	game_viewport = GameViewport.new()
	game_viewport.name = "GameViewport"
	game_viewport.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_split_container.add_child(game_viewport)
	
	# Connect viewport signals
	game_viewport.viewport_resized.connect(_on_viewport_resized)


# Toggle sidebar with smooth animation
func toggle_sidebar():
	is_sidebar_open = !is_sidebar_open
	animate_sidebar_transition()

# Set sidebar open/closed state with optional animation
func set_sidebar_open(open: bool, animate: bool = true):
	if is_sidebar_open == open:
		return
	
	is_sidebar_open = open
	if animate:
		animate_sidebar_transition()
	else:
		apply_sidebar_state_immediately()

# Animate the sidebar transition using split container offset
func animate_sidebar_transition():
	cleanup_tween()
	
	active_tween = create_tween()
	active_tween.set_ease(Tween.EASE_IN_OUT)
	active_tween.set_trans(Tween.TRANS_CUBIC)
	
	var target_offset = SIDEBAR_WIDTH if is_sidebar_open else 0
	active_tween.tween_property(main_split_container, "split_offset", target_offset, TRANSITION_DURATION)
	active_tween.tween_callback(func(): sidebar_state_changed.emit(is_sidebar_open))

# Apply sidebar state immediately without animation
func apply_sidebar_state_immediately():
	var target_offset = SIDEBAR_WIDTH if is_sidebar_open else 0
	main_split_container.split_offset = target_offset
	sidebar_state_changed.emit(is_sidebar_open)

# Get the sidebar panel for adding content
func get_sidebar_panel() -> SidebarPanel:
	return sidebar_panel

# Get the game viewport for adding 3D content
func get_game_viewport() -> GameViewport:
	return game_viewport

# Get the 3D camera
func get_camera_3d() -> Camera3D:
	return game_viewport.get_camera_3d() if game_viewport else null

# Get the current viewport size for camera adaptation
func get_viewport_size() -> Vector2:
	return game_viewport.get_viewport_size() if game_viewport else Vector2.ZERO

# Handle viewport resize
func _on_viewport_resized(new_size: Vector2):
	# Update camera controller with new viewport size for responsive behaviour
	if camera_controller:
		camera_controller.handle_viewport_resize(new_size)
	
	viewport_resized.emit(new_size)

# Set camera controller for responsive updates
func set_camera_controller(controller: CameraController):
	camera_controller = controller
	
	# Set initial viewport size if we have it
	if game_viewport:
		var initial_size = game_viewport.get_viewport_size()
		if initial_size != Vector2.ZERO:
			camera_controller.set_viewport_size(initial_size)

# Clean up active tween
func cleanup_tween():
	if active_tween and active_tween.is_valid():
		active_tween.kill()
		active_tween = null

# Cleanup for scene transitions
func cleanup():
	cleanup_tween()