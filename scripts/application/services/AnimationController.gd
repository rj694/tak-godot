# Animation Controller - Visual animation management
# Focused single responsibility: handle visual animations only
# Replaces complex animation systems with clean, simple approach
class_name AnimationController
extends RefCounted

# Animation components
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve
var ui_service: UIService

# Animation state tracking
var active_animations: Array[Dictionary] = []
var animation_enabled: bool = true

# Animation types
enum AnimationType {
	STONE_PLACEMENT,
	STACK_MOVEMENT,
	BOARD_HIGHLIGHT,
	UI_TRANSITION,
	WIN_EFFECT
}

# Constructor
func _init(p_board_visual: BoardVisual, p_white_reserve: StoneReserve, p_black_reserve: StoneReserve, p_ui_service: UIService):
	board_visual = p_board_visual
	white_reserve = p_white_reserve
	black_reserve = p_black_reserve
	ui_service = p_ui_service

# Animate stone placement
func animate_stone_placement(position: Vector2i, stone: Stone, duration: float = 0.3):
	if not animation_enabled:
		return
	
	var square_visual = board_visual.get_square_visual(position.x, position.y) if board_visual else null
	if not square_visual:
		return
	
	# Create animation data
	var animation = {
		"type": AnimationType.STONE_PLACEMENT,
		"position": position,
		"stone": stone,
		"duration": duration,
		"start_time": Time.get_ticks_msec(),
		"target": square_visual
	}
	
	active_animations.append(animation)
	
	# Trigger placement animation on square visual
	if square_visual.has_method("animate_stone_placement"):
		square_visual.animate_stone_placement(stone, duration)

# Animate stack movement
func animate_stack_movement(source: Vector2i, path: Array[Vector2i], stones: Array[Stone], duration: float = 0.5):
	if not animation_enabled or path.is_empty():
		return
	
	var animation = {
		"type": AnimationType.STACK_MOVEMENT,
		"source": source,
		"path": path,
		"stones": stones,
		"duration": duration,
		"start_time": Time.get_ticks_msec()
	}
	
	active_animations.append(animation)
	
	# Animate movement along path
	animate_movement_path(source, path, stones, duration)

# Animate board highlighting (adjacency, roads, etc.)
func animate_board_highlight(positions: Array[Vector2i], highlight_type: String, duration: float = 2.0):
	if not animation_enabled or not board_visual:
		return
	
	var animation = {
		"type": AnimationType.BOARD_HIGHLIGHT,
		"positions": positions,
		"highlight_type": highlight_type,
		"duration": duration,
		"start_time": Time.get_ticks_msec()
	}
	
	active_animations.append(animation)
	
	# Apply highlighting
	match highlight_type:
		"adjacency":
			animate_adjacency_highlight(positions, duration)
		"road":
			animate_road_highlight(positions, duration)
		"edge":
			animate_edge_highlight(positions, duration)

# Animate UI transitions
func animate_ui_transition(transition_type: String, duration: float = 0.25):
	if not animation_enabled or not ui_service:
		return
	
	var animation = {
		"type": AnimationType.UI_TRANSITION,
		"transition_type": transition_type,
		"duration": duration,
		"start_time": Time.get_ticks_msec()
	}
	
	active_animations.append(animation)
	
	# Trigger UI animation
	match transition_type:
		"game_over":
			ui_service.animate_game_over_show(duration)
		"turn_change":
			ui_service.animate_turn_transition(duration)

# Animate win effects (road highlight, victory display)
func animate_win_effects(winner: Stone.Player, win_type: CoreGameState.EndCondition, road_positions: Array[Vector2i] = []):
	if not animation_enabled:
		return
	
	var animation = {
		"type": AnimationType.WIN_EFFECT,
		"winner": winner,
		"win_type": win_type,
		"road_positions": road_positions,
		"duration": 3.0,
		"start_time": Time.get_ticks_msec()
	}
	
	active_animations.append(animation)
	
	# Animate based on win type
	match win_type:
		CoreGameState.EndCondition.ROAD_WIN:
			animate_road_victory(road_positions, winner)
		CoreGameState.EndCondition.FLAT_WIN:
			animate_flat_victory(winner)

# Process active animations (called from game loop)
func process_animations(delta: float):
	if not animation_enabled:
		return
	
	# Update active animations
	var current_time = Time.get_ticks_msec()
	var completed_animations: Array[int] = []
	
	for i in range(active_animations.size()):
		var animation = active_animations[i]
		var elapsed = (current_time - animation["start_time"]) / 1000.0
		var progress = elapsed / animation["duration"]
		
		if progress >= 1.0:
			completed_animations.append(i)
		else:
			update_animation(animation, progress)
	
	# Remove completed animations (reverse order to maintain indices)
	for i in range(completed_animations.size() - 1, -1, -1):
		var index = completed_animations[i]
		complete_animation(active_animations[index])
		active_animations.remove_at(index)

# Enable/disable animations
func set_animation_enabled(enabled: bool):
	animation_enabled = enabled
	
	# Stop all active animations if disabled
	if not enabled:
		clear_all_animations()

# Clear all active animations
func clear_all_animations():
	for animation in active_animations:
		complete_animation(animation)
	active_animations.clear()

# Private animation implementation methods

func animate_movement_path(source: Vector2i, path: Array[Vector2i], stones: Array[Stone], duration: float):
	# Create floating visual for stack movement
	# This would integrate with the existing FloatingStackVisual system
	pass

func animate_adjacency_highlight(positions: Array[Vector2i], duration: float):
	if board_visual:
		var squares: Array[BoardSquare] = []
		for pos in positions:
			var square = board_visual.get_board().get_square(pos.x, pos.y)
			if square:
				squares.append(square)
		
		board_visual.highlight_squares(squares, true)
		
		# Auto-clear after duration (would need timer integration)

func animate_road_highlight(positions: Array[Vector2i], duration: float):
	if board_visual:
		board_visual.highlight_road(positions, true)

func animate_edge_highlight(positions: Array[Vector2i], duration: float):
	animate_adjacency_highlight(positions, duration)  # Same as adjacency for now

func animate_road_victory(road_positions: Array[Vector2i], winner: Stone.Player):
	# Highlight winning road with special effects
	animate_road_highlight(road_positions, 3.0)
	
	# Additional victory effects could be added here

func animate_flat_victory(winner: Stone.Player):
	# Victory effects for flat win
	# Could include board-wide effects or UI animations
	pass

func update_animation(animation: Dictionary, progress: float):
	# Update animation based on progress (0.0 to 1.0)
	match animation["type"]:
		AnimationType.STONE_PLACEMENT:
			update_placement_animation(animation, progress)
		AnimationType.STACK_MOVEMENT:
			update_movement_animation(animation, progress)
		AnimationType.UI_TRANSITION:
			update_ui_animation(animation, progress)

func complete_animation(animation: Dictionary):
	# Finalize animation when complete
	match animation["type"]:
		AnimationType.BOARD_HIGHLIGHT:
			complete_highlight_animation(animation)

func complete_highlight_animation(animation: Dictionary):
	var positions = animation.get("positions", [])
	
	# Clear highlighting
	if board_visual:
		match animation.get("highlight_type", ""):
			"adjacency", "edge":
				var squares: Array[BoardSquare] = []
				for pos in positions:
					var square = board_visual.get_board().get_square(pos.x, pos.y)
					if square:
						squares.append(square)
				board_visual.highlight_squares(squares, false)
			"road":
				board_visual.highlight_road(positions, false)

func update_placement_animation(animation: Dictionary, progress: float):
	# Update stone placement animation progress
	pass

func update_movement_animation(animation: Dictionary, progress: float):
	# Update stack movement animation progress
	pass

func update_ui_animation(animation: Dictionary, progress: float):
	# Update UI animation progress
	pass

# Get animation status for debugging
func get_animation_status() -> Dictionary:
	return {
		"animation_enabled": animation_enabled,
		"active_animations": active_animations.size(),
		"animation_types": get_active_animation_types()
	}

func get_active_animation_types() -> Array[String]:
	var types: Array[String] = []
	for animation in active_animations:
		var type_name = AnimationType.keys()[animation["type"]]
		if type_name not in types:
			types.append(type_name)
	return types