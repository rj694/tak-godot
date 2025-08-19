# Manages coordinate labels on board edges (file letters A-H, rank numbers 1-8)
# Positions labels in the gap between outermost squares and board platform edge
# Handles upside-down orientation for north and east sides
class_name BoardLabelManager
extends Node3D

# Arrays to hold label references for cleanup
var file_labels_south: Array[Label3D] = []
var file_labels_north: Array[Label3D] = []
var rank_labels_west: Array[Label3D] = []
var rank_labels_east: Array[Label3D] = []

# Board reference for coordinate calculations
var board: Board

# Constants for positioning and styling
const SQUARE_VISUAL_SIZE = 1.0  # Visual size of each square (from BoardSquareVisual)
# Calculate gap for equidistant positioning between square edge and board edge
# Total available space = (SQUARE_SPACING/2 + PLATFORM_BORDER - SQUARE_VISUAL_SIZE/2)
# Labels positioned halfway = Total space / 2
const LABEL_GAP = (TakConstants.SQUARE_SPACING/2 + TakConstants.PLATFORM_BORDER - SQUARE_VISUAL_SIZE/2) / 2
const LABEL_HEIGHT = 0.02  # Slightly above platform surface
const BASE_FONT_SIZE = 32  # Base font size that scales with board size
const FLAT_ROTATION = Vector3(deg_to_rad(-90), 0, 0)  # Rotation to make labels lie flat
const UPSIDE_DOWN_ROTATION = Vector3(deg_to_rad(-90), deg_to_rad(180), 0)  # Flat + 180° for north/east

# Creates and positions all coordinate labels for the given board
# Called when a new board is created or board size changes
func setup_labels(board_ref: Board):
	board = board_ref
	clear_all_labels()  # Remove any existing labels
	
	create_file_labels()
	create_rank_labels()

# Removes all existing labels from the scene
# Called before creating new labels or when board is cleared
func clear_all_labels():
	# Clear and free all existing labels
	for label in file_labels_south + file_labels_north + rank_labels_west + rank_labels_east:
		if label and is_instance_valid(label):
			label.queue_free()
	
	# Clear arrays
	file_labels_south.clear()
	file_labels_north.clear()
	rank_labels_west.clear()
	rank_labels_east.clear()

# Creates file labels (A, B, C, etc.) on south and north edges
func create_file_labels():
	# Calculate positions BEFORE centering, just like BoardVisual does for squares
	# BoardVisual creates squares at x * SQUARE_SPACING, (board.size - 1 - y) * SQUARE_SPACING
	# Then applies centering offset later in center_board()
	
	# Southernmost squares (y=0) are at z = (board.size - 1 - 0) * SQUARE_SPACING
	var southernmost_square_z = (board.size - 1) * TakConstants.SQUARE_SPACING
	# Northernmost squares (y=board.size-1) are at z = (board.size - 1 - (board.size-1)) * SQUARE_SPACING = 0
	var northernmost_square_z = 0.0
	
	# Position labels just outside the square edges
	var south_z = southernmost_square_z + SQUARE_VISUAL_SIZE/2 + LABEL_GAP
	var north_z = northernmost_square_z - SQUARE_VISUAL_SIZE/2 - LABEL_GAP
	
	for x in range(board.size):
		var file_letter = String.chr('A'.unicode_at(0) + x)
		# Match exact square positioning from BoardVisual (BEFORE centering)
		var x_pos = x * TakConstants.SQUARE_SPACING
		
		# South side labels (lying flat on platform)
		var south_label = create_label(file_letter)
		south_label.position = Vector3(x_pos, LABEL_HEIGHT, south_z)
		# Label already has FLAT_ROTATION from create_label
		file_labels_south.append(south_label)
		
		# North side labels (flat and upside down)
		var north_label = create_label(file_letter)
		north_label.position = Vector3(x_pos, LABEL_HEIGHT, north_z)
		north_label.rotation = UPSIDE_DOWN_ROTATION  # Combines flat + 180°
		file_labels_north.append(north_label)

# Creates rank labels (1, 2, 3, etc.) on west and east edges
func create_rank_labels():
	# Calculate positions BEFORE centering, just like BoardVisual does for squares
	# BoardVisual creates squares at x * SQUARE_SPACING, (board.size - 1 - y) * SQUARE_SPACING
	# Then applies centering offset later in center_board()
	
	# Westernmost squares (x=0) are at x = 0 * SQUARE_SPACING = 0
	var westernmost_square_x = 0.0
	# Easternmost squares (x=board.size-1) are at x = (board.size - 1) * SQUARE_SPACING
	var easternmost_square_x = (board.size - 1) * TakConstants.SQUARE_SPACING
	
	# Position labels just outside the square edges
	var west_x = westernmost_square_x - SQUARE_VISUAL_SIZE/2 - LABEL_GAP
	var east_x = easternmost_square_x + SQUARE_VISUAL_SIZE/2 + LABEL_GAP
	
	for y in range(board.size):
		var rank_number = str(y + 1)  # Convert 0-based to 1-based numbering
		# Match exact square positioning from BoardVisual: inverted Y coordinate (BEFORE centering)
		var z_pos = (board.size - 1 - y) * TakConstants.SQUARE_SPACING
		
		# West side labels (lying flat on platform)
		var west_label = create_label(rank_number)
		west_label.position = Vector3(west_x, LABEL_HEIGHT, z_pos)
		# Label already has FLAT_ROTATION from create_label
		rank_labels_west.append(west_label)
		
		# East side labels (flat and upside down)
		var east_label = create_label(rank_number)
		east_label.position = Vector3(east_x, LABEL_HEIGHT, z_pos)
		east_label.rotation = UPSIDE_DOWN_ROTATION  # Combines flat + 180°
		rank_labels_east.append(east_label)

# Creates a new Label3D with consistent styling
func create_label(text: String) -> Label3D:
	var label = Label3D.new()
	label.text = text
	
	# Font size scales with board size for better visibility
	var font_size = BASE_FONT_SIZE + (board.size - 3) * 4
	label.font_size = font_size
	
	# Use same color as board squares for visual consistency
	label.modulate = Color(0.9, 0.85, 0.75)  # Textured beige - matches BoardSquareVisual
	
	# Ensure label faces upward (readable from above)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	# Rotate to lie flat on the board surface
	label.rotation = FLAT_ROTATION
	
	# Add to scene
	add_child(label)
	
	return label