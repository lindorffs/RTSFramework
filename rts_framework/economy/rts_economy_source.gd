class_name RTSEconomySource
extends StaticBody3D
## A minable resource node (asteroid, gold mine, tree...). Must be in the
## "resources" group. Only one gatherer works it at a time; others queue up
## or move to a free one. Frees itself when empty.

signal depleted

@export var resources_remaining: int = 1500

## The gatherer currently working this node.
var current_gatherer: Node3D = null


func is_available(unit: Node3D) -> bool:
	return current_gatherer == null or current_gatherer == unit or not is_instance_valid(current_gatherer)


func claim(unit: Node3D) -> bool:
	if not is_available(unit):
		return false
	current_gatherer = unit
	return true


func release(unit: Node3D) -> void:
	if current_gatherer == unit:
		current_gatherer = null


## Removes up to [param amount] and returns how much was actually taken.
func extract(amount: int) -> int:
	var extracted := mini(amount, resources_remaining)
	resources_remaining -= extracted
	if resources_remaining <= 0:
		depleted.emit()
		queue_free()
	return extracted
