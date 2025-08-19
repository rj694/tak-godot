# Raycast Utilities - Common raycasting operations
# Centralizes plane intersection calculations used across components
class_name RaycastUtils
extends RefCounted

# Raycast intersection with horizontal plane at specified Y level
static func raycast_to_plane(ray_origin: Vector3, ray_direction: Vector3, plane_y: float) -> Vector3:
	# Avoid division by zero
	if abs(ray_direction.y) < 0.0001:
		return Vector3.INF
	
	# Calculate intersection parameter
	var t = (plane_y - ray_origin.y) / ray_direction.y
	
	# Only return forward intersections
	if t < 0:
		return Vector3.INF
	
	# Calculate and return intersection point
	return ray_origin + ray_direction * t

# Get world position from screen coordinates using camera
static func screen_to_world_position(screen_pos: Vector2, camera: Camera3D, plane_y: float = 0.0) -> Vector3:
	if not camera:
		return Vector3.INF
		
	var ray_origin = camera.project_ray_origin(screen_pos)
	var ray_direction = camera.project_ray_normal(screen_pos)
	
	return raycast_to_plane(ray_origin, ray_direction, plane_y)

# Convert screen position to board coordinates
static func screen_to_board_position(screen_pos: Vector2, camera: Camera3D, board: Board) -> Vector2i:
	if not camera or not board:
		return Vector2i(-1, -1)
	
	var world_position = screen_to_world_position(screen_pos, camera, TakConstants.BOARD_Y_LEVEL)
	if world_position == Vector3.INF:
		return Vector2i(-1, -1)
	
	return world_to_board_position(world_position, board)

# Convert 3D world position to board grid coordinates
static func world_to_board_position(world_pos: Vector3, board: Board) -> Vector2i:
	if not board:
		return Vector2i(-1, -1)
	
	# Convert world position to board coordinates
	var board_center = board.get_board_center()
	var offset = Vector3(
		-board_center.x * TakConstants.SQUARE_SPACING,
		0,
		-board_center.y * TakConstants.SQUARE_SPACING
	)
	
	var adjusted_pos = world_pos - offset
	var board_x = int(round(adjusted_pos.x / TakConstants.SQUARE_SPACING))
	var board_z = int(round(adjusted_pos.z / TakConstants.SQUARE_SPACING))
	
	# Invert Y coordinate so Y=0 is south, Y increases northward
	var board_y = board.size - 1 - board_z
	
	# Check bounds
	if board.is_valid_position(board_x, board_y):
		return Vector2i(board_x, board_y)
	
	return Vector2i(-1, -1)

# Check if world position is within reserve bounds for a specific player
static func get_reserve_selection(world_pos: Vector3, white_reserve: StoneReserve, black_reserve: StoneReserve) -> Dictionary:
	# Calculate dynamic reserve bounds
	var reserve_bounds = get_reserve_bounds()
	
	# Check white reserve (east side)
	if world_pos.x >= reserve_bounds.white_min_x and world_pos.x <= reserve_bounds.white_max_x:
		return check_reserve_selection(world_pos, Stone.Player.WHITE, white_reserve)
	# Check black reserve (west side)
	elif world_pos.x >= reserve_bounds.black_min_x and world_pos.x <= reserve_bounds.black_max_x:
		return check_reserve_selection(world_pos, Stone.Player.BLACK, black_reserve)
	
	return {}

# Calculate reserve bounds based on standard positioning
static func get_reserve_bounds() -> Dictionary:
	# Standard board positioning (matches GameController)
	var board_extent = 2.75  # Default for 5x5 board
	var reserve_position_x = board_extent + TakConstants.PLATFORM_BORDER + TakConstants.RESERVE_MARGIN
	var click_tolerance = 0.5
	
	return {
		"white_min_x": reserve_position_x - click_tolerance,
		"white_max_x": reserve_position_x + click_tolerance,
		"black_min_x": -reserve_position_x - click_tolerance,
		"black_max_x": -reserve_position_x + click_tolerance
	}

# Check selection within a specific reserve
static func check_reserve_selection(intersection: Vector3, player: Stone.Player, reserve: StoneReserve) -> Dictionary:
	if not reserve:
		return {}
	
	var stacks = reserve.get_stone_stacks()
	var capstones = reserve.get_capstones()
	
	# Check stone stacks first
	for i in range(stacks.size()):
		var stack_x = i * TakConstants.STACK_SPACING
		if abs(intersection.x - stack_x) < TakConstants.STACK_CLICK_RADIUS:
			return {
				"player": player,
				"stone_type": Stone.Type.FLAT,
				"item_index": i
			}
	
	# Check capstones
	for i in range(capstones.size()):
		var capstone_x = stacks.size() * TakConstants.STACK_SPACING + (i * TakConstants.CAPSTONE_SPACING)
		if abs(intersection.x - capstone_x) < TakConstants.CAPSTONE_CLICK_RADIUS:
			return {
				"player": player,
				"stone_type": Stone.Type.CAPSTONE,
				"item_index": i
			}
	
	return {}