# Player configuration management for Tak games
# Manages player setup, creation, and validation for human vs human games
# Provides centralized player management for human players
class_name PlayerConfiguration
extends RefCounted

# Player setup result
class SetupResult:
	var success: bool
	var white_player: IPlayer
	var black_player: IPlayer
	var error_message: String
	
	func _init(p_success: bool = false, p_white: IPlayer = null, p_black: IPlayer = null, p_error: String = ""):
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

# Core properties
var game_mode: GameMode
var game_state: GameState
var current_players: Dictionary = {} # Color -> IPlayer

# Constructor
func _init(p_game_mode: GameMode, p_game_state: GameState):
	game_mode = p_game_mode
	game_state = p_game_state

# Setup players based on current game mode configuration
func setup_players() -> SetupResult:
	var config = game_mode.get_configuration()
	
	# Validate configuration first
	var validation = validate_configuration()
	if not validation.is_valid:
		return SetupResult.new(false, null, null, validation.error_message)
	
	# Create players
	var white_player = create_player_for_color(Stone.Player.WHITE)
	var black_player = create_player_for_color(Stone.Player.BLACK)
	
	if not white_player or not black_player:
		return SetupResult.new(false, null, null, "Failed to create players")
	
	# Store references
	current_players[Stone.Player.WHITE] = white_player
	current_players[Stone.Player.BLACK] = black_player
	
	return SetupResult.new(true, white_player, black_player, "")

# Create player for specific color based on configuration
func create_player_for_color(player_color: Stone.Player) -> IPlayer:
	var config = game_mode.get_configuration()
	var player_type = config.white_player_type if player_color == Stone.Player.WHITE else config.black_player_type
	
	# Create player info
	var custom_name = game_mode.get_player_name(player_color)
	var player_info = IPlayer.create_human_info(player_color, custom_name)
	
	# Create decision maker
	var decision_maker = create_decision_maker_for_player(player_color, player_type)
	if not decision_maker:
		return null
	
	# Create appropriate player type
	match player_type:
		IPlayer.PlayerType.HUMAN:
			return HumanPlayer.new(player_info, game_state, decision_maker)
		_:
			push_error("Unsupported player type: %s" % IPlayer.PlayerType.keys()[player_type])
			return null

# Create decision maker for specific player
func create_decision_maker_for_player(player_color: Stone.Player, player_type: IPlayer.PlayerType) -> IMoveDecisionMaker:
	match player_type:
		IPlayer.PlayerType.HUMAN:
			return HumanMoveDecisionMaker.new(game_state, player_color)
		_:
			push_error("Unsupported player type for decision maker: %s" % IPlayer.PlayerType.keys()[player_type])
			return null

# Validate current configuration
func validate_configuration() -> ValidationResult:
	var config = game_mode.get_configuration()
	var warnings: Array[String] = []
	
	# Validate game mode configuration
	if not config.is_valid():
		return ValidationResult.new(false, config.get_validation_error(), warnings)
	
	# Check board size
	if config.board_size < 3 or config.board_size > 8:
		return ValidationResult.new(false, "Invalid board size: %d" % config.board_size, warnings)
	
	# Ensure we have valid player types
	if config.white_player_type != IPlayer.PlayerType.HUMAN:
		return ValidationResult.new(false, "White player must be human", warnings)
	
	if config.black_player_type != IPlayer.PlayerType.HUMAN:
		return ValidationResult.new(false, "Black player must be human", warnings)
	
	return ValidationResult.new(true, "", warnings)

# Get current player for specific color
func get_player(player_color: Stone.Player) -> IPlayer:
	return current_players.get(player_color, null)

# Get all current players
func get_all_players() -> Dictionary:
	return current_players.duplicate()

# Check if players are currently set up
func has_players() -> bool:
	return current_players.has(Stone.Player.WHITE) and current_players.has(Stone.Player.BLACK)

# Clean up current players
func cleanup_players():
	for player in current_players.values():
		if player and player.has_method("cleanup"):
			player.cleanup()
	current_players.clear()

# Update game state for all players
func update_game_state(new_game_state: GameState):
	game_state = new_game_state
	for player in current_players.values():
		if player:
			player.set_game_state(new_game_state)

# Get game mode reference
func get_game_mode() -> GameMode:
	return game_mode

# Set new game mode (requires player recreation)
func set_game_mode(new_game_mode: GameMode) -> bool:
	cleanup_players()
	game_mode = new_game_mode
	return true

# Get configuration statistics
func get_statistics() -> Dictionary:
	var player_stats = {}
	for color in current_players:
		var player = current_players[color]
		if player:
			player_stats[Stone.Player.keys()[color]] = player.get_statistics()
	
	return {
		"game_mode": game_mode.get_statistics(),
		"has_players": has_players(),
		"player_count": current_players.size(),
		"players": player_stats
	}

# Static factory methods

# Create configuration for human vs human game
static func create_human_vs_human(game_state: GameState, board_size: int = 5) -> PlayerConfiguration:
	var game_mode = GameMode.create_human_vs_human(board_size)
	return PlayerConfiguration.new(game_mode, game_state)