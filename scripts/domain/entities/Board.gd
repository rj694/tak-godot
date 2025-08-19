# Represents the complete Tak game board as a grid of BoardSquare objects
# This manages the spatial relationships between squares and provides queries for game logic
# Extends RefCounted (not Node) because this is pure game data without visual representation
class_name Board
extends RefCounted

# Board dimensions - Tak supports boards from 3x3 to 8x8
var size: int

# 2D array of BoardSquare objects representing the game board
# Organised as squares[y][x] to match typical row/column array indexing
# Each BoardSquare manages its own stone stack and coordinates
var squares: Array[Array] = []

# Constructor - creates a square board of the specified size
# Default size is 5x5 (standard Tak board) if no size provided
# Automatically creates the grid of empty squares
func _init(board_size: int = 5):
	size = board_size
	create_grid()

# Creates the 2D grid of BoardSquare objects
# Each square is initialised with its correct x,y coordinates
# Called during construction and when resetting the board
func create_grid():
	squares.clear()
	
	# Build the grid row by row (y coordinate)
	for y in range(size):
		var row: Array[BoardSquare] = []
		
		# Add squares column by column within each row (x coordinate)
		for x in range(size):
			var square = BoardSquare.new(x, y)
			row.append(square)
		
		squares.append(row)

# Core accessor method - gets the square at specified coordinates
# Returns null if coordinates are invalid (off the board)
# This is the primary way to access specific board positions
func get_square(x: int, y: int) -> BoardSquare:
	if not is_valid_position(x, y):
		return null
	return squares[y][x]  # Note: y first (row), then x (column)

# Validates that the given coordinates are within board bounds
# Used extensively throughout the codebase to prevent array access errors
func is_valid_position(x: int, y: int) -> bool:
	return x >= 0 and x < size and y >= 0 and y < size

# Movement and connectivity queries - essential for game rule implementation

# Gets all squares orthogonally adjacent to the specified position
# Returns only valid positions (doesn't include off-board directions)
# Critical for movement validation and road detection algorithms
func get_adjacent_squares(x: int, y: int) -> Array[BoardSquare]:
	var adjacent: Array[BoardSquare] = []
	
	# Define the four orthogonal directions (no diagonals in Tak)
	# Uses Godot's Vector2i for clean direction representation
	var directions = [
		Vector2i(0, -1),  # North (up, decreasing y)
		Vector2i(1, 0),   # East (right, increasing x)
		Vector2i(0, 1),   # South (down, increasing y)
		Vector2i(-1, 0)   # West (left, decreasing x)
	]
	
	# Check each direction and add valid adjacent squares
	for direction in directions:
		var adj_x = x + direction.x
		var adj_y = y + direction.y
		if is_valid_position(adj_x, adj_y):
			adjacent.append(get_square(adj_x, adj_y))
	
	return adjacent

# Win condition support - road detection requires edge identification

# Gets edge squares organised by direction (used for road win detection)
# Returns a Dictionary with arrays of squares for each edge
# Essential for determining if a road connects opposite edges
func get_edge_squares() -> Dictionary:
	var edges = {
		"north": [],   # Top edge (y = 0)
		"south": [],   # Bottom edge (y = size-1)
		"east": [],    # Right edge (x = size-1)
		"west": []     # Left edge (x = 0)
	}
	
	# Add top and bottom edge squares
	for x in range(size):
		edges["north"].append(get_square(x, 0))
		edges["south"].append(get_square(x, size - 1))
	
	# Add left and right edge squares
	for y in range(size):
		edges["west"].append(get_square(0, y))
		edges["east"].append(get_square(size - 1, y))
	
	return edges

# Gets all edge squares as a single array (used for highlighting and testing)
# Carefully avoids duplicating corner squares that belong to multiple edges
func get_all_edge_squares() -> Array[BoardSquare]:
	var edge_squares: Array[BoardSquare] = []
	
	# Add top and bottom edges (all x coordinates)
	for x in range(size):
		edge_squares.append(get_square(x, 0))           # Top edge
		if size > 1:  # Avoid duplicate if board is 1x1
			edge_squares.append(get_square(x, size - 1)) # Bottom edge
	
	# Add left and right edges (excluding corners already added)
	for y in range(1, size - 1):  # Skip corners (y=0 and y=size-1)
		edge_squares.append(get_square(0, y))           # Left edge
		if size > 1:  # Avoid duplicate if board is 1x1
			edge_squares.append(get_square(size - 1, y)) # Right edge
	
	return edge_squares

# End game condition detection

# Checks if every square on the board has at least one stone
# One of the conditions that can trigger a flat win (game ends)
# Used in game state management to detect when the game should end
func is_board_full() -> bool:
	for y in range(size):
		for x in range(size):
			var square = get_square(x, y)
			if square.is_empty():
				return false
	return true

# Utility methods for iteration and analysis

# Returns all squares on the board as a flat array
# Useful for iterating over the entire board without nested loops
func get_all_squares() -> Array[BoardSquare]:
	var all_squares: Array[BoardSquare] = []
	for y in range(size):
		for x in range(size):
			all_squares.append(get_square(x, y))
	return all_squares

# Position classification methods for strategic analysis

# Determines if a position is at a corner of the board
# Corners have only 2 adjacent squares (useful for AI evaluation)
func is_corner_position(x: int, y: int) -> bool:
	return (x == 0 or x == size - 1) and (y == 0 or y == size - 1)

# Determines if a position is on any edge of the board
# Edge positions are important for road-building strategy
func is_edge_position(x: int, y: int) -> bool:
	return x == 0 or x == size - 1 or y == 0 or y == size - 1

# Visual and layout support

# Calculates the centre point of the board for camera positioning
# Returns fractional coordinates for boards with even dimensions
# Used by the visual system to centre the board display
func get_board_center() -> Vector2:
	var center = (size - 1) / 2.0
	return Vector2(center, center)

# Generate column header row with letters A-H aligned with squares
func get_column_header() -> String:
	var header = "   "  # 3 spaces for row number alignment
	for x in range(size):
		var letter = String.chr('A'.unicode_at(0) + x)
		header += letter + "  "  # Letter + 2 spaces (3 chars total per square)
	return header

# Creates a text representation of the board state for debugging
# Shows the top stone on each square using compact notation:
# . = empty, WF = white flat, BS = black standing, WC = white capstone, etc.
# Useful for console debugging and test verification
func get_display_string() -> String:
	var result = "Board %dx%d:\n" % [size, size]
	
	# Add top column header with letters
	result += get_column_header() + "\n"
	
	# Display from north (Y=size-1) to south (Y=0) to match coordinate system
	for y in range(size - 1, -1, -1):
		var row_number = str(y + 1)  # Convert Y coordinate to 1-based number
		var row_str = row_number + "  "  # Row number + 2 spaces
		
		for x in range(size):
			var square = get_square(x, y)
			
			if square.is_empty():
				row_str += "."
			else:
				var top = square.get_top_stone()
				# Create compact representation: player + type
				var player_char = "W" if top.player == Stone.Player.WHITE else "B"
				var type_char = "F" if top.is_flat() else ("S" if top.is_standing() else "C")
				row_str += player_char + type_char
			
			row_str += " "  # Space between squares for readability
		
		row_str += " " + row_number  # Add row number on right side
		result += row_str + "\n"
	
	# Add bottom column header with letters
	result += get_column_header() + "\n"
	
	return result

# Convert numeric board coordinates to chess-like alphanumeric notation
# X coordinate (0-7) maps to letters A-H, Y coordinate (0-7) maps to numbers 1-8
# Examples: [0,0] = A1, [4,4] = E5, [7,7] = H8
static func coordinate_to_alphanumeric(x: int, y: int) -> String:
	if x < 0 or x > 7 or y < 0 or y > 7:
		return "??"  # Invalid coordinate fallback
	
	var letter = String.chr('A'.unicode_at(0) + x)
	var number = str(y + 1)
	return letter + number
