# GameOverOverlay - Displays game over information and provides restart/menu options
# Shows winner, win condition, and game statistics in an elegant overlay
# Maintains visibility of the game board while providing clear end-game information
class_name GameOverOverlay
extends Control

# Signals for game flow
signal play_again_requested()
signal return_to_menu_requested()

# UI element references
@onready var title_label: Label = $OverlayContainer/TitleContainer/TitleLabel
@onready var winner_label: Label = $OverlayContainer/WinnerContainer/WinnerLabel
@onready var win_condition_label: Label = $OverlayContainer/DetailsContainer/WinConditionLabel
@onready var moves_label: Label = $OverlayContainer/DetailsContainer/MovesLabel

# Stats labels
@onready var white_flats_label: Label = $OverlayContainer/DetailsContainer/StatsContainer/WhiteStats/WhiteFlats
@onready var white_remaining_label: Label = $OverlayContainer/DetailsContainer/StatsContainer/WhiteStats/WhiteRemaining
@onready var black_flats_label: Label = $OverlayContainer/DetailsContainer/StatsContainer/BlackStats/BlackFlats
@onready var black_remaining_label: Label = $OverlayContainer/DetailsContainer/StatsContainer/BlackStats/BlackRemaining

# Buttons
@onready var play_again_button: Button = $OverlayContainer/ButtonContainer/PlayAgainButton
@onready var return_to_menu_button: Button = $OverlayContainer/ButtonContainer/ReturnToMenuButton

# Active tween tracking for proper cleanup
var active_tween: Tween

# Initialise the overlay (called when first created)
func _ready():
	# Start hidden
	visible = false

# Show the game over overlay with game results
func show_game_over(game_state: GameState):
	if not game_state or not game_state.is_game_over():
		return
	
	# Get game end information
	var winner = game_state.get_winning_player()
	var end_condition = game_state.get_end_condition()
	var turn_count = game_state.get_final_turn_number()
	
	# Update winner display
	update_winner_display(winner)
	
	# Update win condition display
	update_win_condition_display(end_condition, winner, game_state)
	
	# Update game statistics
	update_game_stats(game_state)
	
	# Update move count
	moves_label.text = "Game ended after %d turns" % turn_count
	
	# Show the overlay with fade-in animation
	visible = true
	modulate.a = 0.0
	cleanup_tween()  # Stop any existing tween
	active_tween = create_tween()
	active_tween.tween_property(self, "modulate:a", 1.0, 0.3)

# Hide the overlay with fade-out animation
func hide_overlay():
	cleanup_tween()  # Stop any existing tween
	active_tween = create_tween()
	active_tween.tween_property(self, "modulate:a", 0.0, 0.2)
	active_tween.tween_callback(func(): visible = false)

# Update the winner display with appropriate colors
func update_winner_display(winner: Stone.Player):
	var winner_name = Stone.Player.keys()[winner]
	winner_label.text = "Winner: %s" % winner_name
	
	# Color-code the winner label
	if winner == Stone.Player.WHITE:
		winner_label.modulate = Color(1.0, 1.0, 1.0)  # White
	else:
		winner_label.modulate = Color(0.3, 0.3, 0.3)  # Dark grey for black

# Update the win condition display with details
func update_win_condition_display(condition: GameState.EndCondition, winner: Stone.Player, game_state: GameState):
	match condition:
		GameState.EndCondition.ROAD_WIN:
			if game_state.get_dragon_clause_triggered():
				win_condition_label.text = "Victory by Road (Dragon Clause)"
			else:
				win_condition_label.text = "Victory by Road"
			# Could add road path visualization here in future
		GameState.EndCondition.FLAT_WIN:
			var white_flats = game_state.count_controlled_flats(Stone.Player.WHITE)
			var black_flats = game_state.count_controlled_flats(Stone.Player.BLACK)
			
			if white_flats == black_flats:
				win_condition_label.text = "Victory by Flat Count (Tiebreaker)"
			else:
				win_condition_label.text = "Victory by Flat Count"

# Update game statistics display
func update_game_stats(game_state: GameState):
	# Count controlled flats for both players
	var white_flats = game_state.count_controlled_flats(Stone.Player.WHITE)
	var black_flats = game_state.count_controlled_flats(Stone.Player.BLACK)
	
	# Get remaining stones
	var white_stones_remaining = game_state.get_flat_count(Stone.Player.WHITE) + game_state.get_capstone_count(Stone.Player.WHITE)
	var black_stones_remaining = game_state.get_flat_count(Stone.Player.BLACK) + game_state.get_capstone_count(Stone.Player.BLACK)
	
	# Update labels
	white_flats_label.text = "Flats controlled: %d" % white_flats
	white_remaining_label.text = "Stones remaining: %d" % white_stones_remaining
	black_flats_label.text = "Flats controlled: %d" % black_flats
	black_remaining_label.text = "Stones remaining: %d" % black_stones_remaining
	
	# Highlight the winning stat for flat wins
	if game_state.get_end_condition() == GameState.EndCondition.FLAT_WIN:
		if white_flats > black_flats:
			white_flats_label.modulate = Color(1.0, 1.0, 0.5)  # Yellow highlight
			black_flats_label.modulate = Color.WHITE
		elif black_flats > white_flats:
			black_flats_label.modulate = Color(1.0, 1.0, 0.5)  # Yellow highlight
			white_flats_label.modulate = Color.WHITE
		else:
			# Tie - highlight both
			white_flats_label.modulate = Color(1.0, 1.0, 0.5)
			black_flats_label.modulate = Color(1.0, 1.0, 0.5)
	else:
		# Reset colors for road win
		white_flats_label.modulate = Color.WHITE
		black_flats_label.modulate = Color.WHITE

# Button handlers
func _on_play_again_pressed():
	play_again_requested.emit()

func _on_return_to_menu_pressed():
	return_to_menu_requested.emit()

# Clean up active tweens
func cleanup_tween():
	if active_tween:
		active_tween.kill()
		active_tween = null

# Clean up all visual states for game reset or scene transition
func cleanup_visual_state():
	cleanup_tween()
	visible = false
	modulate.a = 1.0  # Reset to full opacity