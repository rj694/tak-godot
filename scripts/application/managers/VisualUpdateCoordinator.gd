# Visual Update Coordinator - Manages all visual updates and animations
# Extracted from GameController to follow Single Responsibility Principle
# Coordinates board visuals, reserves, UI updates, and animations
class_name VisualUpdateCoordinator
extends RefCounted

# Signals for visual events
signal visual_update_started()
signal visual_update_completed()
signal animation_started(animation_type: String)
signal animation_completed(animation_type: String)

# Core references
var game_state: GameState
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve
var ui_service: UIService
var camera_controller: CameraController
var logger = TakLogger.get_global()

# Floating stack visual management
var floating_stack_visual: FloatingStackVisual = null

# Animation settings
var enable_animations: bool = true
var animation_speed: float = 1.0

# Initialise the coordinator
func initialise(p_game_state: GameState, p_board_visual: BoardVisual, p_white_reserve: StoneReserve, p_black_reserve: StoneReserve, p_ui_service: UIService, p_camera_controller: CameraController):
	game_state = p_game_state
	board_visual = p_board_visual
	white_reserve = p_white_reserve
	black_reserve = p_black_reserve
	ui_service = p_ui_service
	camera_controller = p_camera_controller

# Update all visual components
func update_all_visuals():
	visual_update_started.emit()
	
	update_board_visuals()
	update_reserve_visuals()
	update_ui_displays()
	update_turn_indicators()
	
	visual_update_completed.emit()

# Update board visual state
func update_board_visuals():
	if not board_visual:
		return
	
	logger.debug("VisualUpdateCoordinator", "Updating board visuals")
	board_visual.update_all_squares()

# Update reserve visual state
func update_reserve_visuals():
	if not white_reserve or not black_reserve or not game_state:
		return
	
	logger.debug("VisualUpdateCoordinator", "Updating reserve visuals")
	
	# Update stone counts
	var inventory = game_state.get_inventory(Stone.Player.WHITE)
	white_reserve.update_stone_counts(inventory.flats, inventory.capstones)
	
	inventory = game_state.get_inventory(Stone.Player.BLACK)
	black_reserve.update_stone_counts(inventory.flats, inventory.capstones)
	
	# Update active states based on current player
	var current_player = game_state.get_current_player()
	var is_opening = game_state.is_opening_turn()
	
	if is_opening:
		# During opening, the opposite player's reserve is active
		var active_player = Stone.Player.BLACK if current_player == Stone.Player.WHITE else Stone.Player.WHITE
		white_reserve.set_active(active_player == Stone.Player.WHITE)
		black_reserve.set_active(active_player == Stone.Player.BLACK)
	else:
		# During normal play, current player's reserve is active
		white_reserve.set_active(current_player == Stone.Player.WHITE)
		black_reserve.set_active(current_player == Stone.Player.BLACK)

# Update UI displays
func update_ui_displays():
	if not ui_service or not game_state:
		return
	
	logger.debug("VisualUpdateCoordinator", "Updating UI displays")
	
	# Update game info
	ui_service.update_game_info(
		game_state.get_current_player(),
		game_state.get_turn_number(),
		game_state.is_opening_turn()
	)
	
	# Update board state info
	var board_info = {
		"size": game_state.board.size,
		"total_squares": game_state.board.size * game_state.board.size,
		"occupied_squares": _count_occupied_squares(),
		"white_road": game_state.board.has_road(Stone.Player.WHITE),
		"black_road": game_state.board.has_road(Stone.Player.BLACK)
	}
	ui_service.update_board_state(board_info)

# Update turn indicators
func update_turn_indicators():
	if not ui_service or not game_state:
		return
	
	var current_player = game_state.get_current_player()
	ui_service.highlight_current_player(current_player)

# Show movement feedback at position
func show_movement_feedback(position: Vector2i, feedback_type: String):
	if not board_visual:
		return
	
	logger.debug("VisualUpdateCoordinator", "Showing %s feedback at %s" % [feedback_type, position])
	
	match feedback_type:
		"source_selected":
			highlight_square(position, Color.GREEN, 0.5)
		"invalid_source":
			highlight_square(position, Color.RED, 0.3)
		"invalid_position":
			highlight_square(position, Color.RED, 0.3)
		"invalid_diagonal":
			highlight_square(position, Color.ORANGE, 0.3)
		"blocked_by_wall":
			highlight_square(position, Color.DARK_RED, 0.3)
		"exceeds_carry_limit":
			highlight_square(position, Color.YELLOW, 0.3)
		"cleanup_visual":
			clear_square_highlight(position)

# Highlight a board square
func highlight_square(position: Vector2i, colour: Color, duration: float):
	var square_visual = board_visual.get_square_visual(position.x, position.y)
	if square_visual:
		square_visual.set_highlight(colour, duration)

# Clear square highlight
func clear_square_highlight(position: Vector2i):
	var square_visual = board_visual.get_square_visual(position.x, position.y)
	if square_visual:
		square_visual.clear_highlight()

# Create floating stack visual for movement
func create_floating_stack(stones: Array[Stone], source_position: Vector2i):
	cleanup_floating_stack()
	
	if stones.is_empty():
		logger.warning("VisualUpdateCoordinator", "Cannot create floating stack with no stones")
		return
	
	logger.info("VisualUpdateCoordinator", "Creating floating stack with %d stones from %s" % [stones.size(), source_position])
	
	# Create the floating stack visual
	floating_stack_visual = FloatingStackVisual.new()
	floating_stack_visual.name = "FloatingStack"
	
	# Add to board visual
	if board_visual:
		board_visual.add_child(floating_stack_visual)
		
		# Position at source
		var world_pos = board_visual.get_world_position_for_square(source_position.x, source_position.y)
		floating_stack_visual.global_position = world_pos
		
		# Initialise with stones
		floating_stack_visual.set_stones(stones)
		
		# Start floating animation
		if enable_animations:
			animate_floating_stack_lift()

# Update floating stack position
func update_floating_stack_position(new_position: Vector2i):
	if not floating_stack_visual or not board_visual:
		return
	
	var world_pos = board_visual.get_world_position_for_square(new_position.x, new_position.y)
	
	if enable_animations:
		animate_floating_stack_move(world_pos)
	else:
		floating_stack_visual.global_position = world_pos

# Animate floating stack lift
func animate_floating_stack_lift():
	if not floating_stack_visual:
		return
	
	animation_started.emit("stack_lift")
	
	var tween = floating_stack_visual.create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	
	var lift_height = 1.0
	var current_pos = floating_stack_visual.position
	tween.tween_property(floating_stack_visual, "position:y", current_pos.y + lift_height, 0.3 / animation_speed)
	
	tween.finished.connect(func(): animation_completed.emit("stack_lift"))

# Animate floating stack movement
func animate_floating_stack_move(target_position: Vector3):
	if not floating_stack_visual:
		return
	
	animation_started.emit("stack_move")
	
	var tween = floating_stack_visual.create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN_OUT)
	
	# Move to target position while maintaining height
	var current_height = floating_stack_visual.position.y
	target_position.y = current_height
	tween.tween_property(floating_stack_visual, "global_position", target_position, 0.4 / animation_speed)
	
	tween.finished.connect(func(): animation_completed.emit("stack_move"))

# Cleanup floating stack visual
func cleanup_floating_stack():
	if floating_stack_visual:
		floating_stack_visual.queue_free()
		floating_stack_visual = null

# Hide stones at position (for movement visualisation)
func hide_source_stones(position: Vector2i, count: int):
	var square_visual = board_visual.get_square_visual(position.x, position.y)
	if square_visual:
		square_visual.hide_top_stones(count)

# Show all stones at position
func show_all_stones(position: Vector2i):
	var square_visual = board_visual.get_square_visual(position.x, position.y)
	if square_visual:
		square_visual.show_all_stones()

# Place stone visually during movement
func place_stone_visually(stone: Stone, position: Vector2i):
	var square_visual = board_visual.get_square_visual(position.x, position.y)
	if square_visual:
		square_visual.add_temporary_stone(stone)

# Clear temporary visual stones
func clear_temporary_stones(position: Vector2i):
	var square_visual = board_visual.get_square_visual(position.x, position.y)
	if square_visual:
		square_visual.clear_temporary_stones()

# Animate stone placement
func animate_stone_placement(stone: Stone, position: Vector2i):
	if not enable_animations:
		place_stone_visually(stone, position)
		return
	
	animation_started.emit("stone_placement")
	
	var square_visual = board_visual.get_square_visual(position.x, position.y)
	if square_visual:
		# Create placement animation
		var stone_visual = square_visual.add_temporary_stone(stone)
		if stone_visual:
			# Animate drop from above
			var original_pos = stone_visual.position
			stone_visual.position.y += 2.0
			
			var tween = stone_visual.create_tween()
			tween.set_trans(Tween.TRANS_BOUNCE)
			tween.set_ease(Tween.EASE_OUT)
			tween.tween_property(stone_visual, "position", original_pos, 0.5 / animation_speed)
			
			tween.finished.connect(func(): animation_completed.emit("stone_placement"))

# Show victory animation
func show_victory_animation(winner: Stone.Player):
	if not enable_animations:
		return
	
	animation_started.emit("victory")
	
	# Highlight winning player's reserves
	if winner == Stone.Player.WHITE:
		animate_reserve_victory(white_reserve)
	else:
		animate_reserve_victory(black_reserve)
	
	# Could add more victory effects here
	animation_completed.emit("victory")

# Animate reserve for victory
func animate_reserve_victory(reserve: StoneReserve):
	if not reserve:
		return
	
	# Pulse animation
	var tween = reserve.create_tween()
	tween.set_loops(3)
	tween.set_trans(Tween.TRANS_SINE)
	
	var original_scale = reserve.scale
	tween.tween_property(reserve, "scale", original_scale * 1.1, 0.3 / animation_speed)
	tween.tween_property(reserve, "scale", original_scale, 0.3 / animation_speed)

# Count occupied squares on the board
func _count_occupied_squares() -> int:
	if not game_state:
		return 0
	
	var count = 0
	for x in range(game_state.board.size):
		for y in range(game_state.board.size):
			var square = game_state.board.get_square(x, y)
			if square and not square.is_empty():
				count += 1
	return count

# Get coordinator state for debugging
func get_coordinator_state() -> Dictionary:
	return {
		"animations_enabled": enable_animations,
		"animation_speed": animation_speed,
		"has_floating_stack": floating_stack_visual != null
	}