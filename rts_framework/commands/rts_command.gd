class_name RTSCommand
extends RefCounted
## Base class for everything a unit can be told to do.
##
## Extend this to add new orders. Lifecycle, driven by [RTSUnit]:
##   [method start]  - once, when the command reaches the front of the queue.
##   [method update] - every physics frame while it is at the front. Return true when done.
##   [method stop]   - if the command is interrupted while running.
##   [method cancel] - for every queued command (running or not) when the queue is cleared,
##                     e.g. to refund costs or remove previews.

## Must match a key in the unit's [member RTSUnit.available_actions], or the
## unit rejects the command. Leave empty to allow any unit to run it.
var action_name: String = ""


func start(_unit: RTSUnit) -> void:
	pass


func update(_unit: RTSUnit, _delta: float) -> bool:
	return true


func stop(_unit: RTSUnit) -> void:
	pass


func cancel(_unit: RTSUnit) -> void:
	pass


## World position this command is heading to, used to draw waypoint lines and
## to chain shift-queued orders. Return null if it has no single target.
func get_target_position() -> Variant:
	return null
