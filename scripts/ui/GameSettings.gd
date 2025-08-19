extends Control

signal game_create_requested(board_size: int, show_tak_notifications: bool)
signal cancel_requested()

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var settings_panel: PanelContainer = $CentreContainer/SettingsPanel
@onready var board_size_option: OptionButton = $CentreContainer/SettingsPanel/SettingsContainer/SettingsGrid/BoardSizeSection/BoardSizeContainer/BoardSizeOption
@onready var notification_option: OptionButton = $CentreContainer/SettingsPanel/SettingsContainer/SettingsGrid/NotificationsSection/NotificationContainer/NotificationOption
@onready var board_preview_label: Label = $CentreContainer/SettingsPanel/SettingsContainer/SettingsGrid/BoardSizeSection/BoardPreview
@onready var create_button: Button = $CentreContainer/SettingsPanel/SettingsContainer/ButtonContainer/CreateButton
@onready var cancel_button: Button = $CentreContainer/SettingsPanel/SettingsContainer/ButtonContainer/CancelButton


func _ready() -> void:
	_setup_board_sizes()
	_setup_notification_options()
	_connect_button_effects()
	_load_saved_settings()
	
	# Set initial focus for keyboard navigation
	board_size_option.grab_focus()
	
	# Start fade-in animation
	if animation_player:
		_setup_animations()
		animation_player.play("fade_in")

func _setup_board_sizes() -> void:
	board_size_option.clear()
	board_size_option.add_item("3x3 Board", 3)
	board_size_option.add_item("4x4 Board", 4)
	board_size_option.add_item("5x5 Board", 5)
	board_size_option.add_item("6x6 Board", 6)
	board_size_option.add_item("7x7 Board", 7)
	board_size_option.add_item("8x8 Board", 8)
	board_size_option.selected = 2  # Default to 5x5

func _setup_notification_options() -> void:
	notification_option.clear()
	notification_option.add_item("Enabled", 1)
	notification_option.add_item("Disabled", 0)
	notification_option.selected = 0  # Default to Enabled

func _connect_button_effects() -> void:
	# Connect hover effects for buttons
	create_button.mouse_entered.connect(_on_button_hover.bind(create_button))
	create_button.mouse_exited.connect(_on_button_unhover.bind(create_button))
	create_button.focus_entered.connect(_on_button_focus.bind(create_button))
	create_button.focus_exited.connect(_on_button_unfocus.bind(create_button))
	
	cancel_button.mouse_entered.connect(_on_button_hover.bind(cancel_button))
	cancel_button.mouse_exited.connect(_on_button_unhover.bind(cancel_button))
	cancel_button.focus_entered.connect(_on_button_focus.bind(cancel_button))
	cancel_button.focus_exited.connect(_on_button_unfocus.bind(cancel_button))
	
	# CheckBox uses theme-based visual feedback only (consistent with OptionButton)

func _setup_animations() -> void:
	# Create fade-in animation similar to MainMenu
	var animation = Animation.new()
	animation.length = 0.5
	
	# Track for the settings panel modulation (fade)
	var track_index = animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track_index, "CentreContainer/SettingsPanel:modulate")
	animation.track_insert_key(track_index, 0.0, Color(1, 1, 1, 0))
	animation.track_insert_key(track_index, 0.5, Color(1, 1, 1, 1))
	
	# Track for the settings panel scale
	var scale_track = animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(scale_track, "CentreContainer/SettingsPanel:scale")
	animation.track_insert_key(scale_track, 0.0, Vector2(0.8, 0.8))
	animation.track_insert_key(scale_track, 0.5, Vector2(1.0, 1.0))
	
	# Add animation to library
	var animation_library = AnimationLibrary.new()
	animation_library.add_animation("fade_in", animation)
	animation_player.add_animation_library("default", animation_library)

func _load_saved_settings() -> void:
	# Load settings from previous game (could be expanded to use config file)
	pass

func _save_settings() -> void:
	# Save current settings for next time
	pass

func _input(event: InputEvent) -> void:
	# Handle keyboard shortcuts
	if event.is_action_pressed("ui_cancel"):
		_on_cancel_pressed()
	elif event.is_action_pressed("ui_accept"):
		if create_button.has_focus():
			_on_create_pressed()
		elif cancel_button.has_focus():
			_on_cancel_pressed()

func _on_button_hover(button: Button) -> void:
	# Release focus when mouse interaction begins to avoid visual conflicts
	button.release_focus()
	
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(1.05, 1.05), 0.1)

func _on_button_unhover(button: Button) -> void:
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(1.0, 1.0), 0.1)

func _on_button_focus(button: Button) -> void:
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(1.02, 1.02), 0.2)

func _on_button_unfocus(button: Button) -> void:
	# Clean up focus effects when focus is lost
	var tween = create_tween()
	tween.tween_property(button, "scale", Vector2(1.0, 1.0), 0.2)

# CheckBox animation methods removed to match OptionButton behaviour

func _on_board_size_option_item_selected(index: int) -> void:
	# Board size selection changed
	pass

func _on_notification_option_item_selected(index: int) -> void:
	# Notification option selection changed
	pass

func _on_create_pressed() -> void:
	var board_size_index = board_size_option.selected
	
	if board_size_index >= 0:
		var board_size = board_size_option.get_item_id(board_size_index)
		
		var notification_index = notification_option.selected
		var show_notifications = false
		if notification_index >= 0:
			var notification_id = notification_option.get_item_id(notification_index)
			show_notifications = (notification_id == 1)  # ID 1 = Enabled = true
		
		_save_settings()
		emit_signal("game_create_requested", board_size, show_notifications)

func _on_cancel_pressed() -> void:
	emit_signal("cancel_requested")
