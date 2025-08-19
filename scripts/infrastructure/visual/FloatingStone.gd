# Floating visual representation of a selected stone that hovers above its original position
# Creates a duplicate of the stone visual with floating effects and animations
class_name FloatingStone
extends Node3D

# Visual components - duplicated from the original stone
var stone_visual: Node3D
var stone_visual_scene: PackedScene

# Animation and timing
var tween: Tween
var base_position: Vector3
var floating_height: float = 0.3
var bobbing_amplitude: float = 0.05
var bobbing_speed: float = 2.0
var animation_time: float = 0.0

# Stone data
var stone_data: Stone
var original_position: Vector3

# Visual constants
const FLOATING_ALPHA = 1.0

func _ready():
	stone_visual_scene = preload("res://scenes/stones/StoneVisual.tscn")

# Initialise the floating stone with stone data and position
func initialize(stone: Stone, world_position: Vector3, float_height: float = 0.3):
	stone_data = stone
	original_position = world_position
	floating_height = float_height
	base_position = world_position + Vector3(0, floating_height, 0)
	
	create_floating_visual()
	setup_floating_effects()
	setup_collision_area()
	start_floating_animation()

# Create the visual duplicate of the stone
func create_floating_visual():
	if not stone_visual_scene:
		push_error("FloatingStone: StoneVisual scene not loaded")
		return
	
	# Create stone visual instance
	stone_visual = stone_visual_scene.instantiate()
	add_child(stone_visual)
	
	# Initialise with stone data
	if stone_visual.has_method("initialize_stone"):
		stone_visual.initialize_stone(stone_data)
	
	# Position at floating location
	position = base_position

# Setup visual effects for floating stone
func setup_floating_effects():
	if not stone_visual or not stone_visual.has_method("set_stone_modulate"):
		return
	
	# Set transparency for floating effect
	stone_visual.set_stone_modulate(FLOATING_ALPHA)
	
	# Add glow effect by duplicating and modifying material
	add_glow_effect()

# Setup collision area for cancellation clicks
func setup_collision_area():
	# Create collision area for click detection
	var collision_area = Area3D.new()
	var collision_shape = CollisionShape3D.new()
	
	# Create collision shape based on stone type
	match stone_data.type:
		Stone.Type.FLAT, Stone.Type.STANDING:
			var box_shape = BoxShape3D.new()
			box_shape.size = Vector3(0.8, 0.3, 0.8)  # Match flat stone dimensions
			collision_shape.shape = box_shape
		Stone.Type.CAPSTONE:
			var cylinder_shape = CylinderShape3D.new()
			cylinder_shape.radius = 0.25  # Match capstone radius
			cylinder_shape.height = 0.6   # Match capstone height
			collision_shape.shape = cylinder_shape
	
	collision_area.add_child(collision_shape)
	add_child(collision_area)
	
	# Configure for raycasting detection (match InteractionComponent settings)
	collision_area.collision_layer = 1
	collision_area.collision_mask = 1
	collision_area.input_ray_pickable = true
	collision_area.monitoring = true
	collision_area.monitorable = true

# Add visual effects to floating stone (transparency only, no glow)
func add_glow_effect():
	# Handles transparency setup for floating stone visibility
	pass

# Start the floating animation (gentle bobbing)
func start_floating_animation():
	if not is_inside_tree():
		await ready
	
	# Create tween for smooth floating motion
	tween = create_tween()
	tween.set_loops()
	
	# Animate bobbing motion
	animate_bobbing()

# Animate gentle up-and-down bobbing motion
func animate_bobbing():
	if not tween:
		return
	
	var bob_up = base_position + Vector3(0, bobbing_amplitude, 0)
	var bob_down = base_position - Vector3(0, bobbing_amplitude, 0)
	
	# Create smooth bobbing sequence
	tween.tween_property(self, "position", bob_up, bobbing_speed / 2.0)
	tween.tween_property(self, "position", bob_down, bobbing_speed)
	tween.tween_property(self, "position", base_position, bobbing_speed / 2.0)

# Smoothly animate the floating stone to a new position
func move_to_position(new_position: Vector3, duration: float = 0.3):
	if tween:
		tween.kill()
	
	base_position = new_position + Vector3(0, floating_height, 0)
	
	# Animate movement
	tween = create_tween()
	tween.tween_property(self, "position", base_position, duration)
	tween.tween_callback(start_floating_animation)

# Animate the floating stone being destroyed (fade out and move down)
func animate_destruction(callback: Callable):
	if tween:
		tween.kill()
	
	# Create destruction animation
	tween = create_tween()
	tween.set_parallel(true)  # Allow multiple animations simultaneously
	
	# Fade out
	if stone_visual and stone_visual.has_method("set_stone_modulate"):
		tween.tween_method(func(alpha): stone_visual.set_stone_modulate(alpha), FLOATING_ALPHA, 0.0, 0.3)
	
	# Move down slightly
	tween.tween_property(self, "position", original_position, 0.3)
	
	# Scale down slightly
	tween.tween_property(self, "scale", Vector3(0.8, 0.8, 0.8), 0.3)
	
	# Call callback when finished
	tween.tween_callback(callback)

# Animate the floating stone returning to its original position (cancellation)
func animate_return(callback: Callable):
	if tween:
		tween.kill()
	
	# Create return animation
	tween = create_tween()
	tween.set_parallel(true)
	
	# Move to original position
	tween.tween_property(self, "position", original_position, 0.3)
	
	# Fade out
	if stone_visual and stone_visual.has_method("set_stone_modulate"):
		tween.tween_method(func(alpha): stone_visual.set_stone_modulate(alpha), FLOATING_ALPHA, 0.0, 0.3)
	
	# Call callback when finished
	tween.tween_callback(callback)

# Clean up the floating stone
func cleanup():
	if tween:
		tween.kill()
	
	if stone_visual and is_instance_valid(stone_visual):
		stone_visual.queue_free()
	
	queue_free()

# Get the stone data this floating stone represents
func get_stone_data() -> Stone:
	return stone_data

# Update floating height (for repositioning above stacks)
func update_floating_height(new_height: float):
	floating_height = new_height
	base_position.y = original_position.y + floating_height
	
	if tween:
		tween.kill()
		start_floating_animation()

# Update the stone type visually (for flat/standing toggle)
func update_stone_type(new_stone_type: Stone.Type):
	if stone_data and stone_data.type != new_stone_type:
		# Update the stone data
		stone_data.type = new_stone_type
		
		# Update the visual to reflect the new type
		if stone_visual and stone_visual.has_method("update_visual"):
			stone_visual.update_visual()
		
		# Re-apply visual effects after the type change
		setup_floating_effects()