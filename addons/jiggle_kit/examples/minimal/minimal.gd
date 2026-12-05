extends Node3D

## JiggleKit's minimal example. Press F5: the walker crosses back and forth, hops as it arrives and
## turns round; its hat and its hanging ears (held at the top) lag, swing past and settle, and the
## hat never goes into its head (a JiggleSphere3D). Each landing shakes the jelly a little
## (Jiggle3D.push). Space: another hop. Click the jelly: it wobbles where you poked it. In the editor,
## select a Jiggle3D (Hat, EarLeft, EarRight, Jelly) and press Wobble in the inspector.

## The walker this moves.
@export var walker: Node3D
## The jelly a click pokes.
@export var jelly: Jiggle3D
## The jelly's mesh, what a click must hit.
@export var jelly_mesh: MeshInstance3D
## The camera a click is seen from.
@export var camera: Camera3D

@export_group("Walk")
## Where each crossing starts and ends.
@export var from_x_m := -1.3
@export var to_x_m := 0.3
## How long a crossing takes.
@export_range(0.1, 5.0, 0.05, "suffix:s") var walk_s := 1.0
## How long it waits at each end.
@export_range(0.0, 5.0, 0.05, "suffix:s") var pause_s := 0.9
## How fast it turns round (higher = snappier).
@export_range(1.0, 30.0, 0.5, "suffix:1/s") var turn_rate := 10.0

@export_group("Hop")
@export_range(0.0, 2.0, 0.01, "suffix:m") var hop_height_m := 0.3
@export_range(0.05, 2.0, 0.01, "suffix:s") var hop_s := 0.4
## Speed up each landing gives the jelly.
@export_range(0.0, 5.0, 0.05, "suffix:m/s") var landing_shake_m_s := 0.8

@export_group("Poke")
## Speed a click gives the jelly where it hits.
@export_range(0.0, 10.0, 0.1, "suffix:m/s") var poke_m_s := 2.5
## How far around the hit the poke reaches.
@export_range(0.01, 2.0, 0.01, "suffix:m") var poke_reach_m := 0.3

var _clock_s := 0.0
var _was_walking := false
# Time into the current hop; negative: not hopping.
var _hop_at_s := -1.0


func _process(delta: float) -> void:
	_clock_s += delta
	var leg := walk_s + pause_s
	var lap := fmod(_clock_s, leg * 2.0)
	var going := lap < leg
	var t := clampf(fmod(lap, leg) / walk_s, 0.0, 1.0)
	var eased := smoothstep(0.0, 1.0, t)
	var walking := t < 1.0
	if _was_walking and not walking:
		hop()
	_was_walking = walking
	var y := 0.0
	if _hop_at_s >= 0.0:
		_hop_at_s += delta
		var u := _hop_at_s / hop_s
		if u >= 1.0:
			_hop_at_s = -1.0
			jelly.push(Vector3.UP * landing_shake_m_s)
		else:
			y = 4.0 * hop_height_m * u * (1.0 - u)
	walker.position = Vector3(lerpf(from_x_m, to_x_m, eased if going else 1.0 - eased), y, 0.0)
	# Godot's front is -Z: -90 degrees faces +X.
	var facing := -PI / 2.0 if going else PI / 2.0
	walker.rotation.y = lerp_angle(walker.rotation.y, facing, 1.0 - exp(-turn_rate * delta))


## The walker hops (unless it is already in the air).
func hop() -> void:
	if _hop_at_s < 0.0:
		_hop_at_s = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		hop()
		return
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var from := camera.project_ray_origin(click.position)
	var dir := camera.project_ray_normal(click.position)
	var to_mesh := jelly_mesh.global_transform.affine_inverse()
	var hit: Variant = jelly_mesh.get_aabb().intersects_ray(to_mesh * from, to_mesh.basis * dir)
	if hit is Vector3:
		jelly.push(dir * poke_m_s, jelly_mesh.global_transform * (hit as Vector3), poke_reach_m)
