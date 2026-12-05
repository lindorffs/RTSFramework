class_name RTSGhostManager
extends Node3D
## Shows a translucent "ghost" of a building under the cursor while the player
## is choosing where to place it, and creates the holograms that mark
## construction sites (see [RTSBuildCommand]).

const GHOST_COLOR := Color(0, 0.5, 1, 0.4)

var active_ghost: Node3D = null


## Shows a ghost of [param scene_path]. Move it by setting active_ghost.global_position.
func spawn_ghost(scene_path: String) -> void:
	clear_ghost()
	active_ghost = _instantiate_inert(scene_path)
	if active_ghost:
		active_ghost.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(active_ghost)


func clear_ghost() -> void:
	if is_instance_valid(active_ghost):
		active_ghost.queue_free()
	active_ghost = null


## Creates a non-interactive hologram of a scene at [param pos] under [param parent].
static func create_hologram(scene_path: String, pos: Vector3, parent: Node) -> Node3D:
	var holo := _instantiate_inert(scene_path)
	if holo == null or parent == null:
		return null
	holo.process_mode = Node.PROCESS_MODE_DISABLED
	parent.add_child(holo)
	holo.global_position = pos
	return holo


## Instantiates a scene and makes it purely visual: no collisions, no groups
## (so it can't be selected or used as a base), no sound, flagged as is_holo.
static func _instantiate_inert(scene_path: String) -> Node3D:
	var scene := load(scene_path) as PackedScene
	if scene == null:
		push_error("Could not load %s" % scene_path)
		return null
	var node := scene.instantiate() as Node3D
	_make_inert(node)
	return node


static func _make_inert(node: Node) -> void:
	if "is_holo" in node:
		node.is_holo = true
	for group in node.get_groups():
		node.remove_from_group(group)
	if node is CollisionObject3D:
		node.collision_layer = 0
		node.collision_mask = 0
	if node is AudioStreamPlayer3D or node is AudioStreamPlayer:
		node.autoplay = false
	if node is MeshInstance3D:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = GHOST_COLOR
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		node.material_override = mat
	for child in node.get_children():
		_make_inert(child)
