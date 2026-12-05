class_name RTSWaypointsVisualizer
extends MeshInstance3D
## Draws the order queue of every selected unit as lines, plus a preview line
## while the player is dragging a move or aiming a patrol.
## Uses RTSCommand.get_target_position(), so custom commands are drawn too.

@export var player_controller: RTSPlayerController
@export var line_color: Color = Color(0, 1, 0, 0.5)
@export var queue_color: Color = Color(1, 0.8, 0, 0.5)
@export var patrol_color: Color = Color(0, 1, 1, 0.6)
@export var drop_line_color: Color = Color(1, 1, 1, 0.2)

var _mesh: ImmediateMesh


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mesh = ImmediateMesh.new()
	mesh = _mesh
	material_override = mat
	top_level = true # Draw in world space regardless of where the controller sits.


func _process(_delta: float) -> void:
	_mesh.clear_surfaces()
	if not is_instance_valid(player_controller):
		return

	var units: Array = player_controller.selected_units.filter(func(u): return is_instance_valid(u))
	var previewing := player_controller.is_dragging_waypoint or player_controller.pending_action == "patrol"
	if units.is_empty() or not (previewing or units.any(func(u): return not u.command_queue.is_empty())):
		return

	var target := player_controller.current_waypoint
	var queuing := Input.is_action_pressed("queue_command")

	_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for unit in units:
		var end_of_queue := _draw_queue(unit)
		if previewing:
			var color := patrol_color if player_controller.pending_action == "patrol" else (queue_color if queuing else line_color)
			_line(end_of_queue if queuing else unit.global_position, target, color)
	if previewing:
		_line(target, Vector3(target.x, 0, target.z), drop_line_color) # Height indicator.
	_mesh.surface_end()


## Draws one unit's queue and returns where it ends.
func _draw_queue(unit: RTSUnit) -> Vector3:
	var pos := unit.global_position
	for cmd in unit.command_queue:
		if cmd is RTSPatrolCommand:
			var pts: Array[Vector3] = cmd.patrol_points
			if pts.size() >= 2:
				for i in pts.size():
					_line(pts[i], pts[(i + 1) % pts.size()], patrol_color)
			break # Patrols loop forever; nothing after them runs.
		if cmd is RTSGatherCommand:
			var heading_home: bool = cmd.state == RTSGatherCommand.State.TO_BASE
			if is_instance_valid(cmd.target_resource):
				_line(pos, cmd.target_resource.global_position, queue_color if heading_home else line_color)
			if is_instance_valid(cmd.current_base):
				_line(pos, cmd.current_base.global_position, line_color if heading_home else queue_color)
			break # Gathering loops forever.
		var target = cmd.get_target_position()
		if target != null:
			_line(pos, target, line_color)
			pos = target
	return pos


func _line(from: Vector3, to: Vector3, color: Color) -> void:
	_mesh.surface_set_color(color)
	_mesh.surface_add_vertex(from)
	_mesh.surface_add_vertex(to)
