# Visual representation of a single stone piece in 3D space
# This handles the 3D appearance of stones and their materials
# Extends Node3D because this is a visual element that exists in the 3D scene
class_name StoneVisual
extends Node3D

# References to the 3D mesh components that make up the stone visuals
# Each stone type has its own mesh geometry, only one is visible at a time
@onready var mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var flat_box: CSGBox3D = $MeshInstance3D/FlatBox           # Flat stone: wide, short box
@onready var standing_box: CSGBox3D = $MeshInstance3D/StandingBox   # Standing stone: narrow, tall box
@onready var capstone_cylinder: CSGCylinder3D = $MeshInstance3D/CapstoneCylinder  # Capstone: cylinder

# Reference to the Stone data this visual represents
var stone_data: Stone

# Materials for the two players - created once and reused for performance
var white_material: StandardMaterial3D
var black_material: StandardMaterial3D

# Physical dimensions for each stone type (width, height, depth in metres)
# These define the 3D appearance and are used for stacking calculations
const FLAT_SIZE = Vector3(0.8, 0.1, 0.8)      # Wide and flat
const STANDING_SIZE = Vector3(0.1, 0.8, 0.8)  # Narrow and tall (rotated flat)
const CAPSTONE_SIZE = Vector3(0.4, 0.3, 0.4)  # Medium cylinder dimensions

# Godot lifecycle - called when the node enters the scene tree
func _ready():
	setup_materials()
	setup_meshes()

# Creates the materials for white and black player stones
# Materials define the visual appearance (colour, shine, texture)
# Uses StandardMaterial3D for realistic lighting and shadows
func setup_materials():
	# White player material - bright with slight metallic sheen
	white_material = StandardMaterial3D.new()
	white_material.albedo_color = Color.WHITE
	white_material.metallic = 0.1      # Slight metallic reflection
	white_material.roughness = 0.8     # Mostly matte surface
	
	# Black player material - dark with matching properties
	black_material = StandardMaterial3D.new()
	black_material.albedo_color = Color.BLACK
	black_material.metallic = 0.1      # Slight metallic reflection
	black_material.roughness = 0.8     # Mostly matte surface

# Configures the 3D geometry for each stone type
# Sets up sizes and initially hides all meshes (only one will be shown later)
# Uses Godot's CSG (Constructive Solid Geometry) nodes for simple 3D shapes
func setup_meshes():
	# Flat stone: wide, short box
	flat_box.size = FLAT_SIZE
	flat_box.visible = false
	
	# Standing stone: narrow, tall box (same volume as flat, different orientation)
	standing_box.size = STANDING_SIZE
	standing_box.visible = false
	
	# Capstone: cylinder with height and radius
	capstone_cylinder.height = CAPSTONE_SIZE.y
	capstone_cylinder.radius = CAPSTONE_SIZE.x / 2.0  # Convert diameter to radius
	capstone_cylinder.visible = false

# Initialises this visual with a specific Stone data object
# This connects the visual representation to the game logic
func initialize_stone(stone: Stone):
	stone_data = stone
	update_visual()  # Immediately update appearance to match the stone

# Updates the visual appearance based on the current stone data
# Shows the correct mesh and applies the correct material for the stone type and player
func update_visual():
	if not stone_data:
		return
	
	# Hide all meshes first (only one will be shown)
	flat_box.visible = false
	standing_box.visible = false
	capstone_cylinder.visible = false
	
	# Choose material based on player colour
	var material = white_material if stone_data.player == Stone.Player.WHITE else black_material
	
	# Show the correct mesh and apply material based on stone type
	match stone_data.type:
		Stone.Type.FLAT:
			flat_box.visible = true
			flat_box.material_override = material
		Stone.Type.STANDING:
			standing_box.visible = true
			standing_box.material_override = material
		Stone.Type.CAPSTONE:
			capstone_cylinder.visible = true
			capstone_cylinder.material_override = material

# Returns the physical height of this stone for stacking calculations
# BoardSquareVisual uses this to position stones vertically in stacks
# Height varies by stone type - standing stones are much taller than flat stones
func get_height() -> float:
	match stone_data.type:
		Stone.Type.FLAT:
			return FLAT_SIZE.y        # Short height
		Stone.Type.STANDING:
			return STANDING_SIZE.y    # Tall height
		Stone.Type.CAPSTONE:
			return CAPSTONE_SIZE.y    # Medium height
	return 0.1  # Fallback for invalid stone types

# Set the transparency/modulation of this stone visual
# Modulates the visible mesh components by adjusting their material transparency
func set_stone_modulate(alpha: float):
	if not stone_data:
		return
	
	# Get the current material and adjust its alpha
	var material: StandardMaterial3D
	match stone_data.type:
		Stone.Type.FLAT:
			if flat_box and flat_box.material_override:
				material = flat_box.material_override.duplicate()
				material.albedo_color.a = alpha
				if alpha < 1.0:
					material.flags_transparent = true
				flat_box.material_override = material
		Stone.Type.STANDING:
			if standing_box and standing_box.material_override:
				material = standing_box.material_override.duplicate()
				material.albedo_color.a = alpha
				if alpha < 1.0:
					material.flags_transparent = true
				standing_box.material_override = material
		Stone.Type.CAPSTONE:
			if capstone_cylinder and capstone_cylinder.material_override:
				material = capstone_cylinder.material_override.duplicate()
				material.albedo_color.a = alpha
				if alpha < 1.0:
					material.flags_transparent = true
				capstone_cylinder.material_override = material
