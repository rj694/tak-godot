# Sidebar Panel - Container wrapper for GameSidebar with responsive layout integration
# Manages sidebar visibility and proper sizing within the container system
class_name SidebarPanel
extends Control

# UI Components
var game_sidebar: GameSidebar
var toggle_button: Button

# Layout constants
const SIDEBAR_WIDTH: float = 280.0
const TOGGLE_BUTTON_WIDTH: float = 30.0
const TOGGLE_BUTTON_HEIGHT: float = 60.0

# State
var is_open: bool = true
var responsive_layout: ResponsiveLayout

# Signals
signal toggle_requested()

func _ready():
	setup_panel()

# Set up the sidebar panel
func setup_panel():
	# Set fixed width when open
	custom_minimum_size = Vector2(SIDEBAR_WIDTH, 0)
	size_flags_horizontal = Control.SIZE_SHRINK_END
	
	# Create toggle button positioned on the right edge
	create_toggle_button()

# Create the toggle button for sidebar visibility
func create_toggle_button():
	toggle_button = Button.new()
	toggle_button.name = "SidebarToggleButton"
	toggle_button.custom_minimum_size = Vector2(TOGGLE_BUTTON_WIDTH, TOGGLE_BUTTON_HEIGHT)
	toggle_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	toggle_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	
	# Position at right edge
	toggle_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	toggle_button.offset_left = -TOGGLE_BUTTON_WIDTH
	toggle_button.offset_top = -TOGGLE_BUTTON_HEIGHT / 2
	toggle_button.offset_right = 0
	toggle_button.offset_bottom = TOGGLE_BUTTON_HEIGHT / 2
	
	# Style the button
	toggle_button.flat = true
	toggle_button.add_theme_font_size_override("font_size", 16)
	
	# Connect signal
	toggle_button.pressed.connect(_on_toggle_button_pressed)
	
	add_child(toggle_button)
	update_toggle_button_appearance()

# Set the GameSidebar content
func set_game_sidebar(sidebar: GameSidebar):
	# Remove existing sidebar if any
	if game_sidebar and game_sidebar.get_parent() == self:
		remove_child(game_sidebar)
	
	game_sidebar = sidebar
	if game_sidebar:
		# Enable container mode to disable internal toggle/animation
		game_sidebar.set_container_mode(true)
		
		# Set the sidebar to fill the panel
		game_sidebar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		game_sidebar.custom_minimum_size = Vector2(SIDEBAR_WIDTH - TOGGLE_BUTTON_WIDTH, 0)
		
		add_child(game_sidebar)
		move_child(game_sidebar, 0)  # Ensure sidebar is behind toggle button

# Set the parent responsive layout for communication
func set_responsive_layout(layout: ResponsiveLayout):
	responsive_layout = layout
	if responsive_layout:
		responsive_layout.sidebar_state_changed.connect(_on_sidebar_state_changed)

# Handle toggle button press
func _on_toggle_button_pressed():
	toggle_requested.emit()
	if responsive_layout:
		responsive_layout.toggle_sidebar()

# Handle sidebar state change from responsive layout
func _on_sidebar_state_changed(open: bool):
	is_open = open
	update_toggle_button_appearance()
	update_panel_visibility()

# Update toggle button appearance based on state
func update_toggle_button_appearance():
	if toggle_button:
		toggle_button.text = "◀" if is_open else "▶"
		toggle_button.tooltip_text = "Hide sidebar" if is_open else "Show sidebar"

# Update panel visibility and sizing
func update_panel_visibility():
	if is_open:
		# Show the panel with full width
		visible = true
		custom_minimum_size = Vector2(SIDEBAR_WIDTH, 0)
	else:
		# Hide the panel content but keep toggle button
		visible = true
		custom_minimum_size = Vector2(TOGGLE_BUTTON_WIDTH, 0)
		
		# Hide sidebar content when closed
		if game_sidebar:
			game_sidebar.visible = false
	
	# Show sidebar content when open
	if game_sidebar and is_open:
		game_sidebar.visible = true

# Get the embedded GameSidebar
func get_game_sidebar() -> GameSidebar:
	return game_sidebar

# Force a specific open state (for initialisation)
func set_open(open: bool):
	is_open = open
	update_toggle_button_appearance()
	update_panel_visibility()