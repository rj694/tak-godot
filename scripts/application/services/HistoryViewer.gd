# HistoryViewer - Central coordinator for PTN history viewing functionality
# Manages temporary state restoration and navigation through game history
# Integrates with existing GameStateHistory and PTNDisplay systems
class_name HistoryViewer
extends Node

# Logging
var logger = TakLogger.get_global()

# Component references
var game_state: GameState
var board_visual: BoardVisual  
var white_reserve: StoneReserve
var black_reserve: StoneReserve
var ptn_display: PTNDisplay

# History viewing state
var is_in_history_mode: bool = false
var current_viewing_move_number: int = -1
var current_viewing_is_white: bool = true
var original_game_state_backup: Dictionary = {}

# Direct turn-based snapshot lookup for history navigation

# Signals
signal history_mode_changed(is_in_history: bool)
signal viewing_position_changed(move_number: int, is_white: bool)
signal navigation_state_changed(can_initial: bool, can_previous: bool, can_next: bool, can_present: bool)

# Initialise the history viewer with required components
func initialize(p_game_state: GameState, p_board_visual: BoardVisual, p_white_reserve: StoneReserve, p_black_reserve: StoneReserve, p_ptn_display: PTNDisplay):
	game_state = p_game_state
	board_visual = p_board_visual
	white_reserve = p_white_reserve
	black_reserve = p_black_reserve
	ptn_display = p_ptn_display
	
	# Initialize navigation state - ensure buttons start in correct state
	_initialize_navigation_state()
	
	logger.info("HistoryViewer initialized", "NAVIGATION", "HistoryViewer")

# Set PTN display reference (used by GameController for late binding)
func set_ptn_display(p_ptn_display: PTNDisplay):
	ptn_display = p_ptn_display

# Turn-based snapshot retrieval for position navigation

# Handle PTN entry selection - main entry point for history viewing
func on_ptn_entry_selected(move_number: int, is_white: bool, ptn_notation: String):
	logger.debug("PTN entry selected: Move %d, %s: %s" % [move_number, "White" if is_white else "Black", ptn_notation], "NAVIGATION", "HistoryViewer")
	
	# Check if this is the current game position
	if _is_current_position(move_number, is_white):
		logger.debug("Selected entry is current position, returning to present", "NAVIGATION", "HistoryViewer")
		return_to_present()
		return
	
	# Enter history mode if not already in it
	if not is_in_history_mode:
		_enter_history_mode()
	
	# Navigate to the selected position
	_navigate_to_position(move_number, is_white)

# Check if the selected PTN entry represents the current game position
func _is_current_position(move_number: int, is_white: bool) -> bool:
	if not game_state or not game_state.get_ptn_record():
		return false
	
	var ptn_record = game_state.get_ptn_record()
	var current_move_number = ptn_record.current_move_number
	var has_incomplete_move = ptn_record.current_half_move != ""
	
	# Calculate what the "current" position should be
	if has_incomplete_move:
		# White has moved but black hasn't - current position is after white's move
		return move_number == current_move_number and is_white
	else:
		# Last complete move was black's move in the previous move number
		var last_complete_move = current_move_number - 1
		return move_number == last_complete_move and not is_white

# Enter history viewing mode
func _enter_history_mode():
	if is_in_history_mode:
		return
	
	logger.debug("Entering history viewing mode", "NAVIGATION", "HistoryViewer")
	is_in_history_mode = true
	
	# Backup current game state for restoration later
	_backup_current_state()
	
	# Emit signal to notify other systems
	history_mode_changed.emit(true)
	
	# Emit initial navigation state
	_emit_navigation_state_update()

# Navigate to a specific historical position
func _navigate_to_position(move_number: int, is_white: bool):
	# Convert move number and player to turn number
	var turn_number = (move_number - 1) * 2 + (1 if is_white else 2)
	
	# Get snapshot directly by turn number
	var snapshot = game_state.state_history.get_snapshot_by_turn(turn_number)
	
	if not snapshot:
		logger.warn("No snapshot found for turn %d (Move %d, %s)" % [turn_number, move_number, "white" if is_white else "black"], "NAVIGATION", "HistoryViewer")
		return
	
	logger.debug("Navigating to Turn %d (Move %d, %s)" % [turn_number, move_number, "White" if is_white else "Black"], "NAVIGATION", "HistoryViewer")
	
	# Update viewing position
	current_viewing_move_number = move_number
	current_viewing_is_white = is_white
	
	# Restore visual state from snapshot
	_restore_visual_state_from_snapshot(snapshot)
	
	# Update PTN selection to match current position
	_update_ptn_selection()
	
	# Emit signal to update UI indicators
	viewing_position_changed.emit(move_number, is_white)
	
	# Emit navigation state update
	_emit_navigation_state_update()

# Restore visual state from a game state snapshot
func _restore_visual_state_from_snapshot(snapshot: GameStateSnapshot):
	if not snapshot:
		return
	
	logger.debug("Restoring visual state from snapshot (Turn %d)" % snapshot.turn_number, "NAVIGATION", "HistoryViewer")
	
	# Restore board visual state
	if board_visual:
		_restore_board_visual(snapshot)
	
	# Restore reserve visual state
	if white_reserve:
		_restore_reserve_visual(white_reserve, snapshot.white_inventory,
			snapshot.white_stack_depletion_pattern, snapshot.white_capstone_usage_pattern)
	
	if black_reserve:
		_restore_reserve_visual(black_reserve, snapshot.black_inventory,
			snapshot.black_stack_depletion_pattern, snapshot.black_capstone_usage_pattern)

# Restore board visual from snapshot board state
func _restore_board_visual(snapshot: GameStateSnapshot):
	if not board_visual or not board_visual.board:
		return
	
	var board = board_visual.board
	
	# Clear all current stones from board visuals
	for y in range(board.size):
		for x in range(board.size):
			var square_visual = board_visual.get_square_visual(x, y)
			if square_visual:
				square_visual.clear_all_stones()
	
	# Restore stones from snapshot board state
	for y in range(snapshot.board_state.size()):
		for x in range(snapshot.board_state[y].size()):
			var square_data = snapshot.board_state[y][x]
			var square_visual = board_visual.get_square_visual(x, y)
			
			if square_visual and square_data.size() > 0:
				# Create and place stones from bottom to top
				for stone_data in square_data:
					var stone = Stone.new(stone_data.type, stone_data.player)
					square_visual.place_stone(stone)

# Restore reserve visual from snapshot inventory data and usage patterns
func _restore_reserve_visual(reserve: StoneReserve, inventory_data: Dictionary, 
	stack_depletion_pattern: Array[int] = [], capstone_usage_pattern: Array[bool] = []):
	if not reserve:
		return
	
	var flat_count = inventory_data.get("flats", 0)
	var capstone_count = inventory_data.get("capstones", 0)
	
	# Use pattern-based restoration if patterns are available, otherwise fall back to redistribution
	if stack_depletion_pattern.size() > 0 or capstone_usage_pattern.size() > 0:
		reserve.set_historical_counts_with_pattern(flat_count, capstone_count, 
			stack_depletion_pattern, capstone_usage_pattern)
	else:
		# Backward compatibility: fall back to old redistribution method
		reserve.set_historical_counts(flat_count, capstone_count)

# Return to present game state
func return_to_present():
	if not is_in_history_mode:
		return
	
	logger.debug("Returning to present game state", "NAVIGATION", "HistoryViewer")
	
	# Restore original game state visuals
	_restore_original_state()
	
	# Exit history mode
	_exit_history_mode()

# Exit history viewing mode
func _exit_history_mode():
	if not is_in_history_mode:
		return
	
	logger.debug("Exiting history viewing mode", "NAVIGATION", "HistoryViewer")
	is_in_history_mode = false
	current_viewing_move_number = -1
	current_viewing_is_white = true
	
	# Update PTN selection to match current position (present = no selection)
	_update_ptn_selection()
	
	# Emit signal to notify other systems
	history_mode_changed.emit(false)
	
	# Emit navigation state update (back to present)
	_emit_navigation_state_update()

# Backup current game state for restoration
func _backup_current_state():
	original_game_state_backup.clear()
	
	if not game_state:
		return
	
	# We don't need to backup the actual GameState since we're only changing visuals
	# The visual restoration will be handled by restoring from the current actual state

# Restore original visual state (current game position)
func _restore_original_state():
	if not game_state:
		return
	
	# Get the current game state snapshot to restore visuals
	var current_snapshot = game_state.get_latest_state_snapshot()
	if current_snapshot:
		_restore_visual_state_from_snapshot(current_snapshot)
	else:
		# Fallback: rebuild visuals from current game state
		_rebuild_visuals_from_current_state()

# Rebuild visuals from current game state (fallback method)
func _rebuild_visuals_from_current_state():
	if not game_state or not board_visual:
		return
	
	# Clear and rebuild board visuals
	var board = game_state.board
	for y in range(board.size):
		for x in range(board.size):
			var board_square = board.get_square(x, y)
			var square_visual = board_visual.get_square_visual(x, y)
			
			if square_visual:
				square_visual.clear_all_stones()
				
				# Restore stones from current board state
				for stone in board_square.stack:
					square_visual.place_stone(stone)
	
	# Restore reserve counts
	if white_reserve:
		var white_flats = game_state.get_flat_count(Stone.Player.WHITE)
		var white_caps = game_state.get_capstone_count(Stone.Player.WHITE)
		white_reserve.set_historical_counts(white_flats, white_caps)
	
	if black_reserve:
		var black_flats = game_state.get_flat_count(Stone.Player.BLACK)
		var black_caps = game_state.get_capstone_count(Stone.Player.BLACK)
		black_reserve.set_historical_counts(black_flats, black_caps)

# Clear PTN selection highlighting in the display
func _clear_ptn_selection_highlighting():
	if not ptn_display:
		return
	
	# Find and clear any selected PTN entry highlighting
	for row in ptn_display.move_rows:
		if not is_instance_valid(row):
			continue
		
		# Look for PTN entry controls with selected highlighting
		for child in row.get_children():
			if child.has_meta("ptn_text"):
				var bg = child.get_node("Background") as ColorRect
				if bg:
					bg.color = Color.TRANSPARENT

# Update the cache when new moves are recorded
func update_cache():
	logger.debug("Updating state due to game state change", "NAVIGATION", "HistoryViewer")
	
	# Perform comprehensive state synchronization to ensure navigation buttons work
	synchronize_all_state()
	
	logger.debug("Navigation state updated", "NAVIGATION", "HistoryViewer")

# Get current viewing position info
func get_current_viewing_info() -> Dictionary:
	return {
		"is_in_history_mode": is_in_history_mode,
		"move_number": current_viewing_move_number,
		"is_white": current_viewing_is_white
	}

# Check if currently viewing a specific position
func is_viewing_position(move_number: int, is_white: bool) -> bool:
	return is_in_history_mode and current_viewing_move_number == move_number and current_viewing_is_white == is_white

# Debug method to print available snapshots
func debug_print_snapshots():
	if not game_state or not game_state.state_history:
		logger.debug("No game state or history available for snapshot debug", "NAVIGATION", "HistoryViewer")
		return
	
	var snapshots = game_state.state_history.get_all_snapshots()
	logger.debug("HistoryViewer Snapshots Debug - Available snapshots: %d" % snapshots.size(), "NAVIGATION", "HistoryViewer")

# Debug method to print detailed mapping information
func debug_print_mapping():
	if not game_state or not game_state.state_history:
		logger.debug("No game state or history available for mapping debug", "NAVIGATION", "HistoryViewer")
		return
	
	var snapshots = game_state.state_history.get_all_snapshots()
	var ptn_record = game_state.get_ptn_record()
	var move_count = ptn_record.moves.size() if ptn_record else 0
	
	logger.debug("HistoryViewer Mapping Debug - Snapshots: %d, PTN moves: %d, Current turn: %d, Current move: %d" % [snapshots.size(), move_count, game_state.turn_number, game_state.get_move_number()], "NAVIGATION", "HistoryViewer")

# Navigate to the initial game state (before any moves)
func navigate_to_initial():
	logger.debug("Navigate to initial state requested", "NAVIGATION", "HistoryViewer")
	
	if not can_navigate_to_initial():
		logger.warn("Cannot navigate to initial state", "NAVIGATION", "HistoryViewer")
		return
	
	# Enter history mode if not already in it
	if not is_in_history_mode:
		_enter_history_mode()
	
	# Find the initial snapshot (turn 0)
	var initial_snapshot = _find_initial_snapshot()
	if not initial_snapshot:
		logger.error("No initial snapshot found", "NAVIGATION", "HistoryViewer")
		return
	
	logger.debug("Navigating to initial state", "NAVIGATION", "HistoryViewer")
	
	# Update viewing position to initial
	current_viewing_move_number = 0
	current_viewing_is_white = true
	
	# Restore visual state from initial snapshot
	_restore_visual_state_from_snapshot(initial_snapshot)
	
	# Update PTN selection to match current position
	_update_ptn_selection()
	
	# Emit signals
	viewing_position_changed.emit(0, true)
	_emit_navigation_state_update()

# Navigate to the previous turn in history
func navigate_to_previous():
	logger.debug("Navigate to previous requested", "NAVIGATION", "HistoryViewer")
	
	if not can_navigate_to_previous():
		logger.warn("Cannot navigate to previous", "NAVIGATION", "HistoryViewer")
		return
	
	# Enter history mode if not already in it
	if not is_in_history_mode:
		_enter_history_mode()
	
	# Get the previous position using standardized position management
	var current_pos = get_current_position()
	var previous_pos = get_previous_position(current_pos)
	
	if previous_pos == null:
		logger.error("Previous position is null, but navigation was allowed", "NAVIGATION", "HistoryViewer")
		return
	
	logger.debug("Navigating from %s to %s" % [current_pos.to_display_string(), previous_pos.to_display_string()], "NAVIGATION", "HistoryViewer")
	
	# Navigate to the previous position
	if previous_pos.move_number == 0:
		navigate_to_initial()
	else:
		_navigate_to_position(previous_pos.move_number, previous_pos.is_white)

# Navigate to the next turn in history  
func navigate_to_next():
	logger.debug("Navigate to next requested", "NAVIGATION", "HistoryViewer")
	
	if not can_navigate_to_next():
		logger.warn("Cannot navigate to next", "NAVIGATION", "HistoryViewer")
		return
	
	# Enter history mode if not already in it
	if not is_in_history_mode:
		_enter_history_mode()
	
	# Get the next position using standardized position management
	var current_pos = get_current_position()
	var next_pos = get_next_position(current_pos)
	
	if next_pos == null:
		logger.error("Next position is null, but navigation was allowed", "NAVIGATION", "HistoryViewer")
		return
	
	logger.debug("Navigating from %s to %s" % [current_pos.to_display_string(), next_pos.to_display_string()], "NAVIGATION", "HistoryViewer")
	
	# Check if we're navigating to the current game position
	var current_game_pos = get_current_game_position()
	if next_pos.equals(current_game_pos):
		logger.debug("Navigating to current game position, will exit history mode", "NAVIGATION", "HistoryViewer")
		# Navigate to the position first
		_navigate_to_position(next_pos.move_number, next_pos.is_white)
		# Then exit history mode since we've reached the current position
		_exit_history_mode()
	else:
		# Navigate to a historical position
		_navigate_to_position(next_pos.move_number, next_pos.is_white)

# Navigate to the present game state (exit history mode)
func navigate_to_present():
	logger.debug("Navigate to present requested", "NAVIGATION", "HistoryViewer")
	
	if not can_navigate_to_present():
		logger.warn("Cannot navigate to present (already at present)", "NAVIGATION", "HistoryViewer")
		return
	
	return_to_present()

# Check if navigation to initial state is possible
func can_navigate_to_initial() -> bool:
	# Cannot navigate to initial if no moves have been made
	if not has_moves_in_game():
		return false
	
	var current_pos = get_current_position()
	var initial_pos = get_initial_position()
	
	# Can navigate to initial if not already there and initial exists
	return not current_pos.equals(initial_pos) and position_exists(initial_pos)

# Check if navigation to previous turn is possible
func can_navigate_to_previous() -> bool:
	# Cannot navigate to previous if no moves have been made
	if not has_moves_in_game():
		return false
	
	var current_pos = get_current_position()
	var previous_pos = get_previous_position(current_pos)
	
	# Can navigate to previous if a previous position exists
	return previous_pos != null and position_exists(previous_pos)

# Check if navigation to next turn is possible
func can_navigate_to_next() -> bool:
	var current_pos = get_current_position()
	var next_pos = get_next_position(current_pos)
	
	# Can navigate to next if a next position exists
	return next_pos != null and position_exists(next_pos)

# Check if navigation to present is possible
func can_navigate_to_present() -> bool:
	# Can return to present if currently in history mode
	return is_in_history_mode

# Find the initial game state snapshot
func _find_initial_snapshot() -> GameStateSnapshot:
	if not game_state or not game_state.state_history:
		return null
	
	var snapshots = game_state.state_history.get_all_snapshots()
	for snapshot in snapshots:
		if snapshot.turn_number == 0 or snapshot.snapshot_reason == "initial":
			return snapshot
	
	# If no explicit initial snapshot, use the earliest snapshot
	if snapshots.size() > 0:
		return snapshots[0]
	
	return null

# Check if an initial snapshot exists
func _has_initial_snapshot() -> bool:
	return _find_initial_snapshot() != null

# Check if there are any completed moves in the game
func _has_any_completed_moves() -> bool:
	if not game_state or not game_state.get_ptn_record():
		return false
	
	var ptn_record = game_state.get_ptn_record()
	return ptn_record.moves.size() > 0

# Get the position of the last completed move
func _get_last_completed_move_position() -> Dictionary:
	if not game_state or not game_state.get_ptn_record():
		return {"move_number": 0, "is_white": true}
	
	var ptn_record = game_state.get_ptn_record()
	var has_incomplete_move = ptn_record.current_half_move != ""
	
	if has_incomplete_move:
		# White has moved but black hasn't
		return {
			"move_number": ptn_record.current_move_number,
			"is_white": true
		}
	else:
		# Last complete move was black's move in the previous move number
		var last_complete_move = ptn_record.current_move_number - 1
		if last_complete_move <= 0:
			return {"move_number": 0, "is_white": true}
		return {
			"move_number": last_complete_move,
			"is_white": false
		}

# Emit navigation state update signal
func _emit_navigation_state_update():
	var can_initial = can_navigate_to_initial()
	var can_previous = can_navigate_to_previous()
	var can_next = can_navigate_to_next()
	var can_present = can_navigate_to_present()
	
	navigation_state_changed.emit(can_initial, can_previous, can_next, can_present)

# Initialize navigation state on startup
func _initialize_navigation_state():
	# Set initial viewing position (present state)
	current_viewing_move_number = -1
	current_viewing_is_white = true
	is_in_history_mode = false
	
	# Calculate and emit initial navigation state
	logger.debug("Initializing navigation state", "NAVIGATION", "HistoryViewer")
	
	# Perform comprehensive state synchronization
	synchronize_all_state()
	
	logger.debug("Initial navigation state - Present mode, buttons configured", "NAVIGATION", "HistoryViewer")

# Update PTN selection to match current viewing position
func _update_ptn_selection():
	if not ptn_display:
		return
	
	# Clear any existing PTN selection highlighting first
	_clear_ptn_selection_highlighting()
	
	# Check if we should highlight any PTN entry based on current state
	if not should_highlight_ptn():
		# Clear selection - no PTN should be highlighted
		ptn_display.selected_move_number = -1
		ptn_display.selected_is_white = true
		ptn_display.selected_ptn_entry = null
		logger.debug("PTN selection cleared (no moves to highlight)", "NAVIGATION", "HistoryViewer")
		return
	
	# Get the position that should be highlighted
	var highlight_position = get_ptn_highlight_position()
	var target_move_number = highlight_position.move_number
	var target_is_white = highlight_position.is_white
	
	# For initial position, clear selection
	if target_move_number <= 0:
		ptn_display.selected_move_number = -1
		ptn_display.selected_is_white = true
		ptn_display.selected_ptn_entry = null
		logger.debug("PTN selection cleared (initial position)", "NAVIGATION", "HistoryViewer")
		return
	
	logger.debug("Searching for PTN to highlight - Move %d, %s" % [target_move_number, "White" if target_is_white else "Black"], "NAVIGATION", "HistoryViewer")
	
	# Search through PTN display rows to find matching entry
	for row in ptn_display.move_rows:
		if not is_instance_valid(row):
			continue
		
		# Look for PTN entry controls in this row
		for child in row.get_children():
			if child.has_meta("ptn_text") and child.has_meta("move_number") and child.has_meta("is_white"):
				var entry_move_number = child.get_meta("move_number")
				var entry_is_white = child.get_meta("is_white")
				
				# Check if this entry matches our target position
				if entry_move_number == target_move_number and entry_is_white == target_is_white:
					var ptn_text = child.get_meta("ptn_text")
					
					# Only highlight if there's actual PTN text (not empty)
					if ptn_text != "":
						# Update PTN display selection state
						ptn_display.selected_move_number = target_move_number
						ptn_display.selected_is_white = target_is_white
						ptn_display.selected_ptn_entry = child
						
						# Highlight the entry
						var bg = child.get_node("Background") as ColorRect
						if bg:
							bg.color = ptn_display.SELECTED_BG_COLOR
						
						var mode_desc = "Present mode" if is_viewing_present() else "History mode"
						logger.debug("PTN highlighted (%s) - Move %d, %s: %s" % [mode_desc, target_move_number, "White" if target_is_white else "Black", ptn_text], "NAVIGATION", "HistoryViewer")
						return
	
	# If we get here, the PTN entry wasn't found (might be an incomplete move or empty game)
	logger.debug("PTN entry not found for Move %d, %s (might be incomplete move)" % [target_move_number, "White" if target_is_white else "Black"], "NAVIGATION", "HistoryViewer")

# === STATE BOUNDARY MANAGEMENT ===

# Check if we're currently viewing the live game state (present mode)
func is_viewing_present() -> bool:
	return not is_in_history_mode

# Check if we're currently viewing a historical position
func is_viewing_history() -> bool:
	return is_in_history_mode

# Get the actual current position in the live game (not viewing position)
func get_current_game_position() -> Position:
	if not game_state or not game_state.get_ptn_record():
		return get_initial_position()  # No moves made yet
	
	var ptn_record = game_state.get_ptn_record()
	var has_incomplete_move = ptn_record.current_half_move != ""
	
	if has_incomplete_move:
		# White has moved but black hasn't - current position is after white's move
		return Position.new(ptn_record.current_move_number, true)
	else:
		# Last complete move was black's move in the previous move number
		var last_complete_move = ptn_record.current_move_number - 1
		if last_complete_move <= 0:
			return get_initial_position()  # No completed moves yet
		return Position.new(last_complete_move, false)

# Check if we're viewing the actual current game position (even in present mode)
func is_viewing_current_game_position() -> bool:
	if is_viewing_present():
		# In present mode, we're always viewing the current game position
		return true
	else:
		# In history mode, check if the viewing position matches the current position
		var current_game_pos = get_current_game_position()
		var viewing_pos = get_current_position()
		return viewing_pos.equals(current_game_pos)

# Check if there are any moves in the game
func has_moves_in_game() -> bool:
	if not game_state or not game_state.get_ptn_record():
		return false
	
	var ptn_record = game_state.get_ptn_record()
	return ptn_record.moves.size() > 0 or ptn_record.current_half_move != ""

# Check if we should highlight a PTN entry based on current state
func should_highlight_ptn() -> bool:
	if is_viewing_present():
		# In present mode, highlight current game position if moves exist
		return has_moves_in_game()
	else:
		# In history mode, highlight the position we're viewing (if move number > 0)
		return current_viewing_move_number > 0

# Get the position that should be highlighted in PTN display
func get_ptn_highlight_position() -> Position:
	if is_viewing_present():
		# In present mode, highlight the current game position
		return get_current_game_position()
	else:
		# In history mode, highlight the position we're viewing
		return get_current_position()

# === POSITION MANAGEMENT UTILITIES ===

# Represents a standardized position in the game history
class Position:
	var move_number: int = -1  # -1 = present, 0 = initial, >0 = specific move
	var is_white: bool = true  # which player's turn in that move
	
	func _init(p_move_number: int = -1, p_is_white: bool = true):
		move_number = p_move_number
		is_white = p_is_white
	
	func to_display_string() -> String:
		if move_number == -1:
			return "Present"
		elif move_number == 0:
			return "Initial"
		else:
			return "Move %d (%s)" % [move_number, "White" if is_white else "Black"]
	
	func equals(other: Position) -> bool:
		return move_number == other.move_number and is_white == other.is_white

# Get current viewing position as a standardized Position object
func get_current_position() -> Position:
	return Position.new(current_viewing_move_number, current_viewing_is_white)

# Set current viewing position from a standardized Position object
func set_current_position(position: Position):
	current_viewing_move_number = position.move_number
	current_viewing_is_white = position.is_white

# Get the position representing the current game state (not history viewing)
func get_present_position() -> Position:
	return Position.new(-1, true)

# Get the position representing the initial game state (before any moves)
func get_initial_position() -> Position:
	return Position.new(0, true)

# Get the position representing the last completed move
func get_last_completed_position() -> Position:
	return get_current_game_position()

# Check if a position exists (has a corresponding snapshot)
func position_exists(position: Position) -> bool:
	if position.move_number == -1:  # Present always exists
		return true
	elif position.move_number == 0:  # Initial exists if we have snapshots
		return _has_initial_snapshot()
	else:  # Specific move exists if we have a snapshot for that turn
		var turn_number = (position.move_number - 1) * 2 + (1 if position.is_white else 2)
		return game_state.state_history.has_snapshot_for_turn(turn_number)

# Get the previous position from a given position
func get_previous_position(from_position: Position) -> Position:
	if from_position.move_number == -1:
		# From present mode, go to the previous position relative to current game position
		var current_game_pos = get_current_game_position()
		return get_previous_position(current_game_pos)
	elif from_position.move_number == 0:
		# From initial, cannot go back further
		return null
	else:
		# From specific move, go to previous
		if from_position.is_white:
			# From white's move, go to previous black's move
			var prev_move = from_position.move_number - 1
			if prev_move <= 0:
				return get_initial_position()
			else:
				return Position.new(prev_move, false)
		else:
			# From black's move, go to same move's white move
			return Position.new(from_position.move_number, true)

# Get the next position from a given position
func get_next_position(from_position: Position) -> Position:
	if from_position.move_number == -1:
		# From present, cannot go forward
		return null
	elif from_position.move_number == 0:
		# From initial, go to first move if it exists
		var first_move = Position.new(1, true)
		if position_exists(first_move):
			return first_move
		else:
			return null
	else:
		# From specific move, go to next
		var next_pos: Position
		
		if from_position.is_white:
			# From white's move, go to black's move in same move number
			next_pos = Position.new(from_position.move_number, false)
		else:
			# From black's move, go to next move's white move
			next_pos = Position.new(from_position.move_number + 1, true)
		
		# Check if the next position exists as a snapshot
		if position_exists(next_pos):
			return next_pos
		else:
			# If the next position doesn't exist as a snapshot, check if it's the current game position
			var current_game_pos = get_current_game_position()
			if next_pos.equals(current_game_pos):
				# The next position is the current game position, so we can navigate there
				return next_pos
			else:
				# Neither a snapshot nor the current position
				return null

# === STATE CONSISTENCY AND DEBUGGING ===

# Validate that the current state is consistent
func validate_state_consistency() -> bool:
	var is_consistent = true
	var errors = []
	
	# Validate viewing position exists
	var viewing_pos = get_current_position()
	if viewing_pos.move_number > 0 and not position_exists(viewing_pos):
		errors.append("Viewing position does not exist: %s" % viewing_pos.to_display_string())
		is_consistent = false
	
	# Validate history mode consistency with new state boundaries
	if is_viewing_history() and viewing_pos.move_number == -1:
		errors.append("In history mode but viewing position is Present")
		is_consistent = false
	elif is_viewing_present() and viewing_pos.move_number != -1:
		errors.append("In present mode but viewing position is not Present: %s" % viewing_pos.to_display_string())
		is_consistent = false
	
	# Validate PTN selection consistency with new logic
	if ptn_display:
		var ptn_selected = ptn_display.selected_move_number != -1
		var should_have_ptn_selection = should_highlight_ptn()
		
		if ptn_selected != should_have_ptn_selection:
			var highlight_pos = get_ptn_highlight_position() if should_have_ptn_selection else Position.new(-1, true)
			errors.append("PTN selection inconsistent: has_selection=%s, should_have=%s, highlight_pos=%s" % [ptn_selected, should_have_ptn_selection, highlight_pos.to_display_string()])
			is_consistent = false
	
	# Validate navigation capabilities are sensible
	var nav_capabilities = {
		"can_initial": can_navigate_to_initial(),
		"can_previous": can_navigate_to_previous(),
		"can_next": can_navigate_to_next(),
		"can_present": can_navigate_to_present()
	}
	
	# In present mode, should not be able to navigate to present
	if is_viewing_present() and nav_capabilities.can_present:
		errors.append("In present mode but can navigate to present")
		is_consistent = false
	
	# In history mode, should be able to navigate to present
	if is_viewing_history() and not nav_capabilities.can_present:
		errors.append("In history mode but cannot navigate to present")
		is_consistent = false
	
	# When no moves exist, Initial and Previous buttons should be disabled
	if not has_moves_in_game():
		if nav_capabilities.can_initial:
			errors.append("No moves in game but can navigate to initial")
			is_consistent = false
		if nav_capabilities.can_previous:
			errors.append("No moves in game but can navigate to previous")
			is_consistent = false
	
	# Log any errors found
	if not is_consistent:
		for error in errors:
			logger.error("State consistency error: %s" % error, "NAVIGATION", "HistoryViewer")
	
	return is_consistent

# Get comprehensive debug information about current state
func get_debug_state_info() -> Dictionary:
	var viewing_pos = get_current_position()
	var current_game_pos = get_current_game_position()
	var ptn_highlight_pos = get_ptn_highlight_position()
	
	var info = {
		"viewing_position": viewing_pos.to_display_string(),
		"current_game_position": current_game_pos.to_display_string(),
		"ptn_highlight_position": ptn_highlight_pos.to_display_string(),
		"current_move_number": current_viewing_move_number,
		"current_is_white": current_viewing_is_white,
		"state_boundaries": {
			"is_viewing_present": is_viewing_present(),
			"is_viewing_history": is_viewing_history(),
			"is_viewing_current_game_position": is_viewing_current_game_position(),
			"has_moves_in_game": has_moves_in_game(),
			"should_highlight_ptn": should_highlight_ptn()
		},
		"navigation_capabilities": {
			"can_initial": can_navigate_to_initial(),
			"can_previous": can_navigate_to_previous(), 
			"can_next": can_navigate_to_next(),
			"can_present": can_navigate_to_present()
		}
	}
	
	# Add PTN information if available
	if ptn_display:
		info["ptn_selection"] = {
			"selected_move_number": ptn_display.selected_move_number,
			"selected_is_white": ptn_display.selected_is_white,
			"has_selected_entry": ptn_display.selected_ptn_entry != null
		}
	
	# Add game state information
	if game_state:
		var ptn_record = game_state.get_ptn_record()
		if ptn_record:
			info["game_state"] = {
				"current_move_number": ptn_record.current_move_number,
				"current_half_move": ptn_record.current_half_move,
				"completed_moves_count": ptn_record.moves.size()
			}
	
	return info

# Print detailed debug information
func debug_print_state():
	var info = get_debug_state_info()
	var state = info.state_boundaries
	var nav = info.navigation_capabilities
	var is_consistent = validate_state_consistency()
	
	var debug_summary = "HistoryViewer State Debug - Viewing: %s, Current: %s, PTN: %s, Present/History: %s/%s, Nav: I=%s P=%s N=%s Pr=%s, Consistency: %s" % [
		info.viewing_position, info.current_game_position, info.ptn_highlight_position,
		state.is_viewing_present, state.is_viewing_history,
		nav.can_initial, nav.can_previous, nav.can_next, nav.can_present,
		"VALID" if is_consistent else "INVALID"
	]
	
	logger.debug(debug_summary, "NAVIGATION", "HistoryViewer")
	
	# Log detailed PTN and game state info if available
	if info.has("ptn_selection") and info.has("game_state"):
		var ptn = info.ptn_selection
		var game = info.game_state
		logger.debug("PTN Selection: Move=%d, White=%s, HasEntry=%s | Game State: Move=%d, HalfMove='%s', CompletedMoves=%d" % [
			ptn.selected_move_number, ptn.selected_is_white, ptn.has_selected_entry,
			game.current_move_number, game.current_half_move, game.completed_moves_count
		], "NAVIGATION", "HistoryViewer")

# Comprehensive state synchronization - call this after major state changes
func synchronize_all_state():
	logger.debug("Synchronizing all state", "NAVIGATION", "HistoryViewer")
	
	# Update PTN selection to match current position
	_update_ptn_selection()
	
	# Emit navigation state update
	_emit_navigation_state_update()
	
	# Validate state consistency
	if not validate_state_consistency():
		logger.warn("State inconsistency detected after synchronization", "NAVIGATION", "HistoryViewer")
		debug_print_state()
	else:
		logger.debug("State synchronization completed successfully", "NAVIGATION", "HistoryViewer")
