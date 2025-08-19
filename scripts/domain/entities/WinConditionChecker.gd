# Win Condition Checker - Game end detection and road analysis
# Focused single responsibility: detect win conditions and road threats
# Handles road wins, flat wins, and threat analysis using BFS algorithm
class_name WinConditionChecker
extends RefCounted

# Components needed for win detection
var board: Board
var game_inventory: GameInventory

# Road threat tracking
var current_road_threats: Dictionary = {}

# Constructor
func _init(p_board: Board, p_inventory: GameInventory):
	board = p_board
	game_inventory = p_inventory

# Check for any win condition
func check_win_conditions() -> Dictionary:
	# Check road wins first (immediate win)
	var road_result = check_road_wins()
	if road_result.has_winner:
		return road_result
	
	# Check flat wins (board full or no stones)
	var flat_result = check_flat_win()
	if flat_result.has_winner:
		return flat_result
	
	# No win condition met
	return create_no_win_result()

# Check for road wins using BFS algorithm
func check_road_wins() -> Dictionary:
	var white_road = find_road_for_player(Stone.Player.WHITE)
	var black_road = find_road_for_player(Stone.Player.BLACK)
	
	# Handle Dragon Clause (both players have roads)
	if white_road.size() > 0 and black_road.size() > 0:
		# Last player to move wins (Dragon Clause)
		return create_dragon_clause_result()
	
	# Single road win
	if white_road.size() > 0:
		return create_road_win_result(Stone.Player.WHITE, white_road)
	if black_road.size() > 0:
		return create_road_win_result(Stone.Player.BLACK, black_road)
	
	return create_no_win_result()

# Find road for specific player using BFS
func find_road_for_player(player: Stone.Player) -> Array[Vector2i]:
	var board_size = board.size
	
	# Try both N-S and E-W roads
	var ns_road = find_north_south_road(player)
	if ns_road.size() > 0:
		return ns_road
	
	var ew_road = find_east_west_road(player)
	return ew_road

# Find North-South connecting road
func find_north_south_road(player: Stone.Player) -> Array[Vector2i]:
	# Start from northern edge (y = 0)
	var northern_edge = get_edge_positions(0, board.size, true, player)
	
	for start_pos in northern_edge:
		var path = find_path_to_edge(start_pos, player, false)  # false = looking for southern edge
		if path.size() > 0:
			return path
	
	return []

# Find East-West connecting road  
func find_east_west_road(player: Stone.Player) -> Array[Vector2i]:
	# Start from western edge (x = 0)
	var western_edge = get_edge_positions(0, board.size, false, player)
	
	for start_pos in western_edge:
		var path = find_path_to_edge(start_pos, player, true)  # true = looking for eastern edge
		if path.size() > 0:
			return path
	
	return []

# Get valid starting positions on an edge
func get_edge_positions(edge_coord: int, size: int, is_horizontal: bool, player: Stone.Player) -> Array[Vector2i]:
	var positions: Array[Vector2i] = []
	
	for i in range(size):
		var pos = Vector2i(edge_coord, i) if not is_horizontal else Vector2i(i, edge_coord)
		
		if is_road_square(pos, player):
			positions.append(pos)
	
	return positions

# BFS to find path from start to opposite edge
func find_path_to_edge(start_pos: Vector2i, player: Stone.Player, looking_for_east: bool) -> Array[Vector2i]:
	var queue: Array = [start_pos]
	var visited: Dictionary = {Vector2i_to_string(start_pos): true}
	var parent: Dictionary = {}
	
	while queue.size() > 0:
		var current_pos = queue.pop_front()
		
		# Check if we reached the target edge
		if has_reached_target_edge(current_pos, looking_for_east):
			return reconstruct_path(start_pos, current_pos, parent)
		
		# Explore adjacent squares
		var adjacent = get_adjacent_road_squares(current_pos, player)
		for adj_pos in adjacent:
			var adj_key = Vector2i_to_string(adj_pos)
			if not visited.has(adj_key):
				visited[adj_key] = true
				parent[adj_key] = current_pos
				queue.append(adj_pos)
	
	return []  # No path found

# Check if position has reached target edge
func has_reached_target_edge(pos: Vector2i, looking_for_east: bool) -> bool:
	if looking_for_east:
		return pos.x == board.size - 1  # Eastern edge
	else:
		return pos.y == board.size - 1  # Southern edge

# Reconstruct path from BFS parent tracking
func reconstruct_path(start: Vector2i, end: Vector2i, parent: Dictionary) -> Array[Vector2i]:
	var path: Array[Vector2i] = [end]
	var current = end
	
	while current != start:
		var current_key = Vector2i_to_string(current)
		current = parent[current_key]
		path.push_front(current)
	
	return path

# Get adjacent squares that can be part of road
func get_adjacent_road_squares(pos: Vector2i, player: Stone.Player) -> Array[Vector2i]:
	var adjacent: Array[Vector2i] = []
	var directions = [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]
	
	for direction in directions:
		var adj_pos = pos + direction
		
		# Check bounds
		if adj_pos.x >= 0 and adj_pos.x < board.size and adj_pos.y >= 0 and adj_pos.y < board.size:
			if is_road_square(adj_pos, player):
				adjacent.append(adj_pos)
	
	return adjacent

# Check if square can be part of road (controlled by player, not standing stone)
func is_road_square(pos: Vector2i, player: Stone.Player) -> bool:
	var square = board.get_square(pos.x, pos.y)
	if not square or square.is_empty():
		return false
	
	var top_stone = square.get_top_stone()
	
	# Must be controlled by player and not a standing stone (walls block roads)
	return top_stone.player == player and top_stone.type != Stone.Type.STANDING

# Check for flat win conditions
func check_flat_win() -> Dictionary:
	# Check if board is full
	if is_board_full():
		return determine_flat_winner_by_count()
	
	# Check if any player is out of stones
	var out_of_stones_result = check_out_of_stones()
	if out_of_stones_result.has_winner:
		return out_of_stones_result
	
	return create_no_win_result()

# Check if board is completely full
func is_board_full() -> bool:
	for x in range(board.size):
		for y in range(board.size):
			var square = board.get_square(x, y)
			if square.is_empty():
				return false
	return true

# Determine winner by flat stone count
func determine_flat_winner_by_count() -> Dictionary:
	var white_flats = count_flat_stones(Stone.Player.WHITE)
	var black_flats = count_flat_stones(Stone.Player.BLACK)
	
	if white_flats > black_flats:
		return create_flat_win_result(Stone.Player.WHITE)
	elif black_flats > white_flats:
		return create_flat_win_result(Stone.Player.BLACK)
	else:
		# Tie - last player to move wins
		return create_flat_win_result(Stone.Player.WHITE)  # This should be determined by game state

# Count flat stones for player on board
func count_flat_stones(player: Stone.Player) -> int:
	var count = 0
	
	for x in range(board.size):
		for y in range(board.size):
			var square = board.get_square(x, y)
			for stone in square.stack:
				if stone.player == player and stone.type == Stone.Type.FLAT:
					count += 1
	
	return count

# Check if player is out of stones
func check_out_of_stones() -> Dictionary:
	var white_has_stones = game_inventory.has_any_stones(Stone.Player.WHITE)
	var black_has_stones = game_inventory.has_any_stones(Stone.Player.BLACK)
	
	if not white_has_stones and not black_has_stones:
		# Both out - determine by flat count
		return determine_flat_winner_by_count()
	elif not white_has_stones:
		return create_flat_win_result(Stone.Player.BLACK)
	elif not black_has_stones:
		return create_flat_win_result(Stone.Player.WHITE)
	
	return create_no_win_result()

# Update road threat detection
func update_road_threats():
	current_road_threats.clear()
	
	# Check threats for both players
	current_road_threats[Stone.Player.WHITE] = analyze_road_threats(Stone.Player.WHITE)
	current_road_threats[Stone.Player.BLACK] = analyze_road_threats(Stone.Player.BLACK)

# Check if player has road threats
func has_road_threats(player: Stone.Player) -> bool:
	if not current_road_threats.has(player):
		return false
	return current_road_threats[player].size() > 0

# Analyse potential road threats for player
func analyze_road_threats(player: Stone.Player) -> Array:
	# Simplified threat detection - can be expanded
	var threats: Array = []
	
	# Check if player is one move away from a road
	# This is a complex analysis that would examine near-complete roads
	# For now, return empty array (to be implemented based on specific needs)
	
	return threats

# Utility methods

func Vector2i_to_string(pos: Vector2i) -> String:
	return "%d,%d" % [pos.x, pos.y]

# Result creation helpers

func create_road_win_result(winner: Stone.Player, road_path: Array[Vector2i]) -> Dictionary:
	return {
		"has_winner": true,
		"winner": winner,
		"condition": CoreGameState.EndCondition.ROAD_WIN,
		"road_path": road_path,
		"dragon_clause": false
	}

func create_dragon_clause_result() -> Dictionary:
	return {
		"has_winner": true,
		"winner": Stone.Player.WHITE,  # Should be determined by last player
		"condition": CoreGameState.EndCondition.ROAD_WIN,
		"road_path": [],
		"dragon_clause": true
	}

func create_flat_win_result(winner: Stone.Player) -> Dictionary:
	return {
		"has_winner": true,
		"winner": winner,
		"condition": CoreGameState.EndCondition.FLAT_WIN,
		"road_path": [],
		"dragon_clause": false
	}

func create_no_win_result() -> Dictionary:
	return {
		"has_winner": false,
		"winner": Stone.Player.WHITE,
		"condition": CoreGameState.EndCondition.NONE,
		"road_path": [],
		"dragon_clause": false
	}