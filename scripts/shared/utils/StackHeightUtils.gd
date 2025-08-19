# Stack Height Utilities - Shared logic for consistent stone stacking
# Provides reusable methods for calculating stone positions in both board and reserve stacks
# Ensures visual consistency between different stacking systems
class_name StackHeightUtils
extends RefCounted

# Constants for stone heights (matches StoneVisual.gd)
const FLAT_HEIGHT = 0.1
const STANDING_HEIGHT = 0.8
const CAPSTONE_HEIGHT = 0.3

# Vertical spacing constant (from TakConstants)
const STONE_VERTICAL_SPACING = TakConstants.STONE_VERTICAL_SPACING

# Calculate total height of a stack from an array of StoneVisual objects
# Used by BoardSquareVisual for existing stone stacks
static func calculate_stack_height_from_visuals(stone_visuals: Array[StoneVisual]) -> float:
	var total_height = 0.0
	
	for i in range(stone_visuals.size()):
		# Add spacing between stones (but not before the first stone)
		if i > 0:
			total_height += STONE_VERTICAL_SPACING
		
		# Add the height of this stone
		total_height += stone_visuals[i].get_height()
	
	return total_height

# Calculate total height of a stack from stone types and count
# Used by StoneStack for reserve stacks where we know the stone types
static func calculate_stack_height_from_types(stone_count: int, stone_type: Stone.Type) -> float:
	if stone_count <= 0:
		return 0.0
	
	var stone_height = get_stone_height_for_type(stone_type)
	var total_height = 0.0
	
	for i in range(stone_count):
		# Add spacing between stones (but not before the first stone)
		if i > 0:
			total_height += STONE_VERTICAL_SPACING
		
		# Add the height of this stone
		total_height += stone_height
	
	return total_height

# Calculate Y position for the nth stone in a stack of StoneVisual objects
# Returns the Y position where the stone's centre should be placed
# Used by BoardSquareVisual when adding new stones
static func calculate_stone_position_from_visuals(stone_visuals: Array[StoneVisual], new_stone_height: float, base_height: float = 0.0) -> float:
	var stack_height = calculate_stack_height_from_visuals(stone_visuals)
	return base_height + stack_height + (new_stone_height / 2.0)

# Calculate Y position for the nth stone in a uniform stack
# Returns the Y position where the stone's centre should be placed  
# Used by StoneStack for reserve stacks
static func calculate_stone_position_from_index(stack_index: int, stone_type: Stone.Type, base_height: float = 0.0) -> float:
	var stone_height = get_stone_height_for_type(stone_type)
	var position_height = base_height
	
	# Add height for all stones below this one
	for i in range(stack_index):
		position_height += stone_height + STONE_VERTICAL_SPACING
	
	# Position stone centre (add half stone height)
	return position_height + (stone_height / 2.0)

# Get the physical height of a stone based on its type
# Centralizes stone height definitions to match StoneVisual.gd
static func get_stone_height_for_type(stone_type: Stone.Type) -> float:
	match stone_type:
		Stone.Type.FLAT:
			return FLAT_HEIGHT
		Stone.Type.STANDING:
			return STANDING_HEIGHT
		Stone.Type.CAPSTONE:
			return CAPSTONE_HEIGHT
	return FLAT_HEIGHT  # Fallback to flat height

# Recalculate positions for all stones in a StoneVisual array
# Used by BoardSquareVisual when stones are removed or rearranged
static func recalculate_visual_positions(stone_visuals: Array[StoneVisual], base_height: float = 0.0):
	for i in range(stone_visuals.size()):
		var height = base_height  # Start above the base platform
		
		# Add height for all stones below this one
		for j in range(i):
			height += stone_visuals[j].get_height() + STONE_VERTICAL_SPACING
		
		# Update this stone's position - add half stone height to centre it
		var stone_height = stone_visuals[i].get_height()
		stone_visuals[i].position.y = height + (stone_height / 2.0)

# Calculate total visual height of a stack with given stone count and type
# Used for collision areas and floating stone positioning
static func calculate_total_stack_height(stone_count: int, stone_type: Stone.Type, base_height: float = 0.0) -> float:
	if stone_count <= 0:
		return base_height
	
	var total_height = base_height
	var stone_height = get_stone_height_for_type(stone_type)
	
	# Calculate total height including stones and spacing
	total_height += stone_count * stone_height  # All stone heights
	total_height += (stone_count - 1) * STONE_VERTICAL_SPACING  # Spacing between stones
	
	return total_height

# Calculate height where floating stone should appear above a stack
# Used by StoneReserve for floating stone positioning
static func calculate_floating_height_above_stack(stone_count: int, stone_type: Stone.Type, base_height: float = 0.0, float_offset: float = 0.3) -> float:
	var stack_top = calculate_total_stack_height(stone_count, stone_type, base_height)
	return stack_top + float_offset

# Calculate collision area height for a stack
# Used by StoneStack for interaction component sizing
# Adds some padding for easier clicking
static func calculate_collision_height_for_stack(stone_count: int, stone_type: Stone.Type, min_height: float = 0.5, padding: float = 0.3) -> float:
	if stone_count <= 0:
		return min_height
	
	var stack_height = calculate_stack_height_from_types(stone_count, stone_type)
	return max(min_height, stack_height + padding)