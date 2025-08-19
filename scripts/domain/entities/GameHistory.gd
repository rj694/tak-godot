# Game History - Move recording, PTN notation, and game state history
# Focused single responsibility: track game history and moves
# Handles PTN recording, TPS tracking, and game state snapshots
class_name GameHistory
extends RefCounted

# TPS (Tak Positional System) tracking for complete game history
var tps_history: Array[String] = []

# PTN (Portable Tak Notation) game recording
var ptn_game_record: PTNGameRecord
var pending_move: Move = null

# Game state history for rewind/replay functionality  
var state_history: GameStateHistory

# Constructor
func _init(board_size: int):
	initialize_history_tracking(board_size)

# Initialise history tracking systems
func initialize_history_tracking(board_size: int):
	# Initialise TPS history with starting position
	initialize_tps_history(board_size)
	
	# Initialise PTN game recording
	ptn_game_record = PTNGameRecord.new()
	ptn_game_record.set_board_size(board_size)
	
	# Initialise game state history for rewind/replay
	state_history = GameStateHistory.new(TakConstants.HISTORY_MAX_SNAPSHOTS)

# Initialise TPS history with starting position
func initialize_tps_history(board_size: int):
	tps_history.clear()
	
	# Add initial empty board position (all squares empty)
	var initial_tps = create_initial_tps_string(board_size)
	tps_history.append(initial_tps)

# Create initial TPS string for empty board
func create_initial_tps_string(board_size: int) -> String:
	# TPS format: board_state player_to_move turn_number
	# Empty board: all squares are "x" (empty)
	var board_part = ""
	for row in range(board_size):
		if row > 0:
			board_part += "/"
		for col in range(board_size):
			if col > 0:
				board_part += ","
			board_part += "x"  # Empty square
	
	# Initial state: white to move, turn 1
	return "%s 1 1" % board_part

# Record a move in the game history
func record_move(move: Move):
	pending_move = move
	
	# Record in PTN system
	if ptn_game_record:
		ptn_game_record.add_move(move)

# Add TPS snapshot of current board state
func add_tps_snapshot(board: Board, current_player: Stone.Player, turn_number: int):
	var tps_string = generate_tps_string(board, current_player, turn_number)
	tps_history.append(tps_string)

# Generate TPS string for current board state
func generate_tps_string(board: Board, current_player: Stone.Player, turn_number: int) -> String:
	var board_part = ""
	
	# Build board representation
	for row in range(board.size):
		if row > 0:
			board_part += "/"
		for col in range(board.size):
			if col > 0:
				board_part += ","
			
			var square = board.get_square(col, row)
			if square.is_empty():
				board_part += "x"
			else:
				board_part += get_tps_square_representation(square)
	
	# Add player and move number
	var player_number = 1 if current_player == Stone.Player.WHITE else 2
	var move_number = ((turn_number - 1) / 2) + 1
	
	return "%s %d %d" % [board_part, player_number, move_number]

# Get TPS representation of a square's stack
func get_tps_square_representation(square: BoardSquare) -> String:
	var stack_str = ""
	
	for stone in square.stack:
		match stone.type:
			Stone.Type.FLAT:
				stack_str += "1" if stone.player == Stone.Player.WHITE else "2"
			Stone.Type.STANDING:
				stack_str += "1S" if stone.player == Stone.Player.WHITE else "2S"
			Stone.Type.CAPSTONE:
				stack_str += "1C" if stone.player == Stone.Player.WHITE else "2C"
	
	return stack_str

# Add game state snapshot (for history viewer)
func add_state_snapshot(game_state, board: Board):
	if state_history:
		var snapshot = GameStateSnapshot.new(game_state, board)
		state_history.add_snapshot(snapshot)

# Get PTN game record for display
func get_ptn_record() -> PTNGameRecord:
	return ptn_game_record

# Get TPS history
func get_tps_history() -> Array[String]:
	return tps_history

# Get current TPS string (latest in history)
func get_current_tps() -> String:
	if tps_history.size() > 0:
		return tps_history[-1]
	return ""

# Get game state history for viewer
func get_state_history() -> GameStateHistory:
	return state_history

# Get move count from history
func get_move_count() -> int:
	return ptn_game_record.moves.size() if ptn_game_record else 0

# Check if there's a pending move
func has_pending_move() -> bool:
	return pending_move != null

# Clear pending move (called after turn ends)
func clear_pending_move():
	pending_move = null

# Get all recorded moves
func get_all_moves() -> Array:
	return ptn_game_record.moves if ptn_game_record else []

# Get history information for debugging
func get_history_info() -> Dictionary:
	return {
		"tps_entries": tps_history.size(),
		"ptn_moves": get_move_count(),
		"has_pending_move": has_pending_move(),
		"state_snapshots": state_history.get_snapshot_count() if state_history else 0,
		"current_tps": get_current_tps()
	}

# Reset history for new game
func reset_history(board_size: int):
	initialize_history_tracking(board_size)
	pending_move = null