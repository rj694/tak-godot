class_name TakNotification
extends Control

@onready var tak_label: Label = $Background/MarginContainer/NotificationContainer/TakLabel
@onready var player_label: RichTextLabel = $Background/MarginContainer/NotificationContainer/PlayerLabel
@onready var background: PanelContainer = $Background

# Animation tween - created programmatically
var animation_tween: Tween

# Animation settings
const ANIMATION_DURATION: float = 0.4
const SLIDE_OFFSET: float = -30.0

func _ready() -> void:
	# Start invisible and positioned for slide animation
	visible = false
	modulate.a = 0.0
	position.y = SLIDE_OFFSET
	
	# Apply enhanced background styling for better text visibility
	apply_background_styling()
	
	# Configure base label styling with full script control
	setup_label_styling()
	
	# Adjust positioning responsively based on viewport size
	adjust_responsive_positioning()

func show_tak_notification(player: Stone.Player) -> void:
	# Configure notification appearance for the threatening player
	var player_name = "White" if player == Stone.Player.WHITE else "Black"
	
	# Get player-specific colours for the name only
	var player_colour: Color
	var outline_colour: Color
	
	if player == Stone.Player.WHITE:
		player_colour = TakConstants.NOTIFICATION_WHITE_PRIMARY
		outline_colour = TakConstants.NOTIFICATION_BLACK_OUTLINE  # Black outline for white text
	else:
		player_colour = TakConstants.NOTIFICATION_BLACK_PRIMARY
		outline_colour = TakConstants.NOTIFICATION_WHITE_OUTLINE  # White outline for black text
	
	# TAK! label uses consistent golden colour for both players
	tak_label.text = "TAK!"
	tak_label.add_theme_color_override("font_color", TakConstants.NOTIFICATION_WHITE_ACCENT)  # Consistent golden colour
	tak_label.add_theme_color_override("font_outline_color", TakConstants.NOTIFICATION_BLACK_OUTLINE)
	tak_label.add_theme_constant_override("outline_size", 3)
	
	# Build BBCode string with coloured player name only
	var hex_colour = player_colour.to_html(false)  # Get colour as hex without alpha
	var hex_outline = outline_colour.to_html(false)  # Get outline colour as hex
	var golden_hex = TakConstants.NOTIFICATION_WHITE_ACCENT.to_html(false)  # Golden colour for "threatens victory"
	player_label.text = "[outline_size=2][outline_color=#%s][color=#%s]%s[/color][/outline_color] [color=#%s]threatens victory[/color]" % [hex_outline, hex_colour, player_name, golden_hex]
	player_label.add_theme_color_override("default_color", TakConstants.NOTIFICATION_WHITE_ACCENT)  # Golden for any default text
	player_label.add_theme_font_size_override("normal_font_size", 20)  # Match previous font size
	
	# Force visual update to ensure styling changes take effect
	tak_label.queue_redraw()
	player_label.queue_redraw()
	
	# Show with smooth slide-down and fade-in animation
	visible = true
	
	# Stop any existing animations
	if animation_tween:
		animation_tween.kill()
	
	# Create new tween for show animation
	animation_tween = create_tween()
	animation_tween.set_parallel(true)
	
	# Animate slide down (from negative offset to 0)
	animation_tween.tween_property(self, "position:y", 0.0, ANIMATION_DURATION).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	
	# Animate fade in (from 0 to 1)
	animation_tween.tween_property(self, "modulate:a", 1.0, ANIMATION_DURATION).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

func hide_notification() -> void:
	# Hide with smooth fade-out animation
	if not visible:
		return
	
	# Stop any existing animations
	if animation_tween:
		animation_tween.kill()
	
	# Create new tween for hide animation
	animation_tween = create_tween()
	animation_tween.set_parallel(true)
	
	# Animate fade out (from current alpha to 0)
	animation_tween.tween_property(self, "modulate:a", 0.0, ANIMATION_DURATION * 0.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	
	# Animate slight slide up during fade out
	animation_tween.tween_property(self, "position:y", SLIDE_OFFSET * 0.5, ANIMATION_DURATION * 0.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	
	# Hide completely when animation finishes
	animation_tween.tween_callback(func(): 
		visible = false
		position.y = SLIDE_OFFSET  # Reset position for next show
	).set_delay(ANIMATION_DURATION * 0.6)

# Adjust positioning based on viewport size to prevent screen cut-off
func adjust_responsive_positioning() -> void:
	var viewport_size = get_viewport().get_visible_rect().size
	
	# Calculate safe area margins with increased top margin to prevent cutoff
	var min_top_margin = max(80.0, viewport_size.y * 0.08)  # 8% of screen height or 80px minimum (increased from 5%/40px)
	var max_width = min(320.0, viewport_size.x * 0.8)  # 80% of screen width or 320px maximum (slightly wider)
	
	# Adjust top offset for safe area - ensuring notification is well within screen bounds
	offset_top = min_top_margin
	
	# Adjust width for smaller screens
	var half_width = max_width * 0.5
	offset_left = -half_width
	offset_right = half_width
	
	# Ensure height scales appropriately with more generous sizing for larger text
	var content_height = max(100.0, min(140.0, viewport_size.y * 0.14))  # Increased height for larger player text
	offset_bottom = offset_top + content_height

# Apply sophisticated background styling for enhanced readability
func apply_background_styling() -> void:
	if background:
		# Create a custom StyleBoxFlat for enhanced visibility
		var style_box = StyleBoxFlat.new()
		
		# Apply improved background colour for universal text visibility
		style_box.bg_color = TakConstants.NOTIFICATION_BACKGROUND
		
		# Enhanced border for definition
		style_box.border_width_left = 2
		style_box.border_width_top = 2  
		style_box.border_width_right = 2
		style_box.border_width_bottom = 2
		style_box.border_color = TakConstants.NOTIFICATION_BORDER
		
		# Professional rounded corners
		style_box.corner_radius_top_left = 12
		style_box.corner_radius_top_right = 12
		style_box.corner_radius_bottom_left = 12
		style_box.corner_radius_bottom_right = 12
		
		# Prominent shadow for depth
		style_box.shadow_color = Color(0, 0, 0, 0.6)
		style_box.shadow_size = 10
		style_box.shadow_offset = Vector2(3, 3)
		
		# Apply the enhanced styling
		background.add_theme_stylebox_override("panel", style_box)

# Configure comprehensive label styling with full script control
func setup_label_styling() -> void:
	if tak_label:
		# TAK! header styling - large, prominent
		tak_label.add_theme_font_size_override("font_size", 32)
		tak_label.add_theme_constant_override("outline_size", 3)
		tak_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
		tak_label.add_theme_constant_override("shadow_offset_x", 2)
		tak_label.add_theme_constant_override("shadow_offset_y", 2)
	
	if player_label:
		# Player information styling for RichTextLabel
		player_label.add_theme_font_size_override("normal_font_size", 20)  # Font size for RichTextLabel
		player_label.add_theme_color_override("default_color", TakConstants.NOTIFICATION_WHITE_ACCENT)  # Golden default text colour
