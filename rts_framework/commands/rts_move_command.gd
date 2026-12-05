class_name RTSMoveCommand
extends RTSCommand
## Fly/walk to a point, then finish.

var target_position: Vector3


func _init(target: Vector3) -> void:
	target_position = target
	action_name = "move"


func update(unit: RTSUnit, delta: float) -> bool:
	# The steering math lives on the unit so every command moves the same way.
	return unit.process_movement(target_position, delta)


func get_target_position() -> Variant:
	return target_position
