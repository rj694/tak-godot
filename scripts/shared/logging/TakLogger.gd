# Tak Logger - Comprehensive logging system with levels and outputs
# Industry-standard logging with file output, filtering, and formatting
class_name TakLogger
extends RefCounted

# Log levels following standard conventions
enum LogLevel {
	TRACE = 0,    # Detailed trace information
	DEBUG = 1,    # Debug information
	INFO = 2,     # General information
	WARN = 3,     # Warning messages
	ERROR = 4,    # Error conditions
	FATAL = 5,    # Fatal error conditions
	OFF = 6       # No logging
}

# Log output destinations
enum LogOutput {
	CONSOLE,      # Output to Godot console
	FILE,         # Output to file
	BOTH          # Output to both console and file
}

# Log entry structure
class LogEntry:
	var timestamp: float
	var level: LogLevel
	var message: String
	var category: String
	var source: String
	var context: Dictionary
	var thread_id: int
	
	func _init(p_level: LogLevel, p_message: String, p_category: String = "", p_source: String = ""):
		timestamp = Time.get_ticks_msec() / 1000.0
		level = p_level
		message = p_message
		category = p_category
		source = p_source
		context = {}
		thread_id = OS.get_thread_caller_id()
	
	func with_context(key: String, value: Variant) -> LogEntry:
		context[key] = value
		return self
	
	func format_message() -> String:
		var time_str = Time.get_datetime_string_from_unix_time(timestamp)
		var level_str = LogLevel.keys()[level].rpad(5)
		var category_str = ("[" + category + "]").rpad(12) if category != "" else ""
		var source_str = ("{" + source + "}").rpad(20) if source != "" else ""
		
		var log_line = "%s %s %s%s%s" % [time_str, level_str, category_str, source_str, message]
		
		if not context.is_empty():
			log_line += " | Context: " + str(context)
		
		return log_line

# Null Object Pattern - Safe log entry for filtered logs
class NullLogEntry:
	func with_context(key: String, value: Variant) -> NullLogEntry:
		return self

# Logger configuration
var min_level: LogLevel = LogLevel.INFO
var output_mode: LogOutput = LogOutput.BOTH
var log_file_path: String = "user://tak_game.log"
var max_file_size: int = 10 * 1024 * 1024  # 10MB
var max_backup_files: int = 5
var auto_flush: bool = true

# Runtime state
var _log_buffer: Array[LogEntry] = []
var _file_handle: FileAccess = null
var _current_file_size: int = 0
var _is_enabled: bool = true

# Category-specific log levels
var _category_levels: Dictionary = {}  # category -> LogLevel

# Performance tracking
var _log_count: int = 0
var _start_time: float = 0.0

# Null object instance for filtered logs
static var _null_entry: NullLogEntry = NullLogEntry.new()

# Initialize logger
func _init():
	_start_time = Time.get_ticks_msec() / 1000.0
	_initialize_from_config()
	_setup_file_logging()

# Initialize logger settings from configuration
func _initialize_from_config():
	# Load configuration values
	var config_manager = ConfigManager.get_global()
	
	# Set global log level from config
	var config_level = config_manager.get_value(TakConstants.CONFIG_SECTION_DEBUG, "log_level", "INFO")
	min_level = _string_to_log_level(config_level)
	
	# Set output mode based on config
	var log_to_file = config_manager.get_value(TakConstants.CONFIG_SECTION_DEBUG, "log_to_file", true)
	output_mode = LogOutput.BOTH if log_to_file else LogOutput.CONSOLE
	
	# Load category-specific levels from config
	var category_configs = config_manager.get_value(TakConstants.CONFIG_SECTION_DEBUG, "log_categories", {})
	for category in category_configs.keys():
		var category_level = _string_to_log_level(category_configs[category])
		_category_levels[category] = category_level

# Setup file logging
func _setup_file_logging():
	if output_mode == LogOutput.FILE or output_mode == LogOutput.BOTH:
		_file_handle = FileAccess.open(log_file_path, FileAccess.WRITE)
		if _file_handle:
			_current_file_size = _file_handle.get_position()
			_log_system_startup()
		else:
			push_error("Failed to open log file: " + log_file_path)

# Log system startup information
func _log_system_startup():
	info("Logger initialized", "SYSTEM")
	info("Godot version: " + Engine.get_version_info().string, "SYSTEM")
	info("Platform: " + OS.get_name(), "SYSTEM")
	info("Log level: " + LogLevel.keys()[min_level], "SYSTEM")
	info("Output mode: " + LogOutput.keys()[output_mode], "SYSTEM")

# Core logging method
func log_message(level: LogLevel, message: String, category: String = "", source: String = ""):
	if not _should_log(level, category):
		return _null_entry
	
	var entry = LogEntry.new(level, message, category, source)
	_process_log_entry(entry)
	return entry

# Convenience methods for each log level
func trace(message: String, category: String = "", source: String = ""):
	return log_message(LogLevel.TRACE, message, category, source)

func debug(message: String, category: String = "", source: String = ""):
	return log_message(LogLevel.DEBUG, message, category, source)

func info(message: String, category: String = "", source: String = ""):
	return log_message(LogLevel.INFO, message, category, source)

func warn(message: String, category: String = "", source: String = ""):
	return log_message(LogLevel.WARN, message, category, source)

func error(message: String, category: String = "", source: String = ""):
	return log_message(LogLevel.ERROR, message, category, source)

func fatal(message: String, category: String = "", source: String = ""):
	return log_message(LogLevel.FATAL, message, category, source)

# Specialized logging methods
func log_exception(exception: TakException, source: String = ""):
	var entry = error(exception.get_formatted_message(), "EXCEPTION", source)
	if entry is LogEntry:
		entry.with_context("error_code", exception.error_code)
		entry.with_context("category", exception.category)
		entry.with_context("stack_trace", exception.stack_trace)

func log_performance(operation: String, duration_ms: float, category: String = "PERF"):
	info("Operation '%s' completed in %0.2fms" % [operation, duration_ms], category)

func log_game_event(event_name: String, payload: Dictionary = {}):
	var entry = info("Game event: " + event_name, "GAME")
	if entry is LogEntry and not payload.is_empty():
		for key in payload.keys():
			entry.with_context(key, payload[key])

# Configuration methods
func set_level(level: LogLevel):
	min_level = level
	info("Log level changed to: " + LogLevel.keys()[level], "SYSTEM")

func set_category_level(category: String, level: LogLevel):
	_category_levels[category] = level
	info("Category '%s' log level set to: %s" % [category, LogLevel.keys()[level]], "SYSTEM")

func set_output_mode(mode: LogOutput):
	output_mode = mode
	if mode == LogOutput.FILE or mode == LogOutput.BOTH:
		_setup_file_logging()
	else:
		_close_file_handle()

func enable():
	_is_enabled = true
	info("Logger enabled", "SYSTEM")

func disable():
	info("Logger disabled", "SYSTEM")
	_is_enabled = false

# Reload configuration from ConfigManager
func reload_configuration():
	info("Reloading logger configuration", "SYSTEM")
	_initialize_from_config()
	info("Logger configuration reloaded", "SYSTEM")

# File management
func rotate_logs():
	if not _file_handle:
		return
	
	_close_file_handle()
	
	# Rotate backup files
	for i in range(max_backup_files - 1, 0, -1):
		var old_file = log_file_path + "." + str(i)
		var new_file = log_file_path + "." + str(i + 1)
		if FileAccess.file_exists(old_file):
			DirAccess.rename_absolute(old_file, new_file)
	
	# Move current log to .1
	if FileAccess.file_exists(log_file_path):
		DirAccess.rename_absolute(log_file_path, log_file_path + ".1")
	
	# Reopen log file
	_setup_file_logging()

func flush():
	if _file_handle:
		_file_handle.flush()

func get_statistics() -> Dictionary:
	var uptime = Time.get_ticks_msec() / 1000.0 - _start_time
	return {
		"total_logs": _log_count,
		"uptime_seconds": uptime,
		"logs_per_second": _log_count / uptime if uptime > 0 else 0,
		"current_level": LogLevel.keys()[min_level],
		"file_size_bytes": _current_file_size,
		"buffer_size": _log_buffer.size(),
		"categories": _category_levels.keys()
	}

# Internal methods
func _should_log(level: LogLevel, category: String) -> bool:
	if not _is_enabled or level == LogLevel.OFF:
		return false
	
	# Check category-specific level
	if category != "" and _category_levels.has(category):
		return level >= _category_levels[category]
	
	# Check global level
	return level >= min_level

func _process_log_entry(entry: LogEntry):
	_log_count += 1
	_log_buffer.append(entry)
	
	var log_line = entry.format_message()
	
	# Output to console
	if output_mode == LogOutput.CONSOLE or output_mode == LogOutput.BOTH:
		_output_to_console(entry.level, log_line)
	
	# Output to file
	if output_mode == LogOutput.FILE or output_mode == LogOutput.BOTH:
		_output_to_file(log_line)
	
	# Auto-flush if enabled
	if auto_flush and _file_handle:
		_file_handle.flush()
	
	# Check for log rotation
	if _current_file_size > max_file_size:
		rotate_logs()

func _output_to_console(level: LogLevel, message: String):
	match level:
		LogLevel.TRACE, LogLevel.DEBUG:
			print_rich("[color=gray]%s[/color]" % message)
		LogLevel.INFO:
			print(message)
		LogLevel.WARN:
			print_rich("[color=yellow]%s[/color]" % message)
		LogLevel.ERROR:
			print_rich("[color=red]%s[/color]" % message)
		LogLevel.FATAL:
			print_rich("[color=purple]%s[/color]" % message)

func _output_to_file(message: String):
	if _file_handle:
		_file_handle.store_line(message)
		_current_file_size = _file_handle.get_position()

func _close_file_handle():
	if _file_handle:
		_file_handle.close()
		_file_handle = null

# Convert string log level to enum
func _string_to_log_level(level_string: String) -> LogLevel:
	match level_string.to_upper():
		"TRACE": return LogLevel.TRACE
		"DEBUG": return LogLevel.DEBUG
		"INFO": return LogLevel.INFO
		"WARN", "WARNING": return LogLevel.WARN
		"ERROR": return LogLevel.ERROR
		"FATAL": return LogLevel.FATAL
		"OFF": return LogLevel.OFF
		_: return LogLevel.INFO  # Default fallback

# Global logger instance
static var _global_logger: TakLogger = null

# Get global logger
static func get_global() -> TakLogger:
	if _global_logger == null:
		_global_logger = TakLogger.new()
	return _global_logger

# Set global logger (useful for testing)
static func set_global(logger: TakLogger):
	_global_logger = logger

# Convenience methods for global logger
static func log_global(level: LogLevel, message: String, category: String = "", source: String = ""):
	get_global().log_message(level, message, category, source)

static func trace_global(message: String, category: String = "", source: String = ""):
	get_global().trace(message, category, source)

static func debug_global(message: String, category: String = "", source: String = ""):
	get_global().debug(message, category, source)

static func info_global(message: String, category: String = "", source: String = ""):
	get_global().info(message, category, source)

static func warn_global(message: String, category: String = "", source: String = ""):
	get_global().warn(message, category, source)

static func error_global(message: String, category: String = "", source: String = ""):
	get_global().error(message, category, source)

static func fatal_global(message: String, category: String = "", source: String = ""):
	get_global().fatal(message, category, source)

# Runtime configuration management for global logger
static func set_global_log_level(level: LogLevel):
	get_global().set_level(level)

static func set_global_log_level_from_string(level_string: String):
	var logger = get_global()
	var level = logger._string_to_log_level(level_string)
	logger.set_level(level)

static func set_global_category_level(category: String, level: LogLevel):
	get_global().set_category_level(category, level)

static func set_global_category_level_from_string(category: String, level_string: String):
	var logger = get_global()
	var level = logger._string_to_log_level(level_string)
	logger.set_category_level(category, level)

static func reload_global_configuration():
	get_global().reload_configuration()

static func enable_global_logging():
	get_global().enable()

static func disable_global_logging():
	get_global().disable()

# Performance measurement helper
class PerformanceTimer:
	var operation_name: String
	var start_time: float
	var logger: TakLogger
	var category: String
	
	func _init(p_operation: String, p_logger: TakLogger = null, p_category: String = "PERF"):
		operation_name = p_operation
		logger = p_logger if p_logger else TakLogger.get_global()
		category = p_category
		start_time = Time.get_ticks_msec()
	
	func finish():
		var duration = Time.get_ticks_msec() - start_time
		logger.log_performance(operation_name, duration, category)
		return duration
