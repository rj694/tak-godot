# Parameter object for game initialisation
# Replaces multiple parameters in GameController.initialise and similar methods
class_name GameInitParams
extends RefCounted

# Core game components
var game_state: GameState
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve
var camera: Camera3D
var ui_root: Control

# Optional settings
var show_tak_notifications: bool = true
var show_debug_info: bool = false
var enable_sound: bool = true
var enable_animations: bool = true

# Constructor with required parameters
func _init(p_game_state: GameState, p_board_visual: BoardVisual, 
           p_white_reserve: StoneReserve, p_black_reserve: StoneReserve,
           p_camera: Camera3D, p_ui_root: Control):
	game_state = p_game_state
	board_visual = p_board_visual
	white_reserve = p_white_reserve
	black_reserve = p_black_reserve
	camera = p_camera
	ui_root = p_ui_root

# Builder pattern methods for optional parameters
func with_tak_notifications(enabled: bool) -> GameInitParams:
	show_tak_notifications = enabled
	return self

func with_debug_info(enabled: bool) -> GameInitParams:
	show_debug_info = enabled
	return self

func with_sound(enabled: bool) -> GameInitParams:
	enable_sound = enabled
	return self

func with_animations(enabled: bool) -> GameInitParams:
	enable_animations = enabled
	return self

# Validate all required components are present
func validate() -> String:
	if not game_state:
		return "GameState is required"
	if not board_visual:
		return "BoardVisual is required"
	if not white_reserve:
		return "White StoneReserve is required"
	if not black_reserve:
		return "Black StoneReserve is required"
	if not camera:
		return "Camera3D is required"
	if not ui_root:
		return "UI root Control is required"
	return ""

# Get all visual components
func get_visual_components() -> Dictionary:
	return {
		"board_visual": board_visual,
		"white_reserve": white_reserve,
		"black_reserve": black_reserve,
		"camera": camera,
		"ui_root": ui_root
	}

# Get all game settings
func get_settings() -> Dictionary:
	return {
		"show_tak_notifications": show_tak_notifications,
		"show_debug_info": show_debug_info,
		"enable_sound": enable_sound,
		"enable_animations": enable_animations
	}