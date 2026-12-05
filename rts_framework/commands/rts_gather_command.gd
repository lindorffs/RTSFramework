class_name RTSGatherCommand
extends RTSCommand
## Harvest loop: go to a resource, gather for a while, carry the load to the
## nearest base, deposit credits, repeat. Moves to another resource if the
## target is busy or depleted. Never finishes on its own unless there is
## nothing left to gather and nothing being carried.
##
## Resources are nodes in the "resources" group with the RTSEconomySource API.
## Bases are units in the "bases" group.

enum State { TO_RESOURCE, GATHERING, TO_BASE }

## Tunables. Change them after creating the command, or subclass.
var gather_time: float = 2.0
var carry_capacity: int = 5
var gather_range: float = 5.0
var dropoff_range: float = 7.0

var target_resource: Node3D
var current_base: Node3D = null
var state: State = State.TO_RESOURCE
var current_load: int = 0
var _gather_timer: float = 0.0


func _init(resource: Node3D) -> void:
	target_resource = resource
	action_name = "gather"


func stop(unit: RTSUnit) -> void:
	_release(unit)
	unit.set_ghosting(false)


func update(unit: RTSUnit, delta: float) -> bool:
	match state:
		State.TO_RESOURCE, State.GATHERING:
			return _update_resource_leg(unit, delta)
		State.TO_BASE:
			return _update_base_leg(unit, delta)
	return false


func get_target_position() -> Variant:
	var node := current_base if state == State.TO_BASE else target_resource
	return node.global_position if is_instance_valid(node) else null


func _update_resource_leg(unit: RTSUnit, delta: float) -> bool:
	if not is_instance_valid(target_resource):
		target_resource = find_nearest_available_resource(unit)
		state = State.TO_RESOURCE
		if target_resource == null:
			if current_load > 0:
				state = State.TO_BASE # Bank what we have, then stop.
				return false
			return true # Nothing left anywhere.

	if state == State.TO_RESOURCE:
		# Someone else claimed it while we were on the way: try a free one instead.
		if not target_resource.is_available(unit):
			var alternative := find_nearest_available_resource(unit)
			if alternative:
				target_resource = alternative

		if unit.global_position.distance_to(target_resource.global_position) > gather_range:
			unit.process_movement(target_resource.global_position, delta)
		elif target_resource.claim(unit):
			unit.velocity = Vector3.ZERO
			state = State.GATHERING
		else:
			# In range but occupied and nothing else free: wait in line.
			unit.velocity = unit.velocity.move_toward(Vector3.ZERO, unit.acceleration * delta)
		return false

	# GATHERING
	_gather_timer += delta
	if _gather_timer >= gather_time:
		_gather_timer = 0.0
		current_load += target_resource.extract(carry_capacity)
		_release(unit)
		unit.set_ghosting(true) # Fly through traffic on the way back.
		state = State.TO_BASE
	return false


func _update_base_leg(unit: RTSUnit, delta: float) -> bool:
	current_base = find_nearest_base(unit)
	if current_base == null:
		unit.velocity = unit.velocity.move_toward(Vector3.ZERO, unit.acceleration * delta)
		return false # Hold the cargo until a base exists.

	if unit.global_position.distance_to(current_base.global_position) > dropoff_range:
		unit.process_movement(current_base.global_position, delta)
		return false

	unit.velocity = Vector3.ZERO
	RTSEconomyManager.add_credits(current_load)
	current_load = 0
	unit.set_ghosting(false)
	state = State.TO_RESOURCE
	return false


func _release(unit: RTSUnit) -> void:
	if is_instance_valid(target_resource):
		target_resource.release(unit)


func find_nearest_available_resource(unit: RTSUnit) -> Node3D:
	var closest: Node3D = null
	var closest_dist := INF
	for res in unit.get_tree().get_nodes_in_group(RTS.GROUP_RESOURCES):
		if res.has_method("is_available") and res.is_available(unit):
			var dist := unit.global_position.distance_squared_to(res.global_position)
			if dist < closest_dist:
				closest_dist = dist
				closest = res
	return closest


func find_nearest_base(unit: RTSUnit) -> Node3D:
	var closest: Node3D = null
	var closest_dist := INF
	for base in unit.get_tree().get_nodes_in_group(RTS.GROUP_BASES):
		if base is RTSUnit and base.is_holo:
			continue
		var dist := unit.global_position.distance_squared_to(base.global_position)
		if dist < closest_dist:
			closest_dist = dist
			closest = base
	return closest
