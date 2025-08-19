# Portable Tak Notation (PTN) utility class for move notation conversion
# Handles conversion between game moves and standard PTN format
# Reference: https://ustak.org/portable-tak-notation/
class_name PTNNotation
extends RefCounted

# Direction mapping from Vector2i to PTN symbols
const DIRECTION_TO_PTN = {
	Vector2i(0, -1): "-",  # North (down in rank)
	Vector2i(0, 1): "+",   # South (up in rank)
	Vector2i(-1, 0): "<",  # West (left)
	Vector2i(1, 0): ">"    # East (right)
}

# Convert a placement move to PTN notation
# Format: [Stone][Square] where Stone is optional for flats
# Examples: "a1" (flat), "Sa1" (standing), "Ca1" (capstone)
static func placement_to_ptn(position: Vector2i, stone_type: Stone.Type) -> String:
	var square = Board.coordinate_to_alphanumeric(position.x, position.y).to_lower()
	
	match stone_type:
		Stone.Type.FLAT:
			return square  # No prefix for flat stones
		Stone.Type.STANDING:
			return "S" + square
		Stone.Type.CAPSTONE:
			return "C" + square
		_:
			push_error("Unknown stone type for PTN conversion")
			return square

# Convert a stack movement to PTN notation
# Format: [Count][Square][Direction][Drops][Stone]
# Count is omitted if 1, drops omitted if all stones on adjacent square
# Examples: "a1>", "3b2+111", "5e4<23"
static func movement_to_ptn(source_pos: Vector2i, path: Array[Vector2i], distribution: Array[int]) -> String:
	if path.is_empty():
		push_error("Cannot convert empty movement path to PTN")
		return ""
	
	# Calculate total stones being moved
	var total_stones = 0
	for count in distribution:
		total_stones += count
	
	# Get source square
	var source_square = Board.coordinate_to_alphanumeric(source_pos.x, source_pos.y).to_lower()
	
	# Calculate direction from first move
	var direction_vector = path[0] - source_pos
	var direction_symbol = DIRECTION_TO_PTN.get(direction_vector, "?")
	
	if direction_symbol == "?":
		push_error("Invalid movement direction: %s" % direction_vector)
		return ""
	
	# Build PTN string
	var ptn = ""
	
	# Add count if more than 1 stone
	if total_stones > 1:
		ptn += str(total_stones)
	
	# Add source square
	ptn += source_square
	
	# Add direction
	ptn += direction_symbol
	
	# Add drop counts if not a simple adjacent move
	if path.size() > 1 or (path.size() == 1 and distribution[0] != total_stones):
		# Build drop string
		var drops = ""
		for count in distribution:
			drops += str(count)
		ptn += drops
	
	return ptn

# Convert a complete game move (placement or movement) to PTN
static func move_to_ptn(move: Move) -> String:
	if not move:
		return ""
	
	match move.move_type:
		Move.MoveType.PLACEMENT:
			var placement_move = move as PlacementMove
			if placement_move:
				return placement_to_ptn(placement_move.position, placement_move.stone_type)
			else:
				push_error("Invalid placement move for PTN conversion")
				return ""
		
		Move.MoveType.MOVEMENT:
			var stack_movement = move as StackMovement
			if stack_movement:
				return movement_to_ptn(
					stack_movement.source_position,
					stack_movement.movement_path,
					stack_movement.stone_distribution
				)
			else:
				push_error("Invalid stack movement for PTN conversion")
				return ""
		
		_:
			push_error("Unknown move type for PTN conversion")
			return ""

# Format a move number line with both player moves
# Format: "1. a6 f6" or "2. d4 c4"
static func format_move_line(move_number: int, white_move: String, black_move: String = "") -> String:
	var line = "%d. %s" % [move_number, white_move]
	if black_move != "":
		line += " " + black_move
	return line

# Convert game result to PTN result notation
static func result_to_ptn(end_condition: GameState.EndCondition, winning_player: Stone.Player) -> String:
	match end_condition:
		GameState.EndCondition.ROAD_WIN:
			if winning_player == Stone.Player.WHITE:
				return "R-0"
			else:
				return "0-R"
		
		GameState.EndCondition.FLAT_WIN:
			if winning_player == Stone.Player.WHITE:
				return "F-0"
			else:
				return "0-F"
		
		GameState.EndCondition.NONE:
			# Game still in progress or resigned/timeout
			if winning_player == Stone.Player.WHITE:
				return "1-0"
			elif winning_player == Stone.Player.BLACK:
				return "0-1"
			else:
				return "1/2-1/2"  # Draw
		
		_:
			return "?"

# Validate PTN notation string (basic validation)
static func is_valid_ptn(ptn_string: String) -> bool:
	if ptn_string.is_empty():
		return false
	
	# Basic pattern matching for placement and movement
	# Placement: optional stone type (S/C) + letter + number
	var placement_pattern = RegEx.new()
	placement_pattern.compile("^[SC]?[a-h][1-8]$")
	
	# Movement: optional count + square + direction + optional drops
	var movement_pattern = RegEx.new()
	movement_pattern.compile("^[1-8]?[a-h][1-8][<>+-][1-8]*$")
	
	return placement_pattern.search(ptn_string) != null or movement_pattern.search(ptn_string) != null

# Helper to parse board size from PTN headers
static func parse_board_size(ptn_content: String) -> int:
	var size_pattern = RegEx.new()
	size_pattern.compile("\\[Size \"(\\d+)\"\\]")
	var match = size_pattern.search(ptn_content)
	
	if match:
		return int(match.get_string(1))
	
	return 5  # Default to 5x5 if not specified
