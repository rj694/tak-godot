# Game Session - Manages game lifecycle and resource coordination
# Focused single responsibility: session management, initialisation, cleanup
# Coordinates between all game components during lifecycle events
class_name GameSession
extends RefCounted

# Game session state
enum SessionState {
	UNINITIALIZED,
	ACTIVE,
	PAUSED,
	ENDED
}

var session_state: SessionState = SessionState.UNINITIALIZED
var current_board_size: int = 5

# Session lifecycle signals
signal session_started(board_size: int)
signal session_reset(board_size: int)
signal session_ended()
signal return_to_menu_requested()

# Component references (managed by session)
var game_state: GameState
var orchestrator: GameOrchestrator
var visual_coordinator: VisualCoordinator
var movement_controller: MovementController

# Initialise new game session
func start_session(board_size: int, components: Dictionary):
	current_board_size = board_size
	
	# Create core game state
	var board = Board.new(board_size)
	game_state = GameState.new(board)
	
	# Initialise components with game state
	setup_components(components)
	
	# Set session state
	session_state = SessionState.ACTIVE
	
	session_started.emit(board_size)

# Reset current session with same board size
func reset_session():
	if session_state == SessionState.UNINITIALIZED:
		return
	
	# Store current settings
	var board_size = current_board_size
	
	# Clean up current state
	cleanup_session()
	
	# Create fresh game state
	var new_board = Board.new(board_size)
	game_state = GameState.new(new_board)
	
	# Reset components with new game state
	if orchestrator:
		orchestrator.game_state = game_state
	if visual_coordinator:
		visual_coordinator.game_state = game_state
	if movement_controller:
		movement_controller.game_state = game_state
	
	session_state = SessionState.ACTIVE
	session_reset.emit(board_size)

# End current session and clean up
func end_session():
	cleanup_session()
	session_state = SessionState.ENDED
	session_ended.emit()

# Request return to main menu
func request_return_to_menu():
	end_session()
	return_to_menu_requested.emit()

# Pause/resume session (for UI overlays, etc.)
func pause_session():
	if session_state == SessionState.ACTIVE:
		session_state = SessionState.PAUSED

func resume_session():
	if session_state == SessionState.PAUSED:
		session_state = SessionState.ACTIVE

# Get current session information
func get_session_info() -> Dictionary:
	return {
		"state": SessionState.keys()[session_state],
		"board_size": current_board_size,
		"has_game_state": game_state != null,
		"has_orchestrator": orchestrator != null,
		"has_visual_coordinator": visual_coordinator != null,
		"has_movement_controller": movement_controller != null
	}

# Check if session is active for gameplay
func is_session_active() -> bool:
	return session_state == SessionState.ACTIVE

# Private helper methods

func setup_components(components: Dictionary):
	# Store component references
	orchestrator = components.get("orchestrator")
	visual_coordinator = components.get("visual_coordinator") 
	movement_controller = components.get("movement_controller")
	
	# Initialise components with game state
	if orchestrator:
		orchestrator.game_state = game_state
	if visual_coordinator:
		visual_coordinator.game_state = game_state
	if movement_controller:
		movement_controller.game_state = game_state

func cleanup_session():
	# Clean up visual states
	if visual_coordinator:
		visual_coordinator.cleanup_visual_states()
	
	# Cancel any active movements
	if movement_controller:
		movement_controller.cancel_movement()
	
	# Clear component references (but don't destroy them - that's handled externally)
	# The components themselves are managed by the parent controller