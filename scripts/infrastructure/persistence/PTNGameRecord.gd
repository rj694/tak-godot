# PTN Game Record - Manages complete game recording in Portable Tak Notation format
# Stores move history and metadata for game export and analysis
# Reference: https://ustak.org/portable-tak-notation/
class_name PTNGameRecord
extends RefCounted

# Game metadata (PTN headers)
var site: String = "Tak Game"
var event: String = "Casual Game"
var date: String = ""
var time: String = ""
var player1: String = "White"
var player2: String = "Black"
var clock: String = ""  # Time control format e.g. "10:0 +20"
var result: String = "*"  # * = ongoing, R-0/0-R = road win, F-0/0-F = flat win, 1-0/0-1 = resign/time
var size: int = 5
var komi: float = 0.0  # First player disadvantage compensation (rarely used)
var flats: int = 0  # Number of flat stones per player (0 = default for size)
var caps: int = 0   # Number of capstones per player (0 = default for size)
var round: String = ""  # Tournament round if applicable
var rating1: String = ""  # Player 1 rating
var rating2: String = ""  # Player 2 rating

# Move history storage
var moves: Array[Dictionary] = []  # Each entry: {move_number: int, white: String, black: String}
var current_half_move: String = ""  # Stores white's move until black moves
var current_move_number: int = 1

# Constructor
func _init():
	# Set current date/time
	var datetime = Time.get_datetime_dict_from_system()
	date = "%04d.%02d.%02d" % [datetime.year, datetime.month, datetime.day]
	time = "%02d:%02d:%02d" % [datetime.hour, datetime.minute, datetime.second]

# Sets the board size and updates default stone counts
func set_board_size(board_size: int):
	size = board_size
	# Stone counts will be set to 0 (use defaults) unless explicitly overridden

# Records a move in PTN format
# For white moves, stores temporarily. For black moves, completes the move pair
func record_move(ptn_move: String, is_white_move: bool):
	if is_white_move:
		# Start new move pair
		current_half_move = ptn_move
	else:
		# Complete move pair
		var move_entry = {
			"move_number": current_move_number,
			"white": current_half_move,
			"black": ptn_move
		}
		moves.append(move_entry)
		current_move_number += 1
		current_half_move = ""

# Records a complete move pair (used for importing or replaying)
func record_move_pair(move_number: int, white_move: String, black_move: String):
	var move_entry = {
		"move_number": move_number,
		"white": white_move,
		"black": black_move
	}
	moves.append(move_entry)
	if move_number >= current_move_number:
		current_move_number = move_number + 1

# Sets the game result
func set_result(end_condition: GameState.EndCondition, winning_player: Stone.Player):
	result = PTNNotation.result_to_ptn(end_condition, winning_player)

# Generates the complete PTN file content
func generate_ptn_file_content() -> String:
	var content = ""
	
	# Add metadata headers
	content += generate_headers()
	content += "\n"  # Blank line between headers and moves
	
	# Add moves
	content += generate_moves_section()
	
	# Add result if game is complete
	if result != "*" and result != "":
		content += " " + result
	
	return content

# Generates the PTN header section
func generate_headers() -> String:
	var headers = ""
	
	# Required headers
	headers += '[Site "%s"]\n' % site
	headers += '[Event "%s"]\n' % event
	headers += '[Date "%s"]\n' % date
	headers += '[Time "%s"]\n' % time
	headers += '[Player1 "%s"]\n' % player1
	headers += '[Player2 "%s"]\n' % player2
	headers += '[Result "%s"]\n' % result
	headers += '[Size "%d"]\n' % size
	
	# Optional headers (only include if set)
	if clock != "":
		headers += '[Clock "%s"]\n' % clock
	
	if round != "":
		headers += '[Round "%s"]\n' % round
	
	if rating1 != "":
		headers += '[Rating1 "%s"]\n' % rating1
	
	if rating2 != "":
		headers += '[Rating2 "%s"]\n' % rating2
	
	if komi != 0.0:
		headers += '[Komi "%.1f"]\n' % komi
	
	if flats > 0:
		headers += '[Flats "%d"]\n' % flats
	
	if caps > 0:
		headers += '[Caps "%d"]\n' % caps
	
	return headers

# Generates the moves section of the PTN
func generate_moves_section() -> String:
	var moves_text = ""
	var moves_per_line = 0
	
	for move in moves:
		var move_line = PTNNotation.format_move_line(
			move.move_number,
			move.white,
			move.black
		)
		
		moves_text += move_line
		moves_per_line += 1
		
		# Add space or newline after each move
		if moves_per_line >= 4:  # 4 moves per line for readability
			moves_text += "\n"
			moves_per_line = 0
		else:
			moves_text += " "
	
	# Handle incomplete move (white moved but black hasn't yet)
	if current_half_move != "":
		var incomplete_line = PTNNotation.format_move_line(
			current_move_number,
			current_half_move
		)
		moves_text += incomplete_line
	
	return moves_text.strip_suffix(" ").strip_suffix("\n")

# Gets the full move history as an array of strings
func get_move_history() -> Array[String]:
	var history: Array[String] = []
	
	for move in moves:
		history.append(move.white)
		if move.black != "":
			history.append(move.black)
	
	# Add incomplete move if present
	if current_half_move != "":
		history.append(current_half_move)
	
	return history

# Gets the move count (full moves, not half-moves)
func get_move_count() -> int:
	return moves.size()

# Gets the total number of plies (half-moves)
func get_ply_count() -> int:
	var count = moves.size() * 2  # Each complete move is 2 plies
	if current_half_move != "":
		count += 1  # Add incomplete white move
	# Subtract 1 if last move has no black component
	if moves.size() > 0 and moves[-1].black == "":
		count -= 1
	return count

# Clears all moves (keeps metadata)
func clear_moves():
	moves.clear()
	current_half_move = ""
	current_move_number = 1

# Resets everything including metadata
func reset():
	clear_moves()
	result = "*"
	# Reset to defaults
	site = "Tak Game"
	event = "Casual Game"
	player1 = "White"
	player2 = "Black"
	clock = ""
	round = ""
	rating1 = ""
	rating2 = ""
	komi = 0.0
	flats = 0
	caps = 0
	
	# Update date/time
	var datetime = Time.get_datetime_dict_from_system()
	date = "%04d.%02d.%02d" % [datetime.year, datetime.month, datetime.day]
	time = "%02d:%02d:%02d" % [datetime.hour, datetime.minute, datetime.second]

# Exports the game record to a file
func save_to_file(file_path: String) -> bool:
	var file = FileAccess.open(file_path, FileAccess.WRITE)
	if not file:
		push_error("Failed to open file for writing: " + file_path)
		return false
	
	file.store_string(generate_ptn_file_content())
	file.close()
	return true

# Creates a filename suggestion based on players and date
func get_suggested_filename() -> String:
	var clean_player1 = player1.replace(" ", "_").replace("/", "-")
	var clean_player2 = player2.replace(" ", "_").replace("/", "-")
	var date_part = date.replace(".", "")
	return "%s_vs_%s_%s.ptn" % [clean_player1, clean_player2, date_part]