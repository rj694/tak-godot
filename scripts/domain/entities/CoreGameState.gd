# Core Game State - Essential game state management only
# Focused single responsibility: core game flow, turns, phases, basic state
# No inventory, history, validation, or win detection - pure core state
class_name CoreGameState
extends RefCounted

# Game phases
enum GamePhase {
	OPENING,
	NORMAL,
	GAME_OVER
}

# End conditions
enum EndCondition {
	NONE,
	ROAD_WIN,
	FLAT_WIN
}

# Turn types
enum TurnType {
	NONE,
	PLACE,
	MOVE
}

# Core state variables
var board: Board
var current_player: Stone.Player = Stone.Player.WHITE
var turn_number: int = 1
var last_player: Stone.Player
var current_turn_type: TurnType = TurnType.NONE
var game_phase: GamePhase = GamePhase.OPENING
var end_condition: EndCondition = EndCondition.NONE
var winning_player: Stone.Player
var dragon_clause_triggered: bool = false

# Constructor
func _init(game_board: Board):
	board = game_board

# Basic state queries
func get_current_player() -> Stone.Player:
	return current_player

func get_opponent() -> Stone.Player:
	return Stone.Player.BLACK if current_player == Stone.Player.WHITE else Stone.Player.WHITE

func get_previous_player() -> Stone.Player:
	return last_player

func get_turn_number() -> int:
	return turn_number

func get_move_number() -> int:
	return ((turn_number - 1) / 2) + 1

func get_current_turn_type() -> TurnType:
	return current_turn_type

func get_game_phase() -> GamePhase:
	return game_phase

func get_end_condition() -> EndCondition:
	return end_condition

func get_winning_player() -> Stone.Player:
	return winning_player

func is_dragon_clause_triggered() -> bool:
	return dragon_clause_triggered

# Game phase queries
func is_opening_turn() -> bool:
	return game_phase == GamePhase.OPENING

func is_opening_phase() -> bool:
	return game_phase == GamePhase.OPENING

func is_normal_phase() -> bool:
	return game_phase == GamePhase.NORMAL

func is_game_over() -> bool:
	return game_phase == GamePhase.GAME_OVER

# Turn type management
func set_turn_type(type: TurnType):
	current_turn_type = type

func reset_turn_type():
	current_turn_type = TurnType.NONE

func has_turn_action() -> bool:
	return current_turn_type != TurnType.NONE

# Turn progression
func end_turn():
	# Store previous player
	last_player = current_player
	
	# Switch to next player
	current_player = get_opponent()
	
	# Increment turn counter
	turn_number += 1
	
	# Reset turn type for new turn
	current_turn_type = TurnType.NONE
	
	# Update game phase if needed
	update_game_phase()

func update_game_phase():
	# Opening phase: first 2 turns (move 1)
	if turn_number <= 2:
		game_phase = GamePhase.OPENING
	elif game_phase == GamePhase.OPENING:
		# Transition to normal phase after opening
		game_phase = GamePhase.NORMAL

# Game end management
func end_game(condition: EndCondition, winner: Stone.Player, dragon_clause: bool = false):
	end_condition = condition
	winning_player = winner
	dragon_clause_triggered = dragon_clause
	game_phase = GamePhase.GAME_OVER

# Opening phase logic
func get_placement_stone_owner() -> Stone.Player:
	# During opening phase, place opponent's stone
	if is_opening_turn():
		return get_opponent()
	return current_player

# Basic state information
func get_game_status() -> Dictionary:
	return {
		"current_player": current_player,
		"turn_number": turn_number,
		"move_number": get_move_number(),
		"game_phase": game_phase,
		"turn_type": current_turn_type,
		"is_game_over": is_game_over(),
		"end_condition": end_condition,
		"winning_player": winning_player if is_game_over() else null,
		"dragon_clause": dragon_clause_triggered
	}

# Carry limit calculation (depends on board size)
func get_carry_limit() -> int:
	return board.size

# Board size convenience method
func get_board_size() -> int:
	return board.size

# Reset to initial state (for game restart)
func reset_to_initial_state():
	current_player = Stone.Player.WHITE
	turn_number = 1
	last_player = Stone.Player.WHITE  # Will be set properly on first turn
	current_turn_type = TurnType.NONE
	game_phase = GamePhase.OPENING
	end_condition = EndCondition.NONE
	winning_player = Stone.Player.WHITE  # Will be set properly if game ends
	dragon_clause_triggered = false