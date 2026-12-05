class_name RTSBuildCommand
extends RTSCommand
## Worker order: travel to a spot and construct a building there.
##
## The cost is paid by whoever issues the command (the player controller does
## this when the player places the building). A translucent hologram marks the
## site from the moment the order is given; cancelling refunds the cost.

var target_position: Vector3
var scene_path: String
var build_time: float
var credit_cost: int
var supply_cost: int
## How close the builder must be to start constructing.
var build_range: float = 3.0

var hologram: Node3D = null
var is_constructing: bool = false
var _elapsed: float = 0.0


func _init(pos: Vector3, option: RTSBuildOption, paid_supply: int) -> void:
	action_name = "build"
	target_position = pos
	scene_path = option.scene_path
	build_time = option.build_time
	credit_cost = option.credit_cost
	supply_cost = paid_supply
	var tree := Engine.get_main_loop() as SceneTree
	hologram = RTSGhostManager.create_hologram(scene_path, pos, RTS.get_spawn_parent(tree))


func update(unit: RTSUnit, delta: float) -> bool:
	if not is_constructing:
		if unit.global_position.distance_to(target_position) > build_range:
			unit.process_movement(target_position, delta)
			return false
		is_constructing = true

	unit.velocity = Vector3.ZERO
	_elapsed += delta
	if _elapsed < build_time:
		return false

	_free_hologram()
	var scene := load(scene_path) as PackedScene
	if scene:
		var building := scene.instantiate()
		if building is RTSUnit:
			building.supply_prepaid = true # Supply was charged at placement.
		RTS.get_spawn_parent(unit.get_tree()).add_child(building)
		building.global_position = target_position
	return true


func cancel(_unit: RTSUnit) -> void:
	if not RTSEconomyManager.free_mode:
		RTSEconomyManager.add_credits(credit_cost)
	RTSEconomyManager.free_supply(supply_cost)
	_free_hologram()


func get_target_position() -> Variant:
	return target_position


func _free_hologram() -> void:
	if is_instance_valid(hologram):
		hologram.queue_free()
	hologram = null
