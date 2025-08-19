extends Control

signal game_settings_requested()

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var menu_panel: PanelContainer = $CentreContainer/MenuPanel
@onready var local_play_button: Button = $CentreContainer/MenuPanel/MenuContainer/ButtonContainer/LocalPlayButton
@onready var exit_button: Button = $CentreContainer/MenuPanel/MenuContainer/ButtonContainer/ExitButton

func _ready() -> void:
	# Connect button hover effects first
	_connect_button_effects()
	
	# Set initial focus to Local Play button for keyboard navigation
	# Use call_deferred to avoid conflicts with initial mouse positioning
	local_play_button.call_deferred("grab_focus")
	
	# Start fade-in animation
	if animation_player:
		_setup_animations()
		animation_player.play("fade_in")

func _connect_button_effects() -> void:
	# Connect hover effects for buttons
	local_play_button.mouse_entered.connect(_on_button_hover.bind(local_play_button))
	local_play_button.mouse_exited.connect(_on_button_unhover.bind(local_play_button))
	local_play_button.focus_entered.connect(_on_button_focus.bind(local_play_button))
	local_play_button.focus_exited.connect(_on_button_unfocus.bind(local_play_button))
	
	exit_button.mouse_entered.connect(_on_button_hover.bind(exit_button))
	exit_button.mouse_exited.connect(_on_button_unhover.bind(exit_button))
	exit_button.focus_entered.connect(_on_button_focus.bind(exit_button))
	exit_button.focus_exited.connect(_on_button_unfocus.bind(exit_button))

func _input(event: InputEvent) -> void:
	# Handle keyboard shortcuts
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		if event.is_action_pressed("ui_cancel"):
			_on_exit_pressed()
		elif local_play_button.has_focus():
			_on_local_play_pressed()
		elif exit_button.has_focus():
			_on_exit_pressed()

func _on_button_hover(button: Button) -> void:
	# Release focus from all buttons when mouse interaction begins to avoid visual conflicts
	# Use call_deferred to ensure proper timing with Godot's internal focus handling
	local_play_button.call_deferred("release_focus")
	exit_button.call_deferred("release_focus")
	
	# Create subtle hover animation
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(1.05, 1.05), 0.1)
	tween.tween_property(button, "rotation", deg_to_rad(1), 0.1)

func _on_button_unhover(button: Button) -> void:
	# Return to normal state
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(1.0, 1.0), 0.1)
	tween.tween_property(button, "rotation", 0.0, 0.1)

func _on_button_focus(button: Button) -> void:
	# Focus effect for keyboard navigation
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(1.02, 1.02), 0.2)

func _on_button_unfocus(button: Button) -> void:
	# Clean up focus effects when focus is lost
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(1.0, 1.0), 0.2)
	tween.tween_property(button, "rotation", 0.0, 0.2)

func _setup_animations() -> void:
	# Create fade-in animation
	var animation = Animation.new()
	animation.length = 0.5
	
	# Track for the menu panel modulation (fade)
	var track_index = animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track_index, "CentreContainer/MenuPanel:modulate")
	animation.track_insert_key(track_index, 0.0, Color(1, 1, 1, 0))
	animation.track_insert_key(track_index, 0.5, Color(1, 1, 1, 1))
	
	# Track for the menu panel scale (slight zoom)
	var scale_track = animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(scale_track, "CentreContainer/MenuPanel:scale")
	animation.track_insert_key(scale_track, 0.0, Vector2(0.8, 0.8))
	animation.track_insert_key(scale_track, 0.5, Vector2(1.0, 1.0))
	
	# Add animation to library
	var animation_library = AnimationLibrary.new()
	animation_library.add_animation("fade_in", animation)
	animation_player.add_animation_library("default", animation_library)

func _on_local_play_pressed() -> void:
	emit_signal("game_settings_requested")

func _on_exit_pressed() -> void:
	get_tree().quit()