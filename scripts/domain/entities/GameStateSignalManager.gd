# Game State Signal Manager - Godot-native replacement for ObservableGameState
# Uses native Godot signals instead of custom observer pattern
# Provides event broadcasting for game state changes with better performance
class_name GameStateSignalManager
extends RefCounted

# Core game state reference
var game_state: GameState

# Godot signals for game state events (replacing observer pattern)
signal move_executed(move: Move, result: Move.MoveResult)
signal turn_ended(player: Stone.Player, turn_number: int)
signal game_over(winner: Stone.Player, end_condition: GameState.EndCondition)
signal stone_placed(player: Stone.Player, stone_type: Stone.Type, position: Vector2i)
signal stack_moved(from_position: Vector2i, to_position: Vector2i, stones_moved: int)
signal game_phase_changed(new_phase: String)
signal board_state_changed()
signal inventory_changed(player: Stone.Player, flats: int, capstones: int)
signal tak_detected(threatening_player: Stone.Player)
signal game_restarted()

# Performance tracking (simplified from observer pattern)
var signals_emitted: int = 0
var connected_listeners: int = 0

# Constructor
func _init(p_game_state: GameState):
	game_state = p_game_state
	
	# Connect to game state internal events if they exist
	# This provides automatic signal forwarding for core game events

# Execute move with automatic signal emission
func execute_move(move: Move) -> Move.MoveResult:
	if not game_state:
		return Move.MoveResult.EXECUTION_FAILED
	
	var result = game_state.execute_move(move)
	
	if result == Move.MoveResult.SUCCESS:
		# Emit move executed signal
		move_executed.emit(move, result)
		signals_emitted += 1
		
		# Emit specific signals based on move type
		if move is PlacementMove:
			var placement = move as PlacementMove
			stone_placed.emit(placement.player, placement.stone_type, placement.position)
		elif move is StackMovement:
			var stack_move = move as StackMovement
			# Calculate destination from source + direction + drops
			var destination = calculate_stack_destination(stack_move)
			stack_moved.emit(stack_move.source, destination, stack_move.get_total_stones_dropped())
		
		# Emit board state changed
		board_state_changed.emit()
		signals_emitted += 1
		
		# Check for inventory changes
		var current_player = game_state.get_current_player()
		var inventory = game_state.get_inventory(current_player)
		inventory_changed.emit(current_player, inventory.flats, inventory.capstones)
		signals_emitted += 1
		
		# Check for game over
		if game_state.is_game_over():
			var winner = game_state.get_winner()
			var end_condition = game_state.get_end_condition()
			game_over.emit(winner, end_condition)
		elif should_check_for_tak():
			# Simple TAK detection - could be enhanced
			check_and_emit_tak_signals()
	
	return result

# End turn with automatic signal emission
func end_turn():
	if not game_state:
		return
	
	var ending_player = game_state.get_current_player()
	var turn_number = game_state.get_turn_number()
	
	game_state.end_turn()
	
	# Emit turn ended signal
	turn_ended.emit(ending_player, turn_number)
	signals_emitted += 1
	
	# Emit phase change if needed
	if game_state.is_opening_turn() != was_opening_turn():
		var phase = "opening" if game_state.is_opening_turn() else "normal"
		game_phase_changed.emit(phase)
		signals_emitted += 1

# Restart game with signal emission
func restart_game():
	if not game_state:
		return
	
	game_state.reset()
	game_restarted.emit()
	signals_emitted += 1
	
	# Reset performance tracking
	signals_emitted = 0

# Get current game state (delegate to wrapped state)
func get_game_state() -> GameState:
	return game_state

# Check if specific listeners are connected (for performance monitoring)
func get_connection_count(signal_name: String) -> int:
	match signal_name:
		"move_executed":
			return move_executed.get_connections().size()
		"turn_ended":
			return turn_ended.get_connections().size()
		"game_over":
			return game_over.get_connections().size()
		"board_state_changed":
			return board_state_changed.get_connections().size()
		_:
			return 0

# Get total connected listeners across all signals
func get_total_connections() -> int:
	var total = 0
	total += move_executed.get_connections().size()
	total += turn_ended.get_connections().size()
	total += game_over.get_connections().size()
	total += stone_placed.get_connections().size()
	total += stack_moved.get_connections().size()
	total += game_phase_changed.get_connections().size()
	total += board_state_changed.get_connections().size()
	total += inventory_changed.get_connections().size()
	total += tak_detected.get_connections().size()
	total += game_restarted.get_connections().size()
	return total

# Performance statistics (simplified from observer pattern)
func get_performance_stats() -> Dictionary:
	return {
		"signals_emitted": signals_emitted,
		"total_connections": get_total_connections(),
		"average_connections_per_signal": float(get_total_connections()) / 10.0,  # 10 signals
		"game_state_valid": game_state != null
	}

# Helper methods for signal logic

# Calculate where a stack movement ends up
func calculate_stack_destination(stack_move: StackMovement) -> Vector2i:
	var destination = stack_move.source
	var drops = stack_move.drops
	
	for drop_count in drops:
		destination += stack_move.direction
	
	return destination

# Simple check for if we should check TAK conditions  
func should_check_for_tak() -> bool:
	# Only check TAK in normal game phase, not opening
	return not game_state.is_opening_turn()

# Check for TAK conditions and emit signals
func check_and_emit_tak_signals():
	# Simplified TAK detection - check if any player is threatening to win
	for player in [Stone.Player.WHITE, Stone.Player.BLACK]:
		if is_player_threatening_win(player):
			tak_detected.emit(player)
			signals_emitted += 1

# Simplified TAK detection (placeholder for full implementation)
func is_player_threatening_win(player: Stone.Player) -> bool:
	# This would contain proper TAK detection logic
	# For now, just check edge control as a heuristic
	var board = game_state.board
	var controlled_edges = 0
	
	# Check if player controls multiple edges (simple heuristic)
	for edge in [0, board.size - 1]:  # North and south edges
		for x in range(board.size):
			var square = board.get_square(x, edge)
			if square and not square.is_empty():
				var top_stone = square.get_top_stone()
				if top_stone.player == player and top_stone.type != Stone.Type.STANDING:
					controlled_edges += 1
					break
	
	return controlled_edges >= 2

# Track if previous turn was opening (for phase change detection)
var _previous_opening_state: bool = true

func was_opening_turn() -> bool:
	return _previous_opening_state

# Delegation methods to wrapped game state (maintaining interface compatibility)

func get_current_player() -> Stone.Player:
	return game_state.get_current_player() if game_state else Stone.Player.WHITE

func get_turn_number() -> int:
	return game_state.get_turn_number() if game_state else 0

func is_opening_turn() -> bool:
	return game_state.is_opening_turn() if game_state else true

func is_game_over() -> bool:
	return game_state.is_game_over() if game_state else false

func get_winner() -> Stone.Player:
	return game_state.get_winner() if game_state else Stone.Player.WHITE

func get_end_condition() -> GameState.EndCondition:
	return game_state.get_end_condition() if game_state else GameState.EndCondition.NONE

func get_inventory(player: Stone.Player) -> GameState.PlayerInventory:
	return game_state.get_inventory(player) if game_state else GameState.PlayerInventory.new()

func validate_placement(stone_type: Stone.Type, position: Vector2i) -> String:
	return game_state.validate_placement(stone_type, position) if game_state else "No game state"

func reset():
	if game_state:
		game_state.reset()
	restart_game()

# Factory method for easy creation
static func create_for_game_state(game_state: GameState) -> GameStateSignalManager:
	return GameStateSignalManager.new(game_state)