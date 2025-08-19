# Represents a single interactive capstone within a reserve
# Each capstone is a distinct selectable object
class_name InteractiveCapstone
extends Node3D

# Visual components
var capstone_visual: Node3D
var stone_visual_scene: PackedScene
var interaction_component: InteractionComponent  # Handles collision detection and visual feedback

# Properties
var player_colour: Stone.Player
var is_available: bool = true  # Whether this capstone is still available for placement
var floating_effect_active: bool = false  # Whether floating effect is active (original dimmed)

# Interaction state (delegated to InteractionComponent)
# Access via interaction_component.is_hovered, etc.

# Signals for interaction
signal capstone_clicked()  # Emitted when capstone is clicked

func _ready():
	stone_visual_scene = preload("res://scenes/stones/StoneVisual.tscn")
	setup_interaction_component()

# Initialise this capstone
func initialize(colour: Stone.Player):
	player_colour = colour
	is_available = true
	
	# Create the visual capstone
	create_capstone_visual()

# Create the visual representation of this capstone
func create_capstone_visual():
	if capstone_visual:
		capstone_visual.queue_free()
	
	capstone_visual = stone_visual_scene.instantiate()
	add_child(capstone_visual)
	
	# Create capstone data
	var stone_data = Stone.new(Stone.Type.CAPSTONE, player_colour)
	if capstone_visual.has_method("initialize_stone"):
		capstone_visual.initialize_stone(stone_data)
	
	# Position at origin (will be positioned by reserve)
	capstone_visual.position = Vector3.ZERO

# Use this capstone (remove it from availability)
func use_capstone() -> bool:
	if is_available:
		is_available = false
		# Clear floating effect state when permanently removing
		floating_effect_active = false
		# Hide the capstone instead of destroying immediately
		if capstone_visual:
			capstone_visual.visible = false
		return true
	return false

# Return this capstone to availability (for undo operations)
func return_capstone():
	if not is_available:
		is_available = true
		if capstone_visual:
			capstone_visual.visible = true

# Check if this capstone is available for placement
func is_capstone_available() -> bool:
	return is_available

# Check if this capstone has been used
func is_used() -> bool:
	return not is_available

# Get the player colour of this capstone
func get_player_colour() -> Stone.Player:
	return player_colour

# Setup interaction component for click detection and visual feedback
func setup_interaction_component():
	interaction_component = InteractionComponent.new()
	interaction_component.setup(
		InteractionComponent.CollisionType.CYLINDER,
		{"radius": 0.6, "height": 1.0},
		InteractionComponent.VisualType.CYLINDER,
		{"hover_radius": 0.5, "selection_radius": 0.6, "area_height": 0.6, "area_radius": 0.2},
		false  # Don't show area indicator
	)
	interaction_component.set_button_mask([MOUSE_BUTTON_LEFT])  # Only left click for capstones
	interaction_component.clicked.connect(_on_interaction_clicked)
	interaction_component.hover_changed.connect(_on_interaction_hover_changed)
	add_child(interaction_component)

# Handle interaction component clicks
func _on_interaction_clicked(button: int):
	if is_available:  # Only emit if capstone is available
		capstone_clicked.emit()

# Handle interaction component hover changes
func _on_interaction_hover_changed(is_hovered: bool):
	# Update any additional hover logic if needed
	pass

# Update visual state based on availability
func update_visual_state():
	if capstone_visual:
		if is_available:
			# Hide capstone when floating effect is active
			if floating_effect_active:
				capstone_visual.visible = false
			else:
				capstone_visual.visible = true
				if capstone_visual.has_method("set_stone_modulate"):
					capstone_visual.set_stone_modulate(1.0)  # Full opacity when visible
		else:
			capstone_visual.visible = false
		
	# Update interaction component to respect availability
	if interaction_component:
		interaction_component.set_interactive(is_available)
		# Clear hover and selection when not available
		if not is_available:
			interaction_component.set_hovered(false)
			interaction_component.set_selected(false)

# Clean up when this capstone is no longer needed
func cleanup():
	if capstone_visual and is_instance_valid(capstone_visual):
		capstone_visual.queue_free()
	capstone_visual = null



# Set hover visual state (delegate to InteractionComponent with availability check)
func set_hovered(hovered: bool):
	if interaction_component:
		# Only allow hover if capstone is available
		interaction_component.set_hovered(hovered and is_available)

# Set selection visual state (delegate to InteractionComponent with availability check)
func set_selected(selected: bool):
	if interaction_component:
		# Only allow selection if capstone is available
		interaction_component.set_selected(selected and is_available)
	
	# Additional visual feedback for selection
	if selected and is_available:
		# Make capstone slightly brighter when selected
		if capstone_visual and is_instance_valid(capstone_visual) and capstone_visual.has_method("set_stone_modulate"):
			capstone_visual.set_stone_modulate(1.2)  # Slightly brighter
	else:
		# Return to normal brightness when deselected
		if capstone_visual and is_instance_valid(capstone_visual) and capstone_visual.has_method("set_stone_modulate"):
			capstone_visual.set_stone_modulate(1.0)  # Normal brightness

# Alternative method name for capstone highlighting
func set_highlighted(highlighted: bool):
	set_selected(highlighted)

# Set interactive state (enable/disable clicks) - delegate to InteractionComponent with availability check
func set_interactive(interactive: bool):
	if interaction_component:
		# Only allow interaction if capstone is available
		interaction_component.set_interactive(interactive and is_available)
	
	# Update visual state based on interaction
	if not interactive:
		set_hovered(false)
		if capstone_visual and is_instance_valid(capstone_visual) and capstone_visual.has_method("set_stone_modulate"):
			capstone_visual.set_stone_modulate(0.5)  # Semi-transparent when disabled
	else:
		if capstone_visual and is_instance_valid(capstone_visual) and capstone_visual.has_method("set_stone_modulate"):
			capstone_visual.set_stone_modulate(1.0)  # Fully opaque when enabled

# Property accessors for interaction state (delegate to InteractionComponent)
func get_is_interactive() -> bool:
	return interaction_component.is_interactive if interaction_component else false

func get_is_hovered() -> bool:
	return interaction_component.is_hovered if interaction_component else false

func get_is_selected() -> bool:
	return interaction_component.is_selected if interaction_component else false

# Create floating effect by hiding the capstone (visual only, doesn't affect availability)
func create_floating_stone():
	if is_available and not floating_effect_active:
		floating_effect_active = true
		if capstone_visual:
			capstone_visual.visible = false

# Remove floating effect by showing the capstone again
func remove_floating_stone():
	if floating_effect_active:
		floating_effect_active = false
		if capstone_visual and is_available:
			capstone_visual.visible = true

# Debug information
func get_debug_info() -> String:
	return "Capstone: %s, %s, interactive: %s, hovered: %s, selected: %s" % [
		Stone.Player.keys()[player_colour],
		"available" if is_available else "used",
		get_is_interactive(),
		get_is_hovered(),
		get_is_selected()
	]
