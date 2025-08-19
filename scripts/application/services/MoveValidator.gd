# Centralized move validation logic for Tak game
# Provides comprehensive validation services for all move types
# Separates validation logic from move execution for better architecture
class_name MoveValidator
extends RefCounted

# Validation result with detailed feedback
class ValidationResult:
	var is_valid: bool
	var error_message: String
	var error_code: String
	var affected_positions: Array[Vector2i]
	var suggestions: Array[String] = []
	
	func _init(p_valid: bool, p_error: String = "", p_code: String = "", p_positions: Array[Vector2i] = [], p_suggestions: Array[String] = []):
		is_valid = p_valid
		error_message = p_error
		error_code = p_code
		affected_positions = p_positions
		suggestions = p_suggestions

# Error codes for programmatic error handling
enum ErrorCode {
	NONE,
	GAME_OVER,
	WRONG_PLAYER,
	INVALID_POSITION,
	TURN_TYPE_VIOLATION,
	OPENING_PHASE_VIOLATION,
	INSUFFICIENT_STONES,
	INVALID_PLACEMENT,
	INVALID_MOVEMENT,
	PATH_VIOLATION,
	DISTRIBUTION_ERROR,
	RULE_VIOLATION
}

# Core properties
var game_state: GameState
var enable_suggestions: bool = true
var detailed_feedback: bool = true

# Constructor
func _init(p_game_state: GameState):
	game_state = p_game_state

# Main validation methods

# Validates any move type
func validate_move(move: Move) -> ValidationResult:
	if not move:
		return ValidationResult.new(false, "Invalid move object", "INVALID_MOVE")
	
	# Validate based on move type
	match move.move_type:
		Move.MoveType.PLACEMENT:
			return validate_placement_move(move as PlacementMove)
		Move.MoveType.MOVEMENT:
			return validate_movement_move(move as StackMovement)
		_:
			return ValidationResult.new(false, "Unknown move type", "UNKNOWN_MOVE_TYPE")

# Validates placement moves
func validate_placement_move(placement: PlacementMove) -> ValidationResult:
	if not placement:
		return ValidationResult.new(false, "Invalid placement move", "INVALID_PLACEMENT")
	
	# Check basic game state
	var basic_result = validate_basic_game_state(placement.player)
	if not basic_result.is_valid:
		return basic_result
	
	# Check turn type restrictions
	var turn_result = validate_turn_type(GameState.TurnType.PLACE)
	if not turn_result.is_valid:
		return turn_result
	
	# Check position validity
	var position_result = validate_board_position(placement.position)
	if not position_result.is_valid:
		return position_result
	
	# Check inventory availability
	var inventory_result = validate_stone_inventory(placement.player, placement.stone_type)
	if not inventory_result.is_valid:
		return inventory_result
	
	# Check opening phase restrictions
	var opening_result = validate_opening_phase_restrictions(placement.stone_type)
	if not opening_result.is_valid:
		return opening_result
	
	# Check placement rules
	var placement_result = validate_stone_placement(placement.position, placement.stone_type)
	if not placement_result.is_valid:
		return placement_result
	
	var positions: Array[Vector2i] = [placement.position]
	return ValidationResult.new(true, "", "NONE", positions)

# Validates movement moves
func validate_movement_move(movement: StackMovement) -> ValidationResult:
	if not movement:
		return ValidationResult.new(false, "Invalid movement move", "INVALID_MOVEMENT")
	
	# Check basic game state
	var basic_result = validate_basic_game_state(movement.player)
	if not basic_result.is_valid:
		return basic_result
	
	# Check turn type restrictions
	var turn_result = validate_turn_type(GameState.TurnType.MOVE)
	if not turn_result.is_valid:
		return turn_result
	
	# Check opening phase restrictions
	if game_state.is_opening_turn():
		return ValidationResult.new(false, "Cannot move during opening phase", "OPENING_PHASE_VIOLATION")
	
	# Check source validation
	var source_result = validate_movement_source(movement.source_position, movement.player)
	if not source_result.is_valid:
		return source_result
	
	# Check stone count
	var count_result = validate_stone_count(movement.source_position, movement.stone_count)
	if not count_result.is_valid:
		return count_result
	
	# Check path and distribution
	var path_result = validate_movement_path(movement.source_position, movement.movement_path, movement.stone_distribution)
	if not path_result.is_valid:
		return path_result
	
	# Check execution feasibility
	var execution_result = validate_movement_execution(movement)
	if not execution_result.is_valid:
		return execution_result
	
	var affected_positions: Array[Vector2i] = [movement.source_position]
	affected_positions.append_array(movement.movement_path)
	
	return ValidationResult.new(true, "", "NONE", affected_positions)

# Basic validation methods

# Validates basic game state preconditions
func validate_basic_game_state(player: Stone.Player) -> ValidationResult:
	# Check if game is over
	if game_state.is_game_over():
		return ValidationResult.new(false, "Game is over", "GAME_OVER")
	
	# Check if it's the player's turn
	if game_state.get_current_player() != player:
		var current_player_name = Stone.Player.keys()[game_state.get_current_player()]
		var suggestions: Array[String] = []
		if enable_suggestions:
			suggestions = ["Wait for %s to complete their turn" % current_player_name]
		var positions: Array[Vector2i] = []
		return ValidationResult.new(false, "Not your turn", "WRONG_PLAYER", positions, suggestions)
	
	return ValidationResult.new(true)

# Validates turn type restrictions (place OR move rule)
func validate_turn_type(required_type: GameState.TurnType) -> ValidationResult:
	var current_type = game_state.get_turn_type()
	
	# If no action taken yet, any type is allowed
	if current_type == GameState.TurnType.NONE:
		return ValidationResult.new(true)
	
	# If action already taken, must match required type
	if current_type != required_type:
		var current_action = "placement" if current_type == GameState.TurnType.PLACE else "movement"
		var attempted_action = "place" if required_type == GameState.TurnType.PLACE else "move"
		var suggestions: Array[String] = []
		if enable_suggestions:
			suggestions = ["End turn to perform different action"]
		return ValidationResult.new(
			false, 
			"Already performed %s this turn - cannot %s" % [current_action, attempted_action],
			"TURN_TYPE_VIOLATION",
			[],
			suggestions
		)
	
	return ValidationResult.new(true)

# Validates board position
func validate_board_position(position: Vector2i) -> ValidationResult:
	if not game_state.board.is_valid_position(position.x, position.y):
		return ValidationResult.new(false, "Invalid board position [%d,%d]" % [position.x, position.y], "INVALID_POSITION")
	
	return ValidationResult.new(true)

# Validates stone inventory availability
func validate_stone_inventory(player: Stone.Player, stone_type: Stone.Type) -> ValidationResult:
	if not game_state.can_use_stone(player, stone_type):
		var type_name = Stone.Type.keys()[stone_type]
		var suggestions: Array[String] = []
		
		if enable_suggestions:
			if stone_type == Stone.Type.CAPSTONE:
				if game_state.get_flat_count(player) > 0:
					suggestions.append("Use flat stone instead")
			elif stone_type == Stone.Type.STANDING:
				if game_state.get_flat_count(player) > 0:
					suggestions.append("Use flat stone instead")
		
		return ValidationResult.new(
			false,
			"No %s remaining" % type_name.to_lower(),
			"INSUFFICIENT_STONES",
			[],
			suggestions
		)
	
	return ValidationResult.new(true)

# Validates opening phase restrictions
func validate_opening_phase_restrictions(stone_type: Stone.Type) -> ValidationResult:
	if game_state.is_opening_turn() and stone_type != Stone.Type.FLAT:
		var suggestions: Array[String] = []
		if enable_suggestions:
			suggestions = ["Use flat stone in opening phase"]
		return ValidationResult.new(
			false,
			"Only flat stones allowed in opening phase",
			"OPENING_PHASE_VIOLATION",
			[],
			suggestions
		)
	
	return ValidationResult.new(true)

# Validates stone placement rules
func validate_stone_placement(position: Vector2i, stone_type: Stone.Type) -> ValidationResult:
	var square = game_state.board.get_square(position.x, position.y)
	if not square:
		return ValidationResult.new(false, "Invalid square", "INVALID_POSITION")
	
	# For placement from reserves, square must be empty
	if not square.is_empty():
		var suggestions: Array[String] = []
		if enable_suggestions:
			suggestions.append("Select an empty square for placement")
		
		var positions: Array[Vector2i] = [position]
		return ValidationResult.new(
			false,
			"Cannot place from reserves on occupied square",
			"INVALID_PLACEMENT",
			positions,
			suggestions
		)
	
	# Test if stone can be placed
	var stone_owner = game_state.get_placement_stone_owner()
	var test_stone = Stone.new(stone_type, stone_owner)
	
	if not square.can_place_stone(test_stone):
		var positions: Array[Vector2i] = [position]
		return ValidationResult.new(false, "Cannot place stone at this position", "INVALID_PLACEMENT", positions)
	
	return ValidationResult.new(true)

# Movement-specific validation methods

# Validates movement source
func validate_movement_source(source: Vector2i, player: Stone.Player) -> ValidationResult:
	var position_result = validate_board_position(source)
	if not position_result.is_valid:
		return position_result
	
	var square = game_state.board.get_square(source.x, source.y)
	
	# Check if square has stones
	if square.is_empty():
		var positions: Array[Vector2i] = [source]
		return ValidationResult.new(false, "No stack to move", "INVALID_MOVEMENT", positions)
	
	# Check if player controls the stack
	if square.get_controlling_player() != player:
		var suggestions: Array[String] = []
		if enable_suggestions:
			suggestions = ["Select a stack you control"]
		var positions: Array[Vector2i] = [source]
		return ValidationResult.new(
			false,
			"You don't control this stack",
			"INVALID_MOVEMENT",
			positions,
			suggestions
		)
	
	return ValidationResult.new(true)

# Validates stone count for movement
func validate_stone_count(source: Vector2i, stone_count: int) -> ValidationResult:
	if stone_count <= 0:
		return ValidationResult.new(false, "Must move at least one stone", "INVALID_MOVEMENT")
	
	var max_stones = game_state.get_max_moveable_stones(source)
	if stone_count > max_stones:
		var suggestions: Array[String] = []
		if enable_suggestions and max_stones > 0:
			suggestions.append("Maximum %d stones can be moved" % max_stones)
		
		return ValidationResult.new(
			false,
			"Cannot move %d stones (max: %d)" % [stone_count, max_stones],
			"INVALID_MOVEMENT",
			[source],
			suggestions
		)
	
	return ValidationResult.new(true)

# Validates movement path and stone distribution
func validate_movement_path(source: Vector2i, path: Array[Vector2i], distribution: Array[int]) -> ValidationResult:
	# Check path exists
	if path.is_empty():
		return ValidationResult.new(false, "No movement path specified", "PATH_VIOLATION")
	
	# Check distribution exists and matches path
	if distribution.is_empty():
		return ValidationResult.new(false, "No stone distribution specified", "DISTRIBUTION_ERROR")
	
	if path.size() != distribution.size():
		return ValidationResult.new(false, "Path and distribution size mismatch", "DISTRIBUTION_ERROR")
	
	# Validate stone distribution
	var total_stones = 0
	for count in distribution:
		if count <= 0:
			return ValidationResult.new(false, "Each position must receive at least one stone", "DISTRIBUTION_ERROR")
		total_stones += count
	
	# Validate path continuity
	var current_pos = source
	var locked_direction = Vector2i.ZERO
	
	for i in range(path.size()):
		var dest_pos = path[i]
		
		# Check position validity
		var pos_result = validate_board_position(dest_pos)
		if not pos_result.is_valid:
			return pos_result
		
		# Check adjacency
		if not game_state.is_adjacent_orthogonal(current_pos, dest_pos):
			return ValidationResult.new(
				false,
				"Path position [%d,%d] not adjacent to previous" % [dest_pos.x, dest_pos.y],
				"PATH_VIOLATION",
				[current_pos, dest_pos]
			)
		
		# Check direction locking
		var direction = dest_pos - current_pos
		if locked_direction == Vector2i.ZERO:
			locked_direction = direction
		elif direction != locked_direction:
			var suggestions: Array[String] = []
			if enable_suggestions:
				suggestions = ["Movement must be in a straight line"]
			return ValidationResult.new(
				false,
				"Movement path must be straight",
				"PATH_VIOLATION",
				path,
				suggestions
			)
		
		current_pos = dest_pos
	
	return ValidationResult.new(true)

# Validates movement execution feasibility
func validate_movement_execution(movement: StackMovement) -> ValidationResult:
	# Get stones that would be moved
	var stones_to_move = game_state.get_stones_to_move(movement.source_position, movement.stone_count)
	if stones_to_move.is_empty():
		return ValidationResult.new(false, "No stones available to move", "INVALID_MOVEMENT")
	
	# Check each placement along the path
	var stones_used = 0
	for i in range(movement.movement_path.size()):
		var dest_pos = movement.movement_path[i]
		var stones_for_position = movement.stone_distribution[i]
		
		# Check destination square compatibility
		var dest_square = game_state.board.get_square(dest_pos.x, dest_pos.y)
		if not dest_square.is_empty():
			var dest_top = dest_square.get_top_stone()
			
			# Check for blocked destinations
			if dest_top.type == Stone.Type.CAPSTONE:
				return ValidationResult.new(
					false,
					"Cannot move onto capstone at [%d,%d]" % [dest_pos.x, dest_pos.y],
					"INVALID_MOVEMENT",
					[dest_pos]
				)
			
			# Check standing stone flattening
			if dest_top.type == Stone.Type.STANDING:
				var can_flatten = false
				for j in range(stones_for_position):
					if stones_used + j < stones_to_move.size():
						var stone = stones_to_move[stones_used + j]
						if stone.can_flatten_walls():
							can_flatten = true
							break
				
				if not can_flatten:
					var suggestions: Array[String] = []
					if enable_suggestions:
						suggestions = ["Use capstone to flatten wall"]
					var positions: Array[Vector2i] = [dest_pos]
					return ValidationResult.new(
						false,
						"Cannot move onto standing stone without capstone",
						"INVALID_MOVEMENT",
						positions,
						suggestions
					)
		
		stones_used += stones_for_position
	
	return ValidationResult.new(true)

# Utility methods

# Gets detailed validation report for debugging
func get_validation_report(move: Move) -> Dictionary:
	var result = validate_move(move)
	
	return {
		"move_description": move.get_description() if move else "Invalid move",
		"is_valid": result.is_valid,
		"error_message": result.error_message,
		"error_code": result.error_code,
		"affected_positions": result.affected_positions,
		"suggestions": result.suggestions,
		"game_state": {
			"current_player": Stone.Player.keys()[game_state.get_current_player()],
			"turn_number": game_state.get_turn_number(),
			"turn_type": GameState.TurnType.keys()[game_state.get_turn_type()],
			"is_opening": game_state.is_opening_turn(),
			"game_over": game_state.is_game_over()
		}
	}

# Validates multiple moves and returns summary
func validate_move_batch(moves: Array[Move]) -> Dictionary:
	var valid_count = 0
	var invalid_count = 0
	var errors: Array[String] = []
	
	for move in moves:
		var result = validate_move(move)
		if result.is_valid:
			valid_count += 1
		else:
			invalid_count += 1
			errors.append(result.error_message)
	
	return {
		"total_moves": moves.size(),
		"valid_moves": valid_count,
		"invalid_moves": invalid_count,
		"errors": errors,
		"all_valid": invalid_count == 0
	}

# Configuration methods
func set_suggestions_enabled(enabled: bool):
	enable_suggestions = enabled

func set_detailed_feedback_enabled(enabled: bool):
	detailed_feedback = enabled

# Factory method for creating validator with specific settings
static func create_validator(game_state: GameState, enable_suggestions: bool = true, detailed_feedback: bool = true) -> MoveValidator:
	var validator = MoveValidator.new(game_state)
	validator.enable_suggestions = enable_suggestions
	validator.detailed_feedback = detailed_feedback
	return validator
