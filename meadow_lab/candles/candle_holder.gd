@tool
class_name CandleHolder
extends Node3D

## A brass candleholder with its candles lit. Put a candleholder model under it (candles/*.glb,
## from export_assets.py's candles job): each of the model's Flame_ markers gets a flame
## (candle_flame.gdshader), and the holder one warm light at the middle of its flames that lights
## as flames do: it fades with the square of the distance, its shadows are as soft as its flames are
## spread, and it trembles with them, so the shadows round it tremble too. One pulse beats in the
## light and in the flames: a slow breath, a small quicker stir, now and then a dip, and a draught
## through the place that dips every holder's light at once; all of it more in the wind.
## Sparks rise off the flames and the wind takes them (candle_spark.gdshader). The flames, the light
## and the sparks are made when it enters the tree (in the editor too) and are never saved in the
## scene.

const FLAME_SHADER := preload("res://candles/candle_flame.gdshader")
const SPARK_SHADER := preload("res://candles/candle_spark.gdshader")
## The flame's card is this much as wide as the flame is tall (room for the flame to ripple).
const FLAME_WIDTH := 0.7
## The Flame_ markers' scale is the height of the flame of the model's candle (from the .blend);
## the lab's flames are this much taller, as a candle burns in the open.
const FLAME_GROWTH := 1.6

## How many times brighter than white the flames' core is (glow and glare catch it).
@export_range(0.0, 40.0, 0.1) var flame_brightness := 5.0:
	set(value):
		flame_brightness = value
		if _material != null:
			_material.set_shader_parameter(&"brightness", value)
## The light of one flame at a metre; the holder's light is this times the square root of its
## flames.
@export_range(0.0, 16.0, 0.01, "or_greater") var light_energy := 0.6:
	set(value):
		light_energy = value
		_light_now()
@export var light_color := Color(1.0, 0.6, 0.3):
	set(value):
		light_color = value
		_light_now()
## Where the light ends. It fades with the square of the distance long before, as a flame's does:
## this only saves the pixels past it.
@export_range(0.5, 20.0, 0.1, "suffix:m") var light_range := 6.0:
	set(value):
		light_range = value
		_light_now()
## Its light casts shadows: six shadow passes of what is on shadow_layer within light_range, and
## six of the model alone for its soft light (the arms on the stem, a candle on the next).
@export var shadows := false:
	set(value):
		shadows = value
		_light_now()
## How the model and its flames take part in global illumination (GeometryInstance3D's gi_mode).
## Static: SDFGI and baked GI build their light with them; a candle is thinner than SDFGI's
## smallest cell and goes dark in it. Disabled: they are left out of it and still lit by it.
@export var gi_mode := GeometryInstance3D.GI_MODE_STATIC:
	set(value):
		gi_mode = value
		_gi_now()
## The render layer (1 to 20) of what casts the light's shadows, besides the candleholders: put on it
## what should (the meadow puts the clock). The rest, the ground and the woods, casts no candle
## shadow: at a candle's scale it would not show, and drawing it six times is what costs.
@export_range(1, 20) var shadow_layer := 3:
	set(value):
		shadow_layer = value
		_light_now()
## The render layer (1 to 20) the holder moves its model to. Its light leaves the model out: a flame
## a few centimetres from the wax would burn it white, as the light falls with the square of the
## distance. A soft light of its own lights the wax and the brass instead, brightest by the flames.
@export_range(1, 20) var model_layer := 4:
	set(value):
		model_layer = value
		_light_now()
## How warm the wax glows in the dark: the flames' light through the wax and back off the lit ground,
## which nothing else draws. It is the emission of the model's materials that have one (wax.tres,
## and the candles of a brass atlas, brass_0N_glow), at light_scale; they are shared by every
## holder of a model, so the last holder to change sets it.
@export_range(0.0, 2.0, 0.01) var wax_glow := 0.3:
	set(value):
		wax_glow = value
		_light_now()
## How much the light and the flames flare and dip together (0 steady; 1 a tenth up and down, dips
## to two thirds, a candle in a draught).
@export_range(0.0, 2.0, 0.01) var flicker := 1.0
## Sparks off each flame, at most, at a time (0: none).
@export_range(0, 8) var sparks_per_flame := 1:
	set(value):
		sparks_per_flame = value
		if _sparks != null:
			_sparks.amount = maxi(1, value * _flames)
			_sparks.emitting = value > 0
## How far the light wanders round the middle of its flames as they flutter, in metres: the
## shadows round it tremble with it (0 still).
@export_range(0.0, 0.05, 0.001, "suffix:m") var tremble_m := 0.012
## Scales the light, not the flames (the meadow lowers it in daylight, where a candle lights
## nothing); 0 turns it off.
var light_scale := 1.0:
	set(value):
		if value == light_scale:
			return
		light_scale = value
		_light_now()
## The wind the flames lean with on the ground plane (x, z), its length the wind's strength; the
## light leans with them. The meadow sets it each frame from the grass's wind.
var wind := Vector2.ZERO

var _material: ShaderMaterial
var _light: OmniLight3D
# The soft light that lights the holder's own model (model_layer).
var _near: OmniLight3D
var _sparks: GPUParticles3D
var _spark_process: ParticleProcessMaterial
var _noise := FastNoiseLite.new()
# The draught every holder shares.
static var _draught: FastNoiseLite
# The model's materials that glow (wax_glow).
var _glowing: Array[BaseMaterial3D] = []
var _flames := 0
var _seed := 0.0
# The middle of the flames, the light's rest, and how tall they are on average.
var _middle := Vector3.ZERO
var _flame_height := 0.0
# How far the flames are spread round their middle: the light's size, which softens its shadows.
var _spread := 0.0


func _ready() -> void:
	_seed = fposmod(global_position.x * 12.9898 + global_position.z * 78.233, 100.0)
	_noise.seed = int(_seed * 1000.0)
	_noise.frequency = 1.0
	if _draught == null:
		_draught = FastNoiseLite.new()
		_draught.seed = 7
		_draught.frequency = 1.0
	_material = ShaderMaterial.new()
	_material.shader = FLAME_SHADER
	_material.set_shader_parameter(&"brightness", flame_brightness)
	var card := QuadMesh.new()
	card.size = Vector2(1.0, 1.0)
	card.center_offset = Vector3(0.0, 0.5, 0.0)
	card.material = _material
	var flames: Array[Vector3] = []
	for marker in find_children("Flame_*", "Node3D", true, false):
		var local := global_transform.affine_inverse() * (marker as Node3D).global_transform
		var at := local.origin
		var height := local.basis.get_scale().y * FLAME_GROWTH
		var flame := MeshInstance3D.new()
		flame.mesh = card
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The card turns to the camera in the shader: keep it drawn from every side.
		flame.extra_cull_margin = height
		flame.transform = Transform3D(Basis.from_scale(Vector3(height * FLAME_WIDTH, height, 1.0)), at)
		add_child(flame, false, Node.INTERNAL_MODE_BACK)
		flames.append(at + Vector3(0.0, height * 0.4, 0.0))
		_flame_height += height
	_flames = flames.size()
	_gi_now()
	if _flames == 0:
		return
	for shape in find_children("*", "GeometryInstance3D", true, false):
		(shape as GeometryInstance3D).layers = 1 << (model_layer - 1)
		var mesh := shape as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(i) as BaseMaterial3D
			if material != null and material.emission_enabled and not _glowing.has(material):
				_glowing.append(material)
	for at in flames:
		_middle += at / _flames
	_flame_height /= _flames
	for at in flames:
		_spread = maxf(_spread, Vector2(at.x - _middle.x, at.z - _middle.z).length())
	_spread += _flame_height * FLAME_WIDTH * 0.5
	_light = OmniLight3D.new()
	_light.position = _middle
	# A flame's light falls with the square of the distance.
	_light.omni_attenuation = 2.0
	_light.light_specular = 0.6
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 40.0
	_light.distance_fade_length = 10.0
	add_child(_light, false, Node.INTERNAL_MODE_BACK)
	_near = OmniLight3D.new()
	_near.position = _middle
	# Gentle, so the wax by the wick is brighter than at the foot, never white.
	_near.omni_attenuation = 0.5
	_near.light_specular = 1.0
	_near.distance_fade_enabled = true
	_near.distance_fade_begin = 40.0
	_near.distance_fade_length = 10.0
	add_child(_near, false, Node.INTERNAL_MODE_BACK)
	_light_now()
	_make_sparks()


func _process(_delta: float) -> void:
	if _light == null:
		return
	var t := Time.get_ticks_msec() / 1000.0 + _seed
	var blowing := clampf(wind.length(), 0.0, 2.0)
	var pulse := _pulse(t, blowing)
	_material.set_shader_parameter(&"pulse", pulse)
	if _spark_process != null:
		# The sparks rise from the heat and the wind takes them.
		_spark_process.gravity = Vector3(wind.x * 0.9, 0.3, wind.y * 0.9)
	if not _light.visible:
		return
	_light.light_energy = _energy() * pulse
	_near.light_energy = _near_energy() * pulse
	# The flames flutter and lean with the wind (candle_flame.gdshader): the light goes with them.
	var wander := Vector3(_noise.get_noise_1d(t * 2.0 + 500.0), _noise.get_noise_1d(t * 2.7 + 700.0),
			_noise.get_noise_1d(t * 2.3 + 900.0)) * (1.0 + 0.5 * blowing)
	var lean := Vector3(wind.x, 0.0, wind.y) * _flame_height * 0.25
	_light.position = _middle + global_basis.inverse() * (lean + wander * tremble_m)
	_near.position = _light.position


## The beat of the light and of the flames at `t` seconds: 1 at rest. A slow breath, a small quicker
## stir, now and then a dip as air pulls at the wick, and the draught every holder shares; the wind
## makes them stronger. It rises little and falls more, as a flame does.
func _pulse(t: float, blowing: float) -> float:
	var breath := _noise.get_noise_1d(t * 0.9 + 100.0)
	var stir := _noise.get_noise_1d(t * 3.5 + 200.0)
	var dip := smoothstep(0.2, 0.55, _noise.get_noise_1d(t * 0.45 + 300.0))
	var draught := smoothstep(0.15, 0.55, _draught.get_noise_1d(Time.get_ticks_msec() / 1000.0 * 0.25))
	var beat := 0.16 * breath * (1.0 + 0.5 * blowing) + 0.04 * stir * (1.0 + blowing)
	beat -= 0.2 * dip * (0.6 + 0.4 * blowing) + 0.15 * draught * (0.5 + 0.5 * blowing)
	return clampf(1.0 + flicker * beat, 0.6, 1.12)


func _make_sparks() -> void:
	_spark_process = ParticleProcessMaterial.new()
	_spark_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_spark_process.emission_box_extents = Vector3(_spread, 0.005, _spread)
	_spark_process.direction = Vector3.UP
	_spark_process.spread = 20.0
	_spark_process.initial_velocity_min = 0.1
	_spark_process.initial_velocity_max = 0.35
	_spark_process.gravity = Vector3(0.0, 0.3, 0.0)
	_spark_process.damping_min = 0.2
	_spark_process.damping_max = 0.5
	_spark_process.scale_min = 0.4
	_spark_process.scale_max = 1.0
	_spark_process.turbulence_enabled = true
	_spark_process.turbulence_noise_strength = 1.0
	_spark_process.turbulence_noise_scale = 1.5
	_spark_process.turbulence_influence_min = 0.05
	_spark_process.turbulence_influence_max = 0.2
	# Yellow off the flame, then orange and red as it cools, and out.
	var cooling := Gradient.new()
	cooling.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
	cooling.colors = PackedColorArray([Color(1.0, 0.85, 0.45, 1.0), Color(1.0, 0.45, 0.1, 0.9),
			Color(0.8, 0.15, 0.02, 0.5), Color(0.5, 0.05, 0.0, 0.0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = cooling
	_spark_process.color_ramp = ramp
	var material := ShaderMaterial.new()
	material.shader = SPARK_SHADER
	var speck := QuadMesh.new()
	speck.size = Vector2(0.006, 0.006)
	speck.material = material
	_sparks = GPUParticles3D.new()
	_sparks.process_material = _spark_process
	_sparks.draw_pass_1 = speck
	_sparks.amount = maxi(1, sparks_per_flame * _flames)
	_sparks.emitting = sparks_per_flame > 0
	_sparks.lifetime = 2.5
	_sparks.randomness = 0.6
	_sparks.local_coords = false
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sparks.visibility_aabb = AABB(Vector3(-3.0, -0.5, -3.0), Vector3(6.0, 4.0, 6.0))
	_sparks.position = _middle + Vector3(0.0, _flame_height * 0.5, 0.0)
	add_child(_sparks, false, Node.INTERNAL_MODE_BACK)


# The model's shapes and the flames take gi_mode.
func _gi_now() -> void:
	if not is_inside_tree():
		return
	var shapes := find_children("*", "GeometryInstance3D", true, false)
	for child in get_children(true):
		if child is GeometryInstance3D:
			shapes.append(child)
	for shape in shapes:
		(shape as GeometryInstance3D).gi_mode = gi_mode


func _energy() -> float:
	return light_energy * sqrt(float(_flames)) * light_scale


func _near_energy() -> float:
	return light_energy * 3.0 * light_scale


func _light_now() -> void:
	if _light == null:
		return
	_light.light_color = light_color
	_light.light_energy = _energy()
	_light.visible = light_scale > 0.0
	_light.omni_range = light_range
	_light.shadow_enabled = shadows
	_light.light_cull_mask = 0xFFFFF & ~(1 << (model_layer - 1))
	_light.shadow_caster_mask = (1 << (shadow_layer - 1)) | (1 << (model_layer - 1))
	_near.light_color = light_color
	_near.light_energy = _near_energy()
	_near.visible = _light.visible
	_near.omni_range = _spread + 0.4
	_near.light_cull_mask = 1 << (model_layer - 1)
	_near.shadow_enabled = shadows
	_near.shadow_caster_mask = 1 << (model_layer - 1)
	# Sharp: from among the flames, a candle's shadow on the next is crisp.
	_near.light_size = 0.01
	for material in _glowing:
		material.emission_energy_multiplier = wax_glow * light_scale
	# Soft shadows, as the flames are spread (a candelabrum's are wider than a candle's), yet sharp
	# enough to show the arms and the candles.
	_light.light_size = maxf(_spread, 0.02)
	_light.shadow_blur = 1.0
