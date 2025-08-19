# Reserve Interaction - Handles stone selection from reserve areas
# Manages reserve clicking, validation, and stone selection state
class_name ReserveInteraction
extends Node

# Dependencies
var game_state: GameState
var camera: Camera3D
var white_reserve: StoneReserve
var black_reserve: StoneReserve

# Stone selection state
var selected_stone_type: Stone.Type = Stone.Type.FLAT
var has_stone_selected: bool = false
var selected_player: Stone.Player = Stone.Player.WHITE
var selected_stack_index: int = -1

# Configuration
var mouse_enabled: bool = true

# Constants from centralized constants
const GROUND_Y_LEVEL = TakConstants.GROUND_Y_LEVEL
const STACK_SPACING = TakConstants.STACK_SPACING
const CAPSTONE_SPACING = TakConstants.CAPSTONE_SPACING
const STACK_CLICK_RADIUS = TakConstants.STACK_CLICK_RADIUS
const CAPSTONE_CLICK_RADIUS = TakConstants.CAPSTONE_CLICK_RADIUS
const PLATFORM_BORDER = TakConstants.PLATFORM_BORDER
const RESERVE_MARGIN = TakConstants.RESERVE_MARGIN

# Signals
signal stone_selected(player: Stone.Player, stone_type: Stone.Type, item_index: int)

# Initialise reserve interaction
func initialize(p_game_state: GameState, p_camera: Camera3D, p_white_reserve: StoneReserve, p_black_reserve: StoneReserve):
	game_state = p_game_state
	camera = p_camera
	white_reserve = p_white_reserve
	black_reserve = p_black_reserve

# Handle reserve stone selection from screen position using proper Area3D raycasting
func handle_selection(screen_pos: Vector2) -> bool:
	if not mouse_enabled or not camera:
		return false
	
	# Get the current scene's physics space
	var space_state = camera.get_world_3d().direct_space_state
	if not space_state:
		return false
	
	# Create ray from screen position
	var ray_origin = camera.project_ray_origin(screen_pos)
	var ray_end = ray_origin + camera.project_ray_normal(screen_pos) * 1000
	
	# Set up ray query parameters
	var query = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.collision_mask = 1  # Match the collision layer used by InteractionComponent
	query.collide_with_areas = true
	query.collide_with_bodies = false
	
	# Perform the raycast
	var result = space_state.intersect_ray(query)
	
	if result.is_empty():
		return false
	
	# Try to find the reserve selection from the collided Area3D
	var reserve_result = get_reserve_from_collision(result)
	
	# Check for floating stone cancellation
	if reserve_result.has("action") and reserve_result.action == "cancel":
		clear_selection()
		return true
	
	if reserve_result.has("player"):
		# Check for same-item click cancellation  
		if has_stone_selected and (
			reserve_result.player == selected_player and
			reserve_result.stone_type == selected_stone_type and  
			reserve_result.item_index == selected_stack_index):
			# Same item clicked again - cancel selection
			clear_selection()
			return true
		
		# Validate and handle selection
		if validate_selection(reserve_result.player, reserve_result.stone_type):
			select_stone(reserve_result.player, reserve_result.stone_type, reserve_result.item_index)
			return true
	
	return false

# Extract reserve selection information from collision result
func get_reserve_from_collision(collision_result: Dictionary) -> Dictionary:
	var collider = collision_result.get("collider")
	if not collider or not collider is Area3D:
		return {}
	
	# Walk up the scene tree to find the StoneStack or InteractiveCapstone
	var current_node = collider
	var max_depth = 10  # Prevent infinite loops
	var depth = 0
	
	while current_node and depth < max_depth:
		# Check if we found a FloatingStone (cancellation click)
		if current_node is FloatingStone:
			return {"action": "cancel"}
		
		# Check if we found a StoneStack
		if current_node is StoneStack:
			var stone_stack = current_node as StoneStack
			if stone_stack.has_stones():  # Only return if stack has stones
				# Determine which reserve this stack belongs to
				var reserve = find_parent_reserve(stone_stack)
				if reserve:
					var stack_index = get_stack_index_in_reserve(stone_stack, reserve)
					return {
						"player": reserve.player_colour,
						"stone_type": Stone.Type.FLAT,
						"item_index": stack_index
					}
			return {}
		
		# Check if we found an InteractiveCapstone
		if current_node is InteractiveCapstone:
			var capstone = current_node as InteractiveCapstone
			if capstone.is_capstone_available():  # Only return if capstone is available
				# Determine which reserve this capstone belongs to
				var reserve = find_parent_reserve(capstone)
				if reserve:
					var capstone_index = get_capstone_index_in_reserve(capstone, reserve)
					return {
						"player": reserve.player_colour,
						"stone_type": Stone.Type.CAPSTONE,
						"item_index": capstone_index
					}
			return {}
		
		current_node = current_node.get_parent()
		depth += 1
	
	return {}

# Find the StoneReserve parent of a given node
func find_parent_reserve(node: Node) -> StoneReserve:
	var current_node = node
	var max_depth = 10  # Prevent infinite loops
	var depth = 0
	
	while current_node and depth < max_depth:
		if current_node is StoneReserve:
			return current_node as StoneReserve
		current_node = current_node.get_parent()
		depth += 1
	
	return null

# Find the index of a StoneStack within its reserve
func get_stack_index_in_reserve(stack: StoneStack, reserve: StoneReserve) -> int:
	var stacks = reserve.get_stone_stacks()
	for i in range(stacks.size()):
		if stacks[i] == stack:
			return i
	return -1

# Find the index of an InteractiveCapstone within its reserve
func get_capstone_index_in_reserve(capstone: InteractiveCapstone, reserve: StoneReserve) -> int:
	var capstones = reserve.get_capstones()
	for i in range(capstones.size()):
		if capstones[i] == capstone:
			return i
	return -1

# Handle successful stone selection
func select_stone(player: Stone.Player, stone_type: Stone.Type, item_index: int):
	# Clear any previous selection's usage indices before storing new selection
	if game_state:
		game_state.clear_last_used_indices()
	
	# Store the selection state
	selected_stone_type = stone_type
	selected_player = player
	selected_stack_index = item_index
	has_stone_selected = true
	
	# Create a floating stone above the selected position
	var reserve = white_reserve if player == Stone.Player.WHITE else black_reserve
	if reserve:
		reserve.create_floating_stone(stone_type, item_index)
	
	# Emit signal for external handling
	stone_selected.emit(player, stone_type, item_index)

# Validate reserve selection based on game rules
func validate_selection(player: Stone.Player, stone_type: Stone.Type) -> bool:
	if not game_state:
		return false
	
	# Check if game has ended
	if game_state.is_game_over():
		return false
	
	var stone_owner = game_state.get_placement_stone_owner()
	
	# Check if selecting from correct reserve
	if player != stone_owner:
		return false
	
	# Check stone availability
	if not game_state.can_use_stone(stone_owner, stone_type):
		return false
	
	# Check opening phase restrictions
	if game_state.is_opening_turn() and stone_type != Stone.Type.FLAT:
		return false
	
	# Check if already placed/moved this turn
	if game_state.get_turn_type() == GameState.TurnType.PLACE:
		return false
	elif game_state.get_turn_type() == GameState.TurnType.MOVE:
		return false
	
	return true

# Handle right-click stone type toggle
func handle_stone_type_toggle() -> bool:
	# Only allow toggle if we have a stone selected
	if not has_stone_selected:
		return false
	
	# Check opening phase restrictions
	if game_state.is_opening_turn():
		return false
	
	# Toggle between FLAT and STANDING
	if selected_stone_type == Stone.Type.FLAT:
		selected_stone_type = Stone.Type.STANDING
		return true
	elif selected_stone_type == Stone.Type.STANDING:
		selected_stone_type = Stone.Type.FLAT
		return true
	
	return false

# Clear the current stone selection
func clear_selection():
	# Remove any floating stones before clearing
	if has_stone_selected:
		var reserve = white_reserve if selected_player == Stone.Player.WHITE else black_reserve
		if reserve:
			reserve.remove_floating_stone()
	
	# Clear any usage indices when clearing selection
	if game_state:
		game_state.clear_last_used_indices()
	
	has_stone_selected = false
	selected_stack_index = -1
	selected_stone_type = Stone.Type.FLAT
	selected_player = Stone.Player.WHITE


# Update board size for reserve bounds calculation
func update_board_size(size: int):
	# Recalculate bounds based on new board size
	pass

# Getters for current selection state
func get_selected_stone_type() -> Stone.Type:
	return selected_stone_type

func get_selected_player() -> Stone.Player:
	return selected_player

func get_has_stone_selected() -> bool:
	return has_stone_selected

func get_selected_stack_index() -> int:
	return selected_stack_index

# Configuration methods
func set_mouse_enabled(enabled: bool):
	mouse_enabled = enabled

# Check if mouse position is over any reserve area (for UI input separation)
func is_mouse_over_reserves(screen_pos: Vector2) -> bool:
	if not mouse_enabled or not camera:
		return false
	
	# Get the current scene's physics space
	var space_state = camera.get_world_3d().direct_space_state
	if not space_state:
		return false
	
	# Create ray from screen position
	var ray_origin = camera.project_ray_origin(screen_pos)
	var ray_end = ray_origin + camera.project_ray_normal(screen_pos) * 1000
	
	# Set up ray query parameters
	var query = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.collision_mask = 1  # Match the collision layer used by InteractionComponent
	query.collide_with_areas = true
	query.collide_with_bodies = false
	
	# Perform the raycast
	var result = space_state.intersect_ray(query)
	
	if result.is_empty():
		return false
	
	# Check if the hit area belongs to a reserve
	var reserve_result = get_reserve_from_collision(result)
	return not reserve_result.is_empty()
