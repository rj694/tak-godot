# Represents a distinct stack of flat stones within a reserve
# Each stack is a separate interactive area that can be selected individually
class_name StoneStack
extends Node3D

# Visual components
var stones: Array[Node3D] = []  # Individual stone visuals in this stack
var stone_visual_scene: PackedScene
var interaction_component: InteractionComponent  # Handles collision detection and visual feedback

# Properties
var player_colour: Stone.Player
var initial_count: int = 0      # Original number of stones in this stack
var current_count: int = 0      # Current number of stones remaining
var floating_effect_active: bool = false  # Whether floating effect is active (original dimmed)

# Interaction state (delegated to InteractionComponent)
# Access via interaction_component.is_hovered, etc.

# Visual constants from centralized constants
const STONE_VERTICAL_SPACING = TakConstants.STONE_VERTICAL_SPACING

# Signals for interaction
signal stack_clicked(button: int)  # Emitted when stack is clicked (MOUSE_BUTTON_LEFT/RIGHT)

func _ready():
	stone_visual_scene = preload("res://scenes/stones/StoneVisual.tscn")
	setup_interaction_component()

# Initialise this stack with a specific number of stones
func initialize(colour: Stone.Player, stack_size: int):
	player_colour = colour
	initial_count = stack_size
	current_count = stack_size
	
	# Clear any existing stones
	clear_stones()
	
	# Create visual stones
	for i in range(stack_size):
		create_stone_at_position(i)
	
	# Update area indicator to match this stack size
	update_area_indicator()

# Create a single stone visual at the specified stack position
func create_stone_at_position(stack_index: int):
	var stone_visual = stone_visual_scene.instantiate()
	add_child(stone_visual)
	
	# Create stone data
	var stone_data = Stone.new(Stone.Type.FLAT, player_colour)
	if stone_visual.has_method("initialize_stone"):
		stone_visual.initialize_stone(stone_data)
	
	# Position stone in stack using shared utility for consistent height calculation
	var y_position = StackHeightUtils.calculate_stone_position_from_index(stack_index, Stone.Type.FLAT)
	stone_visual.position = Vector3(0, y_position, 0)
	
	stones.append(stone_visual)

# Remove the top stone from this stack (for placement)
func remove_top_stone() -> bool:
	if current_count > 0:
		current_count -= 1
		# Clear floating effect state when permanently removing
		floating_effect_active = false
		return true
	return false

# Add a stone back to this stack (for undo operations)
func add_stone_back():
	if current_count < initial_count:
		current_count += 1

# Get current number of available stones
func get_current_count() -> int:
	return current_count

# Get initial number of stones this stack started with
func get_initial_count() -> int:
	return initial_count

# Check if this stack has any stones remaining
func has_stones() -> bool:
	return current_count > 0

# Check if this stack is empty
func is_empty() -> bool:
	return current_count == 0

# Clear all stones from this stack
func clear_stones():
	for stone in stones:
		if is_instance_valid(stone):
			stone.queue_free()
	stones.clear()
	current_count = 0

# Update visual appearance based on remaining stones
func update_visual_state():
	# Ensure correct stones are visible/hidden
	for i in range(stones.size()):
		if i < current_count:
			# Check if this is the top stone and floating effect is active
			if i == current_count - 1 and floating_effect_active:
				stones[i].visible = false  # Hide the top stone when floating effect is active
			else:
				stones[i].visible = true
				if stones[i].has_method("set_stone_modulate"):
					stones[i].set_stone_modulate(1.0)  # Full opacity for visible stones
		else:
			stones[i].visible = false
	
	# Update collision area to match stack height
	update_collision_area()
	# Update area indicator to match stack height
	update_area_indicator()

# Get the player colour of stones in this stack
func get_player_colour() -> Stone.Player:
	return player_colour

# Setup interaction component for click detection and visual feedback
func setup_interaction_component():
	interaction_component = InteractionComponent.new()
	interaction_component.setup(
		InteractionComponent.CollisionType.BOX,
		{"size": Vector3(1.2, 1.0, 1.2)},
		InteractionComponent.VisualType.BOX,
		{"hover_size": Vector3(0.9, 0.1, 0.9), "selection_size": Vector3(1.0, 0.12, 1.0), "area_size": Vector3(0.8, 0.02, 0.8)},
		false  # Don't show area indicator
	)
	interaction_component.set_button_mask([MOUSE_BUTTON_LEFT])  # Only left-click for selection
	interaction_component.clicked.connect(_on_interaction_clicked)
	interaction_component.hover_changed.connect(_on_interaction_hover_changed)
	add_child(interaction_component)

# Handle interaction component clicks
func _on_interaction_clicked(button: int):
	stack_clicked.emit(button)

# Handle interaction component hover changes
func _on_interaction_hover_changed(is_hovered: bool):
	# Update any additional hover logic if needed
	pass




# Set hover visual state (delegate to InteractionComponent)
func set_hovered(hovered: bool):
	if interaction_component:
		interaction_component.set_hovered(hovered)

# Set selection visual state (delegate to InteractionComponent)
func set_selected(selected: bool):
	if interaction_component:
		interaction_component.set_selected(selected)
	
	# Additional visual feedback for selection
	if selected:
		# Make stones slightly brighter when selected
		for stone in stones:
			if stone and is_instance_valid(stone) and stone.has_method("set_stone_modulate"):
				stone.set_stone_modulate(1.2)  # Slightly brighter
	else:
		# Return to normal brightness when deselected
		for stone in stones:
			if stone and is_instance_valid(stone) and stone.has_method("set_stone_modulate"):
				stone.set_stone_modulate(1.0)  # Normal brightness

# Alternative method name for stone selection highlighting
func set_highlighted(highlighted: bool):
	set_selected(highlighted)

# Set interactive state (enable/disable clicks) - delegate to InteractionComponent
func set_interactive(interactive: bool):
	if interaction_component:
		interaction_component.set_interactive(interactive)
	
	# Update visual state based on interaction
	if not interactive:
		set_hovered(false)
		# Make all stone visuals semi-transparent when disabled
		for stone in stones:
			if stone and is_instance_valid(stone) and stone.has_method("set_stone_modulate"):
				stone.set_stone_modulate(0.5)
	else:
		# Make all stone visuals fully opaque when enabled
		for stone in stones:
			if stone and is_instance_valid(stone) and stone.has_method("set_stone_modulate"):
				stone.set_stone_modulate(1.0)

# Update collision area size based on stack height - delegate to InteractionComponent
func update_collision_area():
	if interaction_component:
		if current_count > 0:
			# Use full visual stack height (initial_count) to match area indicator and visual appearance
			# This ensures collision area covers the entire visible stack structure
			var stack_height = StackHeightUtils.calculate_collision_height_for_stack(initial_count, Stone.Type.FLAT, 0.5, 0.3)
			interaction_component.update_collision_size(Vector3(0.8, stack_height, 0.8))
			interaction_component.set_interactive(true)
		else:
			# Stack is empty - make collision area inactive
			interaction_component.set_interactive(false)

# Update area indicator size to match actual stack dimensions exactly - delegate to InteractionComponent
func update_area_indicator():
	if interaction_component:
		# Calculate exact stack height using shared utility for consistency
		var stack_height = StackHeightUtils.calculate_total_stack_height(initial_count, Stone.Type.FLAT, 0.0)
		# Use exact flat stone dimensions (0.8 x 0.8) with calculated height
		interaction_component.update_area_indicator_size(Vector3(0.8, stack_height, 0.8))

# Property accessors for interaction state (delegate to InteractionComponent)
func get_is_interactive() -> bool:
	return interaction_component.is_interactive if interaction_component else false

func get_is_hovered() -> bool:
	return interaction_component.is_hovered if interaction_component else false

func get_is_selected() -> bool:
	return interaction_component.is_selected if interaction_component else false

# Create floating effect by hiding the top stone (visual only, doesn't affect count)
func create_floating_stone():
	if current_count > 0 and not floating_effect_active:
		floating_effect_active = true
		# Hide the topmost visible stone
		var top_stone_index = current_count - 1
		if top_stone_index < stones.size() and stones[top_stone_index]:
			stones[top_stone_index].visible = false

# Remove floating effect by showing the top stone again
func remove_floating_stone():
	if floating_effect_active:
		floating_effect_active = false
		# Show the topmost stone again
		var top_stone_index = current_count - 1
		if top_stone_index >= 0 and top_stone_index < stones.size() and stones[top_stone_index]:
			stones[top_stone_index].visible = true

# Debug information
func get_debug_info() -> String:
	return "StoneStack: %s, %d/%d stones, interactive: %s, hovered: %s, selected: %s" % [
		Stone.Player.keys()[player_colour],
		current_count,
		initial_count,
		get_is_interactive(),
		get_is_hovered(),
		get_is_selected()
	]
