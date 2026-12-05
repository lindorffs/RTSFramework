class_name RTSPlayerController
extends Node3D
## Turns mouse/keyboard input into selection and unit commands.
##
## Controls (InputMap action names in brackets):
##   Left click / drag [select]      - select a unit / box-select units.
##   Right click [command]           - smart order: gather if over a resource, otherwise move.
##   Right drag                      - move, while dragging the destination around.
##   Hold Shift [queue_command]      - add the order to the end of the queue instead of replacing it.
##   Hold Alt [adjust_altitude]      - while dragging a destination, mouse up/down changes its height.
##   Hotkeys                         - any InputMap action whose name matches a key in a selected
##                                     unit's available_actions. Instant actions run immediately;
##                                     targeted ones wait for a right click (left click cancels).

@export var camera_rig: RTSCameraRig
@export var ui: RTSUI
## Grid spacing between units when a group is moved together.
@export var formation_spacing: float = 6.0

const DRAG_THRESHOLD: float = 10.0
const RAY_LENGTH: float = 1000.0

var camera: Camera3D
var selection_box: ColorRect
var selected_units: Array[RTSUnit] = []

## Targeted action waiting for a right click ("" when none).
var pending_action: String = ""
## World point under the cursor while dragging a move or aiming a pending action.
var current_waypoint: Vector3
var is_dragging_waypoint: bool = false

var _drag_start: Vector2
var _is_box_selecting: bool = false
var _waypoint_y_offset: float = 0.0
var _command_factories: Dictionary = {}

@onready var ghost_manager: RTSGhostManager = get_node_or_null("RTSGhostManager")


func _ready() -> void:
	camera = camera_rig.camera
	selection_box = ui.selection_box


## Lets your game add its own targeted orders without editing this script.
## [param factory] is called as factory(target_point: Vector3, target_node: Node)
## for each selected unit that lists [param action_name] in available_actions,
## and must return an RTSCommand (or null to skip that unit).
## target_node is the physics body under the cursor, or null.
func register_targeted_action(action_name: String, factory: Callable) -> void:
	_command_factories[action_name] = factory


func _process(_delta: float) -> void:
	if ghost_manager and ghost_manager.active_ghost:
		ghost_manager.active_ghost.global_position = current_waypoint


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.is_echo():
		_handle_hotkeys(event)
	elif event.is_action("select"):
		_handle_left_click(event)
	elif event.is_action("command"):
		_handle_right_click(event)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event)


# --- Input handlers ---

func _handle_hotkeys(event: InputEventKey) -> void:
	_prune_selection()
	var action := _find_triggered_action(event)
	if action != "" and trigger_action(action):
		get_viewport().set_input_as_handled()


## Does what pressing an action's hotkey does, for the current selection:
## instant (Callable) actions run right away; targeted ones are armed and wait
## for a right click (showing a ghost for buildings). Call this from UI buttons.
## Returns false if no selected unit has the action or it can't be afforded.
func trigger_action(action: String) -> bool:
	_prune_selection()
	var value = _first_action_value(action)
	if value == null:
		return false

	if value is Callable:
		for unit in selected_units:
			var callable = unit.available_actions.get(action)
			if callable is Callable and callable.is_valid():
				callable.call()
		return true

	# Targeted action: if it builds something, check cost and show a ghost.
	_cancel_pending_action()
	var option := _find_build_option(action)
	if option:
		var supply := option.get_supply_cost()
		if not RTSEconomyManager.can_afford(option.credit_cost, supply):
			print("Cannot afford %s: need %d credits and %d supply." % [action, option.credit_cost, supply])
			return false
		if ghost_manager:
			ghost_manager.spawn_ghost(option.scene_path)

	pending_action = action
	var pt = get_plane_intersection(get_viewport().get_mouse_position())
	if pt != null:
		current_waypoint = pt
	return true


func _handle_left_click(event: InputEventMouseButton) -> void:
	if event.pressed:
		if pending_action != "":
			_cancel_pending_action() # Left click cancels an aimed order.
			return
		_drag_start = event.position
		_is_box_selecting = true
	elif _is_box_selecting:
		_is_box_selecting = false
		selection_box.visible = false
		if _drag_start.distance_to(event.position) > DRAG_THRESHOLD:
			select_units_in_box(_drag_start, event.position)
		else:
			select_unit_at(event.position)


func _handle_right_click(event: InputEventMouseButton) -> void:
	if event.pressed:
		_prune_selection()
		if pending_action != "":
			var keep_going := _execute_action(pending_action, event.position)
			if not (keep_going and _is_queue_held()):
				_cancel_pending_action()
			return
		# Smart right click.
		var resource := get_resource_at(event.position)
		if resource:
			_execute_gather(resource)
		else:
			_begin_move_drag(event.position)
	else:
		if is_dragging_waypoint:
			commit_formation_command(current_waypoint)
			is_dragging_waypoint = false
		_waypoint_y_offset = 0.0


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if _is_box_selecting:
		update_selection_box(_drag_start, event.position)
		return
	if not (is_dragging_waypoint or pending_action != ""):
		return
	if Input.is_action_pressed("adjust_altitude"):
		_waypoint_y_offset -= event.relative.y * 0.1
	var pt = get_plane_intersection(event.position)
	if pt != null:
		current_waypoint = pt
		current_waypoint.y += _waypoint_y_offset


# --- Command execution ---

## Runs a targeted action at the cursor. Returns false if it could not be
## carried out (e.g. unaffordable), which ends shift-placement.
func _execute_action(action: String, mouse_pos: Vector2) -> bool:
	match action:
		"move":
			_begin_move_drag(mouse_pos)
		"patrol":
			_execute_patrol()
		"gather":
			var resource := get_resource_at(mouse_pos)
			if resource:
				_execute_gather(resource)
		_:
			if _command_factories.has(action):
				_execute_custom(action, mouse_pos)
			else:
				return _execute_build(action)
	return true


func _execute_gather(resource: Node3D) -> void:
	var clear := not _is_queue_held()
	for unit in selected_units:
		if unit.can_perform("gather"):
			unit.issue_command(RTSGatherCommand.new(resource), clear)
		elif unit.can_perform("move"):
			unit.issue_command(RTSMoveCommand.new(resource.global_position), clear)


func _begin_move_drag(mouse_pos: Vector2) -> void:
	var pt = get_plane_intersection(mouse_pos)
	if pt != null:
		is_dragging_waypoint = true
		current_waypoint = pt


func _execute_patrol() -> void:
	var queue := _is_queue_held()
	for unit in selected_units:
		var last: RTSCommand = null if unit.command_queue.is_empty() else unit.command_queue[-1]
		if queue and last is RTSPatrolCommand:
			last.add_point(current_waypoint) # Shift+patrol extends the route.
		else:
			var points: Array[Vector3] = [unit.global_position, current_waypoint]
			unit.issue_command(RTSPatrolCommand.new(points, 1), not queue)


func _execute_custom(action: String, mouse_pos: Vector2) -> void:
	var factory: Callable = _command_factories[action]
	var target_node := _raycast(mouse_pos)
	for unit in selected_units:
		if unit.can_perform(action):
			var cmd = factory.call(current_waypoint, target_node)
			if cmd is RTSCommand:
				unit.issue_command(cmd, not _is_queue_held())


## Gives the build order to the first selected unit that can do it, paying up front.
func _execute_build(action: String) -> bool:
	for unit in selected_units:
		if not unit.can_perform(action):
			continue
		var prod := unit.get_node_or_null("ProductionComponent") as RTSProductionComponent
		var option := prod.get_option(action) if prod else null
		if option == null:
			continue
		var supply := option.get_supply_cost()
		if not RTSEconomyManager.can_afford(option.credit_cost, supply):
			print("Not enough resources to place another %s." % action)
			return false
		RTSEconomyManager.spend_credits(option.credit_cost)
		RTSEconomyManager.use_supply(supply)
		unit.issue_command(RTSBuildCommand.new(current_waypoint, option, supply), not _is_queue_held())
		return true
	return false


func commit_formation_command(target_point: Vector3) -> void:
	_prune_selection()
	if selected_units.is_empty():
		return
	var clear := not _is_queue_held()
	var points := get_grid_formation(target_point, selected_units.size(), formation_spacing)
	for i in selected_units.size():
		selected_units[i].issue_command(RTSMoveCommand.new(points[i]), clear)


func _cancel_pending_action() -> void:
	pending_action = ""
	if ghost_manager:
		ghost_manager.clear_ghost()


# --- Selection ---

func update_selection_box(start_pos: Vector2, end_pos: Vector2) -> void:
	var rect := Rect2(start_pos, end_pos - start_pos).abs()
	selection_box.visible = true
	selection_box.position = rect.position
	selection_box.size = rect.size


func select_units_in_box(start_pos: Vector2, end_pos: Vector2) -> void:
	deselect_all()
	var rect := Rect2(start_pos, end_pos - start_pos).abs()
	for unit in get_tree().get_nodes_in_group(RTS.GROUP_UNITS):
		if unit is RTSUnit and not camera.is_position_behind(unit.global_position):
			if rect.has_point(camera.unproject_position(unit.global_position)):
				add_to_selection(unit)


func select_unit_at(mouse_pos: Vector2) -> void:
	deselect_all()
	var hit := _raycast(mouse_pos)
	if hit is RTSUnit and hit.is_in_group(RTS.GROUP_UNITS):
		add_to_selection(hit)


func add_to_selection(unit: RTSUnit) -> void:
	if unit in selected_units:
		return
	selected_units.append(unit)
	unit.set_selected(true)


func deselect_all() -> void:
	for unit in selected_units:
		if is_instance_valid(unit):
			unit.set_selected(false)
	selected_units.clear()


func _prune_selection() -> void:
	for i in range(selected_units.size() - 1, -1, -1):
		if not is_instance_valid(selected_units[i]):
			selected_units.remove_at(i)


# --- Helpers ---

func _is_queue_held() -> bool:
	return Input.is_action_pressed("queue_command")


func _find_triggered_action(event: InputEventKey) -> String:
	for unit in selected_units:
		for action_name in unit.available_actions:
			if InputMap.has_action(action_name) and event.is_action_pressed(action_name):
				return action_name
	return ""


func _first_action_value(action: String) -> Variant:
	for unit in selected_units:
		if unit.available_actions.has(action):
			return unit.available_actions[action]
	return null


func _find_build_option(action: String) -> RTSBuildOption:
	for unit in selected_units:
		var prod := unit.get_node_or_null("ProductionComponent") as RTSProductionComponent
		if prod:
			var option := prod.get_option(action)
			if option:
				return option
	return null


## Intersects the mouse ray with a horizontal plane at the selection's average height.
func get_plane_intersection(mouse_pos: Vector2) -> Variant:
	_prune_selection()
	if selected_units.is_empty() or camera == null:
		return null
	var plane := Plane(Vector3.UP, get_swarm_center().y)
	return plane.intersects_ray(camera.project_ray_origin(mouse_pos), camera.project_ray_normal(mouse_pos))


func get_grid_formation(center: Vector3, count: int, spacing: float) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var columns := ceili(sqrt(count))
	var rows := ceili(float(count) / columns)
	var start_x := -(columns - 1) * spacing / 2.0
	var start_z := -(rows - 1) * spacing / 2.0
	for i in count:
		@warning_ignore("integer_division")
		var offset := Vector3(start_x + (i % columns) * spacing, 0.0, start_z + (i / columns) * spacing)
		points.append(center + offset)
	return points


func get_swarm_center() -> Vector3:
	var center := Vector3.ZERO
	if selected_units.is_empty():
		return center
	for unit in selected_units:
		center += unit.global_position
	return center / selected_units.size()


func get_resource_at(mouse_pos: Vector2) -> Node3D:
	var hit := _raycast(mouse_pos)
	if hit and hit.is_in_group(RTS.GROUP_RESOURCES):
		return hit
	return null


func _raycast(mouse_pos: Vector2) -> Node3D:
	if camera == null:
		return null
	var origin := camera.project_ray_origin(mouse_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(mouse_pos) * RAY_LENGTH)
	var result := camera.get_world_3d().direct_space_state.intersect_ray(query)
	return result.collider if result else null
