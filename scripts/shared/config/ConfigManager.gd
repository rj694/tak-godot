# Config Manager - Centralized configuration management
# Handles settings, preferences, and runtime configuration
class_name ConfigManager
extends RefCounted

# Configuration sections
enum Section {
	GAME,
	UI,
	AUDIO,
	INPUT,
	GRAPHICS,
	DEBUG
}

# Configuration file management
var config_file: ConfigFile = null
var config_path: String = TakConstants.CONFIG_FILE_PATH
var auto_save: bool = true

# Default configuration values
var _defaults: Dictionary = {
	TakConstants.CONFIG_SECTION_GAME: {
		"board_size": 5,
		"show_tak_notifications": true,
		"enable_sound": true,
		"enable_animations": true,
		"animation_speed": 1.0,
		"auto_save_games": true,
		"show_coordinates": true,
		"highlight_legal_moves": true
	},
	TakConstants.CONFIG_SECTION_UI: {
		"show_debug_info": false,
		"sidebar_auto_hide": false,
		"theme": "default",
		"font_size": 14,
		"show_compass": true,
		"ui_scale": 1.0,
		"tooltip_delay": 0.5
	},
	TakConstants.CONFIG_SECTION_AUDIO: {
		"master_volume": 1.0,
		"sfx_volume": 0.8,
		"music_volume": 0.6,
		"enable_stone_sounds": true,
		"enable_ui_sounds": true,
		"enable_victory_sounds": true
	},
	TakConstants.CONFIG_SECTION_DEBUG: {
		"log_level": "WARN",              # Default production log level
		"enable_development_logging": false,  # Enable detailed dev logging
		"log_categories": {               # Category-specific log levels
			"GAME": "INFO",
			"UI": "WARN", 
			"MOVEMENT": "INFO",
			"VALIDATION": "WARN",
			"PERFORMANCE": "WARN",
			"SYSTEM": "INFO",
			"NAVIGATION": "INFO",
			"VISUAL": "WARN"
		},
		"enable_debug_service": false,    # Enable DebugService console output
		"log_to_file": true,             # Log to file in addition to console
		"debug_ui_visible": false        # Show debug UI elements
	}
}

# Runtime configuration cache
var _cache: Dictionary = {}
var _dirty_sections: Dictionary = {}  # Track which sections need saving

# Configuration change observers
var _observers: Dictionary = {}  # section.key -> Array[Callable]

# Initialize configuration manager
func _init():
	config_file = ConfigFile.new()
	load_configuration()

# Load configuration from file
func load_configuration() -> bool:
	var error = config_file.load(config_path)
	
	if error != OK:
		if error == ERR_FILE_NOT_FOUND:
			# Create default configuration file
			_apply_defaults()
			save_configuration()
			return true
		else:
			push_error("Failed to load config file: " + error_string(error))
			_apply_defaults()
			return false
	
	# Load into cache and apply defaults for missing values
	_load_into_cache()
	_apply_missing_defaults()
	
	return true

# Save configuration to file
func save_configuration() -> bool:
	# Update config file from cache
	_update_config_from_cache()
	
	var error = config_file.save(config_path)
	if error != OK:
		push_error("Failed to save config file: " + error_string(error))
		return false
	
	_dirty_sections.clear()
	return true

# Get configuration value
func get_value(section: String, key: String, default_value: Variant = null) -> Variant:
	var section_cache = _cache.get(section, {})
	if section_cache.has(key):
		return section_cache[key]
	
	# Try config file
	if config_file.has_section_key(section, key):
		var value = config_file.get_value(section, key)
		_cache_value(section, key, value)
		return value
	
	# Use provided default or system default
	if default_value != null:
		return default_value
	
	var defaults = _defaults.get(section, {})
	return defaults.get(key, null)

# Set configuration value
func set_value(section: String, key: String, value: Variant, save_immediately: bool = false):
	_cache_value(section, key, value)
	_dirty_sections[section] = true
	
	# Notify observers
	_notify_observers(section, key, value)
	
	if save_immediately or auto_save:
		save_configuration()

# Get entire section as dictionary
func get_section(section: String) -> Dictionary:
	var result: Dictionary = {}
	
	# Start with defaults
	var defaults = _defaults.get(section, {})
	for key in defaults.keys():
		result[key] = defaults[key]
	
	# Override with config file values
	if config_file.has_section(section):
		var keys = config_file.get_section_keys(section)
		for key in keys:
			result[key] = config_file.get_value(section, key)
	
	# Override with cached values
	var section_cache = _cache.get(section, {})
	for key in section_cache.keys():
		result[key] = section_cache[key]
	
	return result

# Set entire section
func set_section(section: String, values: Dictionary, save_immediately: bool = false):
	for key in values.keys():
		_cache_value(section, key, values[key])
	
	_dirty_sections[section] = true
	
	# Notify observers for all changed values
	for key in values.keys():
		_notify_observers(section, key, values[key])
	
	if save_immediately or auto_save:
		save_configuration()

# Reset section to defaults
func reset_section(section: String, save_immediately: bool = false):
	var defaults = _defaults.get(section, {})
	set_section(section, defaults, save_immediately)

# Reset all configuration to defaults
func reset_all(save_immediately: bool = false):
	_cache.clear()
	_apply_defaults()
	
	if save_immediately or auto_save:
		save_configuration()

# Check if configuration has unsaved changes
func has_unsaved_changes() -> bool:
	return not _dirty_sections.is_empty()

# Get list of sections with unsaved changes
func get_dirty_sections() -> Array[String]:
	var sections: Array[String] = []
	for section in _dirty_sections.keys():
		if _dirty_sections[section]:
			sections.append(section)
	return sections

# Observe configuration changes
func observe_value(section: String, key: String, callback: Callable):
	var observer_key = section + "." + key
	if not _observers.has(observer_key):
		_observers[observer_key] = []
	_observers[observer_key].append(callback)

# Stop observing configuration changes
func unobserve_value(section: String, key: String, callback: Callable):
	var observer_key = section + "." + key
	if _observers.has(observer_key):
		_observers[observer_key].erase(callback)

# Observe entire section changes
func observe_section(section: String, callback: Callable):
	observe_value(section, "*", callback)

# Get configuration statistics
func get_statistics() -> Dictionary:
	var total_keys = 0
	var sections_count = _cache.size()
	
	for section in _cache.keys():
		total_keys += _cache[section].size()
	
	return {
		"sections_count": sections_count,
		"total_keys": total_keys,
		"dirty_sections": _dirty_sections.size(),
		"observers_count": _observers.size(),
		"config_file_exists": FileAccess.file_exists(config_path),
		"auto_save_enabled": auto_save
	}

# Validate configuration values
func validate_configuration() -> Array[String]:
	var errors: Array[String] = []
	
	# Validate game settings
	var game_section = get_section(TakConstants.CONFIG_SECTION_GAME)
	if game_section.get("board_size", 5) < 3 or game_section.get("board_size", 5) > 8:
		errors.append("Invalid board size: must be between 3 and 8")
	
	if game_section.get("animation_speed", 1.0) < 0.1 or game_section.get("animation_speed", 1.0) > 3.0:
		errors.append("Invalid animation speed: must be between 0.1 and 3.0")
	
	# Validate audio settings
	var audio_section = get_section(TakConstants.CONFIG_SECTION_AUDIO)
	for volume_key in ["master_volume", "sfx_volume", "music_volume"]:
		var volume = audio_section.get(volume_key, 1.0)
		if volume < 0.0 or volume > 1.0:
			errors.append("Invalid %s: must be between 0.0 and 1.0" % volume_key)
	
	# Validate UI settings
	var ui_section = get_section(TakConstants.CONFIG_SECTION_UI)
	if ui_section.get("ui_scale", 1.0) < 0.5 or ui_section.get("ui_scale", 1.0) > 2.0:
		errors.append("Invalid UI scale: must be between 0.5 and 2.0")
	
	return errors

# Export configuration to dictionary
func export_configuration() -> Dictionary:
	var export_data: Dictionary = {}
	for section in _defaults.keys():
		export_data[section] = get_section(section)
	return export_data

# Import configuration from dictionary
func import_configuration(data: Dictionary, save_immediately: bool = false):
	for section in data.keys():
		if data[section] is Dictionary:
			set_section(section, data[section], false)
	
	if save_immediately or auto_save:
		save_configuration()

# Internal methods
func _apply_defaults():
	for section in _defaults.keys():
		for key in _defaults[section].keys():
			_cache_value(section, key, _defaults[section][key])

func _apply_missing_defaults():
	for section in _defaults.keys():
		for key in _defaults[section].keys():
			if not _has_cached_value(section, key):
				_cache_value(section, key, _defaults[section][key])

func _load_into_cache():
	for section_name in config_file.get_sections():
		for key in config_file.get_section_keys(section_name):
			var value = config_file.get_value(section_name, key)
			_cache_value(section_name, key, value)

func _update_config_from_cache():
	for section in _cache.keys():
		for key in _cache[section].keys():
			config_file.set_value(section, key, _cache[section][key])

func _cache_value(section: String, key: String, value: Variant):
	if not _cache.has(section):
		_cache[section] = {}
	_cache[section][key] = value

func _has_cached_value(section: String, key: String) -> bool:
	return _cache.has(section) and _cache[section].has(key)

func _notify_observers(section: String, key: String, value: Variant):
	# Notify specific key observers
	var observer_key = section + "." + key
	if _observers.has(observer_key):
		for callback in _observers[observer_key]:
			callback.call(section, key, value)
	
	# Notify section observers
	var section_observer_key = section + ".*"
	if _observers.has(section_observer_key):
		for callback in _observers[section_observer_key]:
			callback.call(section, key, value)

# Global configuration manager instance
static var _global_instance: ConfigManager = null

# Get global configuration manager
static func get_global() -> ConfigManager:
	if _global_instance == null:
		_global_instance = ConfigManager.new()
	return _global_instance

# Convenience methods for global instance
static func get_global_value(section: String, key: String, default_value: Variant = null) -> Variant:
	return get_global().get_value(section, key, default_value)

static func set_global_value(section: String, key: String, value: Variant, save_immediately: bool = false):
	get_global().set_value(section, key, value, save_immediately)

# Game-specific convenience getters
static func get_board_size() -> int:
	return get_global_value(TakConstants.CONFIG_SECTION_GAME, "board_size", 5)

static func get_show_tak_notifications() -> bool:
	return get_global_value(TakConstants.CONFIG_SECTION_GAME, "show_tak_notifications", true)

static func get_enable_animations() -> bool:
	return get_global_value(TakConstants.CONFIG_SECTION_GAME, "enable_animations", true)

static func get_master_volume() -> float:
	return get_global_value(TakConstants.CONFIG_SECTION_AUDIO, "master_volume", 1.0)

static func get_show_debug_info() -> bool:
	return get_global_value(TakConstants.CONFIG_SECTION_UI, "show_debug_info", false)

# Debug-specific convenience getters
static func get_log_level() -> String:
	return get_global_value(TakConstants.CONFIG_SECTION_DEBUG, "log_level", "INFO")

static func is_development_logging_enabled() -> bool:
	return get_global_value(TakConstants.CONFIG_SECTION_DEBUG, "enable_development_logging", false)

static func get_category_log_level(category: String) -> String:
	var categories = get_global_value(TakConstants.CONFIG_SECTION_DEBUG, "log_categories", {})
	return categories.get(category, get_log_level())

static func is_debug_service_enabled() -> bool:
	return get_global_value(TakConstants.CONFIG_SECTION_DEBUG, "enable_debug_service", false)

static func is_log_to_file_enabled() -> bool:
	return get_global_value(TakConstants.CONFIG_SECTION_DEBUG, "log_to_file", true)

static func is_debug_ui_visible() -> bool:
	return get_global_value(TakConstants.CONFIG_SECTION_DEBUG, "debug_ui_visible", false)

# Runtime debug configuration management
static func set_log_level(level: String, save_immediately: bool = true):
	set_global_value(TakConstants.CONFIG_SECTION_DEBUG, "log_level", level, save_immediately)
	TakLogger.set_global_log_level_from_string(level)

static func set_development_logging(enabled: bool, save_immediately: bool = true):
	set_global_value(TakConstants.CONFIG_SECTION_DEBUG, "enable_development_logging", enabled, save_immediately)
	TakLogger.reload_global_configuration()

static func set_debug_service_enabled(enabled: bool, save_immediately: bool = true):
	set_global_value(TakConstants.CONFIG_SECTION_DEBUG, "enable_debug_service", enabled, save_immediately)

static func set_category_log_level(category: String, level: String, save_immediately: bool = true):
	var categories = get_global_value(TakConstants.CONFIG_SECTION_DEBUG, "log_categories", {})
	categories[category] = level
	set_global_value(TakConstants.CONFIG_SECTION_DEBUG, "log_categories", categories, save_immediately)
	TakLogger.set_global_category_level_from_string(category, level)

static func set_debug_ui_visible(visible: bool, save_immediately: bool = true):
	set_global_value(TakConstants.CONFIG_SECTION_DEBUG, "debug_ui_visible", visible, save_immediately)