# Tak Constants - Centralized constants for the entire game
# Prevents duplication and ensures consistency across components
class_name TakConstants
extends RefCounted

# Stone visual spacing
const STONE_VERTICAL_SPACING = 0.05      # Vertical gap between stacked stones
const FLOATING_STACK_HEIGHT = 0.55       # Height for floating stacks (4 flat pieces)

# Platform and board layout
const PLATFORM_BORDER = 0.5              # Extra space around board/reserve edges
const PLATFORM_HEIGHT_BOARD = 0.02       # Board platform thickness
const PLATFORM_HEIGHT_RESERVE = 0.05     # Reserve platform thickness

# Reserve layout
const STACK_SPACING = 1.2                # Horizontal spacing between stone stacks
const CAPSTONE_SPACING = 0.8             # Horizontal spacing between capstones
const RESERVE_MARGIN = 2.5               # Space between board and reserves

# Interaction zones
const STACK_CLICK_RADIUS = 0.6           # Click detection radius for stacks
const CAPSTONE_CLICK_RADIUS = 0.4        # Click detection radius for capstones

# Board layout
const SQUARE_SPACING = 1.1               # Distance between board square centers
const BOARD_Y_LEVEL = 0.0                # Y-level of the board plane
const GROUND_Y_LEVEL = 0.0               # Y-level of the ground plane

# Intersection decorations
const INTERSECTION_SIZE = 0.33           # Size of decorative squares (1/9 area = 1/3 per side)
const INTERSECTION_HEIGHT = 0.004        # Height/thickness of intersection decorations  
const INTERSECTION_Y_OFFSET = 0.026      # Y position above board surface

# Camera control
const MIN_DRAG_DISTANCE = 5.0            # Minimum pixels to start camera drag

# Initial stone counts by board size
const INITIAL_STONE_COUNTS = {
	3: {"flats": 10, "capstones": 0},
	4: {"flats": 15, "capstones": 0},
	5: {"flats": 21, "capstones": 1},
	6: {"flats": 30, "capstones": 1},
	7: {"flats": 40, "capstones": 2},
	8: {"flats": 50, "capstones": 2}
}

# Get initial flat count for board size
static func get_initial_flat_count(board_size: int) -> int:
	if board_size in INITIAL_STONE_COUNTS:
		return INITIAL_STONE_COUNTS[board_size]["flats"]
	return 0

# Get initial capstone count for board size
static func get_initial_capstone_count(board_size: int) -> int:
	if board_size in INITIAL_STONE_COUNTS:
		return INITIAL_STONE_COUNTS[board_size]["capstones"]
	return 0

# Game state history constants
const HISTORY_MAX_SNAPSHOTS = -1         # Maximum snapshots to keep (-1 = unlimited)
const HISTORY_FULL_SNAPSHOT_INTERVAL = 10 # Store full snapshot every N turns
const HISTORY_ENABLE_COMPRESSION = false  # Enable delta compression (future feature)
const HISTORY_AUTO_SAVE_INTERVAL = 0     # Auto-save history every N turns (0 = disabled)
const HISTORY_FILE_EXTENSION = ".takh"   # Tak history file extension


# Stone dimensions
const STONE_FLAT_SIZE = Vector3(0.8, 0.1, 0.8)      # Wide and flat
const STONE_STANDING_SIZE = Vector3(0.1, 0.8, 0.8)  # Narrow and tall
const STONE_CAPSTONE_SIZE = Vector3(0.4, 0.3, 0.4)  # Medium cylinder
const STONE_MATERIAL_METALLIC = 0.1                 # Slight metallic reflection
const STONE_MATERIAL_ROUGHNESS = 0.8                # Mostly matte surface

# UI animation timings
const UI_ANIMATION_DURATION = 0.3         # Standard UI animation duration
const UI_FADE_DURATION = 0.3              # Fade in/out duration
const HIGHLIGHT_DURATION = 2.0            # Highlight effect duration
const ROAD_HIGHLIGHT_DURATION = 3.0       # Road highlight duration

# UI colors
const UI_COLOR_BLACK_STONE = Color(0.3, 0.3, 0.3)    # Dark grey for black stones
const UI_COLOR_INCOMPLETE = Color(0.4, 0.4, 0.4, 1)  # Incomplete move color
const UI_COLOR_SEPARATOR = Color(0.5, 0.5, 0.5)      # UI separator color
const UI_COLOR_HIGHLIGHT = Color(1.0, 1.0, 0.5)      # Yellow highlight
const UI_COLOR_HOVER_ALPHA = 0.5                     # Alpha for hover effects

# Tak Notification colours - following warm theme palette with accessibility focus
const NOTIFICATION_WHITE_PRIMARY = Color(1.0, 1.0, 1.0, 1.0)          # Pure white for maximum contrast  
const NOTIFICATION_WHITE_ACCENT = Color(0.831, 0.686, 0.216, 1.0)     # Golden accent for white player
const NOTIFICATION_BLACK_PRIMARY = Color(0.1, 0.1, 0.1, 1.0)          # Deep black for maximum contrast
const NOTIFICATION_BLACK_ACCENT = Color(0.745, 0.612, 0.180, 1.0)     # Warm golden accent for black player
const NOTIFICATION_BACKGROUND = Color(0.3, 0.2, 0.1, 0.95)            # Dark brown wood to match board
const NOTIFICATION_BORDER = Color(0.4, 0.3, 0.2, 0.8)                # Slightly lighter brown border
const NOTIFICATION_WHITE_OUTLINE = Color(1.0, 1.0, 1.0, 0.9)          # White outline for black text visibility
const NOTIFICATION_BLACK_OUTLINE = Color(0, 0, 0, 0.8)               # Black outline for white text visibility

# Stone interaction sizes
const STONE_HOVER_SIZE = Vector3(0.9, 0.1, 0.9)      # Hover indicator size
const STONE_SELECTION_SIZE = Vector3(1.0, 0.12, 1.0) # Selection indicator size
const STONE_AREA_SIZE = Vector3(0.8, 0.02, 0.8)      # Area indicator size

# Camera settings
const CAMERA_DEFAULT_ANGLE = 45.0         # Default camera vertical angle (degrees)
const CAMERA_MIN_ZOOM = 5.0               # Minimum camera distance
const CAMERA_MAX_ZOOM = 30.0              # Maximum camera distance
const CAMERA_ZOOM_SPEED = 0.1             # Zoom speed multiplier
const CAMERA_ROTATION_SPEED = 0.005       # Rotation speed multiplier
const CAMERA_SMOOTHING = 5.0              # Camera movement smoothing factor

# Board visual settings
const BOARD_LABEL_OFFSET = 0.7            # Offset for board coordinate labels
const BOARD_LABEL_HEIGHT = 0.02           # Height of board labels above surface
const BOARD_HIGHLIGHT_ALPHA = 0.7         # Alpha for board highlights

# Reserve visual settings
const RESERVE_ROTATION_WHITE = -180.0     # White reserve rotation (degrees)
const RESERVE_ROTATION_BLACK = 270.0      # Black reserve rotation (degrees)
const RESERVE_STACK_HEIGHT_BASE = 0.5     # Base height for reserve stacks
const RESERVE_STACK_HEIGHT_CAP = 0.3      # Height cap for reserve stacks

# Configuration file settings
const CONFIG_FILE_PATH = "user://tak_settings.cfg"
const CONFIG_SECTION_GAME = "game"
const CONFIG_SECTION_UI = "ui"
const CONFIG_SECTION_AUDIO = "audio"
const CONFIG_SECTION_DEBUG = "debug"