# Observer interface for game state changes
# Implements the Observer pattern to decouple game logic from visual updates
# Allows multiple observers to react to game state changes independently
class_name IGameStateObserver
extends RefCounted

# Game state change event types
enum EventType {
	STONE_PLACED,        # Stone placed on board
	STACK_MOVED,         # Stack movement completed
	TURN_ENDED,          # Turn has ended
	GAME_STARTED,        # New game started
	GAME_ENDED,          # Game has ended
	INVENTORY_CHANGED,   # Stone inventory changed
	PHASE_CHANGED,       # Game phase changed
	MOVE_EXECUTED,       # Any move executed
	MOVE_UNDONE,         # Move was undone
	STATE_RESET          # Game state reset
}

# Event data structure
class GameStateEvent extends RefCounted:
	var type: EventType
	var player: Stone.Player
	var data: Dictionary
	var timestamp: float
	
	func _init(p_type: EventType, p_player: Stone.Player, p_data: Dictionary = {}):
		type = p_type
		player = p_player
		data = p_data
		timestamp = Time.get_ticks_msec()
	
	func get_event_name() -> String:
		return EventType.keys()[type]

# Observer interface methods (must be implemented by concrete observers)

# Called when any game state change occurs
func on_game_state_changed(event: GameStateEvent) -> void:
	push_error("IGameStateObserver.on_game_state_changed() must be implemented by subclass")

# Called before a move is executed (can be used for validation)
func on_before_move(move: Move) -> void:
	# Optional - default implementation does nothing
	pass

# Called after a move is executed successfully
func on_after_move(move: Move, result: Move.MoveResult) -> void:
	# Optional - default implementation does nothing
	pass

# Priority for observer execution order (lower = earlier)
func get_priority() -> int:
	return 100  # Default priority

# Whether this observer should receive events
func is_active() -> bool:
	return true

# Cleanup when observer is removed
func cleanup() -> void:
	# Optional - default implementation does nothing
	pass

# Utility methods for common event patterns

# Helper to create placement event data
static func create_placement_event_data(position: Vector2i, stone_type: Stone.Type) -> Dictionary:
	return {
		"position": position,
		"stone_type": stone_type,
		"event_subtype": "placement"
	}

# Helper to create movement event data
static func create_movement_event_data(source: Vector2i, target: Vector2i, stone_count: int, path: Array[Vector2i] = []) -> Dictionary:
	return {
		"source": source,
		"target": target,
		"stone_count": stone_count,
		"path": path,
		"event_subtype": "movement"
	}

# Helper to create inventory change event data
static func create_inventory_event_data(stone_type: Stone.Type, old_count: int, new_count: int) -> Dictionary:
	return {
		"stone_type": stone_type,
		"old_count": old_count,
		"new_count": new_count,
		"change": new_count - old_count
	}

# Helper to create game end event data
static func create_game_end_event_data(winner: Stone.Player, end_condition: GameState.EndCondition) -> Dictionary:
	return {
		"winner": winner,
		"end_condition": end_condition,
		"final_turn": -1  # To be filled by game state
	}