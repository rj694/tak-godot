# Audio observer that provides sound feedback for game events
# Implements observer pattern to play sounds in response to game state changes
# Decouples audio system from game logic
class_name AudioObserver
extends IGameStateObserver

# Audio configuration
var master_volume: float = 1.0
var sfx_enabled: bool = true
var feedback_enabled: bool = true

# Audio players (to be set by external system)
var audio_player: AudioStreamPlayer
var placement_sound: AudioStream
var movement_sound: AudioStream
var turn_end_sound: AudioStream
var victory_sound: AudioStream
var game_start_sound: AudioStream

# Sound queue for complex sequences
var sound_queue: Array[Dictionary] = []
var is_playing_sequence: bool = false

# Constructor
func _init(p_audio_player: AudioStreamPlayer = null):
	audio_player = p_audio_player

# Observer interface implementation

func on_game_state_changed(event: GameStateEvent) -> void:
	if not sfx_enabled or not audio_player:
		return
	
	match event.type:
		EventType.STONE_PLACED:
			play_placement_sound(event)
		EventType.STACK_MOVED:
			play_movement_sound(event)
		EventType.TURN_ENDED:
			play_turn_end_sound(event)
		EventType.GAME_STARTED:
			play_game_start_sound(event)
		EventType.GAME_ENDED:
			play_victory_sound(event)

func get_priority() -> int:
	return 90  # Low priority - after visual updates

# Sound playback methods

func play_placement_sound(event: GameStateEvent) -> void:
	if placement_sound:
		var stone_type = event.data.get("stone_type", Stone.Type.FLAT)
		
		# Vary pitch based on stone type
		var pitch = 1.0
		match stone_type:
			Stone.Type.FLAT:
				pitch = 1.0
			Stone.Type.STANDING:
				pitch = 1.2
			Stone.Type.CAPSTONE:
				pitch = 0.8
		
		play_sound(placement_sound, pitch)

func play_movement_sound(event: GameStateEvent) -> void:
	if movement_sound:
		var stone_count = event.data.get("stone_count", 1)
		
		# Vary volume based on stones moved
		var volume_mod = 0.5 + (stone_count * 0.1)
		play_sound(movement_sound, 1.0, volume_mod)

func play_turn_end_sound(event: GameStateEvent) -> void:
	if turn_end_sound and feedback_enabled:
		play_sound(turn_end_sound, 1.0, 0.5)

func play_game_start_sound(event: GameStateEvent) -> void:
	if game_start_sound:
		play_sound(game_start_sound)

func play_victory_sound(event: GameStateEvent) -> void:
	if victory_sound:
		play_sound(victory_sound, 1.0, 1.2)

# Core sound playback
func play_sound(stream: AudioStream, pitch: float = 1.0, volume_mod: float = 1.0) -> void:
	if not audio_player or not stream:
		return
	
	audio_player.stream = stream
	audio_player.pitch_scale = pitch
	audio_player.volume_db = linear_to_db(master_volume * volume_mod)
	audio_player.play()

# Configuration methods
func set_master_volume(volume: float) -> void:
	master_volume = clamp(volume, 0.0, 1.0)

func set_sfx_enabled(enabled: bool) -> void:
	sfx_enabled = enabled

func set_feedback_enabled(enabled: bool) -> void:
	feedback_enabled = enabled

# Audio asset configuration
func set_placement_sound(sound: AudioStream) -> void:
	placement_sound = sound

func set_movement_sound(sound: AudioStream) -> void:
	movement_sound = sound

func set_turn_end_sound(sound: AudioStream) -> void:
	turn_end_sound = sound

func set_victory_sound(sound: AudioStream) -> void:
	victory_sound = sound

func set_game_start_sound(sound: AudioStream) -> void:
	game_start_sound = sound

# Factory method
static func create_with_audio_player(audio_player: AudioStreamPlayer) -> AudioObserver:
	return AudioObserver.new(audio_player)