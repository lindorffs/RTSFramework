class_name RTSCameraRig
extends Node3D
## Classic RTS camera: arrow keys / WASD-style ui_* actions pan along the
## ground, the mouse wheel zooms, optional screen-edge scrolling.
##
## Structure: RTSCameraRig (pans) > Elevation (tilt) > Camera3D (zoom along local Z).

@export var pan_speed: float = 20.0

@export_group("Edge Scroll")
@export var enable_edge_scroll: bool = false
@export var edge_scroll_margin: float = 20.0
@export var edge_scroll_speed: float = 20.0

@export_group("Zoom")
## Distance per mouse-wheel notch.
@export var zoom_speed: float = 20.0
@export var min_zoom: float = 1.0
@export var max_zoom: float = 600.0
@export var zoom_smoothness: float = 10.0

@onready var elevation: Node3D = $Elevation
@onready var camera: Camera3D = $Elevation/Camera3D

var target_zoom: float


func _ready() -> void:
	target_zoom = clampf(camera.position.z, min_zoom, max_zoom)
	camera.position.z = target_zoom


func _process(delta: float) -> void:
	var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	_pan(Vector3(input_dir.x, 0, input_dir.y), pan_speed * delta)
	if enable_edge_scroll:
		_pan(_edge_scroll_direction(), edge_scroll_speed * delta)
	camera.position.z = lerpf(camera.position.z, target_zoom, clampf(zoom_smoothness * delta, 0.0, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			target_zoom = clampf(target_zoom - zoom_speed, min_zoom, max_zoom)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			target_zoom = clampf(target_zoom + zoom_speed, min_zoom, max_zoom)


## Moves the rig parallel to the ground. [param dir]: x = right, z = back.
func _pan(dir: Vector3, distance: float) -> void:
	if dir == Vector3.ZERO:
		return
	var forward := global_transform.basis.z
	var right := global_transform.basis.x
	forward.y = 0
	right.y = 0
	position += (forward.normalized() * dir.z + right.normalized() * dir.x).normalized() * distance


func _edge_scroll_direction() -> Vector3:
	var size := get_viewport().get_visible_rect().size
	var mouse := get_viewport().get_mouse_position()
	var dir := Vector3.ZERO
	if mouse.x < edge_scroll_margin:
		dir.x -= 1
	elif mouse.x > size.x - edge_scroll_margin:
		dir.x += 1
	if mouse.y < edge_scroll_margin:
		dir.z -= 1
	elif mouse.y > size.y - edge_scroll_margin:
		dir.z += 1
	return dir
