class_name MenuController
extends Node

signal game_start_requested(board_size: int, show_tak_notifications: bool)

var main_menu_scene = preload("res://scenes/ui/MainMenu.tscn")
var game_settings_scene = preload("res://scenes/ui/GameSettings.tscn")

var current_menu: Control = null

func _ready() -> void:
	show_main_menu()

func show_main_menu() -> void:
	_clear_current_menu()
	
	var main_menu = main_menu_scene.instantiate()
	add_child(main_menu)
	current_menu = main_menu
	
	main_menu.game_settings_requested.connect(_on_game_settings_requested)

func show_game_settings() -> void:
	_clear_current_menu()
	
	var game_settings = game_settings_scene.instantiate()
	add_child(game_settings)
	current_menu = game_settings
	
	game_settings.game_create_requested.connect(_on_game_create_requested)
	game_settings.cancel_requested.connect(_on_settings_cancel_requested)

func hide_all_menus() -> void:
	_clear_current_menu()

func _clear_current_menu() -> void:
	if current_menu:
		current_menu.queue_free()
		current_menu = null

func _on_game_settings_requested() -> void:
	show_game_settings()

func _on_game_create_requested(board_size: int, show_tak_notifications: bool) -> void:
	emit_signal("game_start_requested", board_size, show_tak_notifications)
	hide_all_menus()

func _on_settings_cancel_requested() -> void:
	show_main_menu()
