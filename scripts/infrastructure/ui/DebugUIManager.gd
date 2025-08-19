# Debug UI Manager - Handles debug UI visibility and state management
# This service manages the debug information display system
# Extends Node to handle signals and debug lifecycle management
class_name DebugUIManager
extends Node

# Debug UI state
var debug_ui_enabled: bool = false
var debug_ui_visible: bool = false

# UI references
var debug_container: Control = null
var game_sidebar: GameSidebar = null

# Signals
signal debug_ui_toggled(visible: bool)

# Initialise the manager with debug setting
func initialize(enabled: bool):
	debug_ui_enabled = enabled
	debug_ui_visible = enabled

# Set debug UI enabled state
func set_debug_enabled(enabled: bool):
	debug_ui_enabled = enabled
	if not enabled:
		debug_ui_visible = false
		update_debug_visibility()

# Toggle debug UI visibility (runtime toggle)
func toggle_debug_ui():
	if debug_ui_enabled:
		debug_ui_visible = not debug_ui_visible
		update_debug_visibility()

# Set debug UI visibility directly
func set_debug_visible(visible: bool):
	if debug_ui_enabled:
		debug_ui_visible = visible
		update_debug_visibility()

# Update actual UI visibility based on current state
func update_debug_visibility():
	# Sidebar is empty, so we just track the state without controlling visibility
	if game_sidebar:
		# Don't control sidebar visibility since it's empty
		pass
	
	
	debug_ui_toggled.emit(debug_ui_visible)

# Register debug UI components
func register_debug_container(container: Control):
	debug_container = container
	update_debug_visibility()


func register_game_sidebar(sidebar: GameSidebar):
	game_sidebar = sidebar
	update_debug_visibility()

# Clean up references
func cleanup():
	debug_container = null
	game_sidebar = null

# Get current state
func is_debug_enabled() -> bool:
	return debug_ui_enabled

func is_debug_visible() -> bool:
	return debug_ui_visible