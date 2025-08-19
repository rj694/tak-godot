extends Node3D

# Logging
var logger = TakLogger.get_global()

@onready var camera: Camera3D = $Camera3D
@onready var ui: Control = $UI

# Scene resources
var board_visual_scene: PackedScene
var stone_reserve_scene: PackedScene
var game_control_widget_scene: PackedScene

# Menu controller
var menu_controller: MenuController

# Game controller - manages all game logic and coordination
var game_controller: GameController

# Game components (managed by orchestrator)
var game_state: GameState
var board_visual: BoardVisual
var white_reserve: StoneReserve
var black_reserve: StoneReserve

# UI components
var game_control_widget: Control

# Current game settings for restart functionality
var current_board_size: int = 5
var current_show_tak_notifications: bool = true

func _ready():
	# Load scene resources
	board_visual_scene = preload("res://scenes/board/BoardVisual.tscn")
	stone_reserve_scene = preload("res://scenes/reserves/StoneReserve.tscn")
	game_control_widget_scene = preload("res://scenes/ui/GameControlWidget.tscn")
	
	# Create menu controller and show main menu
	menu_controller = MenuController.new()
	add_child(menu_controller)
	menu_controller.game_start_requested.connect(_on_game_start_requested)

func create_board(size: int, show_tak_notifications: bool = true):
	# Preserve current game settings for potential restart
	current_board_size = size
	current_show_tak_notifications = show_tak_notifications
	
	# Clean up existing orchestrator with immediate cleanup
	if game_controller:
		# Call explicit cleanup before freeing
		game_controller.cleanup_game_state()
		# Remove from scene tree immediately
		game_controller.get_parent().remove_child(game_controller)
		game_controller.queue_free()
	
	# Clear UI root of any existing GameSidebar or UI components
	clear_ui_root()
	
	# Clean up existing components (orchestrator will handle this, but be safe)
	if board_visual:
		board_visual.queue_free()
	if white_reserve:
		white_reserve.queue_free()
	if black_reserve:
		black_reserve.queue_free()
	
	# Create new board visual with proper type casting
	var board_visual_instance = board_visual_scene.instantiate()
	if board_visual_instance is BoardVisual:
		board_visual = board_visual_instance as BoardVisual
		add_child(board_visual)
		board_visual.create_board(size)
	else:
		push_error("BoardVisual scene instantiation failed: incorrect type")
	
	# Create new game state
	game_state = GameState.new(board_visual.get_board())
	
	# Create stone reserves
	create_stone_reserves(size)
	
	# Create and initialise game controller
	game_controller = GameController.new()
	add_child(game_controller)
	game_controller.initialize(game_state, board_visual, white_reserve, black_reserve, camera, ui, show_tak_notifications)
	
	# Connect to orchestrator signals
	game_controller.test_event_occurred.connect(_on_test_event)
	game_controller.return_to_menu_requested.connect(return_to_menu)
	game_controller.game_restart_requested.connect(restart_game)
	
	# Create and add game control widget
	create_game_control_widget()
	
	# Camera positioning will be handled by GameController's CameraController
	
	# Log board creation
	logger.info("New %dx%d board created" % [size, size], "SYSTEM", "Main")
	
	# Debug: Log component positions after setup
	logger.debug("Component positions - White reserve: %s, Black reserve: %s, Camera: %s" % [white_reserve.position, black_reserve.position, camera.position], "SYSTEM", "Main")

# Restart the current game using preserved settings (identical to main menu flow)
func restart_game():
	logger.info("Restarting game - Board size: %d, Notifications: %s" % [current_board_size, current_show_tak_notifications], "SYSTEM", "Main")
	
	# Use the exact same initialization path as main menu
	create_board(current_board_size, current_show_tak_notifications)

func create_stone_reserves(size: int):
	# Create white reserve (east side) with proper type casting
	var white_reserve_instance = stone_reserve_scene.instantiate()
	if white_reserve_instance is StoneReserve:
		white_reserve = white_reserve_instance as StoneReserve
		add_child(white_reserve)
		white_reserve.player_colour = Stone.Player.WHITE
		white_reserve.setup_for_board_size(size)
	else:
		push_error("StoneReserve scene instantiation failed for white reserve: incorrect type")
	
	# Calculate positioning
	var board_extent = (size * 1.1) / 2
	var platform_border = 0.5
	var reserve_margin = 2.5
	
	# Position white reserve east of the board
	var east_position = board_extent + platform_border + reserve_margin
	white_reserve.position = Vector3(east_position, 0, 0)
	# Rotate white reserve clockwise 90 degrees
	white_reserve.rotation.y = deg_to_rad(90)
	
	# Create black reserve (west side) with proper type casting
	var black_reserve_instance = stone_reserve_scene.instantiate()
	if black_reserve_instance is StoneReserve:
		black_reserve = black_reserve_instance as StoneReserve
		add_child(black_reserve)
		black_reserve.player_colour = Stone.Player.BLACK
		black_reserve.setup_for_board_size(size)
	else:
		push_error("StoneReserve scene instantiation failed for black reserve: incorrect type")
	
	# Position black reserve west of the board
	var west_position = -(board_extent + platform_border + reserve_margin)
	black_reserve.position = Vector3(west_position, 0, 0)
	# Rotate black reserve clockwise 270 degrees
	black_reserve.rotation.y = deg_to_rad(270)
	
	# Enable interaction on both reserves
	white_reserve.set_all_interactive(true)
	black_reserve.set_all_interactive(true)

func create_game_control_widget():
	# Create game control widget instance
	var widget_instance = game_control_widget_scene.instantiate()
	if widget_instance is Control:
		game_control_widget = widget_instance
		ui.add_child(game_control_widget)
		
		# Connect widget signals to existing methods
		game_control_widget.new_game_requested.connect(restart_game)
		game_control_widget.main_menu_requested.connect(return_to_menu)
	else:
		push_error("GameControlWidget scene instantiation failed: incorrect type")

# Handle test events from orchestrator
func _on_test_event(event_type: String, message: String):
	logger.info("Test event: %s - %s" % [event_type, message], "SYSTEM", "Main")

# Delegate input handling to orchestrator
func _input(event):
	if game_controller:
		game_controller.handle_input(event)

# Delegate process to orchestrator
func _process(delta):
	if game_controller:
		game_controller.handle_process(delta)

# Handle game start request from menu
func _on_game_start_requested(board_size: int, show_tak_notifications: bool):
	create_board(board_size, show_tak_notifications)
	# Hide the menu UI since game is starting
	if menu_controller:
		menu_controller.hide_all_menus()

# Return to main menu
func return_to_menu():
	# Clean up game components
	if game_controller:
		game_controller.cleanup_game_state()
		game_controller.queue_free()
		game_controller = null
	
	# Clear UI components
	clear_ui_root()
	
	if board_visual:
		board_visual.queue_free()
		board_visual = null
	
	if white_reserve:
		white_reserve.queue_free()
		white_reserve = null
		
	if black_reserve:
		black_reserve.queue_free()
		black_reserve = null
	
	if game_control_widget:
		game_control_widget.queue_free()
		game_control_widget = null
	
	# Clear game state
	game_state = null
	
	# Show main menu
	if menu_controller:
		menu_controller.show_main_menu()

# Clear UI root of any existing UI components to prevent conflicts
func clear_ui_root():
	if not ui:
		return
	
	# Remove any existing GameSidebar nodes
	var existing_sidebar = ui.get_node_or_null("GameSidebar")
	if existing_sidebar:
		logger.debug("Removing existing GameSidebar from UI root", "UI", "Main")
		ui.remove_child(existing_sidebar)
		existing_sidebar.queue_free()
	
	# Remove game control widget
	if game_control_widget:
		logger.debug("Removing existing GameControlWidget from UI root", "UI", "Main")
		ui.remove_child(game_control_widget)
		game_control_widget.queue_free()
		game_control_widget = null
	
	# Remove any other UI components that might conflict
	var nodes_to_remove = []
	for child in ui.get_children():
		if child.name in ["GameSidebar", "GameOverOverlay", "TakNotification", "GameControlWidget"]:
			nodes_to_remove.append(child)
	
	for node in nodes_to_remove:
		logger.debug("Removing existing UI node: %s" % node.name, "UI", "Main")
		ui.remove_child(node)
		node.queue_free()
