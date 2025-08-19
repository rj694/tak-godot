# GameStateHistory - Manages the collection of game state snapshots for history tracking
# Provides efficient storage, retrieval, and serialization of game history
# Supports future rewind/replay functionality with memory optimization
class_name GameStateHistory
extends RefCounted

# History storage
var snapshots: Array[GameStateSnapshot] = []
var max_snapshots: int = -1  # -1 = unlimited, positive = max count

# Memory optimization settings
var enable_compression: bool = false  # Future: delta compression between snapshots
var full_snapshot_interval: int = 10  # Store full snapshot every N turns

# Quick access cache
var turn_to_index: Dictionary = {}  # Maps turn number to snapshot index
var latest_snapshot: GameStateSnapshot = null

# Statistics
var total_memory_usage: int = 0
var snapshot_count: int = 0

# Constructor
func _init(p_max_snapshots: int = -1):
	max_snapshots = p_max_snapshots

# Add a new snapshot to the history
func add_snapshot(snapshot: GameStateSnapshot):
	# Check if we need to remove old snapshots (memory management)
	if max_snapshots > 0 and snapshots.size() >= max_snapshots:
		_remove_oldest_snapshot()
	
	# Add the snapshot
	var index = snapshots.size()
	snapshots.append(snapshot)
	turn_to_index[snapshot.turn_number] = index
	latest_snapshot = snapshot
	
	# Update statistics
	snapshot_count = snapshots.size()
	total_memory_usage += snapshot.get_memory_size()

# Create and add a snapshot from the current game state
# The reason parameter indicates why this snapshot was taken (e.g., "initial", "turn_end", "manual")
func record_game_state(game_state: GameState, reason: String = "turn_end"):
	var snapshot = GameStateSnapshot.create_from_game_state(game_state, reason)
	add_snapshot(snapshot)

# Get a snapshot by turn number
func get_snapshot_by_turn(turn_number: int) -> GameStateSnapshot:
	if turn_number in turn_to_index:
		var index = turn_to_index[turn_number]
		if index >= 0 and index < snapshots.size():
			return snapshots[index]
	return null

# Get the latest snapshot
func get_latest_snapshot() -> GameStateSnapshot:
	return latest_snapshot

# Get a range of snapshots
func get_snapshots_range(from_turn: int, to_turn: int) -> Array[GameStateSnapshot]:
	var result: Array[GameStateSnapshot] = []
	
	for snapshot in snapshots:
		if snapshot.turn_number >= from_turn and snapshot.turn_number <= to_turn:
			result.append(snapshot)
	
	return result

# Get all snapshots
func get_all_snapshots() -> Array[GameStateSnapshot]:
	return snapshots.duplicate()

# Remove the oldest snapshot (for memory management)
func _remove_oldest_snapshot():
	if snapshots.is_empty():
		return
	
	var removed = snapshots.pop_front()
	total_memory_usage -= removed.get_memory_size()
	
	# Rebuild turn index
	turn_to_index.clear()
	for i in range(snapshots.size()):
		turn_to_index[snapshots[i].turn_number] = i
	
	snapshot_count = snapshots.size()

# Clear all history
func clear():
	snapshots.clear()
	turn_to_index.clear()
	latest_snapshot = null
	total_memory_usage = 0
	snapshot_count = 0

# Get the number of snapshots
func get_snapshot_count() -> int:
	return snapshot_count

# Get total memory usage (approximate)
func get_total_memory_usage() -> int:
	return total_memory_usage

# Check if a turn has a snapshot
func has_snapshot_for_turn(turn_number: int) -> bool:
	return turn_number in turn_to_index

# Get turns that have snapshots
func get_recorded_turns() -> Array[int]:
	var turns: Array[int] = []
	for turn in turn_to_index.keys():
		turns.append(turn)
	turns.sort()
	return turns

# Find the closest snapshot to a given turn (for interpolation)
func get_closest_snapshot(turn_number: int) -> GameStateSnapshot:
	if snapshots.is_empty():
		return null
	
	# Exact match
	var exact = get_snapshot_by_turn(turn_number)
	if exact:
		return exact
	
	# Find closest
	var closest_snapshot: GameStateSnapshot = null
	var min_distance = 999999
	
	for snapshot in snapshots:
		var distance = abs(snapshot.turn_number - turn_number)
		if distance < min_distance:
			min_distance = distance
			closest_snapshot = snapshot
	
	return closest_snapshot

# Get snapshots before and after a turn (for interpolation)
func get_surrounding_snapshots(turn_number: int) -> Dictionary:
	var before: GameStateSnapshot = null
	var after: GameStateSnapshot = null
	
	for snapshot in snapshots:
		if snapshot.turn_number <= turn_number:
			if not before or snapshot.turn_number > before.turn_number:
				before = snapshot
		
		if snapshot.turn_number >= turn_number:
			if not after or snapshot.turn_number < after.turn_number:
				after = snapshot
	
	return {
		"before": before,
		"after": after
	}

# Serialize history to dictionary
func to_dict() -> Dictionary:
	var snapshot_data = []
	for snapshot in snapshots:
		snapshot_data.append(snapshot.to_dict())
	
	return {
		"version": 1,
		"max_snapshots": max_snapshots,
		"enable_compression": enable_compression,
		"full_snapshot_interval": full_snapshot_interval,
		"snapshots": snapshot_data,
		"metadata": {
			"snapshot_count": snapshot_count,
			"total_memory_usage": total_memory_usage,
			"created_at": Time.get_ticks_msec()
		}
	}

# Deserialize history from dictionary
static func from_dict(data: Dictionary) -> GameStateHistory:
	var history = GameStateHistory.new()
	
	# Load settings
	history.max_snapshots = data.get("max_snapshots", -1)
	history.enable_compression = data.get("enable_compression", false)
	history.full_snapshot_interval = data.get("full_snapshot_interval", 10)
	
	# Load snapshots
	var snapshot_data = data.get("snapshots", [])
	for snapshot_dict in snapshot_data:
		var snapshot = GameStateSnapshot.from_dict(snapshot_dict)
		history.add_snapshot(snapshot)
	
	return history

# Save history to file
func save_to_file(file_path: String) -> bool:
	var file = FileAccess.open(file_path, FileAccess.WRITE)
	if not file:
		push_error("Failed to open file for writing: " + file_path)
		return false
	
	var data = to_dict()
	file.store_var(data, true)  # Full objects allowed
	file.close()
	return true

# Load history from file
static func load_from_file(file_path: String) -> GameStateHistory:
	var file = FileAccess.open(file_path, FileAccess.READ)
	if not file:
		push_error("Failed to open file for reading: " + file_path)
		return null
	
	var data = file.get_var(true)  # Full objects allowed
	file.close()
	
	if not data is Dictionary:
		push_error("Invalid history file format")
		return null
	
	return from_dict(data)

# Export history to human-readable format (JSON)
func export_to_json(file_path: String) -> bool:
	var file = FileAccess.open(file_path, FileAccess.WRITE)
	if not file:
		return false
	
	var data = to_dict()
	var json_string = JSON.stringify(data, "\t")
	file.store_string(json_string)
	file.close()
	return true

# Get memory usage statistics
func get_memory_stats() -> Dictionary:
	var stats = {
		"total_snapshots": snapshot_count,
		"total_memory_bytes": total_memory_usage,
		"average_snapshot_size": 0,
		"largest_snapshot_size": 0,
		"smallest_snapshot_size": 999999999
	}
	
	if snapshot_count > 0:
		stats.average_snapshot_size = total_memory_usage / snapshot_count
		
		for snapshot in snapshots:
			var size = snapshot.get_memory_size()
			if size > stats.largest_snapshot_size:
				stats.largest_snapshot_size = size
			if size < stats.smallest_snapshot_size:
				stats.smallest_snapshot_size = size
	
	return stats

# Validate history integrity
func validate() -> Dictionary:
	var issues = []
	var prev_turn = -1
	
	for i in range(snapshots.size()):
		var snapshot = snapshots[i]
		
		# Check turn number sequence
		if snapshot.turn_number <= prev_turn:
			issues.append("Turn number out of sequence at index %d" % i)
		prev_turn = snapshot.turn_number
		
		# Check index mapping
		if turn_to_index.get(snapshot.turn_number, -1) != i:
			issues.append("Index mapping mismatch for turn %d" % snapshot.turn_number)
		
		# Check snapshot validity
		if snapshot.board_size <= 0:
			issues.append("Invalid board size at turn %d" % snapshot.turn_number)
	
	return {
		"valid": issues.is_empty(),
		"issues": issues
	}

# Get a summary of the history
func get_summary() -> String:
	if snapshots.is_empty():
		return "No history recorded"
	
	var first_turn = snapshots[0].turn_number
	var last_turn = latest_snapshot.turn_number if latest_snapshot else 0
	var memory_mb = total_memory_usage / 1048576.0
	
	return "History: Turns %d-%d (%d snapshots, %.2f MB)" % [first_turn, last_turn, snapshot_count, memory_mb]

# Debug display
func get_display_string() -> String:
	var result = "=== Game State History ===\n"
	result += "Snapshots: %d\n" % snapshot_count
	result += "Memory usage: %d bytes\n" % total_memory_usage
	result += "Settings: max=%d, compression=%s\n" % [max_snapshots, enable_compression]
	
	if not snapshots.is_empty():
		result += "\nRecorded turns: "
		var turns = get_recorded_turns()
		var turn_strings = []
		for turn in turns:
			turn_strings.append(str(turn))
		result += ", ".join(turn_strings)
		result += "\n"
	
	return result