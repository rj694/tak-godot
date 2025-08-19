# Player Figure - Visual representation of a player with letter symbols
# Displays a circular icon with player letter (W/B) to represent white or black players
class_name PlayerFigure
extends Control

# Player this figure represents
@export var player: Stone.Player = Stone.Player.WHITE

# Visual properties
@export var figure_size: float = 60.0
@export var border_width: float = 3.0

# Enhanced colors for each player with depth and richness
const WHITE_FIGURE_COLOR = Color(0.98, 0.97, 0.94, 1.0)     # Warm ivory
const WHITE_GRADIENT_COLOR = Color(0.92, 0.90, 0.85, 1.0)   # Subtle warm shadow
const WHITE_BORDER_COLOR = Color(0.75, 0.72, 0.68, 1.0)     # Warm grey border
const WHITE_INNER_BORDER = Color(0.85, 0.83, 0.79, 1.0)     # Inner highlight

const BLACK_FIGURE_COLOR = Color(0.15, 0.15, 0.18, 1.0)     # Rich charcoal
const BLACK_GRADIENT_COLOR = Color(0.08, 0.08, 0.10, 1.0)   # Deep shadow
const BLACK_BORDER_COLOR = Color(0.35, 0.35, 0.40, 1.0)     # Medium border
const BLACK_INNER_BORDER = Color(0.25, 0.25, 0.28, 1.0)     # Inner definition

func _ready():
	# Set minimum size based on figure size with some padding
	custom_minimum_size = Vector2(figure_size + border_width * 4, figure_size + border_width * 4)
	
	# Enable custom drawing
	queue_redraw()

func _draw():
	# Calculate centre position and radius
	var center = size / 2.0
	var radius = figure_size / 2.0
	
	# Enhanced shadow with multiple layers for depth
	var shadow_offset = Vector2(2, 3)
	var shadow_blur = 3
	for i in range(shadow_blur):
		var shadow_alpha = 0.15 - (i * 0.03)
		var shadow_color = Color(0, 0, 0, shadow_alpha)
		var shadow_center = center + shadow_offset + Vector2(i, i)
		draw_circle(shadow_center, radius + border_width + i, shadow_color)
	
	# Draw enhanced circular player icon
	if player == Stone.Player.WHITE:
		draw_enhanced_circle(center, radius, WHITE_FIGURE_COLOR, WHITE_GRADIENT_COLOR, WHITE_BORDER_COLOR, WHITE_INNER_BORDER)
	else:
		draw_enhanced_circle(center, radius, BLACK_FIGURE_COLOR, BLACK_GRADIENT_COLOR, BLACK_BORDER_COLOR, BLACK_INNER_BORDER)
	
	# Clean circular design without text symbols

# Enhanced circular icon drawing with gradient fills and sophisticated borders
func draw_enhanced_circle(center: Vector2, radius: float, base_color: Color, gradient_color: Color, border_color: Color, inner_border_color: Color):
	# Outer border circle
	draw_circle(center, radius + border_width, border_color)
	
	# Inner border circle for definition
	draw_circle(center, radius + 1, inner_border_color)
	
	# Main circle body
	draw_circle(center, radius, base_color)
	
	# Gradient overlay for depth (simulate lighting from top)
	var gradient_steps = 20
	for i in range(gradient_steps):
		var step_ratio = float(i) / float(gradient_steps)
		var step_radius = radius * (0.6 - step_ratio * 0.6)  # Fade from center to 60% radius
		var step_alpha = 1.0 - step_ratio
		var step_color = gradient_color
		step_color.a *= step_alpha * 0.3  # Subtle gradient effect
		
		# Offset gradient slightly upward for lighting effect
		var gradient_center = center + Vector2(0, -radius * 0.2 * step_ratio)
		draw_circle(gradient_center, step_radius, step_color)


# Set which player this figure represents
func set_player(new_player: Stone.Player):
	player = new_player
	queue_redraw()

# Get current player
func get_player() -> Stone.Player:
	return player