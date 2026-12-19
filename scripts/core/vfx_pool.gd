class_name VfxPool
extends Node

@export var max_size: int = 8

var _factory: Callable
var _pool: Array[Node3D] = []
var _cursor: int = 0


func configure(factory: Callable, pool_max_size: int = 8) -> void:
	_factory = factory
	max_size = maxi(1, pool_max_size)
	_cursor = 0


func acquire(world_pos: Vector3) -> Node3D:
	var instance: Node3D
	if _pool.size() < max_size:
		if not _factory.is_valid():
			push_error("VfxPool: factory Callable is not configured.")
			return null
		instance = _factory.call() as Node3D
		if instance == null:
			push_error("VfxPool: factory must return a Node3D.")
			return null
		add_child(instance)
		_pool.append(instance)
	else:
		instance = _pool[_cursor]
		_cursor = (_cursor + 1) % max_size

	if instance.is_inside_tree():
		instance.global_position = world_pos
	else:
		instance.position = world_pos

	if instance is CPUParticles3D:
		var particles: CPUParticles3D = instance as CPUParticles3D
		particles.restart()
		particles.emitting = true

	return instance


func get_active_count() -> int:
	return _pool.size()
