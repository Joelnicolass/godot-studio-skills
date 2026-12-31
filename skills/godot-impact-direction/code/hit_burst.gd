class_name HitBurst
extends Node3D
## The light of a hit: a white contact on the wound, then a star and a column from behind the whole body, which leave it
## cut out in black, and a grinder's jet that goes on burning the wound. Copy it with its two shaders into the same
## folder, add the node to the enemy, and call `strike()`. Meanwhile, dim everything else that glows by `glare`. It runs
## in real seconds, so it still moves while `Engine.time_scale` is low. Forward+ or Mobile, with glow on.

@export_group("When")
## The star is whole between these two, and then it fades.
@export_range(0.0, 1.0, 0.01, "suffix:s") var bursts_from := 0.03
@export_range(0.0, 1.0, 0.01, "suffix:s") var bursts_to := 0.13
@export_range(0.01, 1.0, 0.01, "suffix:s") var fades_s := 0.13
@export_range(0.01, 1.0, 0.01, "suffix:s") var column_fades_s := 0.26
@export_range(0.1, 3.0, 0.01, "suffix:s") var jet_s := 0.75
## How often the jet goes somewhere else, and how far from the wound.
@export_range(0.02, 1.0, 0.01, "suffix:s") var turns_s := 0.09
@export_range(0.0, 0.5, 0.01, "suffix:m") var wanders_m := 0.09
@export_group("Where")
## How far in front of the wound and behind the body.
@export_range(0.0, 1.0, 0.01, "suffix:m") var front_m := 0.24
@export_range(0.0, 2.0, 0.01, "suffix:m") var behind_m := 0.4
## At this distance from the camera it has its own size. Nearer it is smaller and farther it is bigger, within these.
@export_range(0.1, 20.0, 0.1, "suffix:m") var full_at_m := 1.7
@export var sizes := Vector2(0.4, 1.6)
@export_group("Light")
## How much it lights the ground and the walls, from behind the body, how far, and with what colour.
@export_range(0.0, 60.0, 0.5) var lights := 5.0
@export_range(0.5, 40.0, 0.5, "suffix:m") var lights_m := 9.0
@export var tint := Color(1.0, 0.96, 0.9)

## How much it outshines the rest, from 0 to 1.
var glare := 0.0

var _wound: Node3D
var _body: Node3D
var _side := 1.0
var _much := 0.0
var _age := INF
var _turn_in := 0.0
var _wander := Vector2.ZERO
# The game's speed on the last frame.
var _speed := 1.0
var _front := _sheet(preload("hit_burst_front.gdshader"), 3.0, 4)
var _behind := _sheet(preload("hit_burst_behind.gdshader"), 6.0, 3)
var _light := OmniLight3D.new()


func _init() -> void:
	top_level = true
	visible = false
	_light.light_volumetric_fog_energy = 0.5
	for part: Node3D in [_front, _behind, _light]:
		add_child(part)


## `wound` and `body` are nodes that move with it: where it was hit, and its middle (a BoneAttachment3D, for example).
## `way` is where the blow goes, in the world: the jet spits back. `strength` goes from 0, the weakest, to 1.
func strike(wound: Node3D, body: Node3D, way: Vector3, strength := 1.0) -> void:
	var camera := get_viewport().get_camera_3d()
	_side = signf(way.dot(camera.global_basis.x)) if camera != null else 0.0
	_wound = wound
	_body = body
	_much = lerpf(0.65, 1.0, strength)
	_age = 0.0
	_turn_in = 0.0
	_place()
	_draw()


func _process(delta: float) -> void:
	delta = _real(delta)
	if _age > jet_s or not is_instance_valid(_wound) or not is_instance_valid(_body):
		_age = INF
		glare = 0.0
		visible = false
		return
	_age += delta
	_turn_in -= delta
	if _turn_in <= 0.0:
		_turn_in = turns_s * randf_range(0.6, 1.4)
		# Up and back towards where the hit came from.
		_set_both(&"aims", Vector2(-_side * 0.6, 0.8).rotated(randf_range(-0.7, 0.7)).normalized())
		_wander = Vector2.from_angle(randf() * TAU) * wanders_m * randf_range(0.3, 1.0)
	_place()
	_draw()


# Both sheets face the camera and stay upright, so the column goes up even if the camera leans.
func _place() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var at := _wound.global_position
	var out := at.direction_to(eye)
	var right := Vector3.UP.cross(out).normalized()
	var facing := Basis(right, out.cross(right), out)
	var size := Vector3.ONE * clampf(at.distance_to(eye) / full_at_m, sizes.x, sizes.y)
	var on := at + facing * Vector3(_wander.x, _wander.y, 0.0) + out * front_m
	_front.global_transform = Transform3D(facing.scaled(size), on)
	var back := _body.global_position + eye.direction_to(_body.global_position) * behind_m
	_behind.global_transform = Transform3D(facing.scaled(size), back)
	_light.global_position = back


func _draw() -> void:
	visible = true
	var on := 1.0 if _age >= bursts_from else 0.0
	var burst := on * exp(-maxf(_age - bursts_to, 0.0) / fades_s)
	var ends := 1.0 - smoothstep(jet_s * 0.55, jet_s, _age)
	_set_both(&"ball", _much * exp(-pow(_age / 0.045, 2.0)))
	_set_both(&"star", _much * burst)
	_set_both(&"column", _much * on * exp(-maxf(_age - bursts_to, 0.0) / column_fades_s) * ends)
	_set_both(&"jet", smoothstep(0.08, 0.2, _age) * ends)
	_set_both(&"cold", smoothstep(jet_s * 0.35, jet_s, _age))
	# Another drawing on each film frame.
	_set_both(&"seed", floorf(_age * 24.0) * 7.31 + _much * 13.0)
	_light.light_color = tint
	_light.omni_range = lights_m
	_light.light_energy = lights * _much * maxf(burst, 0.12 * ends)
	glare = maxf(burst, 0.85 * ends) if on > 0.0 else 1.0


func _set_both(value: StringName, to: Variant) -> void:
	for sheet: MeshInstance3D in [_front, _behind]:
		(sheet.material_override as ShaderMaterial).set_shader_parameter(value, to)


# The real seconds of this frame. When the hit itself slows the game down, `delta` still comes with the old speed:
# divided by the new one, the whole effect would be over in that frame. With time stopped `delta` is 0 and can't tell.
func _real(delta: float) -> float:
	var speed := maxf(Engine.time_scale, _speed)
	_speed = Engine.time_scale
	return delta / speed if speed > 0.0 else 1.0 / maxf(Engine.get_frames_per_second(), 30.0)


static func _sheet(shader: Shader, size_m: float, priority: int) -> MeshInstance3D:
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size_m
	var look := ShaderMaterial.new()
	look.shader = shader
	look.render_priority = priority
	look.set_shader_parameter(&"size_m", size_m)
	sheet.mesh = quad
	sheet.material_override = look
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sheet
