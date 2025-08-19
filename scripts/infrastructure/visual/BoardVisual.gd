# Visual representation of the complete Tak board with 3D layout
# This manages the spatial arrangement of BoardSquareVisual instances and rendering
# Extends Node3D because this is a 3D scene element that contains other 3D objects
class_name BoardVisual
extends Node3D

# 3D platform that serves as the visual base for the entire board
@onready var base_platform: CSGBox3D = $BasePlatform

# Core data and visual management
var board: Board                                    # The underlying board data model
var square_visuals: Array[Array] = []              # 2D array of visual squares [y][x]
var board_square_scene: PackedScene                # Template for creating square visuals
var selected_square: BoardSquareVisual = null      # Currently highlighted square
var hovered_square: BoardSquareVisual = null       # Currently hovered square
var intersection_decorations: Array[CSGBox3D] = [] # Decorative squares at grid intersections
var board_label_manager: BoardLabelManager = null  # Coordinate labels (A-H, 1-8)


# Use centralized constants
const SQUARE_SPACING = TakConstants.SQUARE_SPACING
const PLATFORM_HEIGHT = TakConstants.PLATFORM_HEIGHT_BOARD
const PLATFORM_BORDER = TakConstants.PLATFORM_BORDER
const BOARD_Y_LEVEL = TakConstants.BOARD_Y_LEVEL
const INTERSECTION_SIZE = TakConstants.INTERSECTION_SIZE
const INTERSECTION_HEIGHT = TakConstants.INTERSECTION_HEIGHT
const INTERSECTION_Y_OFFSET = TakConstants.INTERSECTION_Y_OFFSET

# Emitted when a square is visually selected (for UI feedback only)
signal square_selected(square: BoardSquareVisual)

# Godot lifecycle - called when the node enters the scene tree
func _ready():
	board_square_scene = preload("res://scenes/board/BoardSquareVisual.tscn")
	setup_base_platform()

# Configures the visual appearance of the platform base underneath the board
# Creates a dark wood-like material to represent the game board surface
func setup_base_platform():
	var platform_material = StandardMaterial3D.new()
	platform_material.albedo_color = Color(0.3, 0.2, 0.1)  # Dark brown wood
	platform_material.metallic = 0.2     # Slight metallic reflection
	platform_material.roughness = 0.9    # Mostly matte surface
	base_platform.material_override = platform_material

# Board creation and management

# Creates a new board of the specified size with complete visual setup
# This is the main entry point for setting up a playable board
func create_board(size: int):
	clear_board()           # Remove any existing board
	board = Board.new(size) # Create the data model
	create_visual_grid()    # Create 3D visual squares
	setup_intersection_decorations()  # Add decorative squares at intersections
	setup_board_labels()    # Create coordinate labels (A-H, 1-8)
	update_platform_size()  # Resize the base platform
	center_board()          # Position everything around the origin

# Removes all existing square visuals and resets the visual state
# Called before creating a new board to clean up the previous one
func clear_board():
	# Remove all existing square visuals from the scene
	for row in square_visuals:
		for square_visual in row:
			if square_visual:
				square_visual.queue_free()  # Mark for deletion by Godot
	
	# Remove all intersection decorations
	for decoration in intersection_decorations:
		if decoration:
			decoration.queue_free()
	
	# Remove board label manager
	if board_label_manager:
		board_label_manager.queue_free()
		board_label_manager = null
	
	# Clear our tracking arrays and reset selection
	square_visuals.clear()
	intersection_decorations.clear()
	selected_square = null
	hovered_square = null
	

# Creates the 3D grid of visual squares positioned in space
# Each square is created from a template scene and positioned correctly
func create_visual_grid():
	square_visuals.clear()
	
	# Build the grid row by row, column by column
	for y in range(board.size):
		var row: Array[BoardSquareVisual] = []
		
		for x in range(board.size):
			# Create a new square visual from the template scene
			var square_visual: BoardSquareVisual = board_square_scene.instantiate()
			add_child(square_visual)  # Add to the 3D scene
			
			# Connect the visual to the actual board square data
			var board_square = board.get_square(x, y)
			square_visual.initialize_with_board_square(board_square)
			
			# Position the square in 3D space based on board coordinates
			# Invert Y coordinate so Y=0 is south, Y increases northward
			square_visual.position = Vector3(
				x * SQUARE_SPACING,  # X position
				0,                   # Y position (ground level)
				(board.size - 1 - y) * SQUARE_SPACING   # Z position (inverted Y)
			)
			
			# Note: Input handled by GameController
			row.append(square_visual)
		
		square_visuals.append(row)

# Creates decorative diamond-shaped squares at board intersections
# Places small rotated squares at every point where board square corners meet
func setup_intersection_decorations():
	intersection_decorations.clear()
	
	var decoration_material = create_intersection_material()
	
	# Create grid of decorations at all corner intersection points
	for y in range(board.size + 1):
		for x in range(board.size + 1):
			var decoration = create_intersection_decoration(x, y, decoration_material)
			add_child(decoration)
			intersection_decorations.append(decoration)

# Creates the material for intersection decorations
func create_intersection_material() -> StandardMaterial3D:
	var material = StandardMaterial3D.new()
	material.albedo_color = Color(0.3, 0.2, 0.1)  # Same dark brown as platform border
	material.metallic = 0.2
	material.roughness = 0.9
	return material

# Creates a single intersection decoration at the specified grid position
func create_intersection_decoration(grid_x: int, grid_y: int, material: StandardMaterial3D) -> CSGBox3D:
	var decoration = CSGBox3D.new()
	decoration.size = Vector3(INTERSECTION_SIZE, INTERSECTION_HEIGHT, INTERSECTION_SIZE)
	decoration.position = calculate_intersection_position(grid_x, grid_y)
	decoration.rotation.y = deg_to_rad(45)  # Diamond orientation
	decoration.material_override = material
	return decoration

# Calculates the 3D position for an intersection decoration
func calculate_intersection_position(grid_x: int, grid_y: int) -> Vector3:
	var x_pos = calculate_intersection_x(grid_x)
	var z_pos = calculate_intersection_z(grid_y)
	return Vector3(x_pos, INTERSECTION_Y_OFFSET, z_pos)

# Calculates X coordinate for intersection decoration
func calculate_intersection_x(grid_x: int) -> float:
	if grid_x == 0:
		return -0.5  # Left edge
	elif grid_x == board.size:
		return (board.size - 1) * SQUARE_SPACING + 0.5  # Right edge
	else:
		return grid_x * SQUARE_SPACING - 0.55  # Center of gap between squares

# Calculates Z coordinate for intersection decoration (inverted Y axis)
func calculate_intersection_z(grid_y: int) -> float:
	if grid_y == 0:
		return (board.size - 1) * SQUARE_SPACING + 0.5  # Top edge
	elif grid_y == board.size:
		return -0.5  # Bottom edge
	else:
		return (board.size - grid_y) * SQUARE_SPACING - 0.55  # Center of gap between rows

# Creates and positions coordinate labels around the board edges
func setup_board_labels():
	# Clean up any existing label manager
	if board_label_manager:
		board_label_manager.queue_free()
	
	# Create new BoardLabelManager
	board_label_manager = BoardLabelManager.new()
	add_child(board_label_manager)
	
	# Setup labels for current board
	board_label_manager.setup_labels(board)

# Adjusts the base platform size to accommodate the current board size
# Platform grows/shrinks to fit boards from 3x3 to 8x8
func update_platform_size():
	var platform_size = board.size * SQUARE_SPACING + PLATFORM_BORDER * 2
	base_platform.size = Vector3(platform_size, PLATFORM_HEIGHT, platform_size)

# Centers the entire board around the origin (0,0,0) for optimal camera positioning
# This ensures the board is always centered regardless of its size
func center_board():
	var board_center = board.get_board_center()
	var offset = Vector3(
		-board_center.x * SQUARE_SPACING,
		0,
		-board_center.y * SQUARE_SPACING
	)
	
	# Apply centering offset to all visual elements
	apply_centering_offset(offset)
	
	# Position the platform slightly below the board
	base_platform.position = Vector3(0, -PLATFORM_HEIGHT / 2, 0)

# Applies the centering offset to all board visual elements
func apply_centering_offset(offset: Vector3):
	# Center all board squares
	for row in square_visuals:
		for square_visual in row:
			square_visual.position += offset
	
	# Center all intersection decorations
	for decoration in intersection_decorations:
		if decoration:
			decoration.position += offset
	
	# Center board labels
	if board_label_manager:
		board_label_manager.position += offset


# Data access and convenience methods

# Gets the visual representation of a square at the given coordinates
# Returns null if coordinates are invalid (off the board)
func get_square_visual(x: int, y: int) -> BoardSquareVisual:
	if not board.is_valid_position(x, y):
		return null
	return square_visuals[y][x]  # Note: y first (row), then x (column)

# Gets the underlying Board data model for game logic access
func get_board() -> Board:
	return board

# Gets the currently selected/highlighted square (if any)
func get_selected_square() -> BoardSquareVisual:
	return selected_square

# Gets the currently hovered square (if any)
func get_hovered_square() -> BoardSquareVisual:
	return hovered_square


# Convenience method to place a stone at specific board coordinates
# Returns true if successful, false if invalid position or placement fails
func place_stone_at(x: int, y: int, stone: Stone) -> bool:
	var square_visual = get_square_visual(x, y)
	if square_visual:
		return square_visual.place_stone(stone)
	return false

# User interaction and selection management

# Changes which square is currently selected and highlighted
# Handles the visual feedback and notifies listeners via signal
func select_square(square_visual: BoardSquareVisual):
	# Remove highlight from the previously selected square
	if selected_square:
		selected_square.highlight(false)
	
	# Set new selection and highlight it
	selected_square = square_visual
	if selected_square:
		selected_square.highlight(true)
	
	# Notify listeners (test scenes, game controllers) about the selection change
	square_selected.emit(selected_square)

# Changes which square shows the hover effect
func set_hovered_square(square_visual: BoardSquareVisual):
	# Remove hover from the previously hovered square
	if hovered_square:
		hovered_square.set_hover(false)
	
	# Set new hover
	hovered_square = square_visual
	if hovered_square:
		hovered_square.set_hover(true)


# Visual feedback and utility methods

# Highlights or unhighlights a group of squares (used for previews and testing)
# Takes BoardSquare data objects and highlights their visual representations
# Used for showing adjacent squares, edge squares, movement previews, etc.
func highlight_squares(squares: Array[BoardSquare], enable: bool):
	for square in squares:
		var square_visual = get_square_visual(square.x, square.y)
		if square_visual:
			square_visual.highlight(enable)

# Returns all square visuals as a flat array for iteration
# Useful when you need to operate on every square without nested loops
func get_all_square_visuals() -> Array[BoardSquareVisual]:
	var all_visuals: Array[BoardSquareVisual] = []
	for row in square_visuals:
		for square_visual in row:
			all_visuals.append(square_visual)
	return all_visuals

# Highlights squares that form a winning road
# Takes Vector2i positions and highlights them with aesthetic golden glow
func highlight_road(road_positions: Array[Vector2i], enable: bool):
	for pos in road_positions:
		var square_visual = get_square_visual(pos.x, pos.y)
		if square_visual:
			# Use special road highlighting with golden glow
			square_visual.highlight_road(enable)

# Clean up all visual states for game reset or scene transition
func cleanup_visual_state():
	# Clear selections and hover states
	if selected_square:
		selected_square.highlight(false)
		selected_square = null
	
	if hovered_square:
		hovered_square.set_hover(false)
		hovered_square = null
	
	# Clear all highlights on all squares
	for row in square_visuals:
		for square_visual in row:
			if square_visual:
				square_visual.highlight(false)
				square_visual.highlight_road(false)
				square_visual.set_hover(false)
