# PTN Display - Shows Portable Tak Notation in 3-column table format
# Displays move number, white move, and black move with vertical scrolling
class_name PTNDisplay
extends Control

# UI component references
@onready var scroll_container: ScrollContainer
@onready var move_list_container: VBoxContainer
@onready var header_container: HBoxContainer

# Table styling constants
const COLUMN_RATIOS = [0.12, 0.44, 0.44]  # Move #, White, Black
const ROW_HEIGHT = 28
const HEADER_HEIGHT = 35
const FONT_SIZE = 12
const HEADER_FONT_SIZE = 13

# Colour constants for styling
const HEADER_BG_COLOR = Color(0.9, 0.9, 0.9, 1)
const EVEN_ROW_BG_COLOR = Color(0.98, 0.98, 0.98, 1)
const ODD_ROW_BG_COLOR = Color(0.95, 0.95, 0.95, 1)
const HEADER_TEXT_COLOR = Color(0, 0, 0, 1)
const NORMAL_TEXT_COLOR = Color(0, 0, 0, 1)
const INCOMPLETE_TEXT_COLOR = Color(0.4, 0.4, 0.4, 1)
const SELECTED_BG_COLOR = Color(0.85, 0.85, 0.85, 1)  # Sophisticated grey for selected PTN
const HOVER_BG_COLOR = Color(0.92, 0.92, 0.92, 1)  # Subtle hover effect

# Move data storage
var move_rows: Array[HBoxContainer] = []
var current_move_data: Array[Dictionary] = []

# Selection tracking
var selected_move_number: int = -1
var selected_is_white: bool = true
var selected_ptn_entry: Control = null

# Logging
var logger: TakLogger

# Signals
signal ptn_entry_selected(move_number: int, is_white: bool, ptn_notation: String)

func _ready():
	logger = TakLogger.get_global()
	setup_ui()

# Initialise the UI components
func setup_ui():
	# Create main scroll container
	scroll_container = ScrollContainer.new()
	scroll_container.name = "PTNScrollContainer"
	scroll_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	
	# Add some margin around the scroll area
	scroll_container.add_theme_constant_override("margin_left", 2)
	scroll_container.add_theme_constant_override("margin_right", 2)
	scroll_container.add_theme_constant_override("margin_top", 2)
	scroll_container.add_theme_constant_override("margin_bottom", 2)
	
	add_child(scroll_container)
	
	# Apply professional scrollbar styling after the container is ready
	call_deferred("apply_professional_scrollbar_styling")
	
	# Create main content container
	move_list_container = VBoxContainer.new()
	move_list_container.name = "MoveListContainer"
	move_list_container.size_flags_horizontal = Control.SIZE_FILL
	move_list_container.add_theme_constant_override("separation", 0)  # Tight spacing for table rows
	scroll_container.add_child(move_list_container)
	
	# Create header row
	create_header_row()

# Create the table header with column labels
func create_header_row():
	header_container = HBoxContainer.new()
	header_container.name = "HeaderRow"
	header_container.custom_minimum_size.y = HEADER_HEIGHT
	header_container.size_flags_horizontal = Control.SIZE_FILL
	move_list_container.add_child(header_container)
	
	# Add header background
	var header_bg = ColorRect.new()
	header_bg.color = HEADER_BG_COLOR
	header_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	header_bg.z_index = -1
	header_container.add_child(header_bg)
	
	# Create header labels
	var headers = ["Move", "White", "Black"]
	for i in range(3):
		var label = Label.new()
		label.text = headers[i]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", HEADER_FONT_SIZE)
		label.add_theme_color_override("font_color", HEADER_TEXT_COLOR)
		label.custom_minimum_size.x = get_column_width(i)
		label.size_flags_horizontal = Control.SIZE_FILL
		header_container.add_child(label)
	
	# Add separator line
	var separator = HSeparator.new()
	separator.custom_minimum_size.y = 2
	separator.add_theme_color_override("color", Color(0.5, 0.5, 0.5))
	move_list_container.add_child(separator)

# Calculate column width based on available space and ratios
func get_column_width(column_index: int) -> float:
	var available_width = size.x - 20  # Account for margins/scrollbar
	return available_width * COLUMN_RATIOS[column_index]

# Update the display with new PTN data
func update_ptn_data(moves: Array[Dictionary], incomplete_move: String = "", current_move_number: int = 1):
	current_move_data = moves.duplicate()
	clear_move_rows()
	
	# Add completed moves with validation
	for move in moves:
		if not is_valid_move_structure(move):
			logger.warn("Invalid move structure in PTN data - skipping move", "UI").with_context("move_data", str(move))
			continue
		add_move_row(move.move_number, move.white, move.black, true)
	
	# Add incomplete move if exists (white played but not black)
	if incomplete_move != "":
		add_move_row(current_move_number, incomplete_move, "", false)
	
	# Auto-scroll to bottom
	call_deferred("scroll_to_bottom")

# Clear all move rows (keep header)
func clear_move_rows():
	# Clear selection state
	selected_move_number = -1
	selected_is_white = true
	selected_ptn_entry = null
	
	for row in move_rows:
		if is_instance_valid(row):
			row.queue_free()
	move_rows.clear()

# Add a single move row to the display
func add_move_row(move_number: int, white_move: String, black_move: String, is_complete: bool):
	# Validate and sanitize move notation
	white_move = sanitize_ptn_notation(white_move)
	black_move = sanitize_ptn_notation(black_move)
	var row_container = HBoxContainer.new()
	row_container.name = "MoveRow_%d" % move_number
	row_container.custom_minimum_size.y = ROW_HEIGHT
	row_container.size_flags_horizontal = Control.SIZE_FILL
	move_list_container.add_child(row_container)
	
	# Add alternating row background colour
	var row_bg_color = EVEN_ROW_BG_COLOR if move_number % 2 == 0 else ODD_ROW_BG_COLOR
	var background = ColorRect.new()
	background.color = row_bg_color
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.z_index = -1
	row_container.add_child(background)
	
	# Move number column (non-interactive)
	var move_label = create_cell_label("%d." % move_number, 0)
	move_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	move_label.add_theme_color_override("font_color", NORMAL_TEXT_COLOR)
	row_container.add_child(move_label)
	
	# White move column (interactive)
	var white_entry = create_ptn_entry(white_move, 1, move_number, true, row_bg_color)
	row_container.add_child(white_entry)
	
	# Black move column (interactive)
	var black_entry = create_ptn_entry(black_move, 2, move_number, false, row_bg_color)
	# Update text colour for incomplete moves
	if not is_complete and black_move == "":
		var black_label = black_entry.get_node("PTNLabel") as Label
		if black_label:
			black_label.add_theme_color_override("font_color", INCOMPLETE_TEXT_COLOR)
	row_container.add_child(black_entry)
	
	move_rows.append(row_container)

# Create a formatted label for table cells (non-interactive)
func create_cell_label(text: String, column_index: int) -> Label:
	var label = Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.custom_minimum_size.x = get_column_width(column_index)
	label.size_flags_horizontal = Control.SIZE_FILL
	label.clip_contents = true
	# Add subtle padding for better text appearance
	label.add_theme_constant_override("margin_left", 3)
	label.add_theme_constant_override("margin_right", 3)
	label.add_theme_constant_override("margin_top", 1)
	label.add_theme_constant_override("margin_bottom", 1)
	return label

# Create an interactive PTN entry that can be clicked and highlighted
func create_ptn_entry(text: String, column_index: int, move_number: int, is_white: bool, row_bg_color: Color) -> Control:
	var container = Control.new()
	container.custom_minimum_size.x = get_column_width(column_index)
	container.custom_minimum_size.y = ROW_HEIGHT
	container.size_flags_horizontal = Control.SIZE_FILL
	container.mouse_filter = Control.MOUSE_FILTER_PASS
	
	# Background for hover/selection effects
	var bg = ColorRect.new()
	bg.name = "Background"
	bg.color = Color.TRANSPARENT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(bg)
	
	# Label for the PTN text
	var label = Label.new()
	label.name = "PTNLabel"
	label.text = text
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", NORMAL_TEXT_COLOR if text != "" else INCOMPLETE_TEXT_COLOR)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(label)
	
	# Store metadata for click handling
	container.set_meta("move_number", move_number)
	container.set_meta("is_white", is_white)
	container.set_meta("ptn_text", text)
	container.set_meta("row_bg_color", row_bg_color)
	
	# Connect input handling if there's actual PTN text
	if text != "":
		container.gui_input.connect(_on_ptn_entry_input.bind(container))
		container.mouse_entered.connect(_on_ptn_entry_mouse_entered.bind(container))
		container.mouse_exited.connect(_on_ptn_entry_mouse_exited.bind(container))
	
	return container

# Scroll to the bottom of the list
func scroll_to_bottom():
	if scroll_container and move_list_container:
		await get_tree().process_frame  # Wait for layout to update
		scroll_container.scroll_vertical = int(move_list_container.size.y)

# Handle window resize to recalculate column widths
func _notification(what):
	if what == NOTIFICATION_RESIZED:
		update_column_widths()

# Update column widths when container is resized
func update_column_widths():
	if not header_container:
		return
	
	# Update header column widths
	var header_label_index = 0
	for i in range(header_container.get_child_count()):
		var child = header_container.get_child(i)
		if child is Label:
			if header_label_index < COLUMN_RATIOS.size():
				child.custom_minimum_size.x = get_column_width(header_label_index)
				header_label_index += 1
	
	# Update move row column widths
	for row in move_rows:
		if is_instance_valid(row):
			var row_index = 0
			for i in range(row.get_child_count()):
				var child = row.get_child(i)
				# Handle both Label (move number) and Control (PTN entries)
				if (child is Label or child is Control) and row_index < COLUMN_RATIOS.size():
					if child is ColorRect:
						continue  # Skip background rectangles
					child.custom_minimum_size.x = get_column_width(row_index)
					row_index += 1

# Get current move count
func get_move_count() -> int:
	return move_rows.size()

# Clear all content
func clear_display():
	current_move_data.clear()
	clear_move_rows()

# Check if display is empty
func is_empty() -> bool:
	return move_rows.is_empty()

# Get move data at specific index
func get_move_data(index: int) -> Dictionary:
	if index >= 0 and index < current_move_data.size():
		return current_move_data[index]
	return {}

# Sanitize PTN notation for display (validate and clean up)
func sanitize_ptn_notation(notation: String) -> String:
	if notation.is_empty():
		return ""
	
	# Trim whitespace
	notation = notation.strip_edges()
	
	# Validate the notation
	if not PTNNotation.is_valid_ptn(notation):
		# If invalid, show it but mark it as potentially incorrect
		# We'll display it with a warning indicator
		return notation + "(?)"
	
	return notation

# Enhanced move validation with PTN checking
func is_valid_move_structure(move: Dictionary) -> bool:
	if not move.has("move_number") or not move.has("white") or not move.has("black"):
		return false
	
	# Optionally validate PTN notation strings
	var white_move = move.get("white", "")
	var black_move = move.get("black", "")
	
	if white_move != "" and not PTNNotation.is_valid_ptn(white_move):
		logger.warn("Invalid white PTN notation", "UI").with_context("move_number", move.get("move_number", 0)).with_context("ptn_notation", white_move)
	
	if black_move != "" and not PTNNotation.is_valid_ptn(black_move):
		logger.warn("Invalid black PTN notation", "UI").with_context("move_number", move.get("move_number", 0)).with_context("ptn_notation", black_move)
	
	return true

# Handle input events on PTN entries
func _on_ptn_entry_input(event: InputEvent, ptn_entry: Control):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var move_number = ptn_entry.get_meta("move_number")
		var is_white = ptn_entry.get_meta("is_white")
		var ptn_text = ptn_entry.get_meta("ptn_text")
		
		# Clear previous selection
		if selected_ptn_entry and is_instance_valid(selected_ptn_entry):
			var old_bg = selected_ptn_entry.get_node("Background") as ColorRect
			if old_bg:
				old_bg.color = Color.TRANSPARENT
		
		# Set new selection
		selected_move_number = move_number
		selected_is_white = is_white
		selected_ptn_entry = ptn_entry
		
		# Highlight the selected entry
		var bg = ptn_entry.get_node("Background") as ColorRect
		if bg:
			bg.color = SELECTED_BG_COLOR
		
		# Debug output
		var player = "White" if is_white else "Black"
		logger.debug("PTN entry clicked", "UI").with_context("move_number", move_number).with_context("player", player).with_context("ptn_notation", ptn_text)
		
		# Emit signal
		ptn_entry_selected.emit(move_number, is_white, ptn_text)
		
		# Consume the event so it doesn't propagate
		get_viewport().set_input_as_handled()

# Handle mouse enter for hover effect
func _on_ptn_entry_mouse_entered(ptn_entry: Control):
	if ptn_entry != selected_ptn_entry:
		var bg = ptn_entry.get_node("Background") as ColorRect
		if bg:
			bg.color = HOVER_BG_COLOR

# Handle mouse exit to restore background
func _on_ptn_entry_mouse_exited(ptn_entry: Control):
	if ptn_entry != selected_ptn_entry:
		var bg = ptn_entry.get_node("Background") as ColorRect
		if bg:
			bg.color = Color.TRANSPARENT

# Apply professional scrollbar styling by accessing VScrollBar directly
func apply_professional_scrollbar_styling():
	if not scroll_container:
		return
	
	# Wait for the ScrollContainer to create its VScrollBar child
	await get_tree().process_frame
	
	# Access the VScrollBar directly - this is the correct approach for Godot 4.x
	var v_scrollbar = scroll_container.get_v_scroll_bar()
	if not v_scrollbar:
		logger.warn("VScrollBar not found in ScrollContainer", "UI")
		return
	
	logger.debug("Applying professional scrollbar styling", "UI")
	
	# Create professional scrollbar track background
	var scrollbar_bg = StyleBoxFlat.new()
	scrollbar_bg.bg_color = Color(0.94, 0.94, 0.94, 1.0)  # Very light grey track
	scrollbar_bg.border_width_left = 1
	scrollbar_bg.border_width_right = 1
	scrollbar_bg.border_color = Color(0.88, 0.88, 0.88, 1.0)  # Subtle border
	
	# Create compact, high-contrast grabber (draggable handle)
	var scrollbar_grabber = StyleBoxFlat.new()
	scrollbar_grabber.bg_color = Color(0.4, 0.4, 0.4, 1.0)  # Dark grey for visibility
	scrollbar_grabber.corner_radius_top_left = 5
	scrollbar_grabber.corner_radius_top_right = 5
	scrollbar_grabber.corner_radius_bottom_left = 5
	scrollbar_grabber.corner_radius_bottom_right = 5
	# Add margins to make grabber appear smaller within the track
	scrollbar_grabber.content_margin_left = 2
	scrollbar_grabber.content_margin_right = 2
	scrollbar_grabber.content_margin_top = 3
	scrollbar_grabber.content_margin_bottom = 3
	
	# Create hover state - slightly lighter for feedback
	var scrollbar_grabber_hover = StyleBoxFlat.new()
	scrollbar_grabber_hover.bg_color = Color(0.35, 0.35, 0.35, 1.0)  # Slightly lighter on hover
	scrollbar_grabber_hover.corner_radius_top_left = 5
	scrollbar_grabber_hover.corner_radius_top_right = 5
	scrollbar_grabber_hover.corner_radius_bottom_left = 5
	scrollbar_grabber_hover.corner_radius_bottom_right = 5
	scrollbar_grabber_hover.content_margin_left = 2
	scrollbar_grabber_hover.content_margin_right = 2
	scrollbar_grabber_hover.content_margin_top = 3
	scrollbar_grabber_hover.content_margin_bottom = 3
	
	# Create pressed state - darker for feedback
	var scrollbar_grabber_pressed = StyleBoxFlat.new()
	scrollbar_grabber_pressed.bg_color = Color(0.25, 0.25, 0.25, 1.0)  # Much darker when pressed
	scrollbar_grabber_pressed.corner_radius_top_left = 5
	scrollbar_grabber_pressed.corner_radius_top_right = 5
	scrollbar_grabber_pressed.corner_radius_bottom_left = 5
	scrollbar_grabber_pressed.corner_radius_bottom_right = 5
	scrollbar_grabber_pressed.content_margin_left = 2
	scrollbar_grabber_pressed.content_margin_right = 2
	scrollbar_grabber_pressed.content_margin_top = 3
	scrollbar_grabber_pressed.content_margin_bottom = 3
	
	# Apply theme overrides to the VScrollBar directly (correct approach)
	v_scrollbar.add_theme_stylebox_override("scroll", scrollbar_bg)
	v_scrollbar.add_theme_stylebox_override("grabber", scrollbar_grabber)
	v_scrollbar.add_theme_stylebox_override("grabber_highlight", scrollbar_grabber_hover)
	v_scrollbar.add_theme_stylebox_override("grabber_pressed", scrollbar_grabber_pressed)
	
	# Set professional scrollbar dimensions
	v_scrollbar.custom_minimum_size.x = 12  # Slim 12px width
	
	logger.debug("Professional scrollbar styling applied successfully", "UI")
