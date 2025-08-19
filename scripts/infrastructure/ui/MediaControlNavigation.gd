# MediaControlNavigation - Navigation controls for game history viewing
# Provides media player-style controls to navigate through game history
# Features: Initial, Previous, Next, Present navigation with state management
class_name MediaControlNavigation
extends Control

# Logging
var logger = TakLogger.get_global()

# Button references
var initial_button: Button
var previous_button: Button
var next_button: Button
var present_button: Button

# Button container
var button_container: HBoxContainer

# Navigation state
var can_go_to_initial: bool = false
var can_go_to_previous: bool = false
var can_go_to_next: bool = false
var can_go_to_present: bool = false

# Styling constants - optimized for sidebar container (210px available width)
const BUTTON_SIZE = Vector2(44, 36)
const BUTTON_FONT_SIZE = 16
const BUTTON_SPACING = 8
const CONTAINER_PADDING = 6
const DISABLED_ALPHA = 0.4
const ENABLED_ALPHA = 1.0

# Responsive sizing calculations:
# Available width: 250px (sidebar) - 24px (content margin) - 16px (segment margin) = 210px
# Required width: 4 buttons × 44px + 3 spacings × 8px + 2 padding × 6px = 212px
# Fits within container with minimal overflow that's handled by container flex

# Navigation signals
signal navigate_to_initial_requested()
signal navigate_to_previous_requested()
signal navigate_to_next_requested()
signal navigate_to_present_requested()

func _ready():
	setup_ui()
	update_button_states()

# Create the navigation UI with four media control buttons
func setup_ui():
	# Create main container with responsive layout
	button_container = HBoxContainer.new()
	button_container.name = "ButtonContainer"
	button_container.add_theme_constant_override("separation", BUTTON_SPACING)
	button_container.alignment = BoxContainer.ALIGNMENT_CENTER
	
	# Add padding around the button container for proper spacing
	var padding_container = MarginContainer.new()
	padding_container.name = "PaddingContainer"
	padding_container.add_theme_constant_override("margin_left", CONTAINER_PADDING)
	padding_container.add_theme_constant_override("margin_right", CONTAINER_PADDING)
	padding_container.add_theme_constant_override("margin_top", CONTAINER_PADDING)
	padding_container.add_theme_constant_override("margin_bottom", CONTAINER_PADDING)
	
	add_child(padding_container)
	padding_container.add_child(button_container)
	
	# Create navigation buttons
	create_navigation_buttons()
	
	# Set padding container to fill available space
	padding_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Configure button container for responsive fit within sidebar constraints
	button_container.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button_container.size_flags_vertical = Control.SIZE_SHRINK_CENTER

# Create all four navigation buttons with Unicode symbols
func create_navigation_buttons():
	# Initial button: Skip to start (⏮️ - two triangles left + vertical bar)
	initial_button = create_nav_button("⏮", "")
	initial_button.pressed.connect(_on_initial_pressed)
	button_container.add_child(initial_button)
	
	# Previous button: Go to previous turn (⏪ - two triangles left)
	previous_button = create_nav_button("⏪", "")
	previous_button.pressed.connect(_on_previous_pressed)
	button_container.add_child(previous_button)
	
	# Next button: Go to next turn (⏩ - two triangles right)
	next_button = create_nav_button("⏩", "")
	next_button.pressed.connect(_on_next_pressed)
	button_container.add_child(next_button)
	
	# Present button: Skip to end (⏭️ - two triangles right + vertical bar)
	present_button = create_nav_button("⏭", "")
	present_button.pressed.connect(_on_present_pressed)
	button_container.add_child(present_button)

# Create a styled navigation button with responsive sizing
func create_nav_button(symbol: String, tooltip: String) -> Button:
	var button = Button.new()
	button.text = symbol
	if tooltip != "":
		button.tooltip_text = tooltip
	
	# Set both minimum and maximum size for consistent layout
	button.custom_minimum_size = BUTTON_SIZE
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	
	button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	
	# Apply styling
	apply_button_styling(button)
	
	return button

# Apply modern, sleek styling to navigation buttons
func apply_button_styling(button: Button):
	# Create normal state style with gradient-like appearance
	var normal_style = StyleBoxFlat.new()
	normal_style.bg_color = Color(0.98, 0.98, 0.98, 1.0)  # Clean white-grey
	normal_style.border_width_left = 2
	normal_style.border_width_right = 2
	normal_style.border_width_top = 2
	normal_style.border_width_bottom = 2
	normal_style.border_color = Color(0.75, 0.75, 0.78, 1.0)  # Sophisticated border
	normal_style.corner_radius_top_left = 8
	normal_style.corner_radius_top_right = 8
	normal_style.corner_radius_bottom_left = 8
	normal_style.corner_radius_bottom_right = 8
	# Add subtle shadow for depth
	normal_style.shadow_color = Color(0, 0, 0, 0.1)
	normal_style.shadow_size = 2
	normal_style.shadow_offset = Vector2(0, 1)
	
	# Create hover state style with warm feedback
	var hover_style = StyleBoxFlat.new()
	hover_style.bg_color = Color(0.92, 0.94, 0.96, 1.0)  # Slightly cool tint
	hover_style.border_width_left = 2
	hover_style.border_width_right = 2
	hover_style.border_width_top = 2
	hover_style.border_width_bottom = 2
	hover_style.border_color = Color(0.6, 0.65, 0.7, 1.0)  # Stronger border on hover
	hover_style.corner_radius_top_left = 8
	hover_style.corner_radius_top_right = 8
	hover_style.corner_radius_bottom_left = 8
	hover_style.corner_radius_bottom_right = 8
	# Enhanced shadow on hover
	hover_style.shadow_color = Color(0, 0, 0, 0.15)
	hover_style.shadow_size = 3
	hover_style.shadow_offset = Vector2(0, 2)
	
	# Create pressed state style with satisfying feedback
	var pressed_style = StyleBoxFlat.new()
	pressed_style.bg_color = Color(0.85, 0.87, 0.9, 1.0)  # Deeper press appearance
	pressed_style.border_width_left = 2
	pressed_style.border_width_right = 2
	pressed_style.border_width_top = 2
	pressed_style.border_width_bottom = 2
	pressed_style.border_color = Color(0.5, 0.55, 0.6, 1.0)  # Strong pressed border
	pressed_style.corner_radius_top_left = 8
	pressed_style.corner_radius_top_right = 8
	pressed_style.corner_radius_bottom_left = 8
	pressed_style.corner_radius_bottom_right = 8
	# Inset shadow for pressed effect
	pressed_style.shadow_color = Color(0, 0, 0, 0.2)
	pressed_style.shadow_size = 1
	pressed_style.shadow_offset = Vector2(0, 0)
	
	# Create elegant disabled state style
	var disabled_style = StyleBoxFlat.new()
	disabled_style.bg_color = Color(0.94, 0.94, 0.94, 0.6)  # Subtle faded appearance
	disabled_style.border_width_left = 2
	disabled_style.border_width_right = 2
	disabled_style.border_width_top = 2
	disabled_style.border_width_bottom = 2
	disabled_style.border_color = Color(0.8, 0.8, 0.8, 0.5)  # Very subtle border
	disabled_style.corner_radius_top_left = 8
	disabled_style.corner_radius_top_right = 8
	disabled_style.corner_radius_bottom_left = 8
	disabled_style.corner_radius_bottom_right = 8
	# No shadow when disabled
	
	# Apply styles to button
	button.add_theme_stylebox_override("normal", normal_style)
	button.add_theme_stylebox_override("hover", hover_style)
	button.add_theme_stylebox_override("pressed", pressed_style)
	button.add_theme_stylebox_override("disabled", disabled_style)
	
	# Set enhanced text colors for better contrast
	button.add_theme_color_override("font_color", Color(0.25, 0.25, 0.25, 1.0))  # Darker text for readability
	button.add_theme_color_override("font_hover_color", Color(0.15, 0.15, 0.15, 1.0))  # Even darker on hover
	button.add_theme_color_override("font_pressed_color", Color(0.1, 0.1, 0.1, 1.0))  # Darkest when pressed
	button.add_theme_color_override("font_disabled_color", Color(0.5, 0.5, 0.5, 0.6))  # Subtle disabled text

# Update the state of all navigation buttons based on current position
func update_button_states():
	# Update button enabled/disabled state
	initial_button.disabled = not can_go_to_initial
	previous_button.disabled = not can_go_to_previous
	next_button.disabled = not can_go_to_next
	present_button.disabled = not can_go_to_present
	
	# Update visual feedback
	update_button_visual_state(initial_button, can_go_to_initial)
	update_button_visual_state(previous_button, can_go_to_previous)
	update_button_visual_state(next_button, can_go_to_next)
	update_button_visual_state(present_button, can_go_to_present)

# Update visual state of a specific button
func update_button_visual_state(button: Button, is_enabled: bool):
	if is_enabled:
		button.modulate.a = ENABLED_ALPHA
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	else:
		button.modulate.a = DISABLED_ALPHA
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW

# Set navigation capabilities (called by HistoryViewer)
func set_navigation_state(can_initial: bool, can_previous: bool, can_next: bool, can_present: bool):
	can_go_to_initial = can_initial
	can_go_to_previous = can_previous
	can_go_to_next = can_next
	can_go_to_present = can_present
	
	update_button_states()

# Button event handlers
func _on_initial_pressed():
	if can_go_to_initial:
		logger.info("Navigate to initial requested", "NAVIGATION", "MediaControlNavigation")
		navigate_to_initial_requested.emit()

func _on_previous_pressed():
	if can_go_to_previous:
		logger.info("Navigate to previous requested", "NAVIGATION", "MediaControlNavigation")
		navigate_to_previous_requested.emit()

func _on_next_pressed():
	if can_go_to_next:
		logger.info("Navigate to next requested", "NAVIGATION", "MediaControlNavigation")
		navigate_to_next_requested.emit()

func _on_present_pressed():
	if can_go_to_present:
		logger.info("Navigate to present requested", "NAVIGATION", "MediaControlNavigation")
		navigate_to_present_requested.emit()

# Get current navigation state for debugging
func get_navigation_state() -> Dictionary:
	return {
		"can_go_to_initial": can_go_to_initial,
		"can_go_to_previous": can_go_to_previous,
		"can_go_to_next": can_go_to_next,
		"can_go_to_present": can_go_to_present
	}

# Reset to default state (all buttons disabled)
func reset_navigation_state():
	set_navigation_state(false, false, false, false)

# Enable specific navigation directions (helper methods)
func enable_all_navigation():
	set_navigation_state(true, true, true, true)

func enable_forward_navigation_only():
	set_navigation_state(false, false, true, true)

func enable_backward_navigation_only():
	set_navigation_state(true, true, false, false)

# Clean up for scene transitions
func cleanup():
	# No special cleanup needed - buttons will be freed automatically
	pass