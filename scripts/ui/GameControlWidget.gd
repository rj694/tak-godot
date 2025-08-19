extends Control

# Signals for game control actions
signal new_game_requested()
signal main_menu_requested()

# Node references
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var control_panel: PanelContainer = $ControlPanel
@onready var new_game_button: Button = $ControlPanel/ButtonMargin/ButtonContainer/NewGameButton
@onready var main_menu_button: Button = $ControlPanel/ButtonMargin/ButtonContainer/MainMenuButton

func _ready() -> void:
	# Connect button hover and focus effects
	_connect_button_effects()
	
	# Set up fade-in animation
	if animation_player:
		_setup_animations()
		animation_player.play("fade_in")
	
	# No default focus for secondary controls - let main game area retain focus

func _connect_button_effects() -> void:
	# Connect hover effects for New Game button - only for focus release
	new_game_button.mouse_entered.connect(_on_button_hover.bind(new_game_button))
	
	# Connect hover effects for Main Menu button - only for focus release
	main_menu_button.mouse_entered.connect(_on_button_hover.bind(main_menu_button))

func _input(event: InputEvent) -> void:
	# Handle keyboard shortcuts for focused buttons
	if event.is_action_pressed("ui_accept"):
		if new_game_button.has_focus():
			_on_new_game_pressed()
		elif main_menu_button.has_focus():
			_on_main_menu_pressed()

func _on_button_hover(button: Button) -> void:
	# Release focus from all buttons when mouse interaction begins
	new_game_button.call_deferred("release_focus")
	main_menu_button.call_deferred("release_focus")

func _setup_animations() -> void:
	# Create fade-in animation consistent with existing UI
	var animation = Animation.new()
	animation.length = 0.5
	
	# Track for the control panel modulation (fade)
	var track_index = animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track_index, "ControlPanel:modulate")
	animation.track_insert_key(track_index, 0.0, Color(1, 1, 1, 0))
	animation.track_insert_key(track_index, 0.5, Color(1, 1, 1, 1))
	
	# Add animation to library
	var animation_library = AnimationLibrary.new()
	animation_library.add_animation("fade_in", animation)
	animation_player.add_animation_library("default", animation_library)

# Handle New Game button press
func _on_new_game_pressed() -> void:
	emit_signal("new_game_requested")

# Handle Main Menu button press
func _on_main_menu_pressed() -> void:
	emit_signal("main_menu_requested")
