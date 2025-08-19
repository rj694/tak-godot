# Concrete implementation of Move for placing stones from reserves
# Handles placement validation, execution, and undo operations
# Decoupled from visual system for pure game logic
class_name PlacementMove
extends Move

# Placement-specific properties
var position: Vector2i
var stone_type: Stone.Type

# Constructor
func _init(p_position: Vector2i, p_stone_type: Stone.Type, p_player: Stone.Player):
	super(MoveType.PLACEMENT, p_player)
	position = p_position
	stone_type = p_stone_type

# Validates placement according to Tak rules
func validate(game_state: GameState) -> String:
	# Check basic preconditions
	var basic_error = validate_basic_preconditions(game_state)
	if basic_error != "":
		return basic_error
	
	# Check turn type restriction (cannot place if already moved)
	var turn_type_error = validate_turn_type_restriction(game_state, GameState.TurnType.PLACE)
	if turn_type_error != "":
		return turn_type_error
	
	# Use existing GameState validation (leverages all existing rules)
	return game_state.get_placement_error(position, stone_type)

# Executes the placement move
func execute(game_state: GameState) -> MoveResult:
	if executed:
		return MoveResult.EXECUTION_FAILED
	
	# Validate first
	var validation_error = validate(game_state)
	if validation_error != "":
		return MoveResult.VALIDATION_FAILED
	
	# Store undo data before making changes
	var stone_owner = game_state.get_placement_stone_owner()
	store_undo_data("stone_owner", stone_owner)
	store_undo_data("position", position)
	store_undo_data("stone_type", stone_type)
	store_undo_data("previous_turn_type", game_state.get_turn_type())
	
	# Store inventory state for undo
	if stone_type == Stone.Type.CAPSTONE:
		store_undo_data("previous_capstone_count", game_state.get_capstone_count(stone_owner))
	else:
		store_undo_data("previous_flat_count", game_state.get_flat_count(stone_owner))
	
	# Get the target square
	var board = game_state.board
	var target_square = board.get_square(position.x, position.y)
	if not target_square:
		return MoveResult.EXECUTION_FAILED
	
	# Create and place the stone
	var stone = Stone.new(stone_type, stone_owner)
	if not target_square.place_stone(stone):
		return MoveResult.EXECUTION_FAILED
	
	# Update game state inventory
	var inventory_success = false
	if stone_type == Stone.Type.CAPSTONE:
		inventory_success = game_state.use_capstone(stone_owner)
	else:  # FLAT or STANDING both use flat inventory
		inventory_success = game_state.use_flat(stone_owner)
	
	if not inventory_success:
		# Rollback the stone placement
		target_square.remove_top_stones(1)
		return MoveResult.EXECUTION_FAILED
	
	# Set turn type to indicate placement occurred
	game_state.set_turn_type(GameState.TurnType.PLACE)
	
	# Mark as executed
	mark_executed()
	
	return MoveResult.SUCCESS

# Undoes the placement move
func undo(game_state: GameState) -> MoveResult:
	if not executed:
		return MoveResult.UNDO_FAILED
	
	# Get undo data
	var stone_owner = get_undo_data("stone_owner")
	var undo_position = get_undo_data("position")
	var undo_stone_type = get_undo_data("stone_type")
	var previous_turn_type = get_undo_data("previous_turn_type")
	
	if stone_owner == null or undo_position == null:
		return MoveResult.UNDO_FAILED
	
	# Get the target square
	var board = game_state.board
	var target_square = board.get_square(undo_position.x, undo_position.y)
	if not target_square or target_square.is_empty():
		return MoveResult.UNDO_FAILED
	
	# Remove the placed stone
	var removed_stones = target_square.remove_top_stones(1)
	if removed_stones.size() != 1:
		return MoveResult.UNDO_FAILED
	
	# Restore inventory
	if undo_stone_type == Stone.Type.CAPSTONE:
		game_state.return_capstone(stone_owner)
	else:
		game_state.return_flat(stone_owner)
	
	# Restore turn type
	game_state.set_turn_type(previous_turn_type)
	
	# Mark as not executed
	executed = false
	
	return MoveResult.SUCCESS

# Gets human-readable description
func get_description() -> String:
	var player_name = Stone.Player.keys()[player]
	var stone_name = Stone.Type.keys()[stone_type]
	var coord = Board.coordinate_to_alphanumeric(position.x, position.y)
	return "%s places %s at %s" % [player_name, stone_name, coord]

# Converts this placement move to PTN notation
func to_ptn() -> String:
	return PTNNotation.placement_to_ptn(position, stone_type)

# Gets target position for UI highlighting
func get_target_position() -> Vector2i:
	return position

# Gets affected positions for visual updates
func get_affected_positions() -> Array[Vector2i]:
	return [position]

# Move-specific equality comparison
func equals_specific(other_move: Move) -> bool:
	if not other_move is PlacementMove:
		return false
	
	var other_placement = other_move as PlacementMove
	return position == other_placement.position and stone_type == other_placement.stone_type

# Creates a deep copy
func duplicate_move() -> Move:
	return PlacementMove.new(position, stone_type, player)

# Move-specific serialization
func serialize_specific(data: Dictionary):
	data["position"] = position
	data["stone_type"] = stone_type

# Static factory method for creating placement moves
static func create_placement(position: Vector2i, stone_type: Stone.Type, player: Stone.Player) -> PlacementMove:
	return PlacementMove.new(position, stone_type, player)

# Convenience methods for common placement types
static func create_flat_placement(position: Vector2i, player: Stone.Player) -> PlacementMove:
	return PlacementMove.new(position, Stone.Type.FLAT, player)

static func create_standing_placement(position: Vector2i, player: Stone.Player) -> PlacementMove:
	return PlacementMove.new(position, Stone.Type.STANDING, player)

static func create_capstone_placement(position: Vector2i, player: Stone.Player) -> PlacementMove:
	return PlacementMove.new(position, Stone.Type.CAPSTONE, player)

# Validates placement without creating move object (utility method)
static func validate_placement_at(game_state: GameState, position: Vector2i, stone_type: Stone.Type) -> String:
	var temp_move = PlacementMove.new(position, stone_type, game_state.get_current_player())
	return temp_move.validate(game_state)

# Gets all valid placement positions for a player and stone type
static func get_valid_placements(game_state: GameState, player: Stone.Player, stone_type: Stone.Type) -> Array[Vector2i]:
	var valid_positions: Array[Vector2i] = []
	var board = game_state.board
	
	# Test every position on the board
	for y in range(board.size):
		for x in range(board.size):
			var position = Vector2i(x, y)
			var temp_move = PlacementMove.new(position, stone_type, player)
			if temp_move.validate(game_state) == "":
				valid_positions.append(position)
	
	return valid_positions