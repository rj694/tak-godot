# Bridge utility for converting between lightweight Dictionary moves (AI-optimised) 
# and rich Move objects (presentation layer)
# Enables seamless integration between high-performance AI search and rich UI features
class_name MoveConverter
extends RefCounted

# Convert lightweight Dictionary move to rich Move object
static func dictionary_to_move(move_dict: Dictionary) -> Move:
	if not move_dict.has("type") or not move_dict.has("player"):
		push_error("Invalid move dictionary: missing required fields")
		return null
	
	var player = move_dict.player as Stone.Player
	
	match move_dict.type:
		"placement":
			if not move_dict.has("position") or not move_dict.has("stone_type"):
				push_error("Invalid placement move: missing position or stone_type")
				return null
			
			return PlacementMove.new(
				move_dict.position,
				move_dict.stone_type,
				player
			)
		
		"stack_movement":
			if not move_dict.has("from_position") or not move_dict.has("to_position") or not move_dict.has("stone_count"):
				push_error("Invalid movement move: missing required fields")
				return null
			
			return StackMovement.new(
				move_dict.from_position,
				move_dict.to_position,
				move_dict.stone_count,
				player
			)
		
		_:
			push_error("Unknown move type: %s" % move_dict.type)
			return null

# Convert rich Move object to lightweight Dictionary
static func move_to_dictionary(move: Move) -> Dictionary:
	if not move:
		return {}
	
	var base_dict = {
		"player": move.player,
		"move_id": move.move_id,
		"executed": move.executed
	}
	
	if move is PlacementMove:
		var placement = move as PlacementMove
		base_dict.merge({
			"type": "placement",
			"position": placement.position,
			"stone_type": placement.stone_type
		})
	elif move is StackMovement:
		var movement = move as StackMovement
		base_dict.merge({
			"type": "stack_movement",
			"from_position": movement.source_position,
			"to_position": movement.target_position,
			"stone_count": movement.stone_count
		})
	else:
		push_error("Unknown move type: %s" % move.get_class())
		return {}
	
	return base_dict

# Convert array of Dictionary moves to Move objects
static func dictionary_array_to_moves(move_dicts: Array[Dictionary]) -> Array[Move]:
	var moves: Array[Move] = []
	
	for move_dict in move_dicts:
		var move = dictionary_to_move(move_dict)
		if move:
			moves.append(move)
	
	return moves

# Convert array of Move objects to Dictionary moves
static func moves_to_dictionary_array(moves: Array[Move]) -> Array[Dictionary]:
	var move_dicts: Array[Dictionary] = []
	
	for move in moves:
		var move_dict = move_to_dictionary(move)
		if not move_dict.is_empty():
			move_dicts.append(move_dict)
	
	return move_dicts

# Execute a Dictionary move on TakPosition (AI-optimised path)
static func execute_dictionary_move_on_position(position: TakPosition, move_dict: Dictionary) -> bool:
	if not move_dict.has("type"):
		return false
	
	match move_dict.type:
		"placement":
			if not move_dict.has("position") or not move_dict.has("stone_type") or not move_dict.has("player"):
				return false
			
			return position.make_placement_move(
				move_dict.position,
				move_dict.stone_type,
				move_dict.player
			)
		
		"stack_movement":
			if not move_dict.has("from_position") or not move_dict.has("to_position") or not move_dict.has("stone_count"):
				return false
			
			return position.make_stack_movement(
				move_dict.from_position,
				move_dict.to_position,
				move_dict.stone_count
			)
		
		_:
			return false

# Validate a Dictionary move using TakRules (AI-optimised path)
static func validate_dictionary_move(position: TakPosition, move_dict: Dictionary) -> TakRules.RuleResult:
	if not move_dict.has("type") or not move_dict.has("player"):
		return TakRules.RuleResult.invalid("Invalid move data")
	
	var player = move_dict.player as Stone.Player
	
	match move_dict.type:
		"placement":
			if not move_dict.has("position") or not move_dict.has("stone_type"):
				return TakRules.RuleResult.invalid("Missing placement data")
			
			return TakRules.validate_placement(
				position,
				move_dict.position,
				move_dict.stone_type,
				player
			)
		
		"stack_movement":
			if not move_dict.has("from_position") or not move_dict.has("to_position") or not move_dict.has("stone_count"):
				return TakRules.RuleResult.invalid("Missing movement data")
			
			return TakRules.validate_movement(
				position,
				move_dict.from_position,
				move_dict.to_position,
				move_dict.stone_count
			)
		
		_:
			return TakRules.RuleResult.invalid("Unknown move type")

# Create Dictionary move from TakPosition move generation
static func create_placement_dictionary(position: Vector2i, stone_type: Stone.Type, player: Stone.Player) -> Dictionary:
	return {
		"type": "placement",
		"position": position,
		"stone_type": stone_type,
		"player": player
	}

# Create Dictionary movement move
static func create_movement_dictionary(from_pos: Vector2i, to_pos: Vector2i, stone_count: int, player: Stone.Player) -> Dictionary:
	return {
		"type": "stack_movement",
		"from_position": from_pos,
		"to_position": to_pos,
		"stone_count": stone_count,
		"player": player
	}

# Get human-readable description from Dictionary move (for debugging)
static func get_dictionary_move_description(move_dict: Dictionary) -> String:
	if not move_dict.has("type") or not move_dict.has("player"):
		return "Invalid move"
	
	var player_name = "White" if move_dict.player == Stone.Player.WHITE else "Black"
	
	match move_dict.type:
		"placement":
			if not move_dict.has("position") or not move_dict.has("stone_type"):
				return "Invalid placement"
			
			var stone_name = Stone.Type.keys()[move_dict.stone_type]
			var coord = Board.coordinate_to_alphanumeric(move_dict.position.x, move_dict.position.y)
			return "%s places %s at %s" % [player_name, stone_name, coord]
		
		"stack_movement":
			if not move_dict.has("from_position") or not move_dict.has("to_position") or not move_dict.has("stone_count"):
				return "Invalid movement"
			
			var from_coord = Board.coordinate_to_alphanumeric(move_dict.from_position.x, move_dict.from_position.y)
			var to_coord = Board.coordinate_to_alphanumeric(move_dict.to_position.x, move_dict.to_position.y)
			return "%s moves %d stone(s) from %s to %s" % [player_name, move_dict.stone_count, from_coord, to_coord]
		
		_:
			return "Unknown move type"

# Batch conversion utilities for performance

# Convert PositionMoveGenerator output to Move objects (for presentation layer)
static func generator_output_to_moves(move_dicts: Array[Dictionary]) -> Array[Move]:
	return dictionary_array_to_moves(move_dicts)

# Convert Move objects to generator input format (for AI analysis)
static func moves_to_generator_input(moves: Array[Move]) -> Array[Dictionary]:
	return moves_to_dictionary_array(moves)

# Performance testing utility
static func benchmark_conversion_performance(move_dicts: Array[Dictionary], iterations: int = 1000) -> Dictionary:
	var start_time = Time.get_ticks_usec()
	
	for i in range(iterations):
		var moves = dictionary_array_to_moves(move_dicts)
		var back_to_dicts = moves_to_dictionary_array(moves)
	
	var elapsed_time = Time.get_ticks_usec() - start_time
	var avg_time = float(elapsed_time) / iterations
	
	return {
		"iterations": iterations,
		"total_time_usec": elapsed_time,
		"average_time_usec": avg_time,
		"conversions_per_second": int(1000000.0 / avg_time)
	}

# Validation utility - ensure converted moves are equivalent
static func validate_conversion_fidelity(original_dict: Dictionary, converted_move: Move) -> bool:
	var back_to_dict = move_to_dictionary(converted_move)
	
	# Compare essential fields (ignoring meta fields like move_id)
	var essential_fields = ["type", "player"]
	
	match original_dict.type:
		"placement":
			essential_fields.append_array(["position", "stone_type"])
		"stack_movement":
			essential_fields.append_array(["from_position", "to_position", "stone_count"])
	
	for field in essential_fields:
		if original_dict.get(field) != back_to_dict.get(field):
			return false
	
	return true