# Bitboard position representation for Tak game state
# Encodes full board state using bitboards and stack arrays
class_name BitboardPosition
extends RefCounted

# Primary bitboards for piece presence (64-bit for up to 8x8 boards)
var white: int = 0      # White piece locations
var black: int = 0      # Black piece locations  
var standing: int = 0   # Standing stone locations
var caps: int = 0       # Capstone locations

# Stack data for multi-piece squares
var heights: Array[int] = []     # Stack height at each position
var stacks: Array[Array] = []    # Colour sequences for each stack position

var board_size: int = 5

func _init(size: int = 5):
	board_size = size
	# Initialise arrays for all board positions
	heights.resize(size * size)
	stacks.resize(size * size)
	heights.fill(0)
	for i in range(size * size):
		stacks[i] = []

# Basic presence queries
func has_capstone_at(x: int, y: int) -> bool:
	var bit_index = x + y * board_size
	return (caps & (1 << bit_index)) != 0

func has_standing_at(x: int, y: int) -> bool:
	var bit_index = x + y * board_size
	return (standing & (1 << bit_index)) != 0

func is_empty_at(x: int, y: int) -> bool:
	var bit_index = x + y * board_size
	return heights[bit_index] == 0

func get_stack_height_at(x: int, y: int) -> int:
	var bit_index = x + y * board_size
	return heights[bit_index]

func get_controlling_player_at(x: int, y: int) -> Stone.Player:
	var bit_index = x + y * board_size
	var mask = 1 << bit_index
	
	if (white & mask) != 0:
		return Stone.Player.WHITE
	elif (black & mask) != 0:
		return Stone.Player.BLACK
	else:
		return Stone.Player.WHITE

# Stack manipulation operations
func place_stone_at(x: int, y: int, stone_type: Stone.Type, stone_player: Stone.Player) -> bool:
	var bit_index = x + y * board_size
	var mask = 1 << bit_index
	
	# Handle wall flattening before placement
	if has_standing_at(x, y) and stone_type == Stone.Type.CAPSTONE:
		# Remove standing bit (flatten to flat)
		standing &= ~mask
	
	# Add to appropriate player bitboard
	if stone_player == Stone.Player.WHITE:
		white |= mask
		black &= ~mask  # Ensure only one player bit set
	else:
		black |= mask
		white &= ~mask  # Ensure only one player bit set
	
	# Set type bits
	if stone_type == Stone.Type.CAPSTONE:
		caps |= mask
		standing &= ~mask  # Capstones can't be standing
	elif stone_type == Stone.Type.STANDING:
		standing |= mask
		caps &= ~mask  # Standing stones can't be capstones
	else:  # FLAT
		standing &= ~mask
		caps &= ~mask
	
	# Update stack data
	heights[bit_index] += 1
	stacks[bit_index].append(stone_player)
	
	return true

func remove_top_stones_at(x: int, y: int, count: int) -> Array:
	var bit_index = x + y * board_size
	var current_height = heights[bit_index]
	
	if count <= 0 or count > current_height:
		return []
	
	var removed_stones = []
	
	# Remove stones from stack data
	for i in range(count):
		if stacks[bit_index].size() > 0:
			var stone_player = stacks[bit_index].pop_back()
			removed_stones.append(stone_player)
	
	# Update height
	heights[bit_index] -= count
	
	# If stack is now empty, clear all bitboards for this position
	if heights[bit_index] == 0:
		var mask = ~(1 << bit_index)
		white &= mask
		black &= mask
		standing &= mask
		caps &= mask
	else:
		# Update bitboards based on new top stone
		var new_top_player = stacks[bit_index][-1]
		var mask = 1 << bit_index
		
		# Set player bit for new controlling player
		if new_top_player == Stone.Player.WHITE:
			white |= mask
			black &= ~mask
		else:
			black |= mask
			white &= ~mask
		
		# Type bits remain unchanged (we only track top stone type)
	
	removed_stones.reverse()  # Maintain original stacking order
	return removed_stones

func get_virtual_stack_at(x: int, y: int) -> Array:
	var bit_index = x + y * board_size
	var stack_height = heights[bit_index]
	
	if stack_height == 0:
		return []
	
	var virtual_stack = []
	var stack_colours = stacks[bit_index]
	
	# For now, create stones with basic type information
	# Top stone determines the square's type (flat/standing/capstone)
	for i in range(stack_height):
		var stone_player = stack_colours[i]
		var stone_type = Stone.Type.FLAT  # Default to flat
		
		# If this is the top stone, check actual type
		if i == stack_height - 1:
			if has_capstone_at(x, y):
				stone_type = Stone.Type.CAPSTONE
			elif has_standing_at(x, y):
				stone_type = Stone.Type.STANDING
		
		virtual_stack.append(Stone.new(stone_type, stone_player))
	
	return virtual_stack