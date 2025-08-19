# Game Flow Controller - Orchestrates game flow and turn management
# Extracted from GameController to follow Single Responsibility Principle
# Manages game phases, turn progression, and win conditions
class_name GameFlowController
extends RefCounted

# Game flow events
signal turn_started(player: Stone.Player, turn_number: int)
signal turn_ended(player: Stone.Player)
signal game_phase_changed(new_phase: String)
signal game_over(winner: Stone.Player, end_condition: GameState.EndCondition)
signal tak_detected(threatening_player: Stone.Player)
signal move_executed(move: Move)
signal game_restarted()

# Core references
var game_state: GameState
var ui_service: UIService
var ptn_game_record: PTNGameRecord
var logger = TakLogger.get_global()

# Game settings
var show_tak_notifications: bool = true
var auto_end_turn: bool = true

# Turn state
var current_turn_move: Move = null
var turn_in_progress: bool = false

# Initialise the game flow controller
func initialise(p_game_state: GameState, p_ui_service: UIService, p_show_tak_notifications: bool = true):
	game_state = p_game_state
	ui_service = p_ui_service
	show_tak_notifications = p_show_tak_notifications
	
	# Create PTN game record
	ptn_game_record = PTNGameRecord.new()
	ptn_game_record.set_board_size(game_state.board.size)

# Start a new turn
func start_turn():
	if turn_in_progress:
		logger.warning("GameFlowController", "Turn already in progress")
		return
	
	turn_in_progress = true
	current_turn_move = null
	
	var player = game_state.get_current_player()
	var turn_number = game_state.get_turn_number()
	
	logger.info("GameFlowController", "Starting turn %d for %s" % [turn_number, _get_player_name(player)])
	
	turn_started.emit(player, turn_number)
	
	# Check game phase
	if game_state.is_opening_turn():
		game_phase_changed.emit("opening")
	else:
		game_phase_changed.emit("normal")

# Execute a placement move
func execute_placement(stone_type: Stone.Type, position: Vector2i) -> bool:
	if not turn_in_progress:
		logger.warning("GameFlowController", "Cannot place stone: no turn in progress")
		return false
	
	if current_turn_move != null:
		logger.warning("GameFlowController", "Cannot place stone: move already made this turn")
		return false
	
	# Determine which player's stone to place
	var placing_player = game_state.get_current_player()
	if game_state.is_opening_turn():
		# During opening, place opponent's stone
		placing_player = Stone.Player.BLACK if placing_player == Stone.Player.WHITE else Stone.Player.WHITE
	
	# Create placement move
	var placement = PlacementMove.new(placing_player, stone_type, position)
	
	# Validate the move
	var validation_error = game_state.validate_placement(stone_type, position)
	if validation_error != "":
		logger.warning("GameFlowController", "Invalid placement: %s" % validation_error)
		if ui_service:
			ui_service.show_error_message(validation_error)
		return false
	
	# Execute the move
	var result = game_state.execute_move(placement)
	
	if result == Move.MoveResult.SUCCESS:
		current_turn_move = placement
		move_executed.emit(placement)
		
		# Record in PTN
		if ptn_game_record:
			var ptn_notation = PTNNotation.move_to_ptn(placement)
			ptn_game_record.add_move(ptn_notation)
		
		logger.info("GameFlowController", "Placement executed: %s at %s" % [stone_type, position])
		
		# Auto end turn if enabled
		if auto_end_turn:
			end_turn()
		
		return true
	else:
		logger.error("GameFlowController", "Placement execution failed: %s" % result)
		return false

# Execute a stack movement
func execute_stack_movement(movement: StackMovement) -> bool:
	if not turn_in_progress:
		logger.warning("GameFlowController", "Cannot execute movement: no turn in progress")
		return false
	
	if current_turn_move != null:
		logger.warning("GameFlowController", "Cannot execute movement: move already made this turn")
		return false
	
	# Validate the movement
	var validation_result = game_state.validate_move(movement)
	if validation_result != Move.MoveResult.SUCCESS:
		logger.warning("GameFlowController", "Invalid movement: %s" % validation_result)
		return false
	
	# Execute the movement
	var result = game_state.execute_move(movement)
	
	if result == Move.MoveResult.SUCCESS:
		current_turn_move = movement
		move_executed.emit(movement)
		
		# Record in PTN
		if ptn_game_record:
			var ptn_notation = PTNNotation.move_to_ptn(movement)
			ptn_game_record.add_move(ptn_notation)
		
		logger.info("GameFlowController", "Stack movement executed from %s" % movement.source)
		
		# Auto end turn if enabled
		if auto_end_turn:
			end_turn()
		
		return true
	else:
		logger.error("GameFlowController", "Movement execution failed: %s" % result)
		return false

# End the current turn
func end_turn():
	if not turn_in_progress:
		logger.warning("GameFlowController", "Cannot end turn: no turn in progress")
		return
	
	if current_turn_move == null:
		logger.warning("GameFlowController", "Cannot end turn: no move made")
		return
	
	var ending_player = game_state.get_current_player()
	
	# Check for TAK before ending turn
	check_for_tak()
	
	# Actually end the turn in game state
	game_state.end_turn()
	
	turn_in_progress = false
	current_turn_move = null
	
	logger.info("GameFlowController", "Turn ended for %s" % _get_player_name(ending_player))
	turn_ended.emit(ending_player)
	
	# Check for game over
	if game_state.is_game_over():
		handle_game_over()
	else:
		# Start next turn automatically
		start_turn()

# Check for TAK (one move away from winning)
func check_for_tak():
	if not game_state or not show_tak_notifications:
		return
	
	# Check if either player has a road that's one move from completion
	for player in [Stone.Player.WHITE, Stone.Player.BLACK]:
		if _is_player_threatening_win(player):
			logger.info("GameFlowController", "TAK! %s threatens victory" % _get_player_name(player))
			tak_detected.emit(player)
			
			if ui_service:
				ui_service.show_tak_notification(player)

# Check if a player is threatening to win
func _is_player_threatening_win(player: Stone.Player) -> bool:
	# This is a simplified check - in a full implementation,
	# you would check if the player is one move away from a road victory
	# For now, we'll check if they have a near-complete road
	
	var board = game_state.board
	var board_size = board.size
	
	# Check for near-complete roads (simplified)
	# A more sophisticated implementation would check all possible next moves
	var controlled_edges = 0
	
	# Check north and south edges
	for x in range(board_size):
		if _is_square_controlled_by(Vector2i(x, 0), player):
			controlled_edges += 1
			break
	
	for x in range(board_size):
		if _is_square_controlled_by(Vector2i(x, board_size - 1), player):
			controlled_edges += 1
			break
	
	# Check east and west edges
	for y in range(board_size):
		if _is_square_controlled_by(Vector2i(0, y), player):
			controlled_edges += 1
			break
	
	for y in range(board_size):
		if _is_square_controlled_by(Vector2i(board_size - 1, y), player):
			controlled_edges += 1
			break
	
	# If controlling opposite edges, might be close to winning
	return controlled_edges >= 2

# Check if a square is controlled by a player
func _is_square_controlled_by(position: Vector2i, player: Stone.Player) -> bool:
	var square = game_state.board.get_square(position.x, position.y)
	if not square or square.is_empty():
		return false
	
	var top_stone = square.get_top_stone()
	return top_stone.player == player and top_stone.type != Stone.Type.STANDING

# Handle game over state
func handle_game_over():
	var winner = game_state.get_winner()
	var end_condition = game_state.get_end_condition()
	
	logger.info("GameFlowController", "Game Over! Winner: %s, Condition: %s" % [_get_player_name(winner), end_condition])
	
	game_over.emit(winner, end_condition)
	
	if ui_service:
		ui_service.show_game_over(winner, end_condition)
	
	# Save final PTN
	if ptn_game_record:
		ptn_game_record.set_result(_get_game_result_string(winner, end_condition))
		logger.info("GameFlowController", "Final PTN:\n%s" % ptn_game_record.to_string())

# Restart the game
func restart_game():
	logger.info("GameFlowController", "Restarting game")
	
	# Reset game state
	game_state.reset()
	
	# Reset controller state
	turn_in_progress = false
	current_turn_move = null
	
	# Create new PTN record
	ptn_game_record = PTNGameRecord.new()
	ptn_game_record.set_board_size(game_state.board.size)
	
	game_restarted.emit()
	
	# Start first turn
	start_turn()

# Get current game flow state
func get_flow_state() -> Dictionary:
	return {
		"turn_in_progress": turn_in_progress,
		"has_current_move": current_turn_move != null,
		"current_player": game_state.get_current_player() if game_state else Stone.Player.WHITE,
		"turn_number": game_state.get_turn_number() if game_state else 0,
		"is_opening": game_state.is_opening_turn() if game_state else true,
		"is_game_over": game_state.is_game_over() if game_state else false
	}

# Utility: Get player name as string
func _get_player_name(player: Stone.Player) -> String:
	return "White" if player == Stone.Player.WHITE else "Black"

# Utility: Get game result string for PTN
func _get_game_result_string(winner: Stone.Player, end_condition: GameState.EndCondition) -> String:
	match end_condition:
		GameState.EndCondition.ROAD_WIN:
			return "R-0" if winner == Stone.Player.WHITE else "0-R"
		GameState.EndCondition.FLAT_WIN:
			return "F-0" if winner == Stone.Player.WHITE else "0-F"
		GameState.EndCondition.DRAW:
			return "1/2-1/2"
		_:
			return ""