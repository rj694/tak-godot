# UI Service - Handles all UI creation and management for the game
# This service manages UI logic following service-oriented architecture
# Extends Node to handle signals and UI lifecycle management
class_name UIService
extends Node

# UI element references
var info_label: Label
var coord_label: Label
var board_info_label: Label
var ui_root: Control

# Main UI container (for proper cleanup)
var main_container: VBoxContainer


# Game Sidebar
var game_sidebar: GameSidebar
var game_sidebar_scene = preload("res://scenes/ui/GameSidebar.tscn")

# Game Over Overlay
var game_over_overlay: GameOverOverlay

# Tak Notification
var tak_notification_scene = preload("res://scenes/ui/TakNotification.tscn")
var tak_notification: TakNotification

# Cleanup state tracking
var is_cleaning_up: bool = false

# Logging
var logger: TakLogger

# UI event signals
signal debug_command_requested(command: String)
signal play_again_requested()
signal return_to_menu_requested()

# Initialise the service with UI root and debug manager
func initialize(ui_control: Control, debug_manager: DebugUIManager = null):
	ui_root = ui_control
	logger = TakLogger.get_global()
	setup_ui(debug_manager)

# Create all UI elements
func setup_ui(debug_manager: DebugUIManager = null):
	create_game_sidebar(debug_manager)
	create_main_layout(debug_manager)
	setup_tak_notification()

# Create game sidebar
func create_game_sidebar(debug_manager: DebugUIManager = null):
	if game_sidebar:
		return  # Already created
	
	# Validate ui_root exists
	if not ui_root:
		push_error("UIService: ui_root is null, cannot create GameSidebar")
		return
	
	# Remove any existing GameSidebar that might conflict
	var existing_sidebar = ui_root.get_node_or_null("GameSidebar")
	if existing_sidebar:
		logger.debug("Removing existing GameSidebar before creating new one", "UI")
		ui_root.remove_child(existing_sidebar)
		existing_sidebar.queue_free()
	
	# Validate sidebar scene resource
	if not game_sidebar_scene:
		push_error("UIService: game_sidebar_scene resource is null")
		return
	
	# Instantiate the sidebar scene with error handling
	game_sidebar = game_sidebar_scene.instantiate()
	if not game_sidebar:
		push_error("UIService: Failed to instantiate GameSidebar scene")
		return
	
	# Set properties and add to scene tree
	game_sidebar.name = "GameSidebar"
	ui_root.add_child(game_sidebar)
	
	# Verify successful creation
	if not ui_root.has_node("GameSidebar"):
		push_error("UIService: GameSidebar was not successfully added to ui_root")
		game_sidebar = null
		return
	
	logger.debug("Successfully created GameSidebar", "UI")
	
	# Register with debug manager if available
	if debug_manager:
		debug_manager.register_game_sidebar(game_sidebar)

# Create main layout with proper containers
func create_main_layout(debug_manager: DebugUIManager = null):
	# Don't add any content to the sidebar - keep it empty
	pass

# Create debug UI container with info and controls sections
func create_debug_container(parent: Control, debug_manager: DebugUIManager = null):
	var debug_container = VBoxContainer.new()
	debug_container.name = "DebugContainer"
	debug_container.add_theme_constant_override("separation", 20)
	parent.add_child(debug_container)
	
	# Add debug sections to the container
	create_info_section(debug_container)
	create_controls_section(debug_container)
	
	# Register with debug manager if available
	if debug_manager:
		debug_manager.register_debug_container(debug_container)



# Create information display section
func create_info_section(parent: Control):
	var info_container = VBoxContainer.new()
	info_container.name = "InfoSection"
	info_container.add_theme_constant_override("separation", 5)
	parent.add_child(info_container)
	
	var info_title = Label.new()
	info_title.text = "Game Information:"
	info_title.add_theme_font_size_override("font_size", 14)
	info_container.add_child(info_title)
	
	info_label = Label.new()
	info_label.name = "InfoLabel"
	info_label.text = "Select a square to see info"
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.custom_minimum_size = Vector2(250, 0)
	info_container.add_child(info_label)
	
	coord_label = Label.new()
	coord_label.name = "CoordLabel"
	coord_label.text = ""
	coord_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_container.add_child(coord_label)
	
	board_info_label = Label.new()
	board_info_label.name = "BoardInfoLabel"
	board_info_label.text = ""
	board_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_container.add_child(board_info_label)

# Create controls help section
func create_controls_section(parent: Control):
	var controls_container = VBoxContainer.new()
	controls_container.name = "ControlsSection"
	parent.add_child(controls_container)
	
	var controls_title = Label.new()
	controls_title.text = "Controls:"
	controls_title.add_theme_font_size_override("font_size", 14)
	controls_container.add_child(controls_title)
	
	var controls_label = Label.new()
	controls_label.text = """Left-drag: Orbit camera
Mouse wheel: Zoom
Click: Select squares
Click reserves: Select stones
Stone placement: Select from reserves, then click board
M: Return to main menu
TAB: Toggle sidebar
Escape: Clear stone selection
R: Remove top stone
A: Test adjacency
E: Test edges  
F: Fill board test
O: Test road detection
D: Debug road detection
Space: Board info
I: Square info
T: End turn
G: Debug reserves
P: Print TPS history
U: Test Area3D signals"""
	controls_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_label.custom_minimum_size = Vector2(250, 0)
	controls_label.add_theme_font_size_override("font_size", 11)
	controls_container.add_child(controls_label)

# Update UI methods
func update_info_label(text: String):
	if info_label:
		info_label.text = text

func update_coord_label(text: String):
	if coord_label:
		coord_label.text = text

func update_board_info_label(text: String):
	if board_info_label:
		board_info_label.text = text


# Public interface for external coordination
func get_info_text() -> String:
	return info_label.text if info_label else ""

func get_coord_text() -> String:
	return coord_label.text if coord_label else ""

func get_board_info_text() -> String:
	return board_info_label.text if board_info_label else ""

# Clear all UI text
func clear_all_info():
	update_info_label("Select a square to see info")
	update_coord_label("")
	update_board_info_label("")



# Create and manage game over overlay
func create_game_over_overlay():
	if game_over_overlay:
		return  # Already created
	
	# Load and instantiate the overlay scene
	var overlay_scene = load("res://scenes/ui/GameOverOverlay.tscn")
	if overlay_scene:
		game_over_overlay = overlay_scene.instantiate()
		game_over_overlay.name = "GameOverOverlay"
		ui_root.add_child(game_over_overlay)
		
		# Connect overlay signals
		game_over_overlay.play_again_requested.connect(_on_play_again_requested)
		game_over_overlay.return_to_menu_requested.connect(_on_return_to_menu_requested)

# Show game over overlay with game results
func show_game_over(game_state: GameState):
	# Immediately hide tak notification when game ends
	hide_tak_notification()
	
	create_game_over_overlay()  # Ensure overlay exists
	if game_over_overlay:
		game_over_overlay.show_game_over(game_state)

# Hide game over overlay
func hide_game_over():
	if game_over_overlay:
		game_over_overlay.hide_overlay()

# Handle play again request from overlay
func _on_play_again_requested():
	play_again_requested.emit()

# Handle return to menu request from overlay
func _on_return_to_menu_requested():
	return_to_menu_requested.emit()

# Clean up all UI states for game reset or scene transition
func cleanup_ui_state():
	# Set cleanup state to prevent operations during transition
	is_cleaning_up = true
	
	# Clear PTN display first while game_sidebar is still available
	if game_sidebar and game_sidebar.has_method("get_ptn_display"):
		var ptn_display = game_sidebar.get_ptn_display()
		if ptn_display:
			ptn_display.clear_display()
	
	# Clear references to UI elements (they may not exist)
	info_label = null
	coord_label = null
	board_info_label = null
	main_container = null
	
	# Remove and cleanup game sidebar
	if game_sidebar:
		game_sidebar.cleanup()
		game_sidebar.queue_free()
		game_sidebar = null
	
	
	# Remove and cleanup game over overlay
	if game_over_overlay:
		game_over_overlay.queue_free()
		game_over_overlay = null
	
	# Remove and cleanup tak notification
	if tak_notification:
		tak_notification.queue_free()
		tak_notification = null
	
	# Reset cleanup state
	is_cleaning_up = false

# Set up Tak notification
func setup_tak_notification():
	if tak_notification:
		return  # Already created
	
	# Instantiate the notification scene
	if tak_notification_scene:
		tak_notification = tak_notification_scene.instantiate()
		tak_notification.name = "TakNotification"
		ui_root.add_child(tak_notification)

# Show Tak notification for the specified player
func show_tak_notification(player: Stone.Player):
	# Skip during cleanup or if UI is not available
	if is_cleaning_up or not ui_root:
		return
	
	setup_tak_notification()  # Ensure notification exists
	if tak_notification:
		# Only show if not already visible with same player to prevent unnecessary animations
		if not tak_notification.visible or tak_notification.get_meta("current_player") != player:
			tak_notification.show_tak_notification(player)
			# Track current player to avoid duplicate animations
			tak_notification.set_meta("current_player", player)
		
		if logger:
			logger.debug("Showing Tak notification for player: %s" % Stone.Player.keys()[player], "UI", "UIService")

# Hide Tak notification immediately if needed
func hide_tak_notification():
	# Skip during cleanup or if notification doesn't exist
	if is_cleaning_up or not tak_notification:
		return
	
	# Only hide if currently visible to prevent unnecessary animations
	if tak_notification.visible:
		tak_notification.hide_notification()
		# Clear current player tracking
		tak_notification.set_meta("current_player", null)
		
		if logger:
			logger.debug("Hiding Tak notification", "UI", "UIService")

# Get game sidebar reference
func get_game_sidebar() -> GameSidebar:
	return game_sidebar

# Get PTN display reference
func get_ptn_display() -> PTNDisplay:
	# Silently return null if we're in cleanup phase
	if is_cleaning_up:
		return null
	
	if not game_sidebar:
		# Try to create GameSidebar if it's missing during normal operation
		if not is_cleaning_up:
			logger.warn("GameSidebar not available for PTN display, attempting to create", "UI")
			create_game_sidebar()
			
			# Check if creation was successful
			if not game_sidebar:
				logger.error("Failed to create GameSidebar, PTN display will not be available", "UI")
				return null
			else:
				logger.info("Successfully recovered GameSidebar", "UI")
		else:
			return null
		
	if not game_sidebar.has_method("get_ptn_display"):
		logger.warn("GameSidebar missing get_ptn_display method", "UI")
		return null
		
	var ptn_display = game_sidebar.get_ptn_display()
	if not ptn_display:
		logger.warn("GameSidebar.get_ptn_display() returned null", "UI")
		
	return ptn_display

# Update PTN display with move data
func update_ptn_display(moves: Array[Dictionary], incomplete_move: String = "", current_move_number: int = 1):
	# Skip update during cleanup
	if is_cleaning_up:
		return
		
	var ptn_display = get_ptn_display()
	if ptn_display:
		ptn_display.update_ptn_data(moves, incomplete_move, current_move_number)

# Clear PTN display
func clear_ptn_display():
	# During cleanup, PTN display is handled directly in cleanup_ui_state()
	if is_cleaning_up:
		return
		
	var ptn_display = get_ptn_display()
	if ptn_display:
		ptn_display.clear_display()

# Professional UI input detection - checks if mouse is over any UI element that should block game input
func is_mouse_over_ui(mouse_position: Vector2) -> bool:
	# Check if mouse is over the sidebar when it's open
	if game_sidebar and game_sidebar.is_open:
		var sidebar_rect = game_sidebar.get_global_rect()
		if sidebar_rect.has_point(mouse_position):
			return true
	
	# Check if mouse is over game over overlay
	if game_over_overlay and game_over_overlay.visible:
		var overlay_rect = game_over_overlay.get_global_rect()
		if overlay_rect.has_point(mouse_position):
			return true
	
	# Check if mouse is over tak notification
	if tak_notification and tak_notification.visible:
		var notification_rect = tak_notification.get_global_rect()
		if notification_rect.has_point(mouse_position):
			return true
	
	# No UI element is capturing the mouse input
	return false
