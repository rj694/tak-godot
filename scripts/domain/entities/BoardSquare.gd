# Represents a single square on the Tak board that can hold a stack of stones
# This is the core data structure - each board position is a BoardSquare
# Extends RefCounted (not Node) because this is pure game data, not a visual element
class_name BoardSquare
extends RefCounted

# The stack of stones on this square, stored bottom-to-top
# Uses Godot's typed Array to ensure only Stone objects can be stored
# The last element (index -1) is always the top stone that controls the square
var stack: Array[Stone] = []

# Board coordinates - these never change after creation
var x: int  # Column position (0 to board_size-1)
var y: int  # Row position (0 to board_size-1)

# Constructor - creates a square at the specified board coordinates
# Coordinates are immutable and define this square's position permanently
func _init(board_x: int, board_y: int):
	x = board_x
	y = board_y

# Basic state queries - these are the foundation for all game logic

# Checks if there are no stones on this square
# Uses Godot's Array.is_empty() method for clean boolean check
func is_empty() -> bool:
	return stack.is_empty()

# Gets the stone on top of the stack (the controlling stone)
# Returns null if square is empty - callers must check for this
# Uses negative indexing [-1] to get the last element efficiently
func get_top_stone() -> Stone:
	if is_empty():
		return null
	return stack[-1]

# Determines which player controls this square
# Control is determined by ownership of the top stone (key Tak rule)
# Returns null if square is empty (no control)
func get_controlling_player():
	var top = get_top_stone()
	if top == null:
		return null
	return top.player

# Gets the number of stones in the stack
# Used for movement rules (carry limit) and display purposes
func get_stack_height() -> int:
	return stack.size()

# Core game rule enforcement - determines if a stone placement is legal

# Checks if the specified stone can be legally placed on this square
# Implements the core Tak stacking rules:
# - Can always place on empty squares
# - Cannot stack on capstones (they're immovable)
# - Can only stack on standing stones if placing stone can flatten them
# - Otherwise, can only stack on stones that allow stacking (flat stones)
func can_place_stone(stone: Stone) -> bool:
	if is_empty():
		return true
	
	var top = get_top_stone()
	
	# Capstones block all stacking (key Tak rule)
	if top.is_capstone():
		return false
	
	# Standing stones block stacking unless the new stone can flatten them
	if top.is_standing():
		return stone.can_flatten_walls()
	
	# Otherwise, check if the top stone allows stacking
	return top.can_be_stacked_on()

# Places a stone on this square if the placement is legal
# Returns true if successful, false if placement violates rules
# Handles the flattening mechanic when capstones are placed on walls
func place_stone(stone: Stone) -> bool:
	if not can_place_stone(stone):
		return false
	
	# Handle wall flattening before placing the new stone
	if not is_empty():
		var top = get_top_stone()
		if top.is_standing() and stone.can_flatten_walls():
			top.flatten_to_flat()  # Convert the wall to a flat stone
	
	# Add the new stone to the top of the stack
	stack.append(stone)
	return true

# Removes stones from the top of the stack (used for movement)
# Returns the removed stones in their original stacking order (bottom to top)
# Returns empty array if count is invalid (0, negative, or more than available)
func remove_top_stones(count: int) -> Array:
	if count <= 0 or count > stack.size():
		return []
	
	var removed: Array = []
	
	# Remove stones from the top (pop_back removes and returns last element)
	for i in range(count):
		removed.append(stack.pop_back())
	
	# Reverse to maintain original stacking order (bottom stone first)
	removed.reverse()
	return removed

# Adds multiple stones to this square (used when moving stacks)
# Validates that each stone can be placed before adding any
# Returns false if any stone would violate placement rules
func add_stones(stones: Array):
	# First pass: validate all placements would be legal
	for stone in stones:
		if not can_place_stone(stone):
			return false
	
	# Second pass: actually place the stones (all are guaranteed legal)
	for stone in stones:
		place_stone(stone)
	return true

# Convenience methods for common game logic patterns

# Gets the type of the top stone (or null if empty)
# Used when game logic needs to check stone type without getting the full Stone object
func get_top_stone_type():
	var top = get_top_stone()
	if top == null:
		return null
	return top.type

# Checks if the specified player controls this square
# More readable than comparing get_controlling_player() == player
func is_controlled_by(player: Stone.Player) -> bool:
	if is_empty():
		return false
	return get_controlling_player() == player

# Quick checks for specific stone types on top
# These are used frequently in game rule validation and AI evaluation

func has_flat_on_top() -> bool:
	var top = get_top_stone()
	return top != null and top.is_flat()

func has_capstone_on_top() -> bool:
	var top = get_top_stone()
	return top != null and top.is_capstone()

func has_standing_on_top() -> bool:
	var top = get_top_stone()
	return top != null and top.is_standing()

# Determines if this square counts for road building
# A square counts if it has a road-contributing stone on top (flat or capstone)
func counts_for_road() -> bool:
	var top = get_top_stone()
	return top != null and top.counts_for_road()

# Creates a detailed string representation for debugging and testing
# Shows coordinates and all stones in the stack from bottom to top
# Format: "Square[x,y]: BOTTOM_STONE|MIDDLE_STONE|TOP_STONE"
func get_display_string() -> String:
	if is_empty():
		return "Empty[%d,%d]" % [x, y]
	
	var stack_str = ""
	for i in range(stack.size()):
		if i > 0:
			stack_str += "|"  # Separator between stones in stack
		stack_str += stack[i].get_display_string()
	
	return "Square[%d,%d]: %s" % [x, y, stack_str]
