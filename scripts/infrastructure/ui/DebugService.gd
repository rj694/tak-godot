# Debug Service - Handles debug commands and development tools
# This service manages debug functionality for development
# Extends Node to handle signals and debug lifecycle management
class_name DebugService
extends Node

# Dependencies
var game_state: GameState
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve
var history_viewer: HistoryViewer

# Logging
var logger: TakLogger

# Signals for communication with UI and other services
signal test_feedback(message: String)
signal board_info_updated(info: String)
signal adjacency_test_requested(squares: Array[BoardSquare])
signal edge_highlight_requested(squares: Array[BoardSquare])
signal road_highlight_requested(positions: Array[Vector2i])

# Initialise the service with game components
func initialize(p_game_state: GameState, p_board_visual: BoardVisual, p_white_reserve: StoneReserve, p_black_reserve: StoneReserve, p_history_viewer: HistoryViewer = null):
	game_state = p_game_state
	board_visual = p_board_visual
	white_reserve = p_white_reserve
	black_reserve = p_black_reserve
	history_viewer = p_history_viewer
	logger = TakLogger.get_global()

# Set the history viewer reference (used for late binding)
func set_history_viewer(p_history_viewer: HistoryViewer):
	history_viewer = p_history_viewer

# Check if debug service output should be enabled
func _should_output_debug() -> bool:
	return ConfigManager.is_debug_service_enabled() or ConfigManager.is_development_logging_enabled()

# Execute debug command based on keycode
func handle_debug_command(keycode: int, selected_square: BoardSquareVisual) -> String:
	var feedback_message = ""
	
	# Check if a square is required for the command
	if not selected_square and requires_selection(keycode):
		return "No square selected"
	
	match keycode:
		# KEY_1, KEY_2, KEY_3 available for debug functions
		# Use reserves for stone placement instead of keyboard
		KEY_R:
			feedback_message = remove_top_stone(selected_square)
		KEY_A:
			feedback_message = test_adjacency_highlight(selected_square)
		KEY_E:
			feedback_message = test_edge_detection()
		KEY_O:
			feedback_message = test_road_detection()
		KEY_D:
			feedback_message = debug_road_detection()
		KEY_I:
			feedback_message = print_square_info(selected_square)
		KEY_G:
			feedback_message = debug_reserves()
		KEY_P:
			feedback_message = print_tps_history()
		KEY_SPACE:
			feedback_message = print_board_state()
		KEY_U:
			feedback_message = test_area3d_signals()
		KEY_9:
			feedback_message = set_debug_log_level()
		KEY_0:
			feedback_message = toggle_development_logging()
		_:
			feedback_message = "Unknown command"
	
	return feedback_message

# Check if a command requires a selected square
func requires_selection(keycode: int) -> bool:
	return keycode not in [KEY_SPACE, KEY_E, KEY_O, KEY_D, KEY_I, KEY_P, KEY_G, KEY_U, KEY_9, KEY_0]

# Use reserve-based selection for stone placement

# Remove top stone logic
func remove_top_stone(square_visual: BoardSquareVisual) -> String:
	if not square_visual:
		return "No square selected for removal"
	
	if square_visual.is_empty():
		return "No stone to remove"
	
	var removed = square_visual.remove_top_stones(1)
	if removed.size() > 0:
		return "Removed %s" % removed[0].get_display_string()
	else:
		return "Failed to remove stone"

# Test adjacency highlighting
func test_adjacency_highlight(square_visual: BoardSquareVisual) -> String:
	if not square_visual:
		return "No square selected for adjacency test"
	
	var board = board_visual.get_board()
	var board_square = square_visual.get_board_square()
	var adjacent = board.get_adjacent_squares(board_square.x, board_square.y)
	
	# Signal for highlighting
	adjacency_test_requested.emit(adjacent)
	
	# Create adjacency info string
	var adj_info = "Adjacent squares: "
	for sq in adjacent:
		adj_info += "[%d,%d] " % [sq.x, sq.y]
	
	return adj_info

# Test edge detection
func test_edge_detection() -> String:
	var board = board_visual.get_board()
	var edge_squares = board.get_all_edge_squares()
	
	# Signal for highlighting
	edge_highlight_requested.emit(edge_squares)
	
	return "Highlighting %d edge squares" % edge_squares.size()

# Test fill board with random stones
func test_fill_board() -> String:
	var board = board_visual.get_board()
	var all_squares = board.get_all_squares()
	
	for square in all_squares:
		if square.is_empty():
			var stone = Stone.new(Stone.Type.FLAT, Stone.Player.WHITE if randf() > 0.5 else Stone.Player.BLACK)
			# Place stone in BOTH the underlying board data AND the visual representation
			square.place_stone(stone)
			var square_visual = board_visual.get_square_visual(square.x, square.y)
			square_visual.place_stone(stone)
	
	return "Filled board with random stones"

# Test road detection
func test_road_detection() -> String:
	if not game_state:
		return "No game state"
	
	# Check both players for roads
	var white_has_road = game_state.check_for_road(Stone.Player.WHITE)
	var black_has_road = game_state.check_for_road(Stone.Player.BLACK)
	
	if white_has_road:
		var road_squares = game_state.get_road_squares(Stone.Player.WHITE)
		road_highlight_requested.emit(road_squares)
		return "White has road (%d squares)" % road_squares.size()
	elif black_has_road:
		var road_squares = game_state.get_road_squares(Stone.Player.BLACK)
		road_highlight_requested.emit(road_squares)
		return "Black has road (%d squares)" % road_squares.size()
	else:
		return "No roads detected"

# Debug road detection
func debug_road_detection() -> String:
	if not game_state:
		return "No game state"
	
	var white_debug = game_state.debug_road_detection(Stone.Player.WHITE)
	var black_debug = game_state.debug_road_detection(Stone.Player.BLACK)
	
	if _should_output_debug():
		logger.debug("White player road detection: " + white_debug, "DEBUG_SERVICE")
		logger.debug("Black player road detection: " + black_debug, "DEBUG_SERVICE")
		print(white_debug)
		print(black_debug)
	else:
		logger.debug("Road detection analysis completed", "DEBUG_SERVICE")
	
	return "Debug road detection completed"

# Make simple test road
func make_simple_test_road() -> String:
	if not board_visual:
		return "No board"
	
	# Clear the board first
	var board = board_visual.get_board()
	for square in board.get_all_squares():
		while not square.is_empty():
			square.remove_top_stones(1)
	
	# Create a simple straight North-South road for white in the middle column
	var middle_col = board.size / 2
	for y in range(board.size):
		var square = board.get_square(middle_col, y)
		var stone = Stone.new(Stone.Type.FLAT, Stone.Player.WHITE)
		square.place_stone(stone)
		
		# Update visual
		var square_visual = board_visual.get_square_visual(middle_col, y)
		# Remove any existing stones first, then place the new one
		if not square_visual.is_empty():
			square_visual.remove_top_stones(square_visual.get_stack_height())
		square_visual.place_stone(stone)
	
	return "Created simple test road for WHITE in column %d" % middle_col

# End turn
func end_turn() -> String:
	if game_state and not game_state.is_game_over():
		game_state.end_turn()
		return "Turn ended"
	else:
		return "Cannot end turn"

# Print square info
func print_square_info(square_visual: BoardSquareVisual) -> String:
	if not square_visual:
		logger.debug("No square selected for info", "DEBUG_SERVICE")
		return "No square selected"
	
	var board_square = square_visual.get_board_square()
	var info = "Square [%d,%d] info: %s" % [board_square.x, board_square.y, square_visual.get_display_string()]
	
	if not square_visual.is_empty():
		var player = square_visual.get_controlling_player()
		if player != null:
			var player_info = "  - Controlled by: %s" % Stone.Player.keys()[player]
			info += "\n" + player_info
		var height_info = "  - Stack height: %d" % square_visual.get_stack_height()
		info += "\n" + height_info
	else:
		var empty_info = "  - Square is empty"
		info += "\n" + empty_info
	
	logger.debug("Square info requested", "DEBUG_SERVICE", "print_square_info").with_context("position", "[%d,%d]" % [board_square.x, board_square.y]).with_context("state", square_visual.get_display_string())
	
	if _should_output_debug():
		print(info)
	
	return info

# Debug reserves
func debug_reserves() -> String:
	logger.debug("Reserve debug information requested", "DEBUG_SERVICE")
	
	if _should_output_debug():
		print("=== Reserve Debug Information ===")
		if white_reserve:
			print("WHITE RESERVE:")
			print(white_reserve.get_debug_info())
			print("Total flats via helper: %d" % white_reserve.get_total_flat_stones())
			print("Total capstones via helper: %d" % white_reserve.get_total_capstones())
		
		if black_reserve:
			print("BLACK RESERVE:")
			print(black_reserve.get_debug_info())
			print("Total flats via helper: %d" % black_reserve.get_total_flat_stones())
			print("Total capstones via helper: %d" % black_reserve.get_total_capstones())
		
		if game_state:
			print("GAME STATE INVENTORY:")
			print("White flats: %d, capstones: %d" % [
				game_state.get_flat_count(Stone.Player.WHITE),
				game_state.get_capstone_count(Stone.Player.WHITE)
			])
			print("Black flats: %d, capstones: %d" % [
				game_state.get_flat_count(Stone.Player.BLACK),
				game_state.get_capstone_count(Stone.Player.BLACK)
			])
		
		print("=== End Reserve Debug ===")
	
	# Log structured data for debugging
	if white_reserve and black_reserve and game_state:
		logger.debug("Reserve state analysis", "DEBUG_SERVICE").with_context("white_flats_reserve", white_reserve.get_total_flat_stones()).with_context("white_caps_reserve", white_reserve.get_total_capstones()).with_context("black_flats_reserve", black_reserve.get_total_flat_stones()).with_context("black_caps_reserve", black_reserve.get_total_capstones()).with_context("white_flats_game", game_state.get_flat_count(Stone.Player.WHITE)).with_context("white_caps_game", game_state.get_capstone_count(Stone.Player.WHITE)).with_context("black_flats_game", game_state.get_flat_count(Stone.Player.BLACK)).with_context("black_caps_game", game_state.get_capstone_count(Stone.Player.BLACK))
	
	return "Reserve debug completed"

# Print TPS history
func print_tps_history() -> String:
	if not game_state:
		return "No game state"
	
	var history = game_state.get_tps_history()
	var current_tps = game_state.get_current_tps()
	
	logger.debug("TPS history requested", "DEBUG_SERVICE").with_context("history_length", history.size()).with_context("current_tps", current_tps)
	
	if _should_output_debug():
		print("=== TPS History ===")
		for i in range(history.size()):
			var turn_label = "Turn %d" % i if i > 0 else "Initial"
			print("%s: %s" % [turn_label, history[i]])
		
		print("Current TPS: %s" % current_tps)
		print("=== End TPS History ===")
	
	return "TPS history analysis completed"

# Print board state
func print_board_state() -> String:
	if not board_visual:
		return "No board"
	
	var board = board_visual.get_board()
	var board_full = board.is_board_full()
	var display_string = board.get_display_string()
	
	logger.debug("Board state requested", "DEBUG_SERVICE").with_context("board_size", board.size).with_context("board_full", board_full)
	
	if _should_output_debug():
		print("=== Board State ===")
		print(display_string)
		print("Board full: %s" % board_full)
		print("===================")
	
	return "Board state analysis completed"

# Get board info string
func get_board_info() -> String:
	if board_visual:
		var board = board_visual.get_board()
		return "Board: %dx%d, Full: %s" % [board.size, board.size, board.is_board_full()]
	return "No board"

# Get game state display string
func get_game_state_display() -> String:
	if not game_state:
		return "No game state"
	
	var current_player_name = Stone.Player.keys()[game_state.get_current_player()]
	var phase_name = GameState.GamePhase.keys()[game_state.get_game_phase()]
	var white_flats = game_state.get_flat_count(Stone.Player.WHITE)
	var black_flats = game_state.get_flat_count(Stone.Player.BLACK)
	var white_caps = game_state.get_capstone_count(Stone.Player.WHITE)
	var black_caps = game_state.get_capstone_count(Stone.Player.BLACK)
	
	var state_text = "Turn %d (Move %d) - %s (%s)\nWhite: %d flats, %d caps\nBlack: %d flats, %d caps" % [
		game_state.get_turn_number(),
		game_state.get_move_number(),
		current_player_name,
		phase_name,
		white_flats,
		white_caps,
		black_flats,
		black_caps
	]
	
	if game_state.is_opening_turn():
		var placing_player = Stone.Player.keys()[game_state.get_placement_stone_owner()]
		state_text += "\nPlacing: %s stones" % placing_player
	
	# Show game over information
	if game_state.is_game_over():
		var end_condition_name = GameState.EndCondition.keys()[game_state.get_end_condition()]
		var winner_name = Stone.Player.keys()[game_state.get_winning_player()]
		state_text += "\n*** GAME OVER ***\n%s WIN: %s" % [end_condition_name, winner_name]
		
		# Highlight winning road if it's a road win
		if game_state.get_end_condition() == GameState.EndCondition.ROAD_WIN:
			var road_squares = game_state.get_road_squares(game_state.get_winning_player())
			if road_squares.size() > 0:
				road_highlight_requested.emit(road_squares)
	
	return state_text

# Update reserves state
func update_reserves():
	# Skip reserve updates when viewing history to preserve historical visual state
	if history_viewer and history_viewer.is_viewing_history():
		return
	
	if white_reserve and black_reserve and game_state:
		var white_flats = game_state.get_flat_count(Stone.Player.WHITE)
		var white_caps = game_state.get_capstone_count(Stone.Player.WHITE)
		var white_stack_idx = game_state.get_last_used_stack_index(Stone.Player.WHITE)
		var white_cap_idx = game_state.get_last_used_capstone_index(Stone.Player.WHITE)
		white_reserve.update_stone_counts(white_flats, white_caps, white_stack_idx, white_cap_idx)
		
		var black_flats = game_state.get_flat_count(Stone.Player.BLACK)
		var black_caps = game_state.get_capstone_count(Stone.Player.BLACK)
		var black_stack_idx = game_state.get_last_used_stack_index(Stone.Player.BLACK)
		var black_cap_idx = game_state.get_last_used_capstone_index(Stone.Player.BLACK)
		black_reserve.update_stone_counts(black_flats, black_caps, black_stack_idx, black_cap_idx)
		
		# Update active reserve based on opening phase rules
		update_active_reserve()

# Update active reserve
func update_active_reserve():
	if not white_reserve or not black_reserve or not game_state:
		return
	
	# During opening phase (turns 1-2), active reserve is opponent's reserve
	# During normal phase, active reserve is current player's reserve
	var placing_player = game_state.get_placement_stone_owner()
	
	if placing_player == Stone.Player.WHITE:
		white_reserve.set_active(true)
		black_reserve.set_active(false)
	else:
		white_reserve.set_active(false)
		black_reserve.set_active(true)

# Test Area3D signals manually
func test_area3d_signals() -> String:
	logger.debug("Area3D signal test requested", "DEBUG_SERVICE")
	
	if _should_output_debug():
		print("=== TESTING Area3D SIGNALS MANUALLY ===")
		print("U key pressed, testing signal chain...")
		if white_reserve:
			var stacks = white_reserve.get_stone_stacks()
			if stacks.size() > 0:
				var first_stack = stacks[0]
				print("Testing first white stack Area3D...")
				# Try to trigger mouse entered signal manually
				if first_stack.interaction_component and first_stack.interaction_component.collision_area:
					print("Calling _on_mouse_entered manually...")
					first_stack.interaction_component._on_mouse_entered()
					print("Creating fake mouse button event...")
					var fake_event = InputEventMouseButton.new()
					fake_event.button_index = MOUSE_BUTTON_LEFT
					fake_event.pressed = true
					first_stack.interaction_component._on_input_event(null, fake_event, Vector3.ZERO, Vector3.UP, 0)
		print("=== END Area3D TEST ===")
	
	return "Area3D signal test completed"

# Test logging system with different levels and categories
func test_logging_system() -> String:
	logger.trace("This is a TRACE message", "DEBUG_SERVICE")
	logger.debug("This is a DEBUG message", "DEBUG_SERVICE")
	logger.info("This is an INFO message", "DEBUG_SERVICE")
	logger.warn("This is a WARN message", "DEBUG_SERVICE")
	logger.error("This is an ERROR message", "DEBUG_SERVICE")
	
	logger.info("Testing different categories", "GAME")
	logger.info("Testing UI category", "UI")
	logger.info("Testing MOVEMENT category", "MOVEMENT")
	logger.info("Testing VALIDATION category", "VALIDATION")
	
	return "Logging system test completed - check console/log file"

# Set debug log level (cycles through levels)
func set_debug_log_level() -> String:
	var current_level = ConfigManager.get_log_level()
	var levels = ["TRACE", "DEBUG", "INFO", "WARN", "ERROR", "FATAL", "OFF"]
	var current_index = levels.find(current_level)
	var next_index = (current_index + 1) % levels.size()
	var new_level = levels[next_index]
	
	ConfigManager.set_log_level(new_level)
	logger.info("Log level changed", "DEBUG_SERVICE").with_context("old_level", current_level).with_context("new_level", new_level)
	
	return "Log level changed from %s to %s" % [current_level, new_level]

# Toggle development logging
func toggle_development_logging() -> String:
	var current_state = ConfigManager.is_development_logging_enabled()
	var new_state = not current_state
	
	ConfigManager.set_development_logging(new_state)
	logger.info("Development logging toggled", "DEBUG_SERVICE").with_context("enabled", new_state)
	
	return "Development logging: %s" % ("ENABLED" if new_state else "DISABLED")