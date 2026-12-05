class_name RTS
extends RefCounted
## Shared constants and static helpers used across the framework.
##
## Nothing here needs to be instanced; call the functions directly,
## e.g. [code]RTS.get_spawn_parent(get_tree())[/code].

## Value to put in [member RTSUnit.available_actions] for actions that need
## the player to pick a point (move, patrol, gather, placing a building...).
const TARGETED := "TARGETED"

## Scene groups the framework relies on.
const GROUP_UNITS := &"units"         ## Selectable, commandable units.
const GROUP_BASES := &"bases"         ## Resource drop-off points for gatherers.
const GROUP_RESOURCES := &"resources" ## Things gatherers can mine (RTSEconomySource).

## Name of the node new units and buildings are added under.
## Mark it "Access as Unique Name" or just give it this name anywhere in the main scene.
const SPAWN_PARENT_NAME := "SpawnPath"

static var _scene_property_cache: Dictionary = {}


## Returns the node that spawned units/buildings should be parented to:
## the node named [constant SPAWN_PARENT_NAME] if it exists, otherwise the current scene.
static func get_spawn_parent(tree: SceneTree) -> Node:
	var scene := tree.current_scene
	if scene == null:
		return tree.root
	var spawn := scene.find_child(SPAWN_PARENT_NAME, true, false)
	return spawn if spawn else scene


## Reads an exported property off the root node of a scene file without
## keeping an instance around. Results are cached per (path, property).
## Used to look up things like [member RTSUnit.supply_cost] before a unit exists.
static func get_scene_property(scene_path: String, property: StringName, default: Variant = null) -> Variant:
	if scene_path.is_empty():
		return default
	var key := scene_path + "::" + property
	if _scene_property_cache.has(key):
		return _scene_property_cache[key]

	var value: Variant = default
	var scene := load(scene_path) as PackedScene
	if scene:
		var instance := scene.instantiate()
		var found: Variant = instance.get(property)
		if found != null:
			value = found
		instance.free()
	_scene_property_cache[key] = value
	return value
