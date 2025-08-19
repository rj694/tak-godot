# Event Bus - Centralized event dispatcher for decoupled communication
# Enables loose coupling between components with type-safe events
class_name EventBus
extends RefCounted

# Event subscription information
class EventSubscription:
	var event_name: String
	var callback: Callable
	var priority: int
	var once: bool  # Subscribe only once
	
	func _init(p_event_name: String, p_callback: Callable, p_priority: int = 0, p_once: bool = false):
		event_name = p_event_name
		callback = p_callback
		priority = p_priority
		once = p_once

# Event data wrapper
class EventData:
	var event_name: String
	var payload: Dictionary
	var timestamp: float
	var source: Variant
	var cancelled: bool = false
	
	func _init(p_event_name: String, p_payload: Dictionary = {}, p_source: Variant = null):
		event_name = p_event_name
		payload = p_payload
		timestamp = Time.get_ticks_msec() / 1000.0
		source = p_source
	
	func cancel():
		cancelled = true
	
	func is_cancelled() -> bool:
		return cancelled

# Subscribers storage: event_name -> Array[EventSubscription]
var _subscribers: Dictionary = {}
var _global_subscribers: Array[EventSubscription] = []  # Listen to all events

# Event queue for deferred execution
var _event_queue: Array[EventData] = []
var _processing_queue: bool = false

# Statistics
var _event_count: Dictionary = {}  # event_name -> count
var _total_events: int = 0

# Subscribe to specific event
func subscribe(event_name: String, callback: Callable, priority: int = 0) -> EventSubscription:
	var subscription = EventSubscription.new(event_name, callback, priority)
	
	if not _subscribers.has(event_name):
		_subscribers[event_name] = []
	
	_subscribers[event_name].append(subscription)
	_sort_subscribers(event_name)
	
	return subscription

# Subscribe to event only once
func subscribe_once(event_name: String, callback: Callable, priority: int = 0) -> EventSubscription:
	var subscription = EventSubscription.new(event_name, callback, priority, true)
	
	if not _subscribers.has(event_name):
		_subscribers[event_name] = []
	
	_subscribers[event_name].append(subscription)
	_sort_subscribers(event_name)
	
	return subscription

# Subscribe to all events (global listener)
func subscribe_global(callback: Callable, priority: int = 0) -> EventSubscription:
	var subscription = EventSubscription.new("*", callback, priority)
	_global_subscribers.append(subscription)
	_sort_global_subscribers()
	return subscription

# Unsubscribe from event
func unsubscribe(subscription: EventSubscription):
	if subscription.event_name == "*":
		_global_subscribers.erase(subscription)
	elif _subscribers.has(subscription.event_name):
		_subscribers[subscription.event_name].erase(subscription)

# Unsubscribe all callbacks for an event
func unsubscribe_all(event_name: String):
	if _subscribers.has(event_name):
		_subscribers[event_name].clear()

# Unsubscribe all global listeners
func unsubscribe_all_global():
	_global_subscribers.clear()

# Emit event immediately
func emit_event(event_name: String, payload: Dictionary = {}, source: Variant = null):
	var event_data = EventData.new(event_name, payload, source)
	_process_event(event_data)

# Emit event with deferred processing
func emit_deferred(event_name: String, payload: Dictionary = {}, source: Variant = null):
	var event_data = EventData.new(event_name, payload, source)
	_event_queue.append(event_data)

# Process queued events
func process_queue():
	if _processing_queue:
		return  # Prevent recursive processing
	
	_processing_queue = true
	
	while not _event_queue.is_empty():
		var event_data = _event_queue.pop_front()
		_process_event(event_data)
	
	_processing_queue = false

# Check if there are pending events
func has_pending_events() -> bool:
	return not _event_queue.is_empty()

# Get event statistics
func get_statistics() -> Dictionary:
	return {
		"total_events": _total_events,
		"event_counts": _event_count.duplicate(),
		"subscriber_counts": _get_subscriber_counts(),
		"pending_events": _event_queue.size(),
		"global_subscribers": _global_subscribers.size()
	}

# Clear all subscribers and statistics
func clear():
	_subscribers.clear()
	_global_subscribers.clear()
	_event_queue.clear()
	_event_count.clear()
	_total_events = 0

# Process single event
func _process_event(event_data: EventData):
	# Update statistics
	_total_events += 1
	if not _event_count.has(event_data.event_name):
		_event_count[event_data.event_name] = 0
	_event_count[event_data.event_name] += 1
	
	# Process global subscribers first
	for subscription in _global_subscribers:
		if event_data.is_cancelled():
			break
		_call_subscriber(subscription, event_data)
	
	# Process specific event subscribers
	if _subscribers.has(event_data.event_name):
		var subscribers = _subscribers[event_data.event_name].duplicate()  # Avoid modification during iteration
		
		for subscription in subscribers:
			if event_data.is_cancelled():
				break
			
			_call_subscriber(subscription, event_data)
			
			# Remove one-time subscribers
			if subscription.once:
				_subscribers[event_data.event_name].erase(subscription)

# Call individual subscriber
func _call_subscriber(subscription: EventSubscription, event_data: EventData):
	try:
		if subscription.callback.get_argument_count() == 0:
			subscription.callback.call()
		elif subscription.callback.get_argument_count() == 1:
			subscription.callback.call(event_data)
		else:
			subscription.callback.call(event_data.event_name, event_data.payload, event_data)
	except:
		push_error("Error calling event subscriber for '%s': %s" % [event_data.event_name, str(subscription.callback)])

# Sort subscribers by priority (higher priority first)
func _sort_subscribers(event_name: String):
	if _subscribers.has(event_name):
		_subscribers[event_name].sort_custom(func(a: EventSubscription, b: EventSubscription): return a.priority > b.priority)

func _sort_global_subscribers():
	_global_subscribers.sort_custom(func(a: EventSubscription, b: EventSubscription): return a.priority > b.priority)

# Get subscriber counts for statistics
func _get_subscriber_counts() -> Dictionary:
	var counts: Dictionary = {}
	for event_name in _subscribers.keys():
		counts[event_name] = _subscribers[event_name].size()
	return counts

# Global event bus instance
static var _global_instance: EventBus = null

# Get global event bus
static func get_global() -> EventBus:
	if _global_instance == null:
		_global_instance = EventBus.new()
	return _global_instance

# Set global event bus (useful for testing)
static func set_global(event_bus: EventBus):
	_global_instance = event_bus

# Clear global event bus
static func clear_global():
	if _global_instance:
		_global_instance.clear()
	_global_instance = null

# Convenience methods for global event bus
static func emit_global(event_name: String, payload: Dictionary = {}, source: Variant = null):
	get_global().emit_event(event_name, payload, source)

static func subscribe_global_event(event_name: String, callback: Callable, priority: int = 0) -> EventSubscription:
	return get_global().subscribe(event_name, callback, priority)

# Exception for event handling errors
class EventException extends TakException:
	func _init(message: String, context: Dictionary = {}):
		super(ErrorCode.SYSTEM, message, context)

# Predefined game events for type safety
class GameEvents:
	const GAME_STARTED = "game_started"
	const GAME_ENDED = "game_ended"
	const TURN_STARTED = "turn_started"
	const TURN_ENDED = "turn_ended"
	const MOVE_EXECUTED = "move_executed"
	const MOVE_FAILED = "move_failed"
	const STONE_PLACED = "stone_placed"
	const STACK_MOVED = "stack_moved"
	const BOARD_UPDATED = "board_updated"
	const STATE_CHANGED = "state_changed"
	const ROAD_FORMED = "road_formed"
	const GAME_WON = "game_won"
	const ERROR_OCCURRED = "error_occurred"
	const UI_ACTION = "ui_action"
	const SOUND_REQUESTED = "sound_requested"
	const ANIMATION_REQUESTED = "animation_requested"

# Event payload builders for common events
class EventPayloads:
	static func move_executed(move: Move, player: Stone.Player) -> Dictionary:
		return {
			"move": move,
			"player": player,
			"move_type": move.get_class(),
			"timestamp": Time.get_ticks_msec()
		}
	
	static func game_state_changed(old_state: String, new_state: String) -> Dictionary:
		return {
			"old_state": old_state,
			"new_state": new_state,
			"timestamp": Time.get_ticks_msec()
		}
	
	static func error_occurred(error: TakException) -> Dictionary:
		return {
			"error": error,
			"error_code": error.error_code,
			"error_message": error.message,
			"error_category": error.category,
			"timestamp": Time.get_ticks_msec()
		}