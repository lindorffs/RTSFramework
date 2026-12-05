extends Node3D
## Example level setup: spawns a command ship and five workers at the origin.
## Units could just as well be placed in the scene in the editor; this shows
## how to spawn them from code.

const COMMAND_SHIP := preload("res://examples/space/units/rts_command_ship_example.tscn")
const WORKER := preload("res://examples/space/units/rts_worker_example.tscn")

@onready var spawn_path: Node3D = $SpawnPath


func _ready() -> void:
	_spawn(COMMAND_SHIP, Vector3.ZERO)
	for i in 5:
		_spawn(WORKER, Vector3(-6 + i * 3, 0, 6))


func _spawn(scene: PackedScene, pos: Vector3) -> void:
	var unit := scene.instantiate() as Node3D
	unit.position = pos # Set before add_child; SpawnPath sits at the origin.
	spawn_path.add_child(unit)
