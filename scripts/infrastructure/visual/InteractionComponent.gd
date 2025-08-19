# Reusable interaction component for clickable 3D objects
# Handles collision detection, visual feedback, and input events
# Prevents code duplication between StoneStack and InteractiveCapstone
class_name InteractionComponent
extends Node3D

# Logging
var logger = TakLogger.get_global()

# Configuration enums
enum CollisionType { BOX, CYLINDER }
enum VisualType { BOX, CYLINDER }

# Core 3D components
var collision_area: Area3D
var hover_highlight: MeshInstance3D
var selection_highlight: MeshInstance3D
var area_indicator: MeshInstance3D

# Configuration
var collision_type: CollisionType
var visual_type: VisualType
var collision_params: Dictionary = {}
var visual_params: Dictionary = {}
var button_mask: Array[int] = [MOUSE_BUTTON_LEFT]
var show_area_indicator: bool = false  # Control whether area indicator is visible

# State management
var is_interactive: bool = true
var is_hovered: bool = false
var is_selected: bool = false

# UI coordination for professional input separation
var ui_blocking_check: Callable  # Optional callback to check if UI should block 3D input

# Signals for parent communication
signal clicked(button: int)
signal hover_changed(is_hovered: bool)

# Setup the interaction component with specified configuration
func setup(p_collision_type: CollisionType, p_collision_params: Dictionary, p_visual_type: VisualType, p_visual_params: Dictionary, p_show_area_indicator: bool = false):
	collision_type = p_collision_type
	collision_params = p_collision_params
	visual_type = p_visual_type
	visual_params = p_visual_params
	show_area_indicator = p_show_area_indicator
	
	# Initialise components
	setup_collision_detection()
	setup_visual_feedback()

# Configure which mouse buttons trigger clicks
func set_button_mask(buttons: Array[int]):
	button_mask = buttons

# Set UI blocking check callback for professional input separation
# The callback should return true if UI should block 3D input
func set_ui_blocking_check(callback: Callable):
	ui_blocking_check = callback

# Setup collision detection based on configuration
func setup_collision_detection():
	collision_area = Area3D.new()
	
	# Configure Area3D for input detection (critical for mouse events)
	collision_area.monitoring = true
	collision_area.input_ray_pickable = true
	collision_area.monitorable = true
	
	# Set collision layer and mask (critical for Area3D input detection)
	collision_area.collision_layer = 1
	collision_area.collision_mask = 1
	
	# Force physics processing (might be needed for input detection)
	collision_area.set_process_mode(Node.PROCESS_MODE_ALWAYS)
	
	add_child(collision_area)
	
	# Create collision shape based on type
	var collision_shape = CollisionShape3D.new()
	
	match collision_type:
		CollisionType.BOX:
			var box_shape = BoxShape3D.new()
			var size = collision_params.get("size", Vector3(0.8, 0.5, 0.8))
			box_shape.size = size
			collision_shape.shape = box_shape
		
		CollisionType.CYLINDER:
			var cylinder_shape = CylinderShape3D.new()
			var radius = collision_params.get("radius", 0.4)
			var height = collision_params.get("height", 0.3)
			cylinder_shape.radius = radius
			cylinder_shape.height = height
			collision_shape.shape = cylinder_shape
	
	collision_area.add_child(collision_shape)
	
	# Position collision shape to intersect ground plane (Y=0) for proper ray casting
	# The collision area is at Y=0.05, so offset the shape by -0.1 to center it at Y=0
	collision_shape.position = Vector3(0, -0.1, 0)
	
	# Connect signals
	collision_area.input_event.connect(_on_input_event)
	collision_area.mouse_entered.connect(_on_mouse_entered)
	collision_area.mouse_exited.connect(_on_mouse_exited)
	
	# Debug: Verify signal connections
	logger.debug("Area3D signals connected, monitoring=%s, input_ray_pickable=%s" % [
		collision_area.monitoring, collision_area.input_ray_pickable
	], "UI", "InteractionComponent")
	
	# Debug: Print collision area position after next frame (when transforms are updated)
	# call_deferred("_debug_collision_position")  # Commented out to reduce clutter

# Setup visual feedback components based on configuration
func setup_visual_feedback():
	match visual_type:
		VisualType.BOX:
			setup_box_visual_feedback()
		VisualType.CYLINDER:
			setup_cylinder_visual_feedback()

# Setup box-style visual feedback (for StoneStack)
func setup_box_visual_feedback():
	# Hover highlight
	hover_highlight = MeshInstance3D.new()
	var hover_mesh = BoxMesh.new()
	var hover_size = visual_params.get("hover_size", Vector3(0.9, 0.1, 0.9))
	hover_mesh.size = hover_size
	hover_highlight.mesh = hover_mesh
	
	var hover_material = StandardMaterial3D.new()
	hover_material.albedo_color = Color(1.0, 1.0, 0.0, 0.3)  # Yellow with transparency
	hover_material.flags_transparent = true
	hover_highlight.material_override = hover_material
	hover_highlight.position = Vector3(0, -0.05, 0)  # Below stones
	hover_highlight.visible = false
	add_child(hover_highlight)
	
	# Selection highlight
	selection_highlight = MeshInstance3D.new()
	var selection_mesh = BoxMesh.new()
	var selection_size = visual_params.get("selection_size", Vector3(1.0, 0.12, 1.0))
	selection_mesh.size = selection_size
	selection_highlight.mesh = selection_mesh
	
	var selection_material = StandardMaterial3D.new()
	selection_material.albedo_color = Color(0.0, 1.0, 0.0, 0.4)  # Green with transparency
	selection_material.flags_transparent = true
	selection_material.emission_enabled = true
	selection_material.emission = Color(0.0, 0.5, 0.0)  # Green glow
	selection_highlight.material_override = selection_material
	selection_highlight.position = Vector3(0, -0.06, 0)  # Below hover highlight
	selection_highlight.visible = false
	add_child(selection_highlight)
	
	# Area indicator (always visible)
	area_indicator = MeshInstance3D.new()
	var area_mesh = BoxMesh.new()
	var area_size = visual_params.get("area_size", Vector3(0.8, 0.02, 0.8))
	area_mesh.size = area_size
	area_indicator.mesh = area_mesh
	
	var area_material = StandardMaterial3D.new()
	area_material.albedo_color = Color(0.7, 0.7, 0.7, 0.15)  # Very faint grey
	area_material.flags_transparent = true
	area_material.flags_do_not_receive_shadows = true
	area_material.flags_disable_ambient_light = true
	area_indicator.material_override = area_material
	area_indicator.position = Vector3(0, -0.01, 0)  # Just below surface
	area_indicator.visible = show_area_indicator  # Controlled by configuration
	add_child(area_indicator)

# Setup cylinder-style visual feedback (for InteractiveCapstone)
func setup_cylinder_visual_feedback():
	# Hover highlight (ring around capstone)
	hover_highlight = MeshInstance3D.new()
	var hover_mesh = CylinderMesh.new()
	hover_mesh.height = 0.05
	var hover_radius = visual_params.get("hover_radius", 0.5)
	hover_mesh.top_radius = hover_radius
	hover_mesh.bottom_radius = hover_radius
	hover_highlight.mesh = hover_mesh
	
	var hover_material = StandardMaterial3D.new()
	hover_material.albedo_color = Color(1.0, 1.0, 0.0, 0.4)  # Yellow with transparency
	hover_material.flags_transparent = true
	hover_highlight.material_override = hover_material
	hover_highlight.position = Vector3(0, -0.1, 0)  # Below capstone
	hover_highlight.visible = false
	add_child(hover_highlight)
	
	# Selection highlight (larger ring)
	selection_highlight = MeshInstance3D.new()
	var selection_mesh = CylinderMesh.new()
	selection_mesh.height = 0.06
	var selection_radius = visual_params.get("selection_radius", 0.6)
	selection_mesh.top_radius = selection_radius
	selection_mesh.bottom_radius = selection_radius
	selection_highlight.mesh = selection_mesh
	
	var selection_material = StandardMaterial3D.new()
	selection_material.albedo_color = Color(0.0, 1.0, 0.0, 0.5)  # Green with transparency
	selection_material.flags_transparent = true
	selection_material.emission_enabled = true
	selection_material.emission = Color(0.0, 0.5, 0.0)  # Green glow
	selection_highlight.material_override = selection_material
	selection_highlight.position = Vector3(0, -0.11, 0)  # Below hover highlight
	selection_highlight.visible = false
	add_child(selection_highlight)
	
	# Area indicator (always visible)
	area_indicator = MeshInstance3D.new()
	var area_mesh = CylinderMesh.new()
	var area_height = visual_params.get("area_height", 0.6)
	var area_radius = visual_params.get("area_radius", 0.2)
	area_mesh.height = area_height
	area_mesh.top_radius = area_radius
	area_mesh.bottom_radius = area_radius
	area_indicator.mesh = area_mesh
	
	var area_material = StandardMaterial3D.new()
	area_material.albedo_color = Color(0.7, 0.7, 0.7, 0.15)  # Very faint grey
	area_material.flags_transparent = true
	area_material.flags_do_not_receive_shadows = true
	area_material.flags_disable_ambient_light = true
	area_indicator.material_override = area_material
	area_indicator.position = Vector3(0, -0.01, 0)  # Slightly below surface
	area_indicator.visible = show_area_indicator  # Controlled by configuration
	add_child(area_indicator)

# Handle input events (clicks)
func _on_input_event(_camera: Camera3D, event: InputEvent, _event_position: Vector3, _normal: Vector3, _shape_idx: int):
	logger.debug("Input event called - interactive=%s, event=%s" % [is_interactive, event], "UI", "InteractionComponent")
	
	if not is_interactive:
		logger.debug("Not interactive, ignoring input", "UI", "InteractionComponent")
		return
	
	# Professional UI input separation - check if UI should handle input first
	if ui_blocking_check and ui_blocking_check.is_valid():
		var should_block = ui_blocking_check.call()
		if should_block:
			logger.debug("UI is blocking 3D input, ignoring click", "UI", "InteractionComponent")
			return
		
	if event is InputEventMouseButton and event.pressed:
		logger.debug("Mouse button %d pressed, button_mask=%s" % [event.button_index, button_mask], "UI", "InteractionComponent")
		if event.button_index in button_mask:
			logger.debug("Emitting clicked signal for button %d" % event.button_index, "UI", "InteractionComponent")
			clicked.emit(event.button_index)
		else:
			logger.debug("Button %d not in mask, ignoring" % event.button_index, "UI", "InteractionComponent")

# Handle mouse entering the interaction area
func _on_mouse_entered():
	logger.debug("Mouse entered - interactive=%s" % is_interactive, "UI", "InteractionComponent")
	if is_interactive:
		set_hovered(true)

# Handle mouse leaving the interaction area
func _on_mouse_exited():
	logger.debug("Mouse exited", "UI", "InteractionComponent")
	set_hovered(false)

# Set hover visual state
func set_hovered(hovered: bool):
	is_hovered = hovered
	if hover_highlight:
		hover_highlight.visible = hovered and is_interactive
	hover_changed.emit(is_hovered)

# Set selection visual state
func set_selected(selected: bool):
	is_selected = selected
	if selection_highlight:
		selection_highlight.visible = selected

# Set interactive state (enable/disable clicks)
func set_interactive(interactive: bool):
	is_interactive = interactive
	
	# Update visual state based on interaction
	if not interactive:
		set_hovered(false)

# Update collision area size (for dynamic resizing like StoneStack)
func update_collision_size(new_size: Vector3):
	if collision_area and collision_area.get_child_count() > 0:
		var collision_shape = collision_area.get_child(0) as CollisionShape3D
		if collision_shape and collision_shape.shape is BoxShape3D:
			var box_shape = collision_shape.shape as BoxShape3D
			box_shape.size = new_size

# Update area indicator size (for dynamic resizing)
func update_area_indicator_size(new_size: Vector3):
	if area_indicator and area_indicator.mesh is BoxMesh:
		var box_mesh = area_indicator.mesh as BoxMesh
		box_mesh.size = new_size

# Debug: Print collision area world position
func _debug_collision_position():
	if collision_area:
		logger.debug("Collision area global_position=%s, local_position=%s, parent_position=%s" % [
			collision_area.global_position, collision_area.position,
			get_parent().global_position if get_parent() else "no parent"
		], "UI", "InteractionComponent")

# Debug information
func get_debug_info() -> String:
	return "InteractionComponent: collision=%s, visual=%s, interactive=%s, hovered=%s, selected=%s" % [
		CollisionType.keys()[collision_type],
		VisualType.keys()[visual_type], 
		is_interactive,
		is_hovered,
		is_selected
	]
