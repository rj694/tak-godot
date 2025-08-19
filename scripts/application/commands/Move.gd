# Abstract base class for all moves in the Tak game using Command Pattern
# This decouples move logic from visual execution, enabling batch operations
# Follows industry best practices for game architecture separation of concerns
class_name Move
extends RefCounted

# Move types for polymorphic behavior
enum MoveType {
	PLACEMENT,  # Place a stone from reserves
	MOVEMENT    # Move an existing stack
}

# Move result for execution feedback
enum MoveResult {
	SUCCESS,
	VALIDATION_FAILED,
	EXECUTION_FAILED,
	UNDO_FAILED,
	WAITING_FOR_INPUT,  # Added for human player input states
	INVALID_MOVE        # Added for general invalid move cases
}

# Core move properties
var move_type: MoveType
var player: Stone.Player
var turn_number: int
var move_id: String  # Unique identifier for move tracking

# State for undo functionality
var executed: bool = false
var undo_data: Dictionary = {}

# Constructor
func _init(p_move_type: MoveType, p_player: Stone.Player):
	move_type = p_move_type
	player = p_player
	move_id = generate_move_id()

# Generate unique move identifier
func generate_move_id() -> String:
	return "%s_%d_%d" % [MoveType.keys()[move_type], player, Time.get_ticks_msec()]

# Abstract methods that must be implemented by concrete move classes
# These define the Command Pattern interface

# Validates that this move is legal in the current game state
# Returns empty string if valid, error message if invalid
# Must not modify game state - pure validation only
func validate(game_state: GameState) -> String:
	push_error("Move.validate() must be implemented by subclass")
	return "Abstract method not implemented"

# Executes this move on the game state
# Must only be called after successful validation
# Returns MoveResult indicating success/failure
# Stores undo data for potential reversal
func execute(game_state: GameState) -> MoveResult:
	push_error("Move.execute() must be implemented by subclass")
	return MoveResult.EXECUTION_FAILED

# Reverses this move, restoring previous game state
# Can only be called on moves that were successfully executed
# Returns MoveResult indicating success/failure of undo
func undo(game_state: GameState) -> MoveResult:
	push_error("Move.undo() must be implemented by subclass")
	return MoveResult.UNDO_FAILED

# Gets a human-readable description of this move
# Used for debugging, logging, and user interfaces
func get_description() -> String:
	push_error("Move.get_description() must be implemented by subclass")
	return "Abstract move"

# Gets the target position of this move (for UI highlighting)
# Returns Vector2i(-1, -1) if move has no single target position
func get_target_position() -> Vector2i:
	return Vector2i(-1, -1)

# Gets all positions affected by this move (for visual updates)
# Returns array of Vector2i positions that need visual refresh
func get_affected_positions() -> Array[Vector2i]:
	return []

# Utility methods for concrete implementations

# Validates basic move preconditions (game not over, correct player, etc.)
func validate_basic_preconditions(game_state: GameState) -> String:
	if game_state.is_game_over():
		return "Game is over"
	
	if game_state.get_current_player() != player:
		return "Not your turn"
	
	return ""

# Stores undo data in a standardized format
func store_undo_data(key: String, value):
	undo_data[key] = value

# Retrieves undo data
func get_undo_data(key: String, default_value = null):
	return undo_data.get(key, default_value)

# Marks this move as executed
func mark_executed():
	executed = true
	turn_number = Time.get_ticks_msec()  # Simple timestamp for execution order

# Checks if this move has been executed
func is_executed() -> bool:
	return executed

# Compares moves for equality (useful for move validation and testing)
func equals(other_move: Move) -> bool:
	if not other_move:
		return false
	
	if move_type != other_move.move_type:
		return false
	
	if player != other_move.player:
		return false
	
	return equals_specific(other_move)

# Abstract method for move-specific equality comparison
func equals_specific(other_move: Move) -> bool:
	push_error("Move.equals_specific() should be implemented by subclass")
	return false

# Creates a deep copy of this move (useful for move exploration in AI)
func duplicate_move() -> Move:
	push_error("Move.duplicate_move() must be implemented by subclass")
	return null

# Validates move against turn restrictions (place OR move rule)
func validate_turn_type_restriction(game_state: GameState, required_turn_type: GameState.TurnType) -> String:
	var current_turn_type = game_state.get_turn_type()
	
	# If no action taken yet this turn, any move type is allowed
	if current_turn_type == GameState.TurnType.NONE:
		return ""
	
	# If already took an action, must match the required type
	if current_turn_type != required_turn_type:
		var current_action = "placed" if current_turn_type == GameState.TurnType.PLACE else "moved"
		var attempted_action = "place" if required_turn_type == GameState.TurnType.PLACE else "move"
		return "Already %s this turn - cannot %s" % [current_action, attempted_action]
	
	return ""

# Static factory method for creating moves from serialized data
# Useful for network play, save/load, and move history
static func create_from_data(move_data: Dictionary) -> Move:
	var move_type_int = move_data.get("move_type", -1)
	if move_type_int == -1:
		push_error("Invalid move data: missing move_type")
		return null
	
	var move_type_enum = move_type_int as MoveType
	var player_enum = move_data.get("player", Stone.Player.WHITE) as Stone.Player
	
	match move_type_enum:
		MoveType.PLACEMENT:
			var placement_move = PlacementMove.new(
				move_data.get("position", Vector2i(-1, -1)),
				move_data.get("stone_type", Stone.Type.FLAT),
				player_enum
			)
			return placement_move
		
		MoveType.MOVEMENT:
			var stack_movement = StackMovement.new(
				move_data.get("source_position", Vector2i(-1, -1)),
				move_data.get("target_position", Vector2i(-1, -1)),
				move_data.get("stone_count", 1),
				player_enum
			)
			return stack_movement
		
		_:
			push_error("Unknown move type: %d" % move_type_int)
			return null

# Converts this move to Portable Tak Notation (PTN) format
# Returns the PTN string representation of the move
# Must be implemented by concrete move classes
func to_ptn() -> String:
	push_error("Move.to_ptn() must be implemented by subclass")
	return ""

# Serializes this move to a dictionary for storage/transmission
func serialize() -> Dictionary:
	var data = {
		"move_type": move_type,
		"player": player,
		"move_id": move_id,
		"executed": executed,
		"turn_number": turn_number
	}
	
	# Add move-specific data
	serialize_specific(data)
	
	return data

# Abstract method for move-specific serialization
func serialize_specific(data: Dictionary):
	push_error("Move.serialize_specific() should be implemented by subclass")