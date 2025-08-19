# Strategy Pattern interface for different move execution modes
# Decouples game logic from visual execution, enabling batch operations
# Follows industry best practices for strategy pattern implementation
class_name IExecutionStrategy
extends RefCounted

# Execution context containing all necessary game components
class ExecutionContext:
	var game_state: GameState
	var observable_game_state: ObservableGameState  # Optional observable wrapper
	var board_visual: BoardVisual
	var white_reserve: StoneReserve
	var black_reserve: StoneReserve
	var camera: Camera3D
	var ui_service: UIService
	var game_controller: GameController  # Optional, for animated execution
	var visual_update_manager: VisualUpdateManager  # Optional, for observer pattern
	
	func _init(p_game_state: GameState, p_board_visual: BoardVisual = null, p_white_reserve: StoneReserve = null, p_black_reserve: StoneReserve = null, p_camera: Camera3D = null, p_ui_service: UIService = null, p_game_controller: GameController = null):
		game_state = p_game_state
		board_visual = p_board_visual
		white_reserve = p_white_reserve
		black_reserve = p_black_reserve
		camera = p_camera
		ui_service = p_ui_service
		game_controller = p_game_controller
	
	# Set observable game state and create visual update manager
	func set_observable_game_state(obs_state: ObservableGameState) -> void:
		observable_game_state = obs_state
		
		# Create visual update manager if we have visual components
		if has_visual_components():
			visual_update_manager = VisualUpdateManager.create_immediate(
				board_visual, white_reserve, black_reserve, ui_service
			)
			obs_state.add_observer(visual_update_manager)
	
	# Get the appropriate game state (observable if available, otherwise direct)
	func get_game_state() -> GameState:
		if observable_game_state:
			return observable_game_state.get_game_state()
		return game_state
	
	# Validates that required components are available for this strategy
	func has_visual_components() -> bool:
		return board_visual != null and white_reserve != null and black_reserve != null
	
	func has_ui_components() -> bool:
		return ui_service != null
	
	func has_animation_components() -> bool:
		return has_visual_components() and camera != null and game_controller != null

# Execution result with comprehensive feedback
class ExecutionResult:
	var success: bool
	var move_result: Move.MoveResult
	var error_message: String
	var execution_time_ms: float
	var strategy_used: String
	var visual_update_required: bool
	var affected_positions: Array[Vector2i]
	
	func _init(p_success: bool, p_move_result: Move.MoveResult, p_error: String = "", p_time: float = 0.0, p_strategy: String = "", p_visual_update: bool = false, p_positions: Array[Vector2i] = []):
		success = p_success
		move_result = p_move_result
		error_message = p_error
		execution_time_ms = p_time
		strategy_used = p_strategy
		visual_update_required = p_visual_update
		affected_positions = p_positions

# Strategy execution mode for different scenarios
enum ExecutionMode {
	IMMEDIATE,    # Execute instantly without any visual updates
	ANIMATED,     # Execute with full visual animation
	BATCH,        # Execute multiple moves efficiently
	VALIDATED     # Execute with validation but minimal visuals
}

# Core properties
var execution_mode: ExecutionMode
var context: ExecutionContext

# Constructor
func _init(p_mode: ExecutionMode, p_context: ExecutionContext):
	execution_mode = p_mode
	context = p_context

# Abstract methods that must be implemented by concrete strategies

# Executes a single move using this strategy
# Returns ExecutionResult with comprehensive feedback
func execute_move(move: Move) -> ExecutionResult:
	push_error("IExecutionStrategy.execute_move() must be implemented by subclass")
	return ExecutionResult.new(false, Move.MoveResult.EXECUTION_FAILED, "Abstract method not implemented")

# Executes multiple moves in sequence using this strategy
# May optimise execution for batch operations
func execute_move_sequence(moves: Array[Move]) -> Array[ExecutionResult]:
	push_error("IExecutionStrategy.execute_move_sequence() should be implemented by subclass")
	# Default implementation: execute moves one by one
	var results: Array[ExecutionResult] = []
	for move in moves:
		var result = execute_move(move)
		results.append(result)
		if not result.success:
			break  # Stop on first failure
	return results

# Validates that this strategy can execute the given move
# Returns empty string if valid, error message if invalid
func validate_execution_capability(move: Move) -> String:
	push_error("IExecutionStrategy.validate_execution_capability() should be implemented by subclass")
	return ""

# Gets the execution capabilities of this strategy
func get_capabilities() -> Dictionary:
	return {
		"mode": ExecutionMode.keys()[execution_mode],
		"supports_animation": false,
		"supports_batch": false,
		"requires_visuals": false,
		"performance_optimized": false
	}

# Cleanup method called when strategy is no longer needed
func cleanup():
	# Default implementation does nothing
	pass

# Utility methods for concrete implementations

# Validates that required context components are available
func validate_context_requirements(requires_visuals: bool = false, requires_animation: bool = false) -> String:
	if not context:
		return "No execution context provided"
	
	if not context.game_state:
		return "Game state required but not provided"
	
	if requires_visuals and not context.has_visual_components():
		return "Visual components required but not available"
	
	if requires_animation and not context.has_animation_components():
		return "Animation components required but not available"
	
	return ""

# Updates visual components if available and required
func update_visuals_if_available(affected_positions: Array[Vector2i]):
	if not context.has_visual_components():
		return
	
	for position in affected_positions:
		var square_visual = context.board_visual.get_square_visual(position.x, position.y)
		if square_visual:
			square_visual.rebuild_visuals_from_board_data()

# Updates UI if available
func update_ui_if_available(message: String):
	if context.has_ui_components():
		context.ui_service.update_info_label(message)

# Updates reserves if available
func update_reserves_if_available():
	if not context.has_visual_components():
		return
	
	# This would typically trigger reserve visual updates
	# Use debug service for reserve updates
	if context.game_controller and context.game_controller.debug_service:
		context.game_controller.debug_service.update_reserves()

# Creates minimal context for logic-only execution
static func create_logic_context(game_state: GameState) -> ExecutionContext:
	return ExecutionContext.new(game_state)

# Creates full context for animated execution
static func create_full_context(game_state: GameState, board_visual: BoardVisual, white_reserve: StoneReserve, black_reserve: StoneReserve, camera: Camera3D, ui_service: UIService, game_controller: GameController) -> ExecutionContext:
	return ExecutionContext.new(game_state, board_visual, white_reserve, black_reserve, camera, ui_service, game_controller)

# Creates observable context with automatic visual update management
static func create_observable_context(observable_game_state: ObservableGameState, board_visual: BoardVisual = null, white_reserve: StoneReserve = null, black_reserve: StoneReserve = null, camera: Camera3D = null, ui_service: UIService = null, game_controller: GameController = null) -> ExecutionContext:
	var context = ExecutionContext.new(
		observable_game_state.get_game_state(),
		board_visual,
		white_reserve,
		black_reserve,
		camera,
		ui_service,
		game_controller
	)
	context.set_observable_game_state(observable_game_state)
	return context

# Creates observable context with audio observer
static func create_observable_context_with_audio(observable_game_state: ObservableGameState, board_visual: BoardVisual, white_reserve: StoneReserve, black_reserve: StoneReserve, audio_player: AudioStreamPlayer, ui_service: UIService = null) -> ExecutionContext:
	var context = create_observable_context(
		observable_game_state,
		board_visual,
		white_reserve,
		black_reserve,
		null,
		ui_service
	)
	
	# Add audio observer
	var audio_observer = AudioObserver.create_with_audio_player(audio_player)
	observable_game_state.add_observer(audio_observer)
	
	return context

# Factory method for creating appropriate strategy based on requirements
static func create_strategy(mode: ExecutionMode, context: ExecutionContext) -> IExecutionStrategy:
	match mode:
		ExecutionMode.IMMEDIATE:
			return ImmediateExecutor.new(context)
		ExecutionMode.ANIMATED:
			return AnimatedExecutor.new(context)
		ExecutionMode.BATCH:
			return BatchExecutor.new(context)
		ExecutionMode.VALIDATED:
			return ValidatedExecutor.new(context)
		_:
			push_error("Unknown execution mode: %d" % mode)
			return null

# Static helper to determine best strategy for given context
static func determine_optimal_strategy(context: ExecutionContext, prefer_performance: bool = false) -> ExecutionMode:
	if prefer_performance or not context.has_visual_components():
		return ExecutionMode.IMMEDIATE
	elif context.has_animation_components():
		return ExecutionMode.ANIMATED
	elif context.has_visual_components():
		return ExecutionMode.VALIDATED
	else:
		return ExecutionMode.IMMEDIATE

# Strategy registration system for extensibility
static var registered_strategies: Dictionary = {}

# Register a custom strategy implementation
static func register_strategy(mode: ExecutionMode, strategy_class: GDScript):
	registered_strategies[mode] = strategy_class

# Get registered strategy class for a mode
static func get_strategy_class(mode: ExecutionMode) -> GDScript:
	return registered_strategies.get(mode, null)

# Performance measurement utilities
func measure_execution_time(callable: Callable) -> Dictionary:
	var start_time = Time.get_ticks_msec()
	var result = callable.call()
	var end_time = Time.get_ticks_msec()
	
	return {
		"result": result,
		"execution_time_ms": end_time - start_time
	}

# Error handling utilities
func create_error_result(error_message: String, move_result: Move.MoveResult = Move.MoveResult.EXECUTION_FAILED) -> ExecutionResult:
	return ExecutionResult.new(false, move_result, error_message, 0.0, ExecutionMode.keys()[execution_mode])

func create_success_result(execution_time: float, affected_positions: Array[Vector2i] = [], requires_visual_update: bool = false) -> ExecutionResult:
	return ExecutionResult.new(true, Move.MoveResult.SUCCESS, "", execution_time, ExecutionMode.keys()[execution_mode], requires_visual_update, affected_positions)