# Visual representation of a floating stack during stone-by-stone movement
# Manages multiple stones floating above the board with proper spacing
class_name FloatingStackVisual
extends Node3D

# Visual components
var stone_visuals: Array[Node3D] = []
var stone_visual_scene: PackedScene

# Stack data
var stones: Array[Stone] = []
var current_base_height: float = 0.0

# Visual constants
const BASE_FLOATING_HEIGHT = TakConstants.FLOATING_STACK_HEIGHT
const STONE_SPACING = TakConstants.STONE_VERTICAL_SPACING

func _ready():
	stone_visual_scene = preload("res://scenes/stones/StoneVisual.tscn")

# Initialise the floating stack with stones and initial position
func initialize(stack_stones: Array[Stone], world_position: Vector3, base_height: float = 0.0):
	stones = stack_stones.duplicate()
	current_base_height = base_height
	position = world_position
	
	create_stone_visuals()
	update_stack_positions()

# Create visual representations for all stones in the stack
func create_stone_visuals():
	# Clear any existing visuals
	clear_visuals()
	
	# Create visuals for each stone
	for stone in stones:
		var stone_visual = stone_visual_scene.instantiate()
		add_child(stone_visual)
		
		if stone_visual.has_method("initialize_stone"):
			stone_visual.initialize_stone(stone)
		
		stone_visuals.append(stone_visual)

# Update positions of all stones in the floating stack
func update_stack_positions():
	var current_height = current_base_height + BASE_FLOATING_HEIGHT
	
	# Position stones from bottom to top
	for i in range(stone_visuals.size()):
		var stone_visual = stone_visuals[i]
		if not stone_visual:
			continue
		
		# Get stone height
		var stone_height = 0.1  # Default flat height
		if stone_visual.has_method("get_height"):
			stone_height = stone_visual.get_height()
		
		# Position stone (centered at its midpoint)
		stone_visual.position.y = current_height + (stone_height / 2.0)
		
		# Update height for next stone
		current_height += stone_height + STONE_SPACING

# Remove the bottom stone from the stack (for placement)
func remove_bottom_stone() -> Stone:
	if stones.is_empty():
		return null
	
	# Remove data
	var removed_stone = stones.pop_front()
	
	# Remove visual
	if not stone_visuals.is_empty():
		var removed_visual = stone_visuals.pop_front()
		if removed_visual:
			removed_visual.queue_free()
	
	# Update remaining positions
	update_stack_positions()
	
	return removed_stone

# Move the floating stack to a new position
func move_to_position(new_position: Vector3, new_base_height: float):
	position = new_position
	current_base_height = new_base_height
	update_stack_positions()

# Update the base height (for when stones are placed below)
func update_base_height(new_base_height: float):
	current_base_height = new_base_height
	update_stack_positions()

# Get the number of stones remaining in the floating stack
func get_stone_count() -> int:
	return stones.size()

# Check if the floating stack is empty
func is_empty() -> bool:
	return stones.is_empty()

# Clear all visual components
func clear_visuals():
	for stone_visual in stone_visuals:
		if stone_visual:
			stone_visual.queue_free()
	stone_visuals.clear()

# Clean up the floating stack
func cleanup():
	clear_visuals()
	stones.clear()
	queue_free()