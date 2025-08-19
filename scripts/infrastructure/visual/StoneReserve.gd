# Visual representation of a player's stone reserves
# Shows remaining flat stones in stacks and capstones separately
# Extends Node3D for 3D positioning beside the board
class_name StoneReserve
extends Node3D

# Player colour this reserve represents (set via editor or code)
@export var player_colour: Stone.Player = Stone.Player.WHITE

# Visual components
var stone_stacks: Array[StoneStack] = []  # Individual StoneStack objects
var capstones: Array[InteractiveCapstone] = []  # Individual InteractiveCapstone objects
var reserve_platform: CSGBox3D  # Visual base for the reserve area

# Layout constants from centralized constants
const STACK_SPACING = TakConstants.STACK_SPACING
const CAPSTONE_SPACING = TakConstants.CAPSTONE_SPACING
const STONE_VERTICAL_SPACING = TakConstants.STONE_VERTICAL_SPACING
const PLATFORM_HEIGHT = TakConstants.PLATFORM_HEIGHT_RESERVE
const PLATFORM_MARGIN = 0.3  # Extra space around stones for platform

# Visual state
var is_active: bool = false  # Whether this reserve is currently active for placement

# Selection state
var selected_stack_index: int = -1
var selected_capstone_index: int = -1
var selected_stone_type: Stone.Type = Stone.Type.FLAT

# Floating stone management
var floating_stone: FloatingStone = null
var floating_stone_type: Stone.Type = Stone.Type.FLAT
var floating_item_index: int = -1

# Pure visual component without game state dependency
# Game logic decisions are made by the orchestrator layer

# Signals for interaction
signal stone_selected(stone_type: Stone.Type, stack_index: int)
signal selection_attempted(error_message: String)


# Called when the node enters the scene tree
func _ready():
	setup_platform()

# Create visual platform/background for the reserve area with enhanced aesthetics
func setup_platform():
	reserve_platform = CSGBox3D.new()
	reserve_platform.use_collision = false
	reserve_platform.size = Vector3(1.0, PLATFORM_HEIGHT, 1.0)  # Will be resized based on content
	
	add_child(reserve_platform)
	
	# Create material for platform - will be set by set_active()
	update_platform_material()

# Get initial stone counts based on board size
func get_initial_counts(board_size: int) -> Dictionary:
	if board_size in TakConstants.INITIAL_STONE_COUNTS:
		return TakConstants.INITIAL_STONE_COUNTS[board_size]
	return {"flats": 21, "capstones": 1}  # Default to 5x5

# Determine stack configuration for flat stones
func get_stack_configuration(total_flats: int) -> Array[int]:
	match total_flats:
		10: return [5, 5]                    # 2 stacks of 5
		15: return [5, 5, 5]                 # 3 stacks of 5
		21: return [7, 7, 7]                 # 3 stacks of 7
		30: return [10, 10, 10]              # 3 stacks of 10
		40: return [10, 10, 10, 10]          # 4 stacks of 10
		50: return [10, 10, 10, 10, 10]      # 5 stacks of 10
		_: return []

# Setup reserve for specific board size
func setup_for_board_size(size: int):
	clear_stones()
	var counts = get_initial_counts(size)
	
	# Calculate centered layout bounds based on the total content
	var bounds = calculate_content_bounds_from_counts(counts.flats, counts.capstones)
	
	# Create content using the calculated bounds
	create_flat_stacks_positioned(counts.flats, bounds)
	create_capstones_positioned(counts.capstones, bounds)
	update_platform_size()

# Clear all existing stone visuals
func clear_stones():
	# Remove stone stacks
	for stack in stone_stacks:
		if stack and is_instance_valid(stack):
			stack.queue_free()
	stone_stacks.clear()
	
	# Remove capstones
	for capstone in capstones:
		if capstone and is_instance_valid(capstone):
			capstone.queue_free()
	capstones.clear()

# Create flat stone stacks with pre-calculated positioning
func create_flat_stacks_positioned(total_count: int, bounds: Dictionary):
	var config = get_stack_configuration(total_count)
	var x_offset = bounds.content_start_x
	
	for i in range(config.size()):
		var stack_size = config[i]
		var stone_stack = create_stone_stack(stack_size, x_offset, i)
		stone_stacks.append(stone_stack)
		x_offset += STACK_SPACING

# Create flat stone stacks based on total count (alternative method for compatibility)
func create_flat_stacks(total_count: int):
	var bounds = calculate_content_bounds_from_counts(total_count, 0)
	create_flat_stacks_positioned(total_count, bounds)

# Create a single StoneStack at specified x position
func create_stone_stack(stack_size: int, x_position: float, stack_index: int) -> StoneStack:
	var stone_stack = StoneStack.new()
	add_child(stone_stack)
	
	# Initialise the stack
	stone_stack.initialize(player_colour, stack_size)
	
	# Position the stack
	stone_stack.position = Vector3(x_position, PLATFORM_HEIGHT, 0.0)
	
	# Connect signals
	stone_stack.stack_clicked.connect(_on_stack_clicked.bind(stack_index))
	
	return stone_stack

# Create capstone objects with pre-calculated positioning
func create_capstones_positioned(capstone_count: int, bounds: Dictionary):
	var start_x = bounds.capstone_start_x
	
	for i in range(capstone_count):
		var capstone = InteractiveCapstone.new()
		add_child(capstone)
		
		# Initialise the capstone
		capstone.initialize(player_colour)
		
		# Position capstone above platform (capstones are taller than flat stones)
		var x_position = start_x + (i * CAPSTONE_SPACING)
		capstone.position = Vector3(x_position, PLATFORM_HEIGHT + 0.25, 0.0)
		
		# Connect signals
		capstone.capstone_clicked.connect(_on_capstone_clicked.bind(i))
		
		capstones.append(capstone)

# Create capstone objects (alternative method for compatibility)
func create_capstones(capstone_count: int):
	var flat_count = 0
	if not stone_stacks.is_empty():
		for stack in stone_stacks:
			flat_count += stack.get_initial_count()
	var bounds = calculate_content_bounds_from_counts(flat_count, capstone_count)
	create_capstones_positioned(capstone_count, bounds)

# Update stone counts to reflect current game state
func update_stone_counts(flat_count: int, capstone_count: int, used_stack_index: int = -1, used_capstone_index: int = -1):
	update_stone_stacks(flat_count, used_stack_index)
	update_capstone_availability(capstone_count, used_capstone_index)

# Update stone stacks to reflect remaining count
func update_stone_stacks(remaining_flats: int, used_stack_index: int = -1):
	
	# If a specific stack was used, try to remove from that stack
	if used_stack_index >= 0 and used_stack_index < stone_stacks.size():
		var target_stack = stone_stacks[used_stack_index]
		if target_stack.get_current_count() > 0:
			target_stack.remove_top_stone()
			target_stack.update_visual_state()
			
			# Check if we need to redistribute (in case total doesn't match)
			var current_total = get_total_flat_stones()
			if current_total != remaining_flats:
				# Fall back to redistribution
				_redistribute_stones(remaining_flats)
			return
		else:
			# Selected stack is empty, fall back to redistribution
			_redistribute_stones(remaining_flats)
			return
	
	# No specific stack selected - check if redistribution is needed
	var current_total = get_total_flat_stones()
	if current_total == remaining_flats:
		# Total already matches, preserve current depletion pattern
		return
	
	# Total doesn't match, use redistribution
	_redistribute_stones(remaining_flats)

# Helper method to redistribute stones across all stacks
func _redistribute_stones(remaining_flats: int):
	# Reset all stacks to full, then remove stones as needed
	for stack in stone_stacks:
		# First, restore stack to full
		while stack.get_current_count() < stack.get_initial_count():
			stack.add_stone_back()
	
	# Remove stones from the end until we match the remaining count
	var total_initial = 0
	for stack in stone_stacks:
		total_initial += stack.get_initial_count()
	
	var stones_to_remove = total_initial - remaining_flats
	
	# Remove stones from the last stacks first (like original implementation)
	for i in range(stone_stacks.size() - 1, -1, -1):
		var stack = stone_stacks[i]
		while stones_to_remove > 0 and stack.get_current_count() > 0:
			stack.remove_top_stone()
			stones_to_remove -= 1
	
	# Update visual states
	for stack in stone_stacks:
		stack.update_visual_state()

# Update capstone availability to show remaining count
func update_capstone_availability(remaining_capstones: int, used_capstone_index: int = -1):
	# If a specific capstone was used, mark that one as used
	if used_capstone_index >= 0 and used_capstone_index < capstones.size():
		var target_capstone = capstones[used_capstone_index]
		if target_capstone.is_capstone_available():
			target_capstone.use_capstone()
			target_capstone.update_visual_state()
			
			# Check if total matches after specific update
			var current_total = get_total_capstones()
			if current_total != remaining_capstones:
				# Fall back to redistribution
				_redistribute_capstones(remaining_capstones)
			return
		else:
			# Target capstone already used, fall back to redistribution
			_redistribute_capstones(remaining_capstones)
			return
	
	# No specific capstone selected - check if redistribution is needed
	var current_total = get_total_capstones()
	if current_total == remaining_capstones:
		# Total already matches, preserve current pattern
		return
	
	# Total doesn't match, use redistribution
	_redistribute_capstones(remaining_capstones)

# Helper method to redistribute capstones
func _redistribute_capstones(remaining_capstones: int):
	for i in range(capstones.size()):
		var capstone = capstones[i]
		
		if i < remaining_capstones:
			if capstone.is_used():
				capstone.return_capstone()
		else:
			if capstone.is_capstone_available():
				capstone.use_capstone()
		
		# Update visual state
		capstone.update_visual_state()

# Set whether this reserve is currently active for placement
func set_active(active: bool):
	is_active = active
	update_platform_material()

# Update platform material based on active state with sophisticated styling
func update_platform_material():
	if not reserve_platform:
		return
	
	var platform_material = StandardMaterial3D.new()
	
	if is_active:
		# Active reserve - sophisticated stone-like platform appearance
		platform_material.albedo_color = Color(0.95, 0.92, 0.85, 1.0)  # Warm ivory stone colour
		platform_material.metallic = 0.15  # Subtle metallic sheen for elegance
		platform_material.roughness = 0.25  # Smooth but not glossy finish
		platform_material.emission_enabled = true
		platform_material.emission = Color(0.9, 0.7, 0.4, 0.2)  # Gentle golden glow
		# Add subtle rim lighting effect
		platform_material.rim = 0.8
		platform_material.rim_color = Color(0.98, 0.85, 0.6, 0.4)
	else:
		# Inactive reserve - unified sophisticated neutral color for both players
		platform_material.albedo_color = Color(0.85, 0.85, 0.85, 0.7)  # Elegant neutral grey
		platform_material.metallic = 0.05  # Very subtle metallic for consistency
		platform_material.roughness = 0.6  # More matte when inactive
		platform_material.emission_enabled = false
		# No emission when inactive for clean appearance
	
	# Apply consistent material properties for professional appearance
	platform_material.specular = 0.3  # Controlled specular highlights
	platform_material.clearcoat_enabled = false  # Keep it subtle, not glossy
	
	reserve_platform.material_override = platform_material

# Calculate content bounds for centered layout based on counts
func calculate_content_bounds_from_counts(flat_count: int, capstone_count: int) -> Dictionary:
	var total_width = 0.0
	var flat_stack_width = 0.0
	var capstone_width = 0.0
	
	# Calculate width from stone stacks
	if flat_count > 0:
		var config = get_stack_configuration(flat_count)
		var stack_count = config.size()
		if stack_count > 0:
			# Width = (number_of_stacks - 1) * spacing + stone_width  
			flat_stack_width = (stack_count - 1) * STACK_SPACING + 0.8  # 0.8 is flat stone width
	
	# Calculate width from capstones
	if capstone_count > 0:
		# Width = (number_of_capstones - 1) * spacing + capstone_width
		capstone_width = (capstone_count - 1) * CAPSTONE_SPACING + 0.5  # 0.5 is capstone width
	
	# Calculate total content width
	total_width = flat_stack_width
	if capstone_width > 0:
		if total_width > 0:
			total_width += STACK_SPACING  # Gap between flats and capstones
		total_width += capstone_width
	
	# Calculate starting positions for centered layout
	var content_start_x = -total_width / 2.0
	var capstone_start_x = content_start_x + flat_stack_width
	if flat_stack_width > 0 and capstone_width > 0:
		capstone_start_x += STACK_SPACING  # Add gap between sections
	
	return {
		"total_width": total_width,
		"content_start_x": content_start_x,
		"flat_stack_width": flat_stack_width,
		"capstone_width": capstone_width,
		"capstone_start_x": capstone_start_x
	}

# Calculate content bounds for centered layout (uses current counts)
func calculate_content_bounds() -> Dictionary:
	var flat_count = 0
	var capstone_count = 0
	
	# Get current counts
	if not stone_stacks.is_empty():
		for stack in stone_stacks:
			flat_count += stack.get_initial_count()
	
	if not capstones.is_empty():
		capstone_count = capstones.size()
	
	return calculate_content_bounds_from_counts(flat_count, capstone_count)

# Update platform size to encompass all content with enhanced proportions
func update_platform_size():
	if stone_stacks.is_empty() and capstones.is_empty():
		return
	
	# Calculate content bounds using the new centered layout logic
	var bounds = calculate_content_bounds()
	var total_width = bounds.total_width
	
	# Enhanced platform proportions for better aesthetics
	var platform_width = total_width + PLATFORM_MARGIN * 2
	var platform_depth = 1.2 + PLATFORM_MARGIN * 2  # Slightly deeper for better proportions
	var platform_height = PLATFORM_HEIGHT * 1.5  # Slightly taller for more presence
	
	reserve_platform.size = Vector3(platform_width, platform_height, platform_depth)
	
	# Centre platform at x=0 (reserve centre) to align with board centre
	# Position slightly lower for subtle elevation effect
	reserve_platform.position = Vector3(0, -platform_height * 0.1, 0)

# Get all stone stacks in this reserve
func get_stone_stacks() -> Array[StoneStack]:
	return stone_stacks

# Get all capstones in this reserve
func get_capstones() -> Array[InteractiveCapstone]:
	return capstones

# Get a specific stone stack by index
func get_stone_stack(index: int) -> StoneStack:
	if index >= 0 and index < stone_stacks.size():
		return stone_stacks[index]
	return null

# Get a specific capstone by index
func get_capstone(index: int) -> InteractiveCapstone:
	if index >= 0 and index < capstones.size():
		return capstones[index]
	return null

# Get total number of available flat stones across all stacks
func get_total_flat_stones() -> int:
	var total = 0
	for stack in stone_stacks:
		total += stack.get_current_count()
	return total

# Get total number of available capstones
func get_total_capstones() -> int:
	var total = 0
	for capstone in capstones:
		if capstone.is_capstone_available():
			total += 1
	return total

# Find a stack that has stones available
func get_available_stack() -> StoneStack:
	for stack in stone_stacks:
		if stack.has_stones():
			return stack
	return null

# Find a capstone that is available
func get_available_capstone() -> InteractiveCapstone:
	for capstone in capstones:
		if capstone.is_capstone_available():
			return capstone
	return null

# Handle stack click events
func _on_stack_clicked(button: int, stack_index: int):
	# Always select FLAT stones - orientation toggle handled globally
	request_selection(Stone.Type.FLAT, stack_index)

# Handle capstone click events
func _on_capstone_clicked(capstone_index: int):
	request_selection(Stone.Type.CAPSTONE, capstone_index)

# Process selection request without validation (pure visual)
func request_selection(stone_type: Stone.Type, item_index: int):
	# Visual selection only - validation is done by orchestrator
	clear_all_selections()
	
	# Update selection state
	selected_stone_type = stone_type
	if stone_type == Stone.Type.CAPSTONE:
		selected_capstone_index = item_index
		selected_stack_index = -1
	else:
		selected_stack_index = item_index
		selected_capstone_index = -1
	
	# Show visual feedback
	highlight_selection(stone_type, item_index)
	
	# Emit signals for orchestrator to handle
	stone_selected.emit(stone_type, item_index)
	

# Selection validation handled by orchestrator layer
# StoneReserve is pure visual and doesn't make game logic decisions

# Highlight selected stone
func highlight_selection(stone_type: Stone.Type, item_index: int):
	if stone_type == Stone.Type.CAPSTONE:
		if item_index < capstones.size():
			capstones[item_index].set_selected(true)
	else:
		if item_index < stone_stacks.size():
			stone_stacks[item_index].set_selected(true)

# Clear all selection highlights
func clear_all_selections():
	for stack in stone_stacks:
		stack.set_selected(false)
	for capstone in capstones:
		capstone.set_selected(false)
	
	selected_stack_index = -1
	selected_capstone_index = -1

# Set interactive state for all elements
func set_all_interactive(interactive: bool):
	for stack in stone_stacks:
		stack.set_interactive(interactive)
	for capstone in capstones:
		capstone.set_interactive(interactive)

# Create a floating stone above the selected item
func create_floating_stone(stone_type: Stone.Type, item_index: int):
	# Remove any existing floating stone first
	remove_floating_stone()
	
	# Get the stone data and position
	var stone_data: Stone = null
	var world_position: Vector3 = Vector3.ZERO
	var float_height: float = 0.3
	
	if stone_type == Stone.Type.CAPSTONE:
		if item_index >= 0 and item_index < capstones.size():
			var capstone = capstones[item_index]
			stone_data = Stone.new(stone_type, player_colour)
			world_position = global_transform * capstone.position
			float_height = 0.3
			# Dim the original capstone
			capstone.create_floating_stone()
	else:  # FLAT or STANDING
		if item_index >= 0 and item_index < stone_stacks.size():
			var stack = stone_stacks[item_index]
			stone_data = Stone.new(stone_type, player_colour)
			world_position = global_transform * stack.position
			# Calculate height above the stack using proper height calculation
			float_height = StackHeightUtils.calculate_floating_height_above_stack(
				stack.get_current_count(), 
				Stone.Type.FLAT, 
				0.0, 
				0.3
			)
			# Dim the original stack top
			stack.create_floating_stone()
	
	if stone_data:
		# Create the floating stone
		floating_stone = FloatingStone.new()
		get_tree().current_scene.add_child(floating_stone)
		floating_stone.initialize(stone_data, world_position, float_height)
		
		# Store selection info
		floating_stone_type = stone_type
		floating_item_index = item_index

# Remove the floating stone (cancellation)
func remove_floating_stone():
	if floating_stone:
		# Restore original stone visibility
		if floating_stone_type == Stone.Type.CAPSTONE:
			if floating_item_index >= 0 and floating_item_index < capstones.size():
				capstones[floating_item_index].remove_floating_stone()
		else:  # FLAT or STANDING
			if floating_item_index >= 0 and floating_item_index < stone_stacks.size():
				stone_stacks[floating_item_index].remove_floating_stone()
		
		# Store reference for callback and clear our reference
		var stone_to_cleanup = floating_stone
		floating_stone = null
		floating_stone_type = Stone.Type.FLAT
		floating_item_index = -1
		
		# Animate floating stone return and cleanup
		stone_to_cleanup.animate_return(func(): 
			if is_instance_valid(stone_to_cleanup):
				stone_to_cleanup.cleanup()
		)

# Confirm floating stone removal (successful placement)
func confirm_floating_removal():
	if floating_stone:
		# Store reference for callback and clear our reference
		var stone_to_cleanup = floating_stone
		floating_stone = null
		floating_stone_type = Stone.Type.FLAT
		floating_item_index = -1
		
		# Animate floating stone destruction
		stone_to_cleanup.animate_destruction(func(): 
			if is_instance_valid(stone_to_cleanup):
				stone_to_cleanup.cleanup()
		)
		# Note: Original stone visibility will be handled by normal inventory update

# Update floating stone type (for flat/standing toggle)
func update_floating_stone_type(new_stone_type: Stone.Type):
	if floating_stone:
		floating_stone.update_stone_type(new_stone_type)
		# Update our stored type as well
		floating_stone_type = new_stone_type

# Clean up all visual states for game reset or scene transition
func cleanup_visual_state():
	# Remove any floating stone
	remove_floating_stone()
	
	# Clear all selections
	clear_all_selections()
	
	# Ensure all elements are interactive
	set_all_interactive(true)
	
	# Reset any visual effects or highlights that might be active
	for stack in stone_stacks:
		if stack:
			stack.set_selected(false)
	
	for capstone in capstones:
		if capstone:
			capstone.set_selected(false)


# Set historical stone counts for history viewing mode
# This method is used by HistoryViewer to temporarily display historical stone counts
func set_historical_counts(flat_count: int, capstone_count: int):
	update_stone_counts(flat_count, capstone_count)

# Set historical stone counts with precise depletion pattern for accurate history viewing
# This method restores the exact visual state by applying the specific depletion pattern
func set_historical_counts_with_pattern(flat_count: int, capstone_count: int, 
	stack_depletion_pattern: Array[int], capstone_usage_pattern: Array[bool]):
	
	# First restore all stacks to full, then apply the specific depletion pattern
	_restore_all_stacks_full()
	_apply_stack_depletion_pattern(stack_depletion_pattern)
	
	# Restore all capstones, then apply usage pattern
	_restore_all_capstones_available()
	_apply_capstone_usage_pattern(capstone_usage_pattern)

# Restore all stacks to their full initial state
func _restore_all_stacks_full():
	for stack in stone_stacks:
		while stack.get_current_count() < stack.get_initial_count():
			stack.add_stone_back()
		stack.update_visual_state()

# Apply specific depletion pattern to stacks
func _apply_stack_depletion_pattern(depletion_pattern: Array[int]):
	for i in range(min(depletion_pattern.size(), stone_stacks.size())):
		var stones_to_remove = depletion_pattern[i]
		var stack = stone_stacks[i]
		
		# Remove the specified number of stones from this stack
		for j in range(stones_to_remove):
			if stack.get_current_count() > 0:
				stack.remove_top_stone()
		
		stack.update_visual_state()

# Restore all capstones to available state
func _restore_all_capstones_available():
	for capstone in capstones:
		if capstone.is_used():
			capstone.return_capstone()

# Apply specific capstone usage pattern
func _apply_capstone_usage_pattern(usage_pattern: Array[bool]):
	for i in range(min(usage_pattern.size(), capstones.size())):
		var is_used = usage_pattern[i]
		var capstone = capstones[i]
		
		if is_used and capstone.is_capstone_available():
			# Mark as used
			capstone.use_capstone()
		elif not is_used and capstone.is_used():
			# Mark as available
			capstone.return_capstone()

# Debug information about this reserve
func get_debug_info() -> String:
	var info = "Reserve (%s):\n" % Stone.Player.keys()[player_colour]
	info += "  Stacks: %d\n" % stone_stacks.size()
	for i in range(stone_stacks.size()):
		var stack = stone_stacks[i]
		info += "    Stack %d: %s\n" % [i, stack.get_debug_info()]
	info += "  Capstones: %d\n" % capstones.size()
	for i in range(capstones.size()):
		var capstone = capstones[i]
		info += "    Capstone %d: %s\n" % [i, capstone.get_debug_info()]
	return info
