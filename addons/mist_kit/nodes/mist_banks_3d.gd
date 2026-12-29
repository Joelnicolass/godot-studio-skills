@tool
@icon("res://addons/mist_kit/icons/mist_banks_3d.svg")
class_name MistBanks3D
extends Node3D
## Tall mist over a MistField3D's carpet: put one under the field. It is thick at the ground and torn
## higher up into banks and veils, so who stands in it shows in parts (the head, a shoulder) that
## change as the wind carries the mist, instead of fading as one. The window, the ground, the wind, the
## mask and the furrows that bodies open are the field's.
##
## It is written into Godot's volumetric fog, so the lights and their shadows cross it: only in
## Forward+, and with [member Environment.volumetric_fog_enabled] on (its density can be 0). How far
## it is seen is [member Environment.volumetric_fog_length].

const SHADER := preload("res://addons/mist_kit/shaders/mist_banks.gdshader")

## How high the banks climb over the ground, in metres.
@export_range(0.5, 20.0, 0.1, "or_greater", "suffix:m") var height := 2.6:
	set(value):
		height = maxf(value, 0.1)
		update_gizmos()
## How thick they are at the ground: the share of light they take per metre.
@export_range(0.0, 4.0, 0.01, "or_greater") var density := 0.35
## The mist's own colour; the scene's lights light it.
@export var color := Color(0.95, 0.96, 0.98)
## How much of the ground has banks. The rest has a low, thin mist.
@export_range(0.0, 1.0, 0.01) var coverage := 0.6
## How torn the banks are higher up (0: whole).
@export_range(0.0, 1.0, 0.01) var torn := 0.7
## About how big a bank is, in metres.
@export_range(1.0, 200.0, 0.5, "or_greater", "suffix:m") var bank_size := 14.0
## How fast they change shape on their own.
@export_range(0.0, 5.0, 0.01, "or_greater") var evolve := 0.3
## How far around the camera there are none, so that what is near stays sharp. With several cameras
## (a split screen), around the one of the field's own viewport.
@export_range(0.0, 20.0, 0.1, "or_greater", "suffix:m") var clear_near := 2.0

var _volume: FogVolume
var _material: ShaderMaterial
var _evolved := 0.0
var _warned_of_fog := false


func _enter_tree() -> void:
	set_notify_local_transform(Engine.is_editor_hint())
	update_configuration_warnings()


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED:
		update_configuration_warnings()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() and _warned_of_fog != _is_fog_off():
		update_configuration_warnings()
	var field := get_parent() as MistField3D
	var shown := _can_draw() and field != null and field.is_drawing() and field.ground_texture() != null
	if shown != (_volume != null):
		if shown:
			_build()
		else:
			_volume.queue_free()
			_volume = null
	if not shown:
		return
	_evolved += evolve * delta
	var ground := field.patch.ground_range()
	var tall := ground.y - ground.x + height * 2.0 + 0.5
	_volume.size = Vector3(field.size.x, tall, field.size.y)
	_volume.position = Vector3(field.patch.center.x, ground.x - 0.5 + tall * 0.5, field.patch.center.y)
	var camera := get_viewport().get_camera_3d()
	var mask := field.mask if field.mask != null and field.mask.image != null else null
	var masked := mask.area if mask != null else Rect2()
	var values := {
		&"mist_sim": field.sim_texture(),
		&"mist_ground": field.ground_texture(),
		&"shape_texture": field.shape_texture if field.shape_texture != null else MistField3D.NOISE,
		&"local_from_world": Projection(field.global_transform.affine_inverse()),
		&"size": field.size,
		&"center": field.patch.center,
		&"use_mask": 1.0 if mask != null else 0.0,
		&"mist_mask": mask.texture() if mask != null else null,
		&"mask_area": Vector4(masked.position.x, masked.position.y, masked.size.x, masked.size.y),
		&"mask_outside": field.mask_outside,
		&"noise_drift": field.drift(),
		&"edge_fade": field.edge_fade,
		&"eye": field.to_local(camera.global_position) if camera != null else Vector3(0.0, 1e6, 0.0),
		&"clear_near": clear_near,
		&"mist_color": color,
		&"density": density,
		&"height": height,
		&"coverage": coverage,
		&"torn": torn,
		&"bank_size": bank_size,
		&"evolved": _evolved,
	}
	for key: StringName in values:
		_material.set_shader_parameter(key, values[key])


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if not get_parent() is MistField3D:
		out.append("Put it under a MistField3D: the ground, the window and the wind are the field's.")
	if not transform.is_equal_approx(Transform3D.IDENTITY):
		out.append("Leave it where its field is, with no turn or scale.")
	_warned_of_fog = _is_fog_off()
	if not _can_draw():
		out.append("Volumetric fog is only in Forward+: with this renderer there are no banks.")
	elif _warned_of_fog:
		out.append("Turn on the Environment's volumetric fog (its density can be 0): the banks are written into it.")
	return out


func _can_draw() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


# The scene has an Environment, with no volumetric fog. With none at all (a piece of a level, on its own in the editor)
# there is nothing to say.
func _is_fog_off() -> bool:
	if not is_inside_tree():
		return false
	var environment := get_world_3d().environment
	return environment != null and not environment.volumetric_fog_enabled


func _build() -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_volume = FogVolume.new()
	_volume.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	_volume.material = _material
	add_child(_volume, false, INTERNAL_MODE_BACK)
