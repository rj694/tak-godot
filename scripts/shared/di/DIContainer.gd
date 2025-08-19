# Dependency Injection Container - Lightweight DI for better testability
# Manages object lifecycle and dependencies with proper resolution
class_name DIContainer
extends RefCounted

# Lifecycle types for dependency management
enum Lifecycle {
	SINGLETON,    # One instance per container
	TRANSIENT,    # New instance each time
	SCOPED        # One instance per scope
}

# Registration information
class ServiceRegistration:
	var service_name: String
	var factory: Callable
	var lifecycle: Lifecycle
	var dependencies: Array[String] = []
	var instance: Variant = null
	
	func _init(name: String, p_factory: Callable, p_lifecycle: Lifecycle):
		service_name = name
		factory = p_factory
		lifecycle = p_lifecycle

# Container state
var _services: Dictionary = {}  # String -> ServiceRegistration
var _scoped_instances: Dictionary = {}  # String -> Variant
var _is_scoped: bool = false

# Create a new container
func _init():
	_register_default_services()

# Register a service with factory function
func register(service_name: String, factory: Callable, lifecycle: Lifecycle = Lifecycle.SINGLETON) -> DIContainer:
	var registration = ServiceRegistration.new(service_name, factory, lifecycle)
	_services[service_name] = registration
	return self

# Register a singleton instance
func register_instance(service_name: String, instance: Variant) -> DIContainer:
	var registration = ServiceRegistration.new(service_name, func(): return instance, Lifecycle.SINGLETON)
	registration.instance = instance
	_services[service_name] = registration
	return self

# Register with dependencies
func register_with_deps(service_name: String, factory: Callable, dependencies: Array[String], lifecycle: Lifecycle = Lifecycle.SINGLETON) -> DIContainer:
	var registration = ServiceRegistration.new(service_name, factory, lifecycle)
	registration.dependencies = dependencies
	_services[service_name] = registration
	return self

# Resolve a service by name
func resolve(service_name: String) -> Variant:
	if not _services.has(service_name):
		push_error("Service not registered: " + service_name)
		return null
	
	var registration = _services[service_name]
	
	# Handle different lifecycles
	match registration.lifecycle:
		Lifecycle.SINGLETON:
			return _resolve_singleton(registration)
		Lifecycle.SCOPED:
			return _resolve_scoped(registration)
		Lifecycle.TRANSIENT:
			return _resolve_transient(registration)
		_:
			push_error("Unknown lifecycle: " + str(registration.lifecycle))
			return null

# Resolve all dependencies for a service
func resolve_dependencies(service_name: String) -> Array:
	if not _services.has(service_name):
		return []
	
	var registration = _services[service_name]
	var resolved_deps: Array = []
	
	for dep_name in registration.dependencies:
		var dep_instance = resolve(dep_name)
		if dep_instance == null:
			push_error("Failed to resolve dependency: " + dep_name + " for service: " + service_name)
			return []
		resolved_deps.append(dep_instance)
	
	return resolved_deps

# Create a scoped container
func create_scope() -> DIContainer:
	var scoped_container = DIContainer.new()
	scoped_container._services = _services.duplicate()  # Share registrations
	scoped_container._is_scoped = true
	return scoped_container

# Clear scoped instances
func clear_scope():
	_scoped_instances.clear()

# Check if service is registered
func is_registered(service_name: String) -> bool:
	return _services.has(service_name)

# Get all registered service names
func get_registered_services() -> Array[String]:
	var names: Array[String] = []
	for name in _services.keys():
		names.append(name)
	return names

# Register default framework services
func _register_default_services():
	# Register common interfaces with default implementations
	register("Logger", _create_default_logger, Lifecycle.SINGLETON)
	register("EventBus", _create_event_bus, Lifecycle.SINGLETON)
	register("ConfigManager", _create_config_manager, Lifecycle.SINGLETON)

# Resolve singleton instance
func _resolve_singleton(registration: ServiceRegistration) -> Variant:
	if registration.instance == null:
		registration.instance = _create_instance(registration)
	return registration.instance

# Resolve scoped instance
func _resolve_scoped(registration: ServiceRegistration) -> Variant:
	if not _scoped_instances.has(registration.service_name):
		_scoped_instances[registration.service_name] = _create_instance(registration)
	return _scoped_instances[registration.service_name]

# Resolve transient instance (always new)
func _resolve_transient(registration: ServiceRegistration) -> Variant:
	return _create_instance(registration)

# Create instance with dependency injection
func _create_instance(registration: ServiceRegistration) -> Variant:
	var dependencies = resolve_dependencies(registration.service_name)
	
	if dependencies.is_empty():
		return registration.factory.call()
	else:
		# Call factory with resolved dependencies
		return registration.factory.callv(dependencies)

# Default factory functions
func _create_default_logger() -> TakLogger:
	return TakLogger.new()

func _create_event_bus() -> EventBus:
	return EventBus.new()

func _create_config_manager() -> ConfigManager:
	return ConfigManager.new()

# Static instance for global access
static var _global_container: DIContainer = null

# Get global container instance
static func get_global() -> DIContainer:
	if _global_container == null:
		_global_container = DIContainer.new()
	return _global_container

# Set global container (useful for testing)
static func set_global(container: DIContainer):
	_global_container = container

# Clear global container
static func clear_global():
	_global_container = null

# Convenience method for global resolve
static func resolve_global(service_name: String) -> Variant:
	return get_global().resolve(service_name)

# Builder pattern for easier registration
class ContainerBuilder:
	var container: DIContainer
	
	func _init():
		container = DIContainer.new()
	
	func add_singleton(name: String, factory: Callable) -> ContainerBuilder:
		container.register(name, factory, Lifecycle.SINGLETON)
		return self
	
	func add_transient(name: String, factory: Callable) -> ContainerBuilder:
		container.register(name, factory, Lifecycle.TRANSIENT)
		return self
	
	func add_scoped(name: String, factory: Callable) -> ContainerBuilder:
		container.register(name, factory, Lifecycle.SCOPED)
		return self
	
	func add_instance(name: String, instance: Variant) -> ContainerBuilder:
		container.register_instance(name, instance)
		return self
	
	func with_dependencies(name: String, factory: Callable, deps: Array[String], lifecycle: Lifecycle = Lifecycle.SINGLETON) -> ContainerBuilder:
		container.register_with_deps(name, factory, deps, lifecycle)
		return self
	
	func build() -> DIContainer:
		return container

# Factory for creating configured containers
static func create_game_container() -> DIContainer:
	return ContainerBuilder.new() \
		.add_singleton("GameState", func(): return GameState.new()) \
		.add_singleton("Board", func(game_state: GameState): return game_state.board) \
		.add_transient("MoveValidator", func(): return MoveValidator.new()) \
		.add_scoped("TurnExecutor", func(): return TurnExecutor.new()) \
		.build()

static func create_test_container() -> DIContainer:
	return ContainerBuilder.new() \
		.add_instance("MockGameState", MockGameState.new()) \
		.add_instance("MockBoard", MockBoard.new()) \
		.add_transient("TestValidator", func(): return TestMoveValidator.new()) \
		.build()