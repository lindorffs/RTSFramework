class_name RTSProductionComponent
extends Node
## Add as a child named "ProductionComponent" of an [RTSUnit] to let it build things.
##
## Each [RTSBuildOption] becomes an entry in the unit's available_actions:
##   - Scenes with requires_placement = false (units) are trained here over time
##     and appear at [member spawn_point]. Pressing the hotkey queues one.
##   - Scenes with requires_placement = true (buildings) are placed by the player:
##     the hotkey shows a ghost, right-click places it, and the unit receives an
##     [RTSBuildCommand] to go and construct it.

## Debug: finish training instantly.
static var instant_mode: bool = false

@export var build_options: Array[RTSBuildOption] = []
## Where trained units appear. Falls back to the owner's position.
@export var spawn_point: Node3D

## Indices into build_options waiting to be trained; [0] is in progress.
var build_queue: Array[int] = []
var build_progress: float = 0.0

signal unit_queued(option: RTSBuildOption)
signal unit_produced(unit: Node)


func _ready() -> void:
	var parent := get_parent() as RTSUnit
	if parent == null:
		push_error("RTSProductionComponent must be a child of an RTSUnit.")
		return
	for i in build_options.size():
		var option := build_options[i]
		if option == null or option.action_name.is_empty():
			continue
		if option.requires_placement():
			parent.available_actions[option.action_name] = RTS.TARGETED
		else:
			parent.available_actions[option.action_name] = parent.request_production.bind(i)


func get_option(action_name: String) -> RTSBuildOption:
	for option in build_options:
		if option and option.action_name == action_name:
			return option
	return null


func _process(delta: float) -> void:
	if build_queue.is_empty():
		return
	build_progress += delta
	if instant_mode or build_progress >= build_options[build_queue[0]].build_time:
		_spawn_unit(build_queue.pop_front())


## Pays for and queues build_options[index]. Returns false if unaffordable.
func queue_unit(index: int) -> bool:
	if index < 0 or index >= build_options.size():
		return false
	var option := build_options[index]
	var supply := option.get_supply_cost()
	if not RTSEconomyManager.can_afford(option.credit_cost, supply):
		print("Cannot afford %s: need %d credits and %d supply." % [option.action_name, option.credit_cost, supply])
		return false
	RTSEconomyManager.spend_credits(option.credit_cost)
	RTSEconomyManager.use_supply(supply)
	build_queue.append(index)
	unit_queued.emit(option)
	return true


## Cancels the whole queue and refunds it.
func cancel_all() -> void:
	for index in build_queue:
		var option := build_options[index]
		if not RTSEconomyManager.free_mode:
			RTSEconomyManager.add_credits(option.credit_cost)
		RTSEconomyManager.free_supply(option.get_supply_cost())
	build_queue.clear()
	build_progress = 0.0


func _exit_tree() -> void:
	var parent := get_parent() as RTSUnit
	if parent and not parent.is_holo:
		cancel_all()


func _spawn_unit(index: int) -> void:
	build_progress = 0.0
	var scene := load(build_options[index].scene_path) as PackedScene
	if scene == null:
		push_error("Could not load %s" % build_options[index].scene_path)
		return
	var new_unit := scene.instantiate()
	if new_unit is RTSUnit:
		new_unit.supply_prepaid = true # Paid when queued.
	# Parent to the world, not the factory, so it doesn't move with the factory.
	RTS.get_spawn_parent(get_tree()).add_child(new_unit)
	var origin: Node3D = spawn_point if spawn_point else get_parent()
	new_unit.global_position = origin.global_position
	unit_produced.emit(new_unit)
