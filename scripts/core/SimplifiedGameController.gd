# Simplified Game Controller - Optimised component communication
# Removes indirection layers and uses direct Godot-native patterns
# Consolidates multiple coordination layers into single, focused controller
class_name SimplifiedGameController
extends Node

# Core game components (direct references - no DI)
var game_state: GameState
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve
var camera_controller: CameraController
var ui_service: UIService

# Unified services (from Phase 2 consolidation)
var move_execution_service: MoveExecutionService
var error_manager: TakErrorManager

# Game state with native signals (replacing observer pattern)
var game_state_signals: GameStateSignalManager

# Current game flow
var current_player: Stone.Player = Stone.Player.WHITE
var turn_number: int = 1
var game_over: bool = false

# Movement state (simplified from multiple layers)
enum MovementState { NONE, SELECTING_SOURCE, PLACING_STONES }
var movement_state: MovementState = MovementState.NONE
var selected_source: Vector2i = Vector2i(-1, -1)
var stones_to_place: Array[Stone] = []
var current_stone_index: int = 0

# Input state (simplified)
var selected_stone_type: Stone.Type = Stone.Type.FLAT
var input_enabled: bool = true

# Performance tracking (consolidated)
var moves_executed: int = 0
var total_game_time: float = 0.0
var game_start_time: float = 0.0

# Signals (native Godot communication)
signal move_completed(move: Move)
signal turn_ended(player: Stone.Player)  
signal game_finished(winner: Stone.Player)
signal error_occurred(message: String)

# Initialise with all required components
func initialize(p_game_state: GameState, p_board_visual: BoardVisual, p_white_reserve: StoneReserve, p_black_reserve: StoneReserve, p_ui_service: UIService):
	# Store direct references (no DI container)
	game_state = p_game_state
	board_visual = p_board_visual
	white_reserve = p_white_reserve
	black_reserve = p_black_reserve
	ui_service = p_ui_service
	
	# Create unified services
	move_execution_service = MoveExecutionService.new(MoveExecutionService.ExecutionMode.ANIMATED)
	error_manager = TakErrorManager.get_instance()
	
	# Create signal manager (replacing observer pattern)
	game_state_signals = GameStateSignalManager.create_for_game_state(game_state)
	
	# Create camera controller
	camera_controller = CameraController.new()
	add_child(camera_controller)
	
	# Connect signals directly (no complex event system)
	setup_signal_connections()
	
	# Configure execution context
	setup_execution_context()
	
	# Start game
	game_start_time = Time.get_ticks_msec()
	update_all_visuals()
	
	print("SimplifiedGameController: Initialised with direct component references")

# Setup direct signal connections (native Godot pattern)
func setup_signal_connections():
	# Game state signals
	game_state_signals.move_executed.connect(_on_move_executed)
	game_state_signals.turn_ended.connect(_on_turn_ended)
	game_state_signals.game_over.connect(_on_game_over)
	game_state_signals.board_state_changed.connect(_on_board_changed)
	
	# Board visual signals
	if board_visual:
		board_visual.square_selected.connect(_on_square_selected)
	
	# Reserve signals
	if white_reserve:
		white_reserve.stone_selected.connect(_on_stone_selected.bind(Stone.Player.WHITE))
	if black_reserve:
		black_reserve.stone_selected.connect(_on_stone_selected.bind(Stone.Player.BLACK))
	
	# UI signals  
	if ui_service:
		ui_service.play_again_requested.connect(_on_restart_requested)

# Setup execution context (simplified from multiple context classes)
func setup_execution_context():
	var context = move_execution_service.context
	context.game_state = game_state
	context.board_visual = board_visual
	context.white_reserve = white_reserve
	context.black_reserve = black_reserve
	context.ui_service = ui_service

# Handle input events (direct processing - no input manager indirection)
func _unhandled_input(event):
	if not input_enabled:
		return
	
	# Cancel current action
	if event.is_action_pressed("ui_cancel"):
		cancel_current_action()
	
	# Mouse input for board interaction
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle_mouse_click(event.position)

# Toggle selected stone type
func toggle_stone_type():
	if selected_stone_type == Stone.Type.FLAT:
		selected_stone_type = Stone.Type.STANDING
	elif selected_stone_type == Stone.Type.STANDING:  
		selected_stone_type = Stone.Type.CAPSTONE
	else:
		selected_stone_type = Stone.Type.FLAT
	
	print("Stone type changed to: %s" % selected_stone_type)

# Cancel current action
func cancel_current_action():
	if movement_state != MovementState.NONE:
		reset_movement_state()
		update_all_visuals()

# Handle mouse clicks (simplified input processing)
func handle_mouse_click(screen_position: Vector2):
	var board_position = get_board_position_from_screen(screen_position)
	
	if board_position != Vector2i(-1, -1):
		handle_board_click(board_position)

# Get board position from screen coordinates (simplified raycasting)
func get_board_position_from_screen(screen_pos: Vector2) -> Vector2i:
	if not camera_controller or not camera_controller.camera:
		return Vector2i(-1, -1)
	
	var camera = camera_controller.camera
	var from = camera.project_ray_origin(screen_pos)
	var to = from + camera.project_ray_normal(screen_pos) * 1000
	
	var space_state = camera.get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(from, to)
	var result = space_state.intersect_ray(query)
	
	if result and result.collider and result.collider.has_method("get_board_position"):
		return result.collider.get_board_position()
	
	return Vector2i(-1, -1)

# Handle board square clicks (unified logic)
func handle_board_click(position: Vector2i):
	match movement_state:
		MovementState.NONE:
			# Try to start movement or place stone
			attempt_action_at_position(position)
		
		MovementState.SELECTING_SOURCE:
			# Select source for movement
			if can_select_source(position):
				begin_movement_from_source(position)
			else:
				var error = error_manager.movement_error("Cannot select source at %s" % position, {"position": position})
				show_error_message(error.message)
		
		MovementState.PLACING_STONES:
			# Place stone during movement
			if can_place_stone_at(position):
				place_stone_at_position(position)
			else:
				var error = error_manager.movement_error("Cannot place stone at %s" % position, {"position": position})
				show_error_message(error.message)

# Attempt action at position (placement or movement)
func attempt_action_at_position(position: Vector2i):
	var square = game_state.board.get_square(position.x, position.y)
	
	if not square:
		return
	
	if square.is_empty() or can_place_on_square(square):
		# Empty square or valid placement target - place stone
		attempt_stone_placement(position)
	else:
		# Has stones - try to start movement
		if can_start_movement_from(position):
			begin_movement_from_source(position)

# Attempt stone placement (unified validation and execution)
func attempt_stone_placement(position: Vector2i):
	# Validate placement
	var validation_result = error_manager.validate_placement(selected_stone_type, position, game_state)
	
	if not validation_result.success:
		show_error_message(validation_result.message)
		return
	
	# Determine placing player (handle opening phase)
	var placing_player = current_player
	if game_state.is_opening_turn():
		placing_player = Stone.Player.BLACK if current_player == Stone.Player.WHITE else Stone.Player.WHITE
	
	# Create and execute move
	var placement = PlacementMove.new(placing_player, selected_stone_type, position)
	execute_move(placement)

# Begin movement from source position
func begin_movement_from_source(position: Vector2i):
	var square = game_state.board.get_square(position.x, position.y)
	if not square or square.is_empty():
		return
	
	selected_source = position
	stones_to_place = square.get_all_stones()
	current_stone_index = 0
	movement_state = MovementState.PLACING_STONES
	
	print("Started movement from %s with %d stones" % [position, stones_to_place.size()])

# Place stone at position during movement
func place_stone_at_position(position: Vector2i):
	if current_stone_index >= stones_to_place.size():
		complete_movement()
		return
	
	# Create stack movement (simplified logic)
	var direction = position - selected_source
	direction = direction.sign()  # Normalise to unit direction
	
	var drops = [1]  # Simplified - drop one stone
	var stack_movement = StackMovement.new(current_player, selected_source, direction, drops, [])
	
	execute_move(stack_movement)
	
	current_stone_index += 1
	
	if current_stone_index >= stones_to_place.size():
		complete_movement()

# Complete movement sequence
func complete_movement():
	reset_movement_state()
	update_all_visuals()
	print("Movement completed")

# Reset movement state
func reset_movement_state():
	movement_state = MovementState.NONE
	selected_source = Vector2i(-1, -1)
	stones_to_place.clear()
	current_stone_index = 0

# Execute move (unified execution path)
func execute_move(move: Move):
	var result = move_execution_service.execute_move(move)
	
	if result.success:
		moves_executed += 1
		move_completed.emit(move)
		
		# Check for game over
		if game_state.is_game_over():
			game_over = true
			var winner = game_state.get_winner()
			game_finished.emit(winner)
		else:
			# Advance turn
			advance_turn()
	else:
		show_error_message(result.error_message)
		error_occurred.emit(result.error_message)

# Advance to next turn
func advance_turn():
	current_player = Stone.Player.BLACK if current_player == Stone.Player.WHITE else Stone.Player.WHITE
	turn_number += 1
	
	turn_ended.emit(current_player)
	update_all_visuals()

# Update all visual components (direct calls - no coordinator indirection)
func update_all_visuals():
	if board_visual:
		board_visual.update_all_squares()
	
	if white_reserve:
		var inventory = game_state.get_inventory(Stone.Player.WHITE)
		white_reserve.update_stone_counts(inventory.flats, inventory.capstones)
		white_reserve.set_active(current_player == Stone.Player.WHITE and not game_state.is_opening_turn())
	
	if black_reserve:
		var inventory = game_state.get_inventory(Stone.Player.BLACK)
		black_reserve.update_stone_counts(inventory.flats, inventory.capstones)
		black_reserve.set_active(current_player == Stone.Player.BLACK and not game_state.is_opening_turn())
	
	if ui_service:
		ui_service.update_game_info(current_player, turn_number, game_state.is_opening_turn())

# Show error message (direct UI interaction)
func show_error_message(message: String):
	if ui_service:
		ui_service.show_error_message(message)
	else:
		print("Error: %s" % message)

# Signal handlers (direct event processing)
func _on_move_executed(move: Move, result: Move.MoveResult):
	print("Move executed: %s -> %s" % [move, result])

func _on_turn_ended(player: Stone.Player, turn_num: int):
	print("Turn %d ended for %s" % [turn_num, player])

func _on_game_over(winner: Stone.Player, end_condition: GameState.EndCondition):
	print("Game over: %s wins by %s" % [winner, end_condition])
	game_over = true

func _on_board_changed():
	update_all_visuals()

func _on_square_selected(square_visual: BoardSquareVisual):
	var position = square_visual.get_board_position()
	handle_board_click(position)

func _on_stone_selected(player: Stone.Player, stone_type: Stone.Type, index: int):
	if player != current_player:
		return  # Ignore selection from inactive player
	
	selected_stone_type = stone_type
	print("%s selected %s stone" % [player, stone_type])

func _on_restart_requested():
	restart_game()

# Restart game (direct reset)
func restart_game():
	game_state.reset()
	game_state_signals.restart_game()
	
	current_player = Stone.Player.WHITE
	turn_number = 1
	game_over = false
	reset_movement_state()
	
	moves_executed = 0
	game_start_time = Time.get_ticks_msec()
	
	update_all_visuals()
	print("Game restarted")

# Validation helpers (simplified logic)
func can_select_source(position: Vector2i) -> bool:
	var square = game_state.board.get_square(position.x, position.y)
	return square and not square.is_empty() and square.get_top_stone().player == current_player

func can_place_stone_at(position: Vector2i) -> bool:
	var result = error_manager.validate_placement(selected_stone_type, position, game_state)
	return result.success

func can_place_on_square(square: BoardSquare) -> bool:
	return not square.has_standing_stone()

func can_start_movement_from(position: Vector2i) -> bool:
	return can_select_source(position) and not game_state.is_opening_turn()

# Get game statistics (consolidated performance data)
func get_game_stats() -> Dictionary:
	var current_time = Time.get_ticks_msec()
	total_game_time = (current_time - game_start_time) / 1000.0
	
	var stats = {
		"moves_executed": moves_executed,
		"current_turn": turn_number,
		"current_player": current_player,
		"game_time_seconds": total_game_time,
		"game_over": game_over
	}
	
	# Add service statistics
	if move_execution_service:
		stats["execution_service"] = move_execution_service.get_performance_stats()
	
	if error_manager:
		stats["error_manager"] = error_manager.get_error_stats()
	
	if game_state_signals:
		stats["signals"] = game_state_signals.get_performance_stats()
	
	return stats