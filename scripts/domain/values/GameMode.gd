# Game mode configuration for Tak - defines different gameplay configurations
# Supports human vs human gameplay
# Provides structured approach to game setup and player management
class_name GameMode
extends RefCounted

# Available game modes
enum Mode {
	HUMAN_VS_HUMAN  # Two human players
}

# Game configuration structure
class GameConfiguration:
	var mode: Mode
	var board_size: int
	var white_player_type: IPlayer.PlayerType
	var black_player_type: IPlayer.PlayerType
	var custom_player_names: Dictionary = {}  # Color -> custom name
	var show_tak_notifications: bool = true
	var show_debug_info: bool = false
	var additional_settings: Dictionary = {}
	
	func _init(p_mode: Mode = Mode.HUMAN_VS_HUMAN, p_board_size: int = 5):
		mode = p_mode
		board_size = p_board_size
		setup_player_types_from_mode()
	
	# Set player types based on game mode
	func setup_player_types_from_mode():
		match mode:
			Mode.HUMAN_VS_HUMAN:
				white_player_type = IPlayer.PlayerType.HUMAN
				black_player_type = IPlayer.PlayerType.HUMAN
	
	# Get display name for this game mode
	func get_display_name() -> String:
		match mode:
			Mode.HUMAN_VS_HUMAN:
				return "Human vs Human"
			_:
				return "Unknown Mode"
	
	# Get description of the game configuration
	func get_description() -> String:
		return "%s on %dx%d board" % [get_display_name(), board_size, board_size]
	
	# Validate configuration
	func is_valid() -> bool:
		return board_size >= 3 and board_size <= 8
	
	# Get validation error message
	func get_validation_error() -> String:
		if board_size < 3 or board_size > 8:
			return "Board size must be between 3 and 8"
		return ""

# Core properties
var current_configuration: GameConfiguration

# Constructor
func _init(initial_mode: Mode = Mode.HUMAN_VS_HUMAN, board_size: int = 5):
	current_configuration = GameConfiguration.new(initial_mode, board_size)

# Get current game configuration
func get_configuration() -> GameConfiguration:
	return current_configuration

# Set new game configuration
func set_configuration(config: GameConfiguration) -> bool:
	if not config.is_valid():
		push_error("Invalid game configuration: %s" % config.get_validation_error())
		return false
	
	current_configuration = config
	return true

# Quick configuration methods

# Configure human vs human game
func set_human_vs_human(board_size: int = 5) -> bool:
	var config = GameConfiguration.new(Mode.HUMAN_VS_HUMAN, board_size)
	return set_configuration(config)

# Utility methods

# Check if current mode includes human players
func has_human_players() -> bool:
	return true  # Always true since we only support human vs human

# Check if mode is human vs human
func is_human_vs_human() -> bool:
	return current_configuration.mode == Mode.HUMAN_VS_HUMAN

# Get player type for specific color
func get_player_type(player_color: Stone.Player) -> IPlayer.PlayerType:
	return IPlayer.PlayerType.HUMAN  # Always human

# Set custom player name
func set_player_name(player_color: Stone.Player, name: String):
	current_configuration.custom_player_names[player_color] = name

# Get custom player name (returns empty string if none set)
func get_player_name(player_color: Stone.Player) -> String:
	return current_configuration.custom_player_names.get(player_color, "")

# Static factory methods for common configurations

# Create standard human vs human configuration
static func create_human_vs_human(board_size: int = 5) -> GameMode:
	return GameMode.new(Mode.HUMAN_VS_HUMAN, board_size)

# Create from legacy player color integer (for backward compatibility)
static func create_from_legacy_cpu_color(cpu_player_color: int, board_size: int = 5) -> GameMode:
	# Always return human vs human regardless of input
	return create_human_vs_human(board_size)

# Get game mode statistics for analysis
func get_statistics() -> Dictionary:
	return {
		"mode": Mode.keys()[current_configuration.mode],
		"display_name": current_configuration.get_display_name(),
		"board_size": current_configuration.board_size,
		"has_human_players": has_human_players(),
		"white_player_type": IPlayer.PlayerType.keys()[current_configuration.white_player_type],
		"black_player_type": IPlayer.PlayerType.keys()[current_configuration.black_player_type],
		"custom_names": current_configuration.custom_player_names,
		"configuration_valid": current_configuration.is_valid()
	}