# Parameter object for execution context
# Replaces multiple parameters in IExecutionStrategy and TurnExecutor
class_name ExecutionContextParams
extends RefCounted

# Core execution components
var game_state: GameState
var observable_game_state: ObservableGameState

# Visual components (optional)
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve

# UI and interaction components (optional)
var camera: Camera3D
var ui_service: UIService
var game_controller: Node  # Avoid circular dependency
var audio_player: AudioStreamPlayer

# Execution options
var enable_visual_updates: bool = true
var enable_audio_feedback: bool = true
var enable_animations: bool = true
var animation_speed: float = 1.0

# Constructor with minimal required parameters
func _init(p_game_state: GameState = null, p_observable_state: ObservableGameState = null):
	if p_observable_state:
		observable_game_state = p_observable_state
		game_state = p_observable_state.game_state if p_observable_state.has_method("get_game_state") else p_game_state
	elif p_game_state:
		game_state = p_game_state
		observable_game_state = ObservableGameState.new(p_game_state)

# Builder methods for visual components
func with_board_visual(visual: BoardVisual) -> ExecutionContextParams:
	board_visual = visual
	return self

func with_reserves(white: StoneReserve, black: StoneReserve) -> ExecutionContextParams:
	white_reserve = white
	black_reserve = black
	return self

func with_ui_components(p_camera: Camera3D, p_ui_service: UIService) -> ExecutionContextParams:
	camera = p_camera
	ui_service = p_ui_service
	return self

func with_controller(controller: Node) -> ExecutionContextParams:
	game_controller = controller
	return self

func with_audio(player: AudioStreamPlayer) -> ExecutionContextParams:
	audio_player = player
	enable_audio_feedback = true
	return self

# Builder methods for execution options
func with_visual_updates(enabled: bool) -> ExecutionContextParams:
	enable_visual_updates = enabled
	return self

func with_animations(enabled: bool, speed: float = 1.0) -> ExecutionContextParams:
	enable_animations = enabled
	animation_speed = speed
	return self

# Check if context has visual components
func has_visual_components() -> bool:
	return board_visual != null and white_reserve != null and black_reserve != null

# Check if context has UI components
func has_ui_components() -> bool:
	return ui_service != null and camera != null

# Check if context is minimal (game state only)
func is_minimal() -> bool:
	return not has_visual_components() and not has_ui_components()

# Validate required components
func validate() -> String:
	if not game_state and not observable_game_state:
		return "Either GameState or ObservableGameState is required"
	return ""

# Convert to dictionary for legacy compatibility
func to_dict() -> Dictionary:
	return {
		"game_state": game_state,
		"observable_game_state": observable_game_state,
		"board_visual": board_visual,
		"white_reserve": white_reserve,
		"black_reserve": black_reserve,
		"camera": camera,
		"ui_service": ui_service,
		"game_controller": game_controller,
		"audio_player": audio_player,
		"enable_visual_updates": enable_visual_updates,
		"enable_audio_feedback": enable_audio_feedback,
		"enable_animations": enable_animations,
		"animation_speed": animation_speed
	}