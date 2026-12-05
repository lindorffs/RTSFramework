class_name RTSBuildOption
extends Resource
## One entry in a unit's build menu (see [RTSProductionComponent]).
##
## The supply cost and whether the result must be placed in the world are read
## from the built scene itself ([member RTSUnit.supply_cost] and
## [member RTSUnit.requires_placement]), so they never get out of sync.

## Hotkey / action name, e.g. "build_worker". Create an InputMap action with
## the same name (Project Settings > Input Map) to bind it to a key.
@export var action_name: String = ""
## Scene to build. Stored as a path (not a PackedScene) so units can build each
## other without creating a circular preload.
@export_file("*.tscn") var scene_path: String = ""
@export var credit_cost: int = 50
## Seconds to train (factories) or to construct once the builder arrives (workers).
@export var build_time: float = 10.0


func get_supply_cost() -> int:
	return RTS.get_scene_property(scene_path, &"supply_cost", 0)


func requires_placement() -> bool:
	return RTS.get_scene_property(scene_path, &"requires_placement", false)
