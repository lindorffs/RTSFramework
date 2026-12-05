class_name RTSPatrolCommand
extends RTSCommand
## Loop through a list of points forever (until the player gives a new order).

var patrol_points: Array[Vector3] = []
var current_index: int = 0


func _init(initial_points: Array[Vector3], start_index: int = 0) -> void:
	patrol_points = initial_points
	current_index = start_index
	action_name = "patrol"


func add_point(new_point: Vector3) -> void:
	patrol_points.append(new_point)


func update(unit: RTSUnit, delta: float) -> bool:
	if patrol_points.is_empty():
		return true
	if unit.process_movement(patrol_points[current_index], delta):
		current_index = (current_index + 1) % patrol_points.size()
	return false # Patrols never finish on their own.


func get_target_position() -> Variant:
	if patrol_points.is_empty():
		return null
	return patrol_points[current_index]
