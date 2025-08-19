# Represents a single stone piece in the Tak game
# This is the fundamental game piece - every stone on the board is represented by this class
# Extends RefCounted (not Node) because stones are pure data objects, not scene elements
class_name Stone
extends RefCounted

# The three types of stone pieces in Tak
# FLAT: Normal stones that can be stacked upon and count for roads
# STANDING: Flat stones placed vertically - block stacking and roads but can be flattened
# CAPSTONE: Special stones that can flatten walls and count for roads but cannot be stacked upon
enum Type {
	FLAT,
	STANDING,
	CAPSTONE
}

# The two players in Tak - traditionally represented as white and black pieces
enum Player {
	WHITE,
	BLACK
}

# Core properties of this stone piece
var type: Type      # What kind of stone this is (flat/standing/capstone)
var player: Player  # Which player owns this stone (white/black)

# Constructor - creates a new stone with specified type and ownership
# Called via Stone.new(Stone.Type.FLAT, Stone.Player.WHITE)
func _init(stone_type: Type, stone_player: Player):
	type = stone_type
	player = stone_player

# Creates a human-readable string representation for debugging and UI
# Returns format like "WHITE_FLAT" or "BLACK_CAPSTONE"
# Uses Godot's enum.keys() to convert enum values to strings
func get_display_string() -> String:
	var type_str = Type.keys()[type]
	var player_str = Player.keys()[player]
	return "%s_%s" % [player_str, type_str]

# Type checking methods - these provide clean boolean tests for stone types
# Used throughout the game logic to determine what actions are valid

func is_flat() -> bool:
	return type == Type.FLAT

func is_standing() -> bool:
	return type == Type.STANDING

func is_capstone() -> bool:
	return type == Type.CAPSTONE

# Game rule methods - these encode the core Tak rules about stone behaviour

# Determines if other stones can be placed on top of this one
# Only flat stones can have pieces stacked on them (key Tak rule)
func can_be_stacked_on() -> bool:
	return type == Type.FLAT

# Determines if this stone can flatten standing stones (walls)
# Only capstones have this ability (key Tak rule)
func can_flatten_walls() -> bool:
	return type == Type.CAPSTONE

# Determines if this stone counts towards building roads for victory
# Flat stones and capstones count, but standing stones do not (key Tak rule)
func counts_for_road() -> bool:
	return type == Type.FLAT or type == Type.CAPSTONE

# Converts a standing stone to a flat stone (used when capstones flatten walls)
# This modifies the stone's type in-place - used during capstone placement
# Only standing stones can be flattened, and they become flat stones
func flatten_to_flat():
	if type == Type.STANDING:
		type = Type.FLAT