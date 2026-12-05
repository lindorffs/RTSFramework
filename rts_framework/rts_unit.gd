class_name RTSUnit
extends CharacterBody3D
## Base script for every selectable, commandable unit or building.
##
## A unit owns a queue of [RTSCommand]s. The first command in the queue runs
## every physics frame until it reports it is finished, then the next one starts.
##
## Expected children (see rts_unit_template.tscn):
##   - CollisionShape3D  : the unit's body (disabled while "ghosted").
##   - SelectionRing     : any VisualInstance3D shown while selected (optional).
##   - NeighborDetector  : Area3D used to push nearby units apart (optional).
##   - ProductionComponent : RTSProductionComponent, if the unit can build things (optional).

# --- Movement ---
@export_group("Movement")
@export var max_speed: float = 10.0
@export var acceleration: float = 5.0
@export var rotation_speed: float = 5.0
## Units closer than this push each other apart.
@export var separation_radius: float = 4.0
## How strongly units push apart.
@export var separation_weight: float = 1.5
## Inside this radius a unit that is being blocked by others counts as "arrived".
@export var arrival_tolerance_radius: float = 15.0

# --- Gameplay ---
@export_group("Gameplay")
## Actions this unit accepts, keyed by action name.
## Value is [constant RTS.TARGETED] for actions where the player picks a point,
## or a Callable for instant actions (RTSProductionComponent fills these in).
## If an InputMap action with the same name exists, its key triggers the action.
@export var available_actions: Dictionary = {}
## If true, workers place this scene in the world with a ghost preview
## (a building). If false, it is trained by a factory and pops out of its SpawnPoint.
@export var requires_placement: bool = false

# --- Economy ---
@export_group("Economy")
## Supply (population) this unit occupies while alive.
@export var supply_cost: int = 1
## Max supply this unit provides while alive (e.g. a depot or command ship).
@export var supply_provided: int = 0

## True for preview/hologram copies: they don't move, cost, or accept commands.
var is_holo: bool = false
## Set by whoever spawns the unit after already charging its supply
## (production and build commands do this). Units placed directly in a
## level leave it false and claim their own supply in _ready().
var supply_prepaid: bool = false
## While ghosted the unit ignores collisions (used by gatherers to avoid traffic jams).
var is_ghosted: bool = false

var command_queue: Array[RTSCommand] = []

@onready var selection_ring: Node3D = get_node_or_null("SelectionRing")
@onready var neighbor_detector: Area3D = get_node_or_null("NeighborDetector")
@onready var collision_shape: CollisionShape3D = get_node_or_null("CollisionShape3D")

# Stuck detection / detour state used by process_movement().
const STUCK_THRESHOLD := 0.25
var _time_stuck: float = 0.0
var _last_frame_distance: float = 0.0
var _detour_vector: Vector3 = Vector3.ZERO
var _detour_timer: float = 0.0
var _economy_registered: bool = false


func _ready() -> void:
	# Exported dictionaries can be shared between instances of the same scene;
	# give each unit its own copy so per-unit Callables don't collide.
	available_actions = available_actions.duplicate()
	if selection_ring:
		selection_ring.visible = false
	if is_holo:
		return
	if not supply_prepaid and supply_cost > 0:
		RTSEconomyManager.use_supply(supply_cost, true)
	if supply_provided > 0:
		RTSEconomyManager.mod_max_supply(supply_provided)
	_economy_registered = true


func _exit_tree() -> void:
	if is_holo or not _economy_registered:
		return
	clear_commands()
	if supply_cost > 0:
		RTSEconomyManager.free_supply(supply_cost)
	if supply_provided > 0:
		RTSEconomyManager.mod_max_supply(-supply_provided)
	_economy_registered = false


func set_selected(is_selected: bool) -> void:
	if selection_ring:
		selection_ring.visible = is_selected


func can_perform(action_name: String) -> bool:
	return action_name == "" or available_actions.has(action_name)


# --- Command queue ---

## Gives the unit a command. With [param clear_queue] false the command is
## appended to the queue (shift-queueing) instead of replacing it.
func issue_command(command: RTSCommand, clear_queue: bool = true) -> void:
	if is_holo:
		return
	if not can_perform(command.action_name):
		push_warning("%s rejected command '%s' (not in available_actions)." % [name, command.action_name])
		return
	if clear_queue:
		clear_commands()
		set_ghosting(false)
	command_queue.append(command)
	if command_queue.size() == 1:
		command.start(self)


## Stops the current command and cancels everything queued.
func clear_commands() -> void:
	if command_queue.is_empty():
		return
	command_queue[0].stop(self)
	for cmd in command_queue:
		cmd.cancel(self)
	command_queue.clear()


func _physics_process(delta: float) -> void:
	if is_holo:
		return
	if command_queue.is_empty():
		# Idle: coast to a halt.
		velocity = velocity.move_toward(Vector3.ZERO, acceleration * delta)
	elif command_queue[0].update(self, delta):
		command_queue.pop_front()
		if not command_queue.is_empty():
			command_queue[0].start(self)
	move_and_slide()


# --- Movement ---

## Steers toward [param target_pos] for one frame. Returns true once arrived.
## Commands call this every frame instead of touching velocity themselves.
## Handles separation from neighbours, "good enough" arrival when a crowd
## blocks the exact spot, and random sidesteps when stuck.
func process_movement(target_pos: Vector3, delta: float) -> bool:
	if is_holo:
		return false
	var distance_to_target := global_position.distance_to(target_pos)
	var desired_direction := global_position.direction_to(target_pos)

	# 1. Close enough to the exact point.
	if distance_to_target <= 2.0:
		_time_stuck = 0.0
		velocity = Vector3.ZERO
		return true
	if distance_to_target <= 3.0:
		_time_stuck = 0.0
		velocity /= 2.0
		return true

	# 2. "Good enough" arrival: near the target but the swarm is blocking us.
	var approach_speed := velocity.dot(desired_direction)
	if distance_to_target <= arrival_tolerance_radius:
		if approach_speed < max_speed * 0.1:
			_time_stuck += delta
			if _time_stuck > 0.5:
				_time_stuck = 0.0
				_last_frame_distance = 0.0
				velocity = Vector3.ZERO
				return true
		else:
			_time_stuck = 0.0
	elif approach_speed < max_speed * 0.1 or _last_frame_distance == distance_to_target:
		_time_stuck += delta
	else:
		_time_stuck = 0.0

	# 3. Stuck far from the target: pick a random sidestep for a short while.
	if _time_stuck > STUCK_THRESHOLD:
		var vertical_perpendicular := desired_direction.cross(global_transform.basis.x).normalized()
		var side_perpendicular := desired_direction.cross(Vector3.UP).normalized()
		var sidestep := vertical_perpendicular if randf() < 0.7 else side_perpendicular
		_detour_vector = sidestep if randf() > 0.5 else -sidestep
		_detour_timer = 0.8
		_time_stuck = 0.0

	# 4. Separation from neighbours.
	var separation_vector := Vector3.ZERO
	if not is_ghosted and neighbor_detector:
		for other in neighbor_detector.get_overlapping_bodies():
			if other == self:
				continue
			var dist := global_position.distance_to(other.global_position)
			if dist < separation_radius and dist > 0.01:
				var push_strength := (separation_radius - dist) / separation_radius
				separation_vector += other.global_position.direction_to(global_position) * push_strength
		separation_vector = separation_vector.limit_length(2.0)

	var intent_direction := desired_direction
	if _detour_timer > 0.0:
		_detour_timer -= delta
		intent_direction = (desired_direction + _detour_vector * 1.5).normalized()

	var final_direction := (intent_direction + separation_vector * separation_weight).normalized()
	velocity = velocity.move_toward(final_direction * max_speed, acceleration * delta)

	# Face the direction of travel (skip near-vertical motion, where looking_at is undefined).
	if velocity.length_squared() > 0.1 and absf(velocity.normalized().dot(Vector3.UP)) < 0.99:
		var target_transform := global_transform.looking_at(global_position + velocity, Vector3.UP)
		global_transform = global_transform.interpolate_with(target_transform, clampf(rotation_speed * delta, 0.0, 1.0))

	_last_frame_distance = distance_to_target
	return false


## Toggles collision off/on so the unit can fly through others.
func set_ghosting(enabled: bool) -> void:
	is_ghosted = enabled
	if collision_shape:
		collision_shape.set_deferred("disabled", enabled)


# --- Production ---

## Called by the hotkey Callables RTSProductionComponent registers.
func request_production(index: int) -> void:
	if is_holo:
		return
	var prod := get_node_or_null("ProductionComponent") as RTSProductionComponent
	if prod:
		prod.queue_unit(index)
	else:
		push_error("%s tried to produce, but has no ProductionComponent child." % name)
