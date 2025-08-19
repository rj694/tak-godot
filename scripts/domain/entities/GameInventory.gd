# Game Inventory - Stone inventory tracking and management
# Focused single responsibility: manage player stone inventories
# Handles flat stones, capstones, usage tracking, and depletion patterns
class_name GameInventory
extends RefCounted

# Player inventories: {player: {"flats": count, "capstones": count}}
var inventories: Dictionary = {}

# Track which specific stack/capstone was used (for visual depletion)
var last_used_white_stack_index: int = -1
var last_used_black_stack_index: int = -1
var last_used_white_capstone_index: int = -1
var last_used_black_capstone_index: int = -1

# Track cumulative usage patterns for accurate history restoration
var white_stack_depletion_counts: Array[int] = []
var black_stack_depletion_counts: Array[int] = []
var white_capstone_used: Array[bool] = []
var black_capstone_used: Array[bool] = []

# Constructor
func _init(board_size: int):
	initialize_inventories(board_size)

# Initialise inventories based on board size
func initialize_inventories(board_size: int):
	var flat_count = TakConstants.get_initial_flat_count(board_size)
	var capstone_count = TakConstants.get_initial_capstone_count(board_size)
	
	inventories = {
		Stone.Player.WHITE: {
			"flats": flat_count,
			"capstones": capstone_count
		},
		Stone.Player.BLACK: {
			"flats": flat_count,
			"capstones": capstone_count
		}
	}
	
	initialize_depletion_tracking(board_size, flat_count, capstone_count)

# Initialise depletion tracking arrays
func initialize_depletion_tracking(board_size: int, flat_count: int, capstone_count: int):
	var stack_config = get_stack_configuration(flat_count)
	var num_stacks = stack_config.size()
	
	# Initialise depletion count arrays
	white_stack_depletion_counts.clear()
	black_stack_depletion_counts.clear()
	for i in range(num_stacks):
		white_stack_depletion_counts.append(0)
		black_stack_depletion_counts.append(0)
	
	# Initialise capstone usage arrays
	white_capstone_used.clear()
	black_capstone_used.clear()
	for i in range(capstone_count):
		white_capstone_used.append(false)
		black_capstone_used.append(false)

# Get stack configuration for given flat count
func get_stack_configuration(total_flats: int) -> Array[int]:
	match total_flats:
		10: return [5, 5]
		15: return [5, 5, 5]
		21: return [7, 7, 7]
		30: return [10, 10, 10]
		40: return [10, 10, 10, 10]
		50: return [10, 10, 10, 10, 10]
		_: return [5]

# Basic inventory queries
func get_flat_count(player: Stone.Player) -> int:
	return inventories[player]["flats"]

func get_capstone_count(player: Stone.Player) -> int:
	return inventories[player]["capstones"]

func has_flat_stones(player: Stone.Player) -> bool:
	return get_flat_count(player) > 0

func has_capstones(player: Stone.Player) -> bool:
	return get_capstone_count(player) > 0

func has_any_stones(player: Stone.Player) -> bool:
	return has_flat_stones(player) or has_capstones(player)

# Stone usage - decrements inventory counts
func use_flat_stone(player: Stone.Player) -> bool:
	if not has_flat_stones(player):
		return false
	
	inventories[player]["flats"] -= 1
	return true

func use_capstone(player: Stone.Player) -> bool:
	if not has_capstones(player):
		return false
	
	inventories[player]["capstones"] -= 1
	return true

# Specific stack/capstone usage (for visual tracking)
func use_specific_flat(player: Stone.Player, stack_index: int) -> bool:
	if not use_flat_stone(player):
		return false
	
	# Update usage tracking
	if player == Stone.Player.WHITE:
		last_used_white_stack_index = stack_index
		if stack_index < white_stack_depletion_counts.size():
			white_stack_depletion_counts[stack_index] += 1
	else:
		last_used_black_stack_index = stack_index
		if stack_index < black_stack_depletion_counts.size():
			black_stack_depletion_counts[stack_index] += 1
	
	return true

func use_specific_capstone(player: Stone.Player, capstone_index: int) -> bool:
	if not use_capstone(player):
		return false
	
	# Update usage tracking
	if player == Stone.Player.WHITE:
		last_used_white_capstone_index = capstone_index
		if capstone_index < white_capstone_used.size():
			white_capstone_used[capstone_index] = true
	else:
		last_used_black_capstone_index = capstone_index
		if capstone_index < black_capstone_used.size():
			black_capstone_used[capstone_index] = true
	
	return true

# Get last used indices (for visual feedback)
func get_last_used_stack_index(player: Stone.Player) -> int:
	return last_used_white_stack_index if player == Stone.Player.WHITE else last_used_black_stack_index

func get_last_used_capstone_index(player: Stone.Player) -> int:
	return last_used_white_capstone_index if player == Stone.Player.WHITE else last_used_black_capstone_index

# Get depletion tracking data (for visual updates)
func get_stack_depletion_counts(player: Stone.Player) -> Array[int]:
	return white_stack_depletion_counts if player == Stone.Player.WHITE else black_stack_depletion_counts

func get_capstone_usage(player: Stone.Player) -> Array[bool]:
	return white_capstone_used if player == Stone.Player.WHITE else black_capstone_used

# Inventory state for debugging/display
func get_inventory_info() -> Dictionary:
	return {
		"white_flats": get_flat_count(Stone.Player.WHITE),
		"white_capstones": get_capstone_count(Stone.Player.WHITE),
		"black_flats": get_flat_count(Stone.Player.BLACK),
		"black_capstones": get_capstone_count(Stone.Player.BLACK),
		"last_used_white_stack": last_used_white_stack_index,
		"last_used_black_stack": last_used_black_stack_index,
		"last_used_white_capstone": last_used_white_capstone_index,
		"last_used_black_capstone": last_used_black_capstone_index
	}

# Reset inventories to initial state
func reset_inventories(board_size: int):
	initialize_inventories(board_size)
	
	# Reset usage tracking
	last_used_white_stack_index = -1
	last_used_black_stack_index = -1
	last_used_white_capstone_index = -1
	last_used_black_capstone_index = -1