# Visual representation of a board square with 3D stone stacking and mouse interaction
# This bridges the gap between BoardSquare (pure data) and the 3D visual representation
# Extends Node3D because this exists as a 3D object in the game scene
class_name BoardSquareVisual
extends Node3D

# Logging
var logger = TakLogger.get_global()

# 3D components that make up the visual square
@onready var base_square: CSGBox3D = $BaseSquare      # The visible platform for this square
var hover_indicator: CSGCombiner3D                    # Blue ring for hover effect
var placement_hint: CSGCylinder3D                     # Green ring for valid placement

# Core data and visual management
var board_square: BoardSquare                         # The underlying game data for this square
var stone_visuals: Array[StoneVisual] = []           # Visual representations of stones in the stack
var stone_visual_scene: PackedScene                  # Template for creating new stone visuals

# Layout constants for 3D positioning
const STONE_VERTICAL_SPACING = TakConstants.STONE_VERTICAL_SPACING    # Gap between stones in a stack
const BASE_HEIGHT = 0.05               # Height of the square platform itself
const BASE_SIZE = Vector3(1.0, BASE_HEIGHT, 1.0)  # Dimensions of the square platform


# Godot lifecycle - called when the node enters the scene tree
func _ready():
	stone_visual_scene = preload("res://scenes/stones/StoneVisual.tscn")
	setup_base()
	setup_hover_indicator()
	setup_placement_hint()

# Creates the visual appearance of the square base platform
# Uses a textured beige material to represent the board square
func setup_base():
	base_square.size = BASE_SIZE
	var base_material = StandardMaterial3D.new()
	base_material.albedo_color = Color(0.9, 0.85, 0.75)  # Textured beige color
	base_material.roughness = 0.85  # Slightly rough surface for texture
	base_material.metallic = 0.05  # Very slight sheen
	base_square.material_override = base_material

# Creates the hover indicator (blue ring)
func setup_hover_indicator():
	# Create a ring using a CSGCombiner3D with two cylinders (outer - inner)
	var ring_combiner = CSGCombiner3D.new()
	ring_combiner.operation = CSGCombiner3D.OPERATION_SUBTRACTION
	add_child(ring_combiner)
	
	# Outer cylinder (main ring)
	var outer_cylinder = CSGCylinder3D.new()
	outer_cylinder.height = 0.01  # Very thin
	outer_cylinder.sides = 24  # Smooth circle
	ring_combiner.add_child(outer_cylinder)
	
	# Inner cylinder (creates the hole)
	var inner_cylinder = CSGCylinder3D.new()
	inner_cylinder.height = 0.012  # Slightly taller to ensure clean subtraction
	inner_cylinder.sides = 24  # Smooth circle
	inner_cylinder.scale = Vector3(0.7, 1.0, 0.7)  # 70% size creates ring thickness
	ring_combiner.add_child(inner_cylinder)
	
	# Scale the ring to be slightly larger than square edge-to-edge distance (1.0 unit)
	ring_combiner.scale = Vector3(1.1, 1.0, 1.1)  # 1.1 units diameter
	
	# Position just above the base
	ring_combiner.position.y = BASE_HEIGHT + 0.005
	
	# Blue material with some transparency
	var hover_material = StandardMaterial3D.new()
	hover_material.albedo_color = Color(0.2, 0.5, 1.0, 0.7)  # Blue with transparency
	hover_material.flags_transparent = true
	ring_combiner.material_override = hover_material
	
	# Store reference and start hidden
	hover_indicator = ring_combiner
	hover_indicator.visible = false

# Initialises this visual square with game data and 3D position
# Creates the underlying BoardSquare data and positions this node in 3D space
func initialize_square(x: int, y: int):
	board_square = BoardSquare.new(x, y)
	position = Vector3(x, 0, y)  # Position in 3D space matches board coordinates

# Initialises this visual square with an existing BoardSquare from the main board
# This ensures visual and data layers use the same BoardSquare objects
func initialize_with_board_square(existing_board_square: BoardSquare):
	board_square = existing_board_square
	position = Vector3(board_square.x, 0, board_square.y)

# Stone placement and visual management

# Places a stone on this square (both in data and visually)
# Returns true if successful, false if placement violates game rules
# This is the main entry point for adding stones to squares
func place_stone(stone: Stone) -> bool:
	# First, try to place the stone in the game data
	if not board_square.place_stone(stone):
		return false
	
	# If successful, add the visual representation
	add_stone_visual(stone)
	
	# Update all existing stone visuals to reflect any data changes (e.g., capstone flattening)
	update_all_stone_visuals()
	
	# Recalculate stack positioning in case stone heights changed (e.g., wall flattened)
	update_stack_visual()
	
	return true

# Creates and positions a 3D visual representation of a stone
# Calculates the correct height based on existing stones in the stack
func add_stone_visual(stone: Stone):
	# Create a new StoneVisual instance from the template scene
	var stone_visual: StoneVisual = stone_visual_scene.instantiate()
	add_child(stone_visual)  # Add to the 3D scene as a child of this square
	stone_visual.initialize_stone(stone)  # Set up the visual with the stone data
	
	# Position the stone at the correct height in the stack using shared utility
	var stone_height = stone_visual.get_height()
	stone_visual.position.y = StackHeightUtils.calculate_stone_position_from_visuals(stone_visuals, stone_height, BASE_HEIGHT)
	
	# Track this visual for future stack calculations
	stone_visuals.append(stone_visual)

# Calculates the total height of all stones currently in the visual stack
# Used to position new stones at the correct height
# Delegates to StackHeightUtils for consistent height calculation
func calculate_stack_visual_height() -> float:
	return StackHeightUtils.calculate_stack_height_from_visuals(stone_visuals)

# Removes stones from the top of the stack (used for movement)
# Removes both the game data and the visual representations
# Returns the Stone data objects that were removed
func remove_top_stones(count: int) -> Array[Stone]:
	# Remove from game data first
	var removed_stones = board_square.remove_top_stones(count)
	
	# Remove corresponding visual stones from the top of the stack
	for i in range(count):
		if stone_visuals.size() > 0:
			var visual = stone_visuals.pop_back()  # Remove from our tracking array
			visual.queue_free()  # Mark for deletion by Godot's scene manager
	
	return removed_stones

# Recalculates and updates the positions of all stone visuals in the stack
# Used when stones are removed or rearranged to ensure correct positioning
# Delegates to StackHeightUtils for consistent positioning logic
func update_stack_visual():
	StackHeightUtils.recalculate_visual_positions(stone_visuals, BASE_HEIGHT)

# Updates the visual appearance of all stone visuals to match their current data
# Used after stone placement to ensure visuals reflect any type changes (e.g., capstone flattening)
func update_all_stone_visuals():
	for stone_visual in stone_visuals:
		stone_visual.update_visual()

# Data access methods - these delegate to the underlying BoardSquare

# Gets the BoardSquare data object for direct access to game logic
func get_board_square() -> BoardSquare:
	return board_square

# Convenience methods that delegate to BoardSquare for common queries
# These allow other systems to query this square without needing the BoardSquare directly

func is_empty() -> bool:
	return board_square.is_empty()

func get_controlling_player() -> Stone.Player:
	return board_square.get_controlling_player()

func get_stack_height() -> int:
	return board_square.get_stack_height()

func can_place_stone(stone: Stone) -> bool:
	return board_square.can_place_stone(stone)

func get_display_string() -> String:
	return board_square.get_display_string()

# Visual feedback for user interaction

# Changes the appearance of the square to show selection/highlighting
# Used to indicate which square is currently selected or being previewed
# Always shows normal colour without yellow highlight effect
func highlight(enable: bool):
	var highlight_material = StandardMaterial3D.new()
	
	# Always use normal beige colour - no yellow highlight effect
	highlight_material.albedo_color = Color(0.9, 0.85, 0.75)
	highlight_material.roughness = 0.85
	highlight_material.metallic = 0.05
	
	base_square.material_override = highlight_material

# Special highlighting for winning roads with aesthetic golden glow
func highlight_road(enable: bool):
	var road_material = StandardMaterial3D.new()
	
	if enable:
		# Golden/amber glow for winning road
		road_material.albedo_color = Color(1.0, 0.8, 0.2)  # Golden color
		road_material.emission_enabled = true
		road_material.emission = Color(0.8, 0.6, 0.1)  # Golden emission
		road_material.metallic = 0.3
		road_material.roughness = 0.7
	else:
		# Revert to normal beige
		road_material.albedo_color = Color(0.9, 0.85, 0.75)
		road_material.roughness = 0.85
		road_material.metallic = 0.05
	
	base_square.material_override = road_material

# Creates the placement hint indicator (green ring)
func setup_placement_hint():
	placement_hint = CSGCylinder3D.new()
	add_child(placement_hint)
	
	# Make it a flat ring
	placement_hint.height = 0.02  # Slightly thicker than hover
	placement_hint.sides = 16  # Smooth circle
	
	# Scale it down to be smaller than hover
	placement_hint.scale = Vector3(0.6, 1.0, 0.6)  # 60% size in X and Z
	
	# Position slightly above hover
	placement_hint.position.y = BASE_HEIGHT + 0.008
	
	# Green material with transparency
	var hint_material = StandardMaterial3D.new()
	hint_material.albedo_color = Color(0.2, 1.0, 0.2, 0.6)  # Green with transparency
	hint_material.flags_transparent = true
	hint_material.emission_enabled = true
	hint_material.emission = Color(0.1, 0.5, 0.1)  # Green glow
	placement_hint.material_override = hint_material
	
	# Start hidden
	placement_hint.visible = false

# Shows/hides the hover effect (blue circle)
func set_hover(enable: bool):
	if hover_indicator:
		hover_indicator.visible = enable

# Shows/hides the placement hint (green ring)
func set_placement_hint(enable: bool):
	if placement_hint:
		placement_hint.visible = enable

# Rebuilds visual representation from current BoardSquare data
# Used after movement execution to synchronise visuals with data changes
func rebuild_visuals_from_board_data():
	# Clear existing stone visuals
	for stone_visual in stone_visuals:
		if stone_visual:
			stone_visual.queue_free()
	stone_visuals.clear()
	
	# Rebuild visuals from BoardSquare stack
	if board_square and not board_square.is_empty():
		for stone in board_square.stack:
			add_stone_visual(stone)
	
	# Update positioning and appearance
	update_all_stone_visuals()
	update_stack_visual()
	
	logger.debug("Rebuilt visuals for [%d,%d] (%s) with %d stones" % [board_square.x, board_square.y, Board.coordinate_to_alphanumeric(board_square.x, board_square.y), stone_visuals.size()], "VISUAL", "BoardSquareVisual")

# Hides the top N stones visually (used during movement)
func hide_top_stones(count: int):
	# Calculate how many stones to hide from the top
	var stones_to_hide = min(count, stone_visuals.size())
	
	# Hide from the top (end of array) backwards
	for i in range(stones_to_hide):
		var index = stone_visuals.size() - 1 - i
		if index >= 0 and stone_visuals[index]:
			stone_visuals[index].visible = false

# Shows all stones (used when canceling movement or restoring visibility)
func show_all_stones():
	for stone_visual in stone_visuals:
		if stone_visual:
			stone_visual.visible = true

# Shows a specific stone at the given index from the bottom of the stack
# Used during stone-by-stone movement when stones stay at source
func show_stone_at_index(stone_index: int):
	if stone_index >= 0 and stone_index < stone_visuals.size():
		if stone_visuals[stone_index]:
			stone_visuals[stone_index].visible = true

# Clear all stones from this square (used for history viewing state restoration)
func clear_all_stones():
	# Remove all stones from the underlying board square
	if board_square and not board_square.is_empty():
		var stack_size = board_square.get_stack_height()
		board_square.remove_top_stones(stack_size)
	
	# Remove all visual representations
	for stone_visual in stone_visuals:
		if stone_visual:
			stone_visual.queue_free()
	stone_visuals.clear()
