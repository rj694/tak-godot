# Player Configuration V2 - Updated for Phase 3 standardisation
# Manages player setup without interface abstractions - uses concrete classes
# Simplified configuration management following Godot-native patterns
class_name PlayerConfigurationV2
extends RefCounted

# Player types (enum without interface dependency)
enum PlayerType {
	HUMAN,        # Human player using input
	AI_EASY,      # Future: Easy AI player
	AI_MEDIUM,    # Future: Medium AI player  
	AI_HARD       # Future: Hard AI player
}

# Player setup result (using concrete classes)
class SetupResult:
	var success: bool
	var white_player: HumanPlayer
	var black_player: HumanPlayer
	var error_message: String
	
	func _init(p_success: bool = false, p_white: HumanPlayer = null, p_black: HumanPlayer = null, p_error: String = ""):
		success = p_success
		white_player = p_white
		black_player = p_black
		error_message = p_error

# Player validation result  
class ValidationResult:
	var is_valid: bool
	var error_message: String
	var warnings: Array[String]
	
	func _init(p_valid: bool = false, p_error: String = "", p_warnings: Array[String] = []):
		is_valid = p_valid
		error_message = p_error
		var empty_warnings: Array[String] = []
		warnings = p_warnings if p_warnings.size() > 0 else empty_warnings

# Configuration structure (simplified from GameMode dependency)
class GameConfiguration:
	var board_size: int = 5
	var white_player_type: PlayerType = PlayerType.HUMAN
	var black_player_type: PlayerType = PlayerType.HUMAN
	var time_limit_minutes: int = 0  # 0 = no time limit
	var enable_tak_notifications: bool = true
	
	func is_valid() -> bool:
		return board_size >= 3 and board_size <= 8
	
	func get_validation_error() -> String:
		if board_size < 3 or board_size > 8:
			return "Board size must be between 3 and 8"
		return ""

# Core properties (simplified)
var game_configuration: GameConfiguration
var game_state: GameState
var current_players: Dictionary = {} # Stone.Player -> HumanPlayer

# Error manager for unified error handling
var error_manager: TakErrorManager

# Constructor (simplified)
func _init(p_game_state: GameState, p_config: GameConfiguration = null):
	game_state = p_game_state
	game_configuration = p_config if p_config else GameConfiguration.new()
	error_manager = TakErrorManager.get_instance()

# Setup players based on configuration (concrete classes only)
func setup_players() -> SetupResult:
	# Validate configuration first
	var validation = validate_configuration()
	if not validation.is_valid:
		return SetupResult.new(false, null, null, validation.error_message)
	
	# Create white player
	var white_player = create_player_for_color(Stone.Player.WHITE, game_configuration.white_player_type)
	if not white_player:
		return SetupResult.new(false, null, null, "Failed to create white player")
	
	# Create black player
	var black_player = create_player_for_color(Stone.Player.BLACK, game_configuration.black_player_type)
	if not black_player:
		return SetupResult.new(false, null, null, "Failed to create black player")
	
	# Store players
	current_players[Stone.Player.WHITE] = white_player
	current_players[Stone.Player.BLACK] = black_player
	
	print("PlayerConfigurationV2: Successfully created players for %dx%d game" % [game_configuration.board_size, game_configuration.board_size])
	
	return SetupResult.new(true, white_player, black_player)

# Create player for specific colour (direct instantiation)
func create_player_for_color(player_color: Stone.Player, player_type: PlayerType) -> HumanPlayer:
	match player_type:
		PlayerType.HUMAN:
			# Create human decision maker directly (no interface)
			var decision_maker = create_decision_maker_for_player(player_color, player_type)
			if not decision_maker:
				return null
			
			# Create human player directly (no interface) 
			var player = HumanPlayer.new()
			# Note: Updated constructor would need to be implemented without IPlayer interface
			# For now, we'll create a simplified version
			
			return player
		
		_:
			error_manager.log_error(TakErrorManager.ErrorType.VALIDATION, "Unsupported player type: %s" % PlayerType.keys()[player_type])
			return null

# Create decision maker for specific player (concrete class return)
func create_decision_maker_for_player(player_color: Stone.Player, player_type: PlayerType) -> HumanMoveDecisionMaker:
	match player_type:
		PlayerType.HUMAN:
			# Direct instantiation - no interface reference
			return HumanMoveDecisionMaker.new()
		_:
			error_manager.log_error(TakErrorManager.ErrorType.VALIDATION, "Unsupported player type for decision maker: %s" % PlayerType.keys()[player_type])
			return null

# Validate current configuration
func validate_configuration() -> ValidationResult:
	var warnings: Array[String] = []
	
	# Validate game configuration
	if not game_configuration.is_valid():
		return ValidationResult.new(false, game_configuration.get_validation_error(), warnings)
	
	# Check board size
	if game_configuration.board_size < 3 or game_configuration.board_size > 8:
		return ValidationResult.new(false, "Invalid board size: %d" % game_configuration.board_size, warnings)
	
	# For now, only support human players (AI players would be future enhancement)
	if game_configuration.white_player_type != PlayerType.HUMAN:
		return ValidationResult.new(false, "White player must be human (AI not yet implemented)", warnings)
	
	if game_configuration.black_player_type != PlayerType.HUMAN:
		return ValidationResult.new(false, "Black player must be human (AI not yet implemented)", warnings)
	
	return ValidationResult.new(true, "", warnings)

# Get current player for specific colour (concrete class return)
func get_player(player_color: Stone.Player) -> HumanPlayer:
	return current_players.get(player_color, null)

# Get all current players (concrete classes)
func get_all_players() -> Dictionary:
	return current_players.duplicate()

# Check if specific player is human
func is_human_player(player_color: Stone.Player) -> bool:
	var player = get_player(player_color)
	return player != null  # Since we only support human players currently

# Update game configuration
func update_configuration(new_config: GameConfiguration) -> bool:
	var validation = ValidationResult.new(true)
	
	# Create temporary configuration for validation
	var old_config = game_configuration
	game_configuration = new_config
	
	validation = validate_configuration()
	
	if validation.is_valid:
		print("PlayerConfigurationV2: Configuration updated successfully")
		return true
	else:
		# Restore old configuration
		game_configuration = old_config
		error_manager.log_error(TakErrorManager.ErrorType.VALIDATION, "Invalid configuration: %s" % validation.error_message)
		return false

# Get current configuration
func get_configuration() -> GameConfiguration:
	return game_configuration

# Reset all players
func reset_players():
	current_players.clear()
	print("PlayerConfigurationV2: All players cleared")

# Factory method for common configurations
static func create_human_vs_human(game_state: GameState, board_size: int = 5) -> PlayerConfigurationV2:
	var config = GameConfiguration.new()
	config.board_size = board_size
	config.white_player_type = PlayerType.HUMAN
	config.black_player_type = PlayerType.HUMAN
	
	return PlayerConfigurationV2.new(game_state, config)

# Get configuration summary for debugging
func get_configuration_summary() -> String:
	return "Board: %dx%d, White: %s, Black: %s" % [
		game_configuration.board_size,
		game_configuration.board_size,
		PlayerType.keys()[game_configuration.white_player_type],
		PlayerType.keys()[game_configuration.black_player_type]
	]