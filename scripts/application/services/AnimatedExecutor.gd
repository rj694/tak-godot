# Animated execution strategy - executes moves with full visual animation
# Integrates with existing visual system for human player experience
# Manages animation timing and visual feedback
class_name AnimatedExecutor
extends IExecutionStrategy

# Animation state management
var is_animating: bool = false
var animation_queue: Array[Dictionary] = []
var current_animation_callback: Callable

# Animation timing constants
const ANIMATION_DELAY_MS = 500  # Default delay between animations
const PLACEMENT_DURATION_MS = 300
const MOVEMENT_DURATION_MS = 500

# Constructor
func _init(p_context: ExecutionContext):
	super(ExecutionMode.ANIMATED, p_context)

# Executes a move with visual animation
func execute_move(move: Move) -> ExecutionResult:
	var start_time = Time.get_ticks_msec()
	
	# Validate context requirements (needs visual components)
	var context_error = validate_context_requirements(true, true)
	if context_error != "":
		return create_error_result(context_error)
	
	# Validate execution capability
	var capability_error = validate_execution_capability(move)
	if capability_error != "":
		return create_error_result(capability_error)
	
	# Check if already animating
	if is_animating:
		return create_error_result("Animation already in progress")
	
	# Execute based on move type
	match move.move_type:
		Move.MoveType.PLACEMENT:
			return execute_placement_animated(move as PlacementMove, start_time)
		Move.MoveType.MOVEMENT:
			return execute_movement_animated(move as StackMovement, start_time)
		_:
			return create_error_result("Unsupported move type for animation")

# Executes placement move with animation
func execute_placement_animated(placement: PlacementMove, start_time: float) -> ExecutionResult:
	# Use direct visual execution
	return execute_placement_direct_visual(placement, start_time)

# Executes movement move with animation
func execute_movement_animated(movement: StackMovement, start_time: float) -> ExecutionResult:
	# Use direct visual execution
	return execute_movement_direct_visual(movement, start_time)



# Direct visual execution
func execute_placement_direct_visual(placement: PlacementMove, start_time: float) -> ExecutionResult:
	# Execute the move logic first
	var move_result = placement.execute(context.game_state)
	
	if move_result != Move.MoveResult.SUCCESS:
		return create_error_result("Move execution failed", move_result)
	
	# Update visuals directly
	update_visuals_if_available(placement.get_affected_positions())
	
	# Update reserves
	update_reserves_if_available()
	
	# Update UI
	update_ui_if_available("Placed %s" % placement.get_description())
	
	# End turn
	context.game_state.end_turn()
	
	var execution_time = Time.get_ticks_msec() - start_time
	return create_success_result(execution_time, placement.get_affected_positions(), false)

# Direct visual execution for movement
func execute_movement_direct_visual(movement: StackMovement, start_time: float) -> ExecutionResult:
	# Execute the move logic first
	var move_result = movement.execute(context.game_state)
	
	if move_result != Move.MoveResult.SUCCESS:
		return create_error_result("Move execution failed", move_result)
	
	# Update visuals directly
	update_visuals_if_available(movement.get_affected_positions())
	
	# Update UI
	update_ui_if_available("Moved %s" % movement.get_description())
	
	# End turn
	context.game_state.end_turn()
	
	var execution_time = Time.get_ticks_msec() - start_time
	return create_success_result(execution_time, movement.get_affected_positions(), false)

# Animated batch execution (with delays between moves)
func execute_move_sequence(moves: Array[Move]) -> Array[ExecutionResult]:
	var results: Array[ExecutionResult] = []
	
	for i in range(moves.size()):
		var move = moves[i]
		var result = execute_move(move)
		results.append(result)
		
		if not result.success:
			break
		
		# Add delay between animated moves (except for last move)
		if i < moves.size() - 1:
			add_animation_delay_sync()
	
	return results

# Adds delay between animations (async version for standalone use)
func add_animation_delay():
	if context.game_controller:
		var timer = Timer.new()
		context.game_controller.add_child(timer)
		timer.wait_time = ANIMATION_DELAY_MS / 1000.0
		timer.one_shot = true
		timer.start()
		await timer.timeout
		timer.queue_free()

# Adds synchronous delay between animations
func add_animation_delay_sync():
	OS.delay_msec(ANIMATION_DELAY_MS)

# Validates execution capability
func validate_execution_capability(move: Move) -> String:
	if not move:
		return "Invalid move object"
	
	# Animated execution requires full visual context
	var context_error = validate_context_requirements(true, true)
	if context_error != "":
		return context_error
	
	# Validate move itself
	return move.validate(context.game_state)

# Gets execution capabilities
func get_capabilities() -> Dictionary:
	return {
		"mode": "ANIMATED",
		"supports_animation": true,
		"supports_batch": true,
		"requires_visuals": true,
		"performance_optimized": false,
		"user_friendly": true,
		"visual_feedback": true
	}

# Cleanup animation state
func cleanup():
	is_animating = false
	animation_queue.clear()
	current_animation_callback = Callable()

# Animation state queries
func is_animation_in_progress() -> bool:
	return is_animating

func can_start_new_animation() -> bool:
	return not is_animating

# Queue-based animation management for complex sequences
func queue_move_for_animation(move: Move, callback: Callable = Callable()):
	animation_queue.append({
		"move": move,
		"callback": callback
	})
	
	# Start processing queue if not already animating
	if not is_animating:
		process_animation_queue()

func process_animation_queue():
	if is_animating or animation_queue.is_empty():
		return
	
	var next_animation = animation_queue.pop_front()
	var move = next_animation.move
	var callback = next_animation.callback
	
	# Execute the move
	var result = execute_move(move)
	
	# Call callback if provided
	if callback.is_valid():
		callback.call(result)
	
	# Process next item in queue after delay
	if not animation_queue.is_empty():
		add_animation_delay_sync()
		process_animation_queue()

# Integration helpers for existing visual system

# Executes move using existing GameController visual flow
func execute_with_game_controller_flow(move: Move) -> ExecutionResult:
	if not context.game_controller:
		return create_error_result("Game controller required for visual flow")
	
	var start_time = Time.get_ticks_msec()
	
	# This would integrate with the existing GameController movement/placement flow
	# For now, we fall back to direct execution
	match move.move_type:
		Move.MoveType.PLACEMENT:
			return execute_placement_direct_visual(move as PlacementMove, start_time)
		Move.MoveType.MOVEMENT:
			return execute_movement_direct_visual(move as StackMovement, start_time)
		_:
			return create_error_result("Unsupported move type")

# Helper method to trigger visual updates through GameController
func trigger_game_controller_updates():
	if context.game_controller:
		context.game_controller.update_all_displays()

# Static factory methods

# Creates animated executor for human players
static func create_for_human_player(context: ExecutionContext) -> AnimatedExecutor:
	return AnimatedExecutor.new(context)

# Creates animated executor with existing GameController integration
static func create_with_game_controller(game_controller: GameController) -> AnimatedExecutor:
	var context = IExecutionStrategy.create_full_context(
		game_controller.game_state,
		game_controller.board_visual,
		game_controller.white_reserve,
		game_controller.black_reserve,
		game_controller.camera,
		game_controller.ui_service,
		game_controller
	)
	return AnimatedExecutor.new(context)

# Utility method for testing animations
static func create_for_testing(context: ExecutionContext) -> AnimatedExecutor:
	var executor = AnimatedExecutor.new(context)
	# Could add test-specific configuration here
	return executor
