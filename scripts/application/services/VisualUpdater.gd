# Visual Updater - Synchronises visual components with game state
# Replaces observer pattern complexity with clean update service
# Handles board, reserve, and UI synchronisation after game changes
class_name VisualUpdater
extends RefCounted

# Visual components to update
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve
var ui_service: UIService

# Game state components
var core_game_state: CoreGameState
var game_inventory: GameInventory
var game_history: GameHistory
var win_condition_checker: WinConditionChecker

# Update tracking
var last_turn_number: int = 0
var last_move_count: int = 0

# Constructor
func _init(p_board_visual: BoardVisual, p_white_reserve: StoneReserve, p_black_reserve: StoneReserve, p_ui_service: UIService):
	board_visual = p_board_visual
	white_reserve = p_white_reserve
	black_reserve = p_black_reserve
	ui_service = p_ui_service

# Initialise with game state components
func initialize_game_state_components(p_core_state: CoreGameState, p_inventory: GameInventory, p_history: GameHistory, p_win_checker: WinConditionChecker):
	core_game_state = p_core_state
	game_inventory = p_inventory
	game_history = p_history
	win_condition_checker = p_win_checker

# Update all visuals after game state change
func update_all_visuals():
	update_board_visual()
	update_reserve_visuals()
	update_ui_displays()
	update_game_state_displays()

# Update board visual after move
func update_board_visual():
	if not board_visual:
		return
	
	# Refresh board visuals from current board state
	# The board visual should sync with the underlying board data
	board_visual.refresh_all_squares()

# Update specific board positions after targeted changes
func update_board_positions(positions: Array[Vector2i]):
	if not board_visual:
		return
	
	for position in positions:
		var square_visual = board_visual.get_square_visual(position.x, position.y)
		if square_visual:
			square_visual.rebuild_visuals_from_board_data()

# Update reserve visuals to reflect inventory changes
func update_reserve_visuals():
	if not game_inventory:
		return
	
	update_reserve_for_player(Stone.Player.WHITE)
	update_reserve_for_player(Stone.Player.BLACK)

# Update reserve for specific player
func update_reserve_for_player(player: Stone.Player):
	var reserve = white_reserve if player == Stone.Player.WHITE else black_reserve
	if not reserve:
		return
	
	# Update inventory counts
	var flat_count = game_inventory.get_flat_count(player)
	var capstone_count = game_inventory.get_capstone_count(player)
	
	reserve.update_stone_counts(flat_count, capstone_count)
	
	# Update depletion patterns
	var stack_depletion = game_inventory.get_stack_depletion_counts(player)
	var capstone_usage = game_inventory.get_capstone_usage(player)
	
	reserve.update_depletion_patterns(stack_depletion, capstone_usage)

# Update UI displays (PTN, game info, etc.)
func update_ui_displays():
	if not ui_service:
		return
	
	update_ptn_display()
	update_game_info()
	update_turn_indicator()

# Update PTN (Portable Tak Notation) display
func update_ptn_display():
	if not game_history or not ui_service:
		return
	
	# Skip PTN updates if UI service is in cleanup mode
	if ui_service.is_cleaning_up:
		return
	
	var ptn_record = game_history.get_ptn_record()
	if not ptn_record:
		return
	
	var moves = ptn_record.moves
	var incomplete_move = ptn_record.current_half_move
	var current_move_number = ptn_record.current_move_number
	
	ui_service.update_ptn_display(moves, incomplete_move, current_move_number)

# Update game information displays
func update_game_info():
	if not core_game_state or not ui_service:
		return
	
	var game_info = core_game_state.get_game_status()
	ui_service.update_game_info(game_info)

# Update turn indicator and player information
func update_turn_indicator():
	if not core_game_state or not ui_service:
		return
	
	var current_player = core_game_state.get_current_player()
	var turn_number = core_game_state.get_turn_number()
	var game_phase = core_game_state.get_game_phase()
	
	ui_service.update_turn_indicator(current_player, turn_number, game_phase)

# Update game state specific displays (threats, win conditions, etc.)
func update_game_state_displays():
	update_threat_notifications()
	update_game_over_display()

# Update threat notifications (Tak warnings)
func update_threat_notifications():
	if not win_condition_checker or not ui_service or not core_game_state:
		return
	
	if core_game_state.is_game_over():
		ui_service.hide_tak_notification()
		return
	
	# Show notification if opponent threatens victory
	var current_player = core_game_state.get_current_player()
	var opponent = core_game_state.get_opponent()
	
	if win_condition_checker.has_road_threats(opponent):
		ui_service.show_tak_notification(opponent)
	else:
		ui_service.hide_tak_notification()

# Update game over display
func update_game_over_display():
	if not core_game_state or not ui_service:
		return
	
	if core_game_state.is_game_over():
		# Create game state info for overlay
		var game_state_info = create_game_state_info()
		ui_service.show_game_over(game_state_info)
		
		# Show winning road if road win
		if core_game_state.get_end_condition() == CoreGameState.EndCondition.ROAD_WIN:
			highlight_winning_road()

# Highlight winning road on board
func highlight_winning_road():
	if not board_visual or not win_condition_checker:
		return
	
	var winning_player = core_game_state.get_winning_player()
	var road_positions = get_winning_road_positions(winning_player)
	
	if road_positions.size() > 0:
		board_visual.highlight_road(road_positions, true)

# Get winning road positions (simplified - would need full implementation)
func get_winning_road_positions(player: Stone.Player) -> Array[Vector2i]:
	# This would need to be implemented to get the actual winning road
	# For now return empty array
	return []

# Update visuals after placement move
func update_after_placement(position: Vector2i, stone: Stone, player: Stone.Player):
	# Update specific board position
	update_board_positions([position])
	
	# Update reserve for player who used the stone
	update_reserve_for_player(player)
	
	# Update displays
	update_ui_displays()
	update_game_state_displays()

# Update visuals after movement
func update_after_movement(source_position: Vector2i, affected_positions: Array[Vector2i]):
	# Update all affected board positions
	var all_positions = [source_position] + affected_positions
	update_board_positions(all_positions)
	
	# Update displays (inventory doesn't change for movement)
	update_ui_displays()
	update_game_state_displays()

# Update visuals after game reset
func update_after_game_reset(board_size: int):
	# Update reserves for new board size
	if white_reserve:
		white_reserve.setup_for_board_size(board_size)
	if black_reserve:
		black_reserve.setup_for_board_size(board_size)
	
	# Clear board highlights
	if board_visual:
		board_visual.clear_all_highlights()
	
	# Update all displays
	update_all_visuals()

# Create game state info for UI
func create_game_state_info() -> Dictionary:
	if not core_game_state:
		return {}
	
	return {
		"is_game_over": core_game_state.is_game_over(),
		"winning_player": core_game_state.get_winning_player(),
		"end_condition": core_game_state.get_end_condition(),
		"dragon_clause": core_game_state.is_dragon_clause_triggered(),
		"turn_number": core_game_state.get_turn_number(),
		"game_phase": core_game_state.get_game_phase()
	}

# Check if updates are needed based on state changes
func needs_update() -> bool:
	if not core_game_state or not game_history:
		return false
	
	var current_turn = core_game_state.get_turn_number()
	var current_moves = game_history.get_move_count()
	
	var needs_update = (current_turn != last_turn_number) or (current_moves != last_move_count)
	
	if needs_update:
		last_turn_number = current_turn
		last_move_count = current_moves
	
	return needs_update

# Get update status for debugging
func get_update_status() -> Dictionary:
	return {
		"has_board_visual": board_visual != null,
		"has_white_reserve": white_reserve != null,
		"has_black_reserve": black_reserve != null,
		"has_ui_service": ui_service != null,
		"last_turn_number": last_turn_number,
		"last_move_count": last_move_count,
		"current_turn": core_game_state.get_turn_number() if core_game_state else 0,
		"current_moves": game_history.get_move_count() if game_history else 0
	}