@tool
@icon("res://addons/ground_kit/icons/ground_steps_3d.svg")
class_name GroundSteps3D
extends Node3D

## Put it under whatever walks, at the height of its feet, and it leaves a mark on the `SoftGround3D` of the scene with
## every step.

## A foot came down at `where`.
signal stepped(where: Vector3, is_left: bool)

## What each foot leaves, drawn as the right one.
@export var mark: GroundMark:
	set(value):
		mark = value
		update_configuration_warnings()
## From one foot to the next.
@export_range(0.05, 3.0, 0.01, "suffix:m") var stride_m := 0.75
## Between the line of the left foot and the one of the right.
@export_range(0.0, 1.0, 0.01, "suffix:m") var width_m := 0.2
## How far out each foot points.
@export_range(0.0, 45.0, 1.0, "radians_as_degrees") var toes_out := deg_to_rad(7.0)
## Multiplies the depth of the marks: a heavier body sinks more.
@export_range(0.0, 4.0, 0.05) var weight := 1.0
## The ground it walks on. Empty: the one of the scene. Choose it when there are several.
@export var ground: SoftGround3D
## Higher than this over the ground there are no steps, as in a jump.
@export_range(0.05, 2.0, 0.05, "suffix:m") var reach_down_m := 0.35

var _last := Vector3.INF
var _walked := 0.0
var _is_left := false


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var here := global_position
	var moved := Vector3(here.x - _last.x, 0.0, here.z - _last.z)
	_last = here
	# The first frame, and a jump to another place, are not a walk.
	if not moved.is_finite() or moved.length() > stride_m:
		_walked = 0.0
		return
	_walked += moved.length()
	if _walked < stride_m or moved.is_zero_approx():
		return
	_walked = fmod(_walked, stride_m)
	_step(here, moved.normalized())


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray(["Choose the `mark` it leaves."] if mark == null else [])


func _step(here: Vector3, way: Vector3) -> void:
	var under := ground if ground != null else SoftGround3D.of(self)
	if under == null or mark == null or here.y - under.height_at(here) > reach_down_m:
		return
	_is_left = not _is_left
	var side := -1.0 if _is_left else 1.0
	var where := here + way.cross(Vector3.UP) * side * width_m * 0.5
	where.y = under.height_at(where)
	# From -Z to `way`, around the vertical.
	var angle := atan2(-way.x, -way.z)
	under.press(mark, where, angle - side * toes_out, weight, _is_left)
	stepped.emit(where, _is_left)
