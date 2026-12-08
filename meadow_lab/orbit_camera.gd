class_name OrbitCamera
extends Camera3D

## The meadow's camera: circles `target` (the clock), drag with either mouse button to turn it, the
## wheel to come closer. Left alone for `idle_s` it drifts around on its own. It keeps above the
## ground and focuses on the target: the camera's depth of field (CameraAttributesPractical) blurs
## what is nearer and farther than the target, by its distance.

@export var target: Node3D
## The point it looks at, above the target's origin (m).
@export var look_height_m := 1.3
@export var ground: MeadowGround
## The least height over the ground (m).
@export var clearance_m := 0.35
@export_range(1.0, 80.0, 0.1, "suffix:m") var distance_m := 10.0
@export_range(-180.0, 180.0, 0.1, "suffix:°") var yaw_deg := 0.0
@export_range(-80.0, 80.0, 0.1, "suffix:°") var pitch_deg := 5.0
@export var distance_range := Vector2(2.5, 40.0)
@export var pitch_range := Vector2(-15.0, 60.0)
@export_range(0.01, 1.0, 0.01) var drag_degrees_per_pixel := 0.25
## How fast it drifts around when left alone (°/s; 0: it stays), and after how long.
@export var drift_deg_s := 0.0
@export var idle_s := 6.0
## Smoothing toward where the mouse or a view put it (higher: quicker).
@export var follow := 4.0
## How quickly the point it looks at catches up with the target as the target moves (higher:
## quicker; 0: it stays on the target). For a target that moves in jumps, as a rotoscoped one does.
@export_range(0.0, 30.0, 0.1) var target_follow := 0.0
@export_group("Focus")
## Sharp from this far in front of the target to this far behind it (m).
@export var sharp_before_m := 2.0
@export var sharp_after_m := 8.0
## Over how many metres the blur grows, near and far, per metre of distance to the target.
@export var near_blur_per_m := 0.5
@export var far_blur_per_m := 9.0

var _goal := Vector3.ZERO  # yaw, pitch, distance
var _now := Vector3.ZERO
var _idle := 0.0
var _goal_fov := 0.0
var _center := Vector3.INF


func _ready() -> void:
	_goal = Vector3(yaw_deg, pitch_deg, distance_m)
	_now = _goal
	_goal_fov = fov
	_place()


## Moves the camera to a view (degrees, degrees, metres) and a field of view, smoothly.
func set_view(yaw: float, pitch: float, distance: float, view_fov: float) -> void:
	# The shortest way around.
	_goal = Vector3(_now.x + wrapf(yaw - _now.x, -180.0, 180.0), pitch, distance)
	_goal_fov = view_fov
	_idle = 0.0


## Puts the camera on a view at once, with no smoothing: a cut. It is placed when it next processes.
func cut_to_view(yaw: float, pitch: float, distance: float, view_fov: float) -> void:
	_goal = Vector3(yaw, pitch, distance)
	_now = _goal
	_goal_fov = view_fov
	fov = view_fov
	_idle = 0.0


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		_goal.x -= motion.relative.x * drag_degrees_per_pixel
		_goal.y = clampf(_goal.y + motion.relative.y * drag_degrees_per_pixel, pitch_range.x, pitch_range.y)
		_idle = 0.0
	var button := event as InputEventMouseButton
	if button != null and button.pressed:
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_goal.z = maxf(distance_range.x, _goal.z * 0.9)
			_idle = 0.0
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_goal.z = minf(distance_range.y, _goal.z / 0.9)
			_idle = 0.0


func _process(delta: float) -> void:
	_idle += delta
	if _idle > idle_s:
		_goal.x += drift_deg_s * delta
	var blend := 1.0 - exp(-follow * delta)
	_now = _now.lerp(_goal, blend)
	fov = lerpf(fov, _goal_fov, blend)
	if target != null:
		var goal := target.global_position + Vector3.UP * look_height_m
		var catch := 1.0 if target_follow <= 0.0 or _center == Vector3.INF else 1.0 - exp(-target_follow * delta)
		_center = _center.lerp(goal, catch) if catch < 1.0 else goal
	_place()


func _place() -> void:
	if target == null:
		return
	var center := target.global_position + Vector3.UP * look_height_m
	if target_follow > 0.0 and _center != Vector3.INF:
		center = _center
	var turn := Basis.from_euler(Vector3(deg_to_rad(-_now.y), deg_to_rad(_now.x), 0.0))
	var at := center + turn * Vector3(0.0, 0.0, _now.z)
	if ground != null:
		var local := ground.to_local(at)
		var floor_y := ground.to_global(Vector3(local.x, ground.height_at(local.x, local.z), local.z)).y
		at.y = maxf(at.y, floor_y + clearance_m)
	global_position = at
	look_at(center)
	focus(at.distance_to(center))


## Focuses the depth of field on a point this far away (m).
func focus(distance: float) -> void:
	var practical := attributes as CameraAttributesPractical
	if practical == null:
		return
	practical.dof_blur_near_distance = maxf(0.05, distance - sharp_before_m)
	practical.dof_blur_near_transition = maxf(0.05, distance * near_blur_per_m)
	practical.dof_blur_far_distance = distance + sharp_after_m
	practical.dof_blur_far_transition = maxf(1.0, distance * far_blur_per_m)
