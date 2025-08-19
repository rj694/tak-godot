# Observable wrapper for GameState that implements the Observer pattern
# Maintains a list of observers and notifies them of state changes
# Provides clean separation between game logic and visual/audio/network systems
class_name ObservableGameState
extends RefCounted

# Core game state
var game_state: GameState
var observers: Array[IGameStateObserver] = []
var is_notifying: bool = false
var pending_events: Array[IGameStateObserver.GameStateEvent] = []

# Performance tracking
var total_notifications_sent: int = 0
var total_observer_time_ms: float = 0.0

# Constructor
func _init(p_game_state: GameState):
	game_state = p_game_state

# Observer management

# Add an observer to the notification list
func add_observer(observer: IGameStateObserver) -> void:
	if not observer:
		return
	
	if observer in observers:
		print("ObservableGameState: Observer already registered")
		return
	
	observers.append(observer)
	
	# Sort by priority
	observers.sort_custom(func(a, b): return a.get_priority() < b.get_priority())
	
	print("ObservableGameState: Added observer %s (priority: %d)" % [observer.get_class(), observer.get_priority()])

# Remove an observer from the notification list
func remove_observer(observer: IGameStateObserver) -> void:
	if not observer:
		return
	
	var index = observers.find(observer)
	if index >= 0:
		observers.remove_at(index)
		observer.cleanup()
		print("ObservableGameState: Removed observer %s" % observer.get_class())

# Remove all observers
func clear_observers() -> void:
	for observer in observers:
		observer.cleanup()
	observers.clear()
	print("ObservableGameState: Cleared all observers")

# Get active observer count
func get_observer_count() -> int:
	var active_count = 0
	for observer in observers:
		if observer.is_active():
			active_count += 1
	return active_count

# Notification system

# Notify all observers of a game state change
func notify_observers(event: IGameStateObserver.GameStateEvent) -> void:
	# Queue events if already notifying (prevents recursive notifications)
	if is_notifying:
		pending_events.append(event)
		return
	
	is_notifying = true
	var start_time = Time.get_ticks_msec()
	
	# Notify each active observer
	var notified_count = 0
	for observer in observers:
		if observer.is_active():
			observer.on_game_state_changed(event)
			notified_count += 1
	
	total_notifications_sent += notified_count
	total_observer_time_ms += Time.get_ticks_msec() - start_time
	
	is_notifying = false
	
	# Process any pending events
	process_pending_events()

# Process events that were queued during notification
func process_pending_events() -> void:
	while not pending_events.is_empty() and not is_notifying:
		var event = pending_events.pop_front()
		notify_observers(event)

# Notify before move execution
func notify_before_move(move: Move) -> void:
	for observer in observers:
		if observer.is_active():
			observer.on_before_move(move)

# Notify after move execution
func notify_after_move(move: Move, result: Move.MoveResult) -> void:
	for observer in observers:
		if observer.is_active():
			observer.on_after_move(move, result)

# Observable game state methods (wrap GameState methods with notifications)

# Execute a move with observer notifications
func execute_move(move: Move) -> Move.MoveResult:
	if not move:
		return Move.MoveResult.VALIDATION_FAILED
	
	# Notify before move
	notify_before_move(move)
	
	# Execute the move
	var result = move.execute(game_state)
	
	# Notify after move
	notify_after_move(move, result)
	
	# Create appropriate event based on move type
	if result == Move.MoveResult.SUCCESS:
		var event_data: Dictionary = {}
		var event_type: IGameStateObserver.EventType = IGameStateObserver.EventType.MOVE_EXECUTED
		
		if move is PlacementMove:
			var placement = move as PlacementMove
			event_type = IGameStateObserver.EventType.STONE_PLACED
			event_data = IGameStateObserver.create_placement_event_data(
				placement.position,
				placement.stone_type
			)
		elif move is StackMovement:
			var movement = move as StackMovement
			event_type = IGameStateObserver.EventType.STACK_MOVED
			event_data = IGameStateObserver.create_movement_event_data(
				movement.source_position,
				movement.target_position,
				movement.stone_count,
				movement.movement_path
			)
		
		var event = IGameStateObserver.GameStateEvent.new(
			event_type,
			move.player,
			event_data
		)
		notify_observers(event)
	
	return result

# End turn with observer notification
func end_turn() -> void:
	var current_player = game_state.get_current_player()
	
	game_state.end_turn()
	
	# Notify turn ended
	var event = IGameStateObserver.GameStateEvent.new(
		IGameStateObserver.EventType.TURN_ENDED,
		current_player,
		{
			"turn_number": game_state.get_turn_number(),
			"next_player": game_state.get_current_player()
		}
	)
	notify_observers(event)
	
	# Check for phase change
	if game_state.get_phase() != game_state.phase:
		var phase_event = IGameStateObserver.GameStateEvent.new(
			IGameStateObserver.EventType.PHASE_CHANGED,
			game_state.get_current_player(),
			{
				"old_phase": game_state.phase,
				"new_phase": game_state.get_phase()
			}
		)
		notify_observers(phase_event)
	
	# Check for game end
	if game_state.is_game_over():
		var event_data = IGameStateObserver.create_game_end_event_data(
			game_state.get_winning_player(),
			game_state.get_end_condition()
		)
		event_data["game_state"] = game_state  # Add game_state for UI components
		
		var end_event = IGameStateObserver.GameStateEvent.new(
			IGameStateObserver.EventType.GAME_ENDED,
			game_state.get_winning_player(),
			event_data
		)
		notify_observers(end_event)

# Start new game with observer notification
func start_new_game(board_size: int = 5) -> void:
	# Create new board and game state
	var new_board = Board.new(board_size)
	game_state = GameState.new(new_board)
	
	# Notify game started
	var event = IGameStateObserver.GameStateEvent.new(
		IGameStateObserver.EventType.GAME_STARTED,
		Stone.Player.WHITE,
		{
			"board_size": board_size,
			"white_flats": game_state.white_flats,
			"white_capstones": game_state.white_capstones,
			"black_flats": game_state.black_flats,
			"black_capstones": game_state.black_capstones
		}
	)
	notify_observers(event)

# Reset game state with observer notification
func reset_game_state() -> void:
	var board_size = game_state.board.size
	start_new_game(board_size)
	
	# Notify state reset
	var event = IGameStateObserver.GameStateEvent.new(
		IGameStateObserver.EventType.STATE_RESET,
		Stone.Player.WHITE,
		{"board_size": board_size}
	)
	notify_observers(event)

# Direct game state access (for operations that don't need notifications)
func get_game_state() -> GameState:
	return game_state

# Delegated GameState methods (read-only, no notifications needed)
func get_current_player() -> Stone.Player:
	return game_state.get_current_player()

func get_turn_number() -> int:
	return game_state.get_turn_number()

func get_phase() -> GameState.GamePhase:
	return game_state.get_game_phase()

func is_game_over() -> bool:
	return game_state.is_game_over()

func get_winning_player() -> Stone.Player:
	return game_state.get_winning_player()

func get_end_condition() -> GameState.EndCondition:
	return game_state.get_end_condition()

func get_stone_count(player: Stone.Player, stone_type: Stone.Type) -> int:
	return game_state.get_stone_count(player, stone_type)

# Performance statistics
func get_observer_statistics() -> Dictionary:
	return {
		"observer_count": observers.size(),
		"active_observer_count": get_observer_count(),
		"total_notifications_sent": total_notifications_sent,
		"total_observer_time_ms": total_observer_time_ms,
		"average_notification_time_ms": total_observer_time_ms / max(1, total_notifications_sent)
	}

# Reset statistics
func reset_statistics() -> void:
	total_notifications_sent = 0
	total_observer_time_ms = 0.0

# Factory methods

# Create observable game state with board size
static func create(board_size: int = 5) -> ObservableGameState:
	var board = Board.new(board_size)
	var game_state = GameState.new(board)
	return ObservableGameState.new(game_state)

# Create from existing game state
static func wrap(game_state: GameState) -> ObservableGameState:
	return ObservableGameState.new(game_state)
