# Manages visual updates in response to game state changes
# Acts as a concrete observer and coordinates updates to all visual components
# Provides batching, queueing, and performance optimization for visual updates
class_name VisualUpdateManager
extends IGameStateObserver

# Visual update modes
enum UpdateMode {
	IMMEDIATE,      # Update visuals immediately
	BATCHED,        # Batch updates for performance
	QUEUED,         # Queue updates for controlled timing
	SELECTIVE       # Update only changed elements
}

# Update queue entry
class VisualUpdate extends RefCounted:
	var type: String
	var target: Node
	var data: Dictionary
	var priority: int
	
	func _init(p_type: String, p_target: Node, p_data: Dictionary = {}, p_priority: int = 0):
		type = p_type
		target = p_target
		data = p_data
		priority = p_priority

# Visual components
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve
var ui_service: UIService
var camera_controller: CameraController

# Update configuration
var update_mode: UpdateMode = UpdateMode.IMMEDIATE
var batch_interval_ms: float = 100.0
var max_updates_per_frame: int = 10

# Update state
var update_queue: Array[VisualUpdate] = []
var pending_batch: Array[VisualUpdate] = []
var last_batch_time: float = 0.0
var is_updating: bool = false

# Performance tracking
var updates_processed: int = 0
var total_update_time_ms: float = 0.0

# Constructor
func _init(p_board_visual: BoardVisual, p_white_reserve: StoneReserve, p_black_reserve: StoneReserve, p_ui_service: UIService = null, p_camera: CameraController = null):
	board_visual = p_board_visual
	white_reserve = p_white_reserve
	black_reserve = p_black_reserve
	ui_service = p_ui_service
	camera_controller = p_camera

# Observer interface implementation

func on_game_state_changed(event: GameStateEvent) -> void:
	match event.type:
		EventType.STONE_PLACED:
			handle_stone_placed(event)
		EventType.STACK_MOVED:
			handle_stack_moved(event)
		EventType.TURN_ENDED:
			handle_turn_ended(event)
		EventType.GAME_STARTED:
			handle_game_started(event)
		EventType.GAME_ENDED:
			handle_game_ended(event)
		EventType.INVENTORY_CHANGED:
			handle_inventory_changed(event)
		EventType.PHASE_CHANGED:
			handle_phase_changed(event)
		EventType.MOVE_EXECUTED:
			handle_move_executed(event)
		EventType.STATE_RESET:
			handle_state_reset(event)

func get_priority() -> int:
	return 50  # Medium priority - after game logic but before UI

# Event handlers

func handle_stone_placed(event: GameStateEvent) -> void:
	var position = event.data.get("position", Vector2i.ZERO)
	var stone_type = event.data.get("stone_type", Stone.Type.FLAT)
	
	# Queue board visual update
	queue_update(VisualUpdate.new(
		"board_square",
		board_visual,
		{
			"position": position,
			"action": "rebuild"
		},
		10  # High priority
	))
	
	# Queue reserve update
	var reserve = white_reserve if event.player == Stone.Player.WHITE else black_reserve
	queue_update(VisualUpdate.new(
		"reserve",
		reserve,
		{"action": "refresh"},
		5
	))
	
	# Process updates based on mode
	process_updates()

func handle_stack_moved(event: GameStateEvent) -> void:
	var source = event.data.get("source", Vector2i.ZERO)
	var target = event.data.get("target", Vector2i.ZERO)
	var path = event.data.get("path", [])
	
	# Queue updates for all affected positions
	var affected_positions = [source, target]
	if not path.is_empty():
		affected_positions.append_array(path)
	
	for pos in affected_positions:
		queue_update(VisualUpdate.new(
			"board_square",
			board_visual,
			{
				"position": pos,
				"action": "rebuild"
			},
			10
		))
	
	process_updates()

func handle_turn_ended(event: GameStateEvent) -> void:
	# Update UI if available
	if ui_service:
		queue_update(VisualUpdate.new(
			"ui",
			ui_service,
			{
				"action": "update_turn_display",
				"turn_number": event.data.get("turn_number", 0),
				"current_player": event.data.get("next_player", Stone.Player.WHITE)
			},
			1
		))
	
	# Update reserve visual states
	queue_update(VisualUpdate.new(
		"reserve_state",
		white_reserve,
		{"active": event.data.get("next_player") == Stone.Player.WHITE},
		5
	))
	
	queue_update(VisualUpdate.new(
		"reserve_state",
		black_reserve,
		{"active": event.data.get("next_player") == Stone.Player.BLACK},
		5
	))
	
	process_updates()

func handle_game_started(event: GameStateEvent) -> void:
	# Full visual reset
	queue_update(VisualUpdate.new(
		"full_reset",
		board_visual,
		event.data,
		20  # Highest priority
	))
	
	# Reset reserves
	queue_update(VisualUpdate.new(
		"reserve_reset",
		white_reserve,
		{
			"flats": event.data.get("white_flats", 0),
			"capstones": event.data.get("white_capstones", 0)
		},
		15
	))
	
	queue_update(VisualUpdate.new(
		"reserve_reset",
		black_reserve,
		{
			"flats": event.data.get("black_flats", 0),
			"capstones": event.data.get("black_capstones", 0)
		},
		15
	))
	
	process_updates()

func handle_game_ended(event: GameStateEvent) -> void:
	if ui_service:
		queue_update(VisualUpdate.new(
			"ui",
			ui_service,
			{
				"action": "show_game_over",
				"game_state": event.data.get("game_state"),
				"winner": event.data.get("winner"),
				"end_condition": event.data.get("end_condition")
			},
			20
		))
	
	process_updates()

func handle_inventory_changed(event: GameStateEvent) -> void:
	var player = event.player
	var reserve = white_reserve if player == Stone.Player.WHITE else black_reserve
	
	queue_update(VisualUpdate.new(
		"reserve",
		reserve,
		{"action": "refresh"},
		5
	))
	
	process_updates()

func handle_phase_changed(event: GameStateEvent) -> void:
	# Update reserves to reflect phase change
	queue_update(VisualUpdate.new(
		"reserve_phase",
		white_reserve,
		{"phase": event.data.get("new_phase")},
		5
	))
	
	queue_update(VisualUpdate.new(
		"reserve_phase",
		black_reserve,
		{"phase": event.data.get("new_phase")},
		5
	))
	
	process_updates()

func handle_move_executed(event: GameStateEvent) -> void:
	# Generic move handler - already handled by specific events
	pass

func handle_state_reset(event: GameStateEvent) -> void:
	# Full visual reset
	handle_game_started(event)

# Update processing

func queue_update(update: VisualUpdate) -> void:
	update_queue.append(update)
	
	# Sort by priority (higher priority first)
	update_queue.sort_custom(func(a, b): return a.priority > b.priority)

func process_updates() -> void:
	match update_mode:
		UpdateMode.IMMEDIATE:
			process_immediate_updates()
		UpdateMode.BATCHED:
			process_batched_updates()
		UpdateMode.QUEUED:
			process_queued_updates()
		UpdateMode.SELECTIVE:
			process_selective_updates()

func process_immediate_updates() -> void:
	if is_updating:
		return
	
	is_updating = true
	var start_time = Time.get_ticks_msec()
	
	while not update_queue.is_empty():
		var update = update_queue.pop_front()
		execute_update(update)
		updates_processed += 1
	
	total_update_time_ms += Time.get_ticks_msec() - start_time
	is_updating = false

func process_batched_updates() -> void:
	# Add to pending batch
	pending_batch.append_array(update_queue)
	update_queue.clear()
	
	# Check if batch interval has passed
	var current_time = Time.get_ticks_msec()
	if current_time - last_batch_time >= batch_interval_ms:
		execute_batch()
		last_batch_time = current_time

func process_queued_updates() -> void:
	if is_updating:
		return
	
	is_updating = true
	var start_time = Time.get_ticks_msec()
	var updates_this_frame = 0
	
	# Process limited updates per frame
	while not update_queue.is_empty() and updates_this_frame < max_updates_per_frame:
		var update = update_queue.pop_front()
		execute_update(update)
		updates_processed += 1
		updates_this_frame += 1
	
	total_update_time_ms += Time.get_ticks_msec() - start_time
	is_updating = false

func process_selective_updates() -> void:
	# Merge similar updates before processing
	var merged_updates = merge_similar_updates(update_queue)
	update_queue.clear()
	
	is_updating = true
	var start_time = Time.get_ticks_msec()
	
	for update in merged_updates:
		execute_update(update)
		updates_processed += 1
	
	total_update_time_ms += Time.get_ticks_msec() - start_time
	is_updating = false

func execute_batch() -> void:
	if pending_batch.is_empty():
		return
	
	is_updating = true
	var start_time = Time.get_ticks_msec()
	
	# Merge similar updates in batch
	var merged = merge_similar_updates(pending_batch)
	
	for update in merged:
		execute_update(update)
		updates_processed += 1
	
	pending_batch.clear()
	total_update_time_ms += Time.get_ticks_msec() - start_time
	is_updating = false

func execute_update(update: VisualUpdate) -> void:
	if not update.target:
		return
	
	match update.type:
		"board_square":
			execute_board_square_update(update)
		"reserve":
			execute_reserve_update(update)
		"reserve_state":
			execute_reserve_state_update(update)
		"reserve_reset":
			execute_reserve_reset_update(update)
		"reserve_phase":
			execute_reserve_phase_update(update)
		"ui":
			execute_ui_update(update)
		"full_reset":
			execute_full_reset(update)

func execute_board_square_update(update: VisualUpdate) -> void:
	var position = update.data.get("position", Vector2i.ZERO)
	var action = update.data.get("action", "rebuild")
	
	if board_visual:
		var square_visual = board_visual.get_square_visual(position.x, position.y)
		if square_visual and action == "rebuild":
			square_visual.rebuild_visuals_from_board_data()

func execute_reserve_update(update: VisualUpdate) -> void:
	var reserve = update.target as StoneReserve
	if reserve:
		reserve.refresh_visual_state()

func execute_reserve_state_update(update: VisualUpdate) -> void:
	var reserve = update.target as StoneReserve
	if reserve:
		var active = update.data.get("active", false)
		reserve.set_active_state(active)

func execute_reserve_reset_update(update: VisualUpdate) -> void:
	var reserve = update.target as StoneReserve
	if reserve:
		# Reserve visual reset logic
		reserve.refresh_visual_state()

func execute_reserve_phase_update(update: VisualUpdate) -> void:
	var reserve = update.target as StoneReserve
	if reserve:
		# Update reserve based on phase
		reserve.refresh_visual_state()

func execute_ui_update(update: VisualUpdate) -> void:
	if not ui_service:
		return
	
	var action = update.data.get("action", "")
	match action:
		"update_turn_display":
			ui_service.update_turn_display(
				update.data.get("turn_number", 0),
				update.data.get("current_player", Stone.Player.WHITE)
			)
		"show_game_over":
			var game_state = update.data.get("game_state")
			if game_state:
				ui_service.show_game_over(game_state)

func execute_full_reset(update: VisualUpdate) -> void:
	if board_visual:
		# Rebuild entire board visual
		board_visual.rebuild_all_visuals()

# Update optimization

func merge_similar_updates(updates: Array[VisualUpdate]) -> Array[VisualUpdate]:
	var merged: Array[VisualUpdate] = []
	var seen_keys: Dictionary = {}
	
	# Merge updates for the same target and type
	for update in updates:
		var key = "%s_%s" % [update.type, update.target.get_instance_id() if update.target else "null"]
		
		if seen_keys.has(key):
			# Merge data
			var existing = merged[seen_keys[key]]
			for k in update.data:
				existing.data[k] = update.data[k]
		else:
			seen_keys[key] = merged.size()
			merged.append(update)
	
	return merged

# Configuration methods

func set_update_mode(mode: UpdateMode) -> void:
	update_mode = mode
	print("VisualUpdateManager: Update mode set to %s" % UpdateMode.keys()[mode])

func set_batch_interval(interval_ms: float) -> void:
	batch_interval_ms = max(16.0, interval_ms)  # Minimum 16ms (60 FPS)

func set_max_updates_per_frame(max_updates: int) -> void:
	max_updates_per_frame = max(1, max_updates)

# Force immediate processing of all pending updates
func flush_updates() -> void:
	var original_mode = update_mode
	update_mode = UpdateMode.IMMEDIATE
	
	# Process queue
	process_updates()
	
	# Process batch if any
	if not pending_batch.is_empty():
		execute_batch()
	
	update_mode = original_mode

# Statistics
func get_statistics() -> Dictionary:
	return {
		"update_mode": UpdateMode.keys()[update_mode],
		"updates_processed": updates_processed,
		"total_update_time_ms": total_update_time_ms,
		"average_update_time_ms": total_update_time_ms / max(1, updates_processed),
		"pending_updates": update_queue.size(),
		"pending_batch": pending_batch.size()
	}

func reset_statistics() -> void:
	updates_processed = 0
	total_update_time_ms = 0.0

# Cleanup
func cleanup() -> void:
	update_queue.clear()
	pending_batch.clear()
	is_updating = false

# Factory methods

static func create_immediate(board_visual: BoardVisual, white_reserve: StoneReserve, black_reserve: StoneReserve, ui_service: UIService = null) -> VisualUpdateManager:
	var manager = VisualUpdateManager.new(board_visual, white_reserve, black_reserve, ui_service)
	manager.set_update_mode(UpdateMode.IMMEDIATE)
	return manager

static func create_batched(board_visual: BoardVisual, white_reserve: StoneReserve, black_reserve: StoneReserve, batch_interval: float = 100.0) -> VisualUpdateManager:
	var manager = VisualUpdateManager.new(board_visual, white_reserve, black_reserve)
	manager.set_update_mode(UpdateMode.BATCHED)
	manager.set_batch_interval(batch_interval)
	return manager

static func create_optimized(board_visual: BoardVisual, white_reserve: StoneReserve, black_reserve: StoneReserve) -> VisualUpdateManager:
	var manager = VisualUpdateManager.new(board_visual, white_reserve, black_reserve)
	manager.set_update_mode(UpdateMode.SELECTIVE)
	return manager
