@tool
@icon("res://addons/sky_kit/icons/sky_cloud_puffs_3d.svg")
class_name SkyCloudPuffs3D
extends Node3D
## Clouds made of puffs: real geometry in the world, so a camera flies through them, they stand in
## front of the mountains and they can cast real shadows. Clouds of a few balls each fill a square
## of [member area] metres (around the camera, or around this node), drawn with one MultiMesh and a
## cheap unshaded shader that runs in every renderer, the web's included.
##
## Where there is cloud comes from the cloud deck (sky_deck.gdshaderinc), the same shape as a
## SkyComposer's sky clouds and the cloud shadows on the ground: a cloud grows as much as the deck
## has cloud over it, from its middle puff out. The wind carries the clouds (skykit_wind) and wraps
## them around the square, so they never run out. The sun, the moon, the day's colours, the storm and
## the lightning light them; [member profile] is their shape and look.
##
## Its [member field] (the core) places the clouds from a RandomNumberGenerator: its own from
## [member rng_seed], or the game's in [member rng]. The square stays level: turning or scaling the
## node changes nothing. In the editor it stays around the node.

## Where the clouds' cover comes from.
enum Cover {
	DECK,  ## The composer's cloud deck: its shape, cover, height and drift. With none, as OWN.
	WEATHER,  ## The cover below as a SkyWeather moves it (0.5 leaves it), with the shape below.
	OWN,  ## The cover and the shape below, whatever the weather.
}

## Over this many puffs the field is heavy for a phone or the web.
const MANY_PUFFS := 20000
const SHADER := preload("res://addons/sky_kit/shaders/sky_cloud_puff.gdshader")
# Warns about one of the kit's own files used as it is in a game's scene.
const KIT_FILES := preload("res://addons/sky_kit/core/sky_kit_files.gd")

# Hands out the seeds of fields left at rng_seed 0 (two fresh generators made in the same
# microsecond would share one).
static var _seeds := RandomNumberGenerator.new()

## The clouds' shape and look. Empty: a cumulus. A profile is a resource: fields that share one
## share its changes.
@export var profile: SkyPuffProfile:
	set(value):
		if profile != null and profile.changed.is_connected(_on_profile_changed):
			profile.changed.disconnect(_on_profile_changed)
		profile = value
		if profile != null:
			profile.changed.connect(_on_profile_changed)
		_on_profile_changed()
## Where the cover comes from: the composer's cloud deck, this node's as the weather moves it, or this
## node's.
@export var cover_from := Cover.DECK:
	set(value):
		cover_from = value
		_look_dirty = true
		update_configuration_warnings()
## How much of the sky is cloud, 0 to 1 (WEATHER and OWN).
@export_range(0.0, 1.0, 0.01) var cover := 0.5:
	set(value):
		cover = value
		_look_dirty = true
## How big the patches of cloud are, in metres (WEATHER and OWN): a few clouds fit in one.
@export_range(1.0, 20000.0, 1.0, "or_greater", "suffix:m") var cloud_size := 900.0:
	set(value):
		cloud_size = value
		_look_dirty = true
## How soft the edge of a patch is (WEATHER and OWN): the clouds there grow smaller.
@export_range(0.0, 1.0, 0.01) var softness := 0.5:
	set(value):
		softness = value
		_look_dirty = true
## How fast the wind carries them (WEATHER and OWN; the deck's own otherwise): 1 as fast as the wind.
@export_range(0.0, 4.0, 0.01, "or_greater") var drift := 1.0:
	set(value):
		drift = value
		_look_dirty = true
## Another layout of the patches (WEATHER and OWN).
@export_range(0.0, 100.0, 0.01, "or_greater") var pattern := 0.0:
	set(value):
		pattern = value
		_look_dirty = true
## The height of the clouds' bases over this node, in metres (WEATHER and OWN; the deck's own
## otherwise).
@export_range(0.0, 20000.0, 1.0, "or_greater", "suffix:m") var height := 350.0
## The side of the square the clouds fill, in metres.
@export_range(10.0, 100000.0, 1.0, "or_greater", "suffix:m") var area := 3000.0:
	set(value):
		area = value
		_build_dirty = true
		_look_dirty = true
## How many clouds are in the square (each has the profile's puffs).
@export_range(1, 4096, 1, "or_greater") var clouds := 100:
	set(value):
		clouds = value
		_build_dirty = true
		update_configuration_warnings()
## The square follows the camera while the game runs, so the clouds never end.
@export var follow_camera := true:
	set(value):
		follow_camera = value
		update_configuration_warnings()
## The clouds cast shadows from the lights that cast them (the sun's).
@export var cast_shadows := false:
	set(value):
		cast_shadows = value
		_set_shadows()
## Another mesh for the puffs (a ball of radius 1 fits). Empty: the kit's (the profile's detail).
@export var mesh: Mesh:
	set(value):
		mesh = value
		_build_dirty = true
## Grows the clouds again: a new mesh or values changed from code show. The same rng_seed grows the
## same clouds; change it for others (a new rng_seed, profile or count grows them again by itself).
@export_tool_button("Regenerate", "Reload") var regenerate_button: Callable = regenerate

@export_group("Fade")
## Closer than this a cloud fades out, so the camera flies through it, in metres.
@export_range(0.0, 1000.0, 0.1, "or_greater", "suffix:m") var fade_near := 40.0:
	set(value):
		fade_near = value
		_look_dirty = true
## How much of the square's edge fades the clouds in and out as they wrap around.
@export_range(0.0, 1.0, 0.01) var fade_edge := 0.2:
	set(value):
		fade_edge = value
		_look_dirty = true

@export_group("Random")
## The seed of the field's own rng: the same seed gives the same clouds, however often they grow
## again. 0: a seed of its own each start. Changing it grows the clouds again; an rng you assigned is
## never touched.
@export var rng_seed := 1:
	set(value):
		rng_seed = value
		if _own_rng:
			_rng = null
			_grown = false
		_build_dirty = true

## Where the field takes its random numbers: its own, from rng_seed, or the game's. The game's gives
## one number when assigned (and at each regenerate()): the clouds grow from it, the same until then.
## Null goes back to its own.
var rng: RandomNumberGenerator:
	get:
		if _rng == null:
			_rng = RandomNumberGenerator.new()
			_rng.seed = rng_seed if rng_seed != 0 else (_seeds.randi() << 32) | _seeds.randi()
		return _rng
	set(value):
		_rng = value
		_own_rng = value == null
		_grown = false
		_build_dirty = true
## Where the clouds and their puffs are (the core).
var field := SkyPuffField.new()

var _rng: RandomNumberGenerator
var _own_rng := true
# The seed the clouds grow from, kept so a rebuild (a new count, area or mesh, the tree again) grows
# the same ones.
var _grow_seed := 0
var _grown := false
var _material := ShaderMaterial.new()
var _multimesh := RID()
var _instance := RID()
var _build_dirty := true
var _look_dirty := true
var _middle := Vector3(INF, INF, INF)
var _had_deck := false
var _cumulus := SkyPuffProfile.cumulus()


func _init() -> void:
	_material.shader = SHADER
	_cumulus.changed.connect(_on_profile_changed)


func _enter_tree() -> void:
	SkyGlobals.declare()
	_multimesh = RenderingServer.multimesh_create()
	_instance = RenderingServer.instance_create()
	RenderingServer.instance_set_base(_instance, _multimesh)
	RenderingServer.instance_set_scenario(_instance, get_world_3d().scenario)
	RenderingServer.instance_geometry_set_material_override(_instance, _material.get_rid())
	RenderingServer.instance_set_visible(_instance, is_visible_in_tree())
	_set_shadows()
	_build_dirty = true
	_look_dirty = true
	_middle = Vector3(INF, INF, INF)


func _exit_tree() -> void:
	if _instance.is_valid():
		RenderingServer.free_rid(_instance)
	if _multimesh.is_valid():
		RenderingServer.free_rid(_multimesh)
	_instance = RID()
	_multimesh = RID()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _instance.is_valid():
		RenderingServer.instance_set_visible(_instance, is_visible_in_tree())


func _process(_delta: float) -> void:
	if not _instance.is_valid():
		return
	if _build_dirty:
		_build()
	if _look_dirty:
		_apply_look()
	_follow()


## Grows the clouds again from the rng: its own starts over from rng_seed (with 0, a new seed), the
## game's gives a new number.
func regenerate() -> void:
	if _own_rng:
		_rng = null
	_grown = false
	_build_dirty = true


## The profile used: [member profile], or a cumulus.
func drawn_profile() -> SkyPuffProfile:
	return profile if profile != null else _cumulus


## The material the clouds are drawn with (a ShaderMaterial with shaders/sky_cloud_puff.gdshader):
## read it, change it to try a value; this node sets its parameters again when its own change.
func material() -> ShaderMaterial:
	return _material


## The middle of the square and the height of the clouds' bases now (x, z the middle, y the base).
func middle() -> Vector3:
	var at := global_position
	if follow_camera and not Engine.is_editor_hint() and is_inside_tree():
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			at = camera.global_position
	var base := global_position.y + height
	if _uses_deck():
		base = (SkyGlobals.value(&"skykit_deck") as Vector4).x
	return Vector3(at.x, base, at.z)


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	var puffs := clouds * maxi(drawn_profile().puffs, 1)
	if puffs > MANY_PUFFS:
		out.append("%d puffs: heavy on the web and on phones. Fewer clouds or puffs." % puffs)
	if cover_from == Cover.DECK and not _uses_deck():
		out.append("No cloud layer of a SkyComposer casts a deck: the clouds take their own cover and shape (as OWN).")
	if follow_camera and is_inside_tree():
		var root := get_tree().edited_scene_root if Engine.is_editor_hint() else get_tree().current_scene
		if root != null and root.find_children("*", "Camera3D", true, false).is_empty():
			out.append("No Camera3D in the scene to follow: the clouds stay around this node.")
	if is_inside_tree() and not global_basis.is_equal_approx(Basis()):
		out.append("Turning or scaling this node changes nothing: the clouds stay level.")
	var kit_file := KIT_FILES.warning(self, profile, "profile")
	if not kit_file.is_empty():
		out.append(kit_file)
	return out


func _uses_deck() -> bool:
	return cover_from == Cover.DECK and (SkyGlobals.value(&"skykit_deck") as Vector4).x > 0.0


func _on_profile_changed() -> void:
	_build_dirty = true
	_look_dirty = true
	if is_inside_tree():
		update_configuration_warnings()


func _build() -> void:
	_build_dirty = false
	var shape := drawn_profile()
	field.size = area
	field.clouds = clouds
	field.profile = shape
	if not _grown:
		_grown = true
		_grow_seed = rng.seed if _own_rng else rng.randi()
	var grow := RandomNumberGenerator.new()
	grow.seed = _grow_seed
	field.build(grow)
	var puff := mesh if mesh != null else SkyPuffField.puff_mesh(shape.detail)
	RenderingServer.multimesh_set_mesh(_multimesh, puff.get_rid())
	var count := field.count()
	RenderingServer.multimesh_allocate_data(_multimesh, count, RenderingServer.MULTIMESH_TRANSFORM_3D, false, true)
	# 12 floats of transform (rows of the basis, each with its origin), then 4 of custom data.
	var buffer := PackedFloat32Array()
	buffer.resize(count * 16)
	for i in count:
		var t := field.puffs[i]
		var c := field.customs[i]
		var o := i * 16
		buffer[o] = t.basis.x.x
		buffer[o + 1] = t.basis.y.x
		buffer[o + 2] = t.basis.z.x
		buffer[o + 3] = t.origin.x
		buffer[o + 4] = t.basis.x.y
		buffer[o + 5] = t.basis.y.y
		buffer[o + 6] = t.basis.z.y
		buffer[o + 7] = t.origin.y
		buffer[o + 8] = t.basis.x.z
		buffer[o + 9] = t.basis.y.z
		buffer[o + 10] = t.basis.z.z
		buffer[o + 11] = t.origin.z
		buffer[o + 12] = c.r
		buffer[o + 13] = c.g
		buffer[o + 14] = c.b
		buffer[o + 15] = c.a
	RenderingServer.multimesh_set_buffer(_multimesh, buffer)
	_middle = Vector3(INF, INF, INF)
	update_configuration_warnings()


func _apply_look() -> void:
	_look_dirty = false
	var shape := drawn_profile()
	var m := _material
	m.set_shader_parameter(&"area_size", area)
	m.set_shader_parameter(&"cover_from", int(cover_from))
	m.set_shader_parameter(&"cover", cover)
	m.set_shader_parameter(&"cloud_size", cloud_size)
	m.set_shader_parameter(&"softness", softness)
	m.set_shader_parameter(&"drift", drift)
	m.set_shader_parameter(&"pattern", pattern)
	m.set_shader_parameter(&"thickness", shape.height)
	m.set_shader_parameter(&"cloud_width", shape.width)
	m.set_shader_parameter(&"merge", shape.merge)
	m.set_shader_parameter(&"lumpiness", shape.lumpiness)
	m.set_shader_parameter(&"flat_base", shape.flat_base)
	m.set_shader_parameter(&"style", int(shape.style))
	m.set_shader_parameter(&"color", shape.color)
	m.set_shader_parameter(&"shade", shape.shade)
	m.set_shader_parameter(&"ambient", shape.ambient)
	m.set_shader_parameter(&"base_light", shape.base_light)
	m.set_shader_parameter(&"bands", shape.bands)
	m.set_shader_parameter(&"rim", shape.rim)
	m.set_shader_parameter(&"storm_darkness", shape.storm_darkness)
	m.set_shader_parameter(&"pixel_size", shape.pixel_size)
	m.set_shader_parameter(&"fade_near", fade_near)
	m.set_shader_parameter(&"fade_edge", fade_edge)


# Every frame: the square's middle (the camera may move) and the box the renderer culls with.
func _follow() -> void:
	var now := middle()
	var has_deck := _uses_deck()
	if has_deck != _had_deck:
		_had_deck = has_deck
		update_configuration_warnings()
	if now.is_equal_approx(_middle):
		return
	_middle = now
	_material.set_shader_parameter(&"area_middle", now)
	var shape := drawn_profile()
	var reach := area * 0.5 + shape.width
	var top := shape.height * 1.25 + shape.puff_size * 2.5
	var low := shape.puff_size * 2.0
	var box := AABB(Vector3(now.x - reach, now.y - low, now.z - reach), Vector3(reach * 2.0, top + low, reach * 2.0))
	RenderingServer.instance_set_custom_aabb(_instance, box)


func _set_shadows() -> void:
	if not _instance.is_valid():
		return
	var setting := RenderingServer.SHADOW_CASTING_SETTING_OFF
	if cast_shadows:
		setting = RenderingServer.SHADOW_CASTING_SETTING_ON
	RenderingServer.instance_geometry_set_cast_shadows_setting(_instance, setting)
