# Visual Coordinator - Manages visual updates and synchronization
# Focused single responsibility: coordinate visual component updates
# No game logic - pure visual coordination and state management
class_name VisualCoordinator
extends RefCounted

# Visual components
var game_state: GameState
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve
var ui_service: UIService
var debug_service: DebugService

# Visual state tracking
var show_tak_notifications: bool = true

# Constructor
func _init(p_game_state: GameState, p_board_visual: BoardVisual, p_white_reserve: StoneReserve, p_black_reserve: StoneReserve, p_ui_service: UIService, p_debug_service: DebugService = null):
	game_state = p_game_state
	board_visual = p_board_visual
	white_reserve = p_white_reserve
	black_reserve = p_black_reserve
	ui_service = p_ui_service
	debug_service = p_debug_service

# Update all visual displays after game state changes
func update_all_visuals():
	update_board_info()
	update_reserves()
	update_ptn_display()
	check_game_over_state()
	check_tak_notifications()

# Update board information display
func update_board_info():
	if not debug_service or not ui_service:
		return
	
	var board_info = debug_service.get_board_info()
	ui_service.update_board_info_label(board_info)

# Update visual state of stone reserves
func update_reserves():
	if debug_service:
		debug_service.update_reserves()

# Update PTN (Portable Tak Notation) display with current moves
func update_ptn_display():
	if not ui_service or not game_state:
		return
	
	# Skip PTN updates if UI service is in cleanup mode
	if ui_service.is_cleaning_up:
		return
	
	var ptn_record = game_state.get_ptn_record()
	if not ptn_record:
		return
	
	var moves = ptn_record.moves
	var incomplete_move = ptn_record.current_half_move
	var current_move_number = ptn_record.current_move_number
	
	ui_service.update_ptn_display(moves, incomplete_move, current_move_number)

# Check and handle game over visual state
func check_game_over_state():
	if not game_state.is_game_over():
		return
	
	# Show game over overlay
	if ui_service:
		ui_service.show_game_over(game_state)
	
	# Handle victory visuals
	handle_victory_visuals()

# Handle victory-specific visual effects
func handle_victory_visuals():
	# Highlight winning road if it's a road win
	if game_state.get_end_condition() == GameState.EndCondition.ROAD_WIN:
		var winning_player = game_state.get_winning_player()
		var road_positions = game_state.get_road_squares(winning_player)
		if board_visual and road_positions.size() > 0:
			board_visual.highlight_road(road_positions, true)

# Check for Tak threat notifications
func check_tak_notifications():
	if not show_tak_notifications or not ui_service or game_state.is_game_over():
		ui_service.hide_tak_notification() if ui_service else null
		return
	
	# Show notification if opponent is threatening
	var current_player = game_state.get_current_player()
	var opponent = game_state.get_opponent()
	
	if game_state.has_road_threats(opponent):
		ui_service.show_tak_notification(opponent)
	else:
		ui_service.hide_tak_notification()

# Update coordinate display with selection info
func update_coordinate_display(position: Vector2i, square_info: String = ""):
	if not ui_service:
		return
	
	if position != Vector2i(-1, -1):
		ui_service.update_coord_label("Selected: [%d,%d]" % [position.x, position.y])
		if square_info != "":
			ui_service.update_info_label(square_info)
	else:
		ui_service.update_coord_label("No selection")
		ui_service.update_info_label("")

# Show feedback message to user
func show_feedback(message: String):
	if ui_service:
		ui_service.update_info_label(message)

# Clean up all visual states for game reset
func cleanup_visual_states():
	# Clean up board visual states
	if board_visual:
		board_visual.cleanup_visual_state()
	
	# Clean up reserve visual states
	if white_reserve:
		white_reserve.cleanup_visual_state()
	if black_reserve:
		black_reserve.cleanup_visual_state()
	
	# Clean up UI states
	if ui_service:
		ui_service.cleanup_ui_state()

# Enable/disable Tak notifications
func set_tak_notifications_enabled(enabled: bool):
	show_tak_notifications = enabled

# Get current visual state for debugging
func get_visual_state() -> Dictionary:
	return {
		"has_board_visual": board_visual != null,
		"has_white_reserve": white_reserve != null,
		"has_black_reserve": black_reserve != null,
		"has_ui_service": ui_service != null,
		"has_debug_service": debug_service != null,
		"tak_notifications_enabled": show_tak_notifications,
		"game_over": game_state.is_game_over() if game_state else false
	}