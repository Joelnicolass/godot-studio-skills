extends SceneTree

## Window check of SkyKit's weather pieces: the clouds' shadows (SkyCloudShadows' pass, and a floor
## whose own shader includes sky_shadows.gdshaderinc) and lightning (SkyWeather + SkyLightning).
##   godot --path skykit_lab --script res://probe/weather_shadows.gd -- <out_dir>
## Add --rendering-method forward_plus (or mobile). A cloud deck is cast by a stand-in layer, so this
## needs no cloud layer. Saves <shot>_00.00_<renderer>.png and prints numbers for each:
##   SHADOWS pass / include: <how much the floor darkened> <how uneven>; together: <the include and
##   the pass on at once: about the pass alone, not the two added>;
##   BOLT: <the brightest sky pixel near the strike over the one without>
## then WEATHER SHOTS PASS, or WEATHER SHOTS FAIL: <why>.

const SIZE := Vector2i(640, 360)


## Casts a cloud deck and draws nothing: a stand-in for a cloud layer.
class DeckStub:
	extends SkyLayer

	func _sky_deck() -> Array[Vector4]:
		return [Vector4(900.0, 260.0, 0.5, 0.25), Vector4(1.0, 0.0, 0.0, 0.0)]


var _out := ""
var _renderer := ""
var _fails: PackedStringArray = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else "user://weather_shots"
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	_renderer = RenderingServer.get_current_rendering_method()
	_run.call_deferred()


func _run() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_SKY
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	holder.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 150.0, 0.0)
	sun.shadow_enabled = true
	holder.add_child(sun)
	var flash := DirectionalLight3D.new()
	flash.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	holder.add_child(flash)
	var camera := Camera3D.new()
	camera.fov = 70.0
	camera.far = 4000.0
	camera.position = Vector3(0.0, 80.0, 0.0)
	camera.rotation_degrees = Vector3(-40.0, 0.0, 0.0)
	holder.add_child(camera)
	camera.make_current()
	var floor := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(3000.0, 3000.0)
	floor.mesh = plane
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.55, 0.6, 0.5)
	floor.material_override = grey
	holder.add_child(floor)
	for i in 6:
		var box := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(8.0, 20.0, 8.0)
		box.mesh = mesh
		box.position = Vector3(-60.0 + i * 24.0, 10.0, -120.0 - i * 10.0)
		holder.add_child(box)

	var gradient := SkyGradient.new()
	gradient.top = Color(0.2, 0.32, 0.55)
	gradient.horizon = Color(0.6, 0.68, 0.75)
	var lightning := SkyLightning.new()
	var recipe := SkyRecipe.new()
	var layers: Array[SkyLayer] = [gradient, lightning, DeckStub.new()]
	recipe.layers = layers
	var composer := SkyComposer.new()
	composer.recipe = recipe
	composer.sun = sun
	composer.time_scale = 0.0
	holder.add_child(composer)
	var shadows := SkyCloudShadows.new()
	holder.add_child(shadows)
	var weather := SkyWeather.new()
	weather.rng_seed = 3
	weather.running = false
	weather.cover = 0.5
	weather.flash_light = flash
	holder.add_child(weather)

	# The clouds' shadows: off, the pass, a floor shader that includes sky_shadows.gdshaderinc.
	shadows.darkness = 0.0
	var off := await _shot("shadows-off")
	shadows.darkness = 0.6
	var on := await _shot("shadows-pass")
	var by_pass := _measure("pass", off, on)
	# The floor's own shader includes sky_shadows.gdshaderinc; the pass is off.
	shadows.on_everything = false
	var own := ShaderMaterial.new()
	own.shader = _floor_shader()
	floor.material_override = own
	shadows.darkness = 0.0
	var own_off := await _shot("include-off")
	shadows.darkness = 0.6
	var own_on := await _shot("include-on")
	var by_include := _measure("include", own_off, own_on)
	# Both: the include leaves it to the pass, so the floor is about as dark as with the pass alone,
	# not the two added.
	shadows.on_everything = true
	var both := await _shot("include-and-pass")
	var together := _mean_dark(own_off, both)
	print("SHADOWS together: %.4f (pass %.4f, include %.4f)" % [together, by_pass, by_include])
	if together > by_pass + by_include * 0.5:
		_fails.append("the include and the pass darken twice (%.4f)" % together)
	floor.material_override = grey

	# Lightning, seen toward the horizon.
	camera.position = Vector3(0.0, 2.0, 0.0)
	camera.rotation_degrees = Vector3(8.0, 0.0, 0.0)
	weather.storm = 1.0
	weather.time = 1000.0
	await _frames(4)
	var calm := await _shot("bolt-before")
	weather.strike(Vector3(0.15, 0.08, -1.0), 2500.0)
	var bolt := await _shot("bolt")
	var gain := _brightest(bolt) - _brightest(calm)
	print("BOLT %.3f" % gain)
	if gain < 0.15:
		_fails.append("no bolt (%.3f)" % gain)
	if not flash.visible:
		_fails.append("the flash light did not flash")
	if _fails.is_empty():
		print("WEATHER SHOTS PASS")
	else:
		print("WEATHER SHOTS FAIL: %s" % ", ".join(_fails))
	quit()


func _floor_shader() -> Shader:
	var shader := Shader.new()
	shader.code = """shader_type spatial;
#include "res://addons/sky_kit/shaders/sky_shadows.gdshaderinc"
varying vec3 world_position;
void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	ALBEDO = vec3(0.55, 0.6, 0.5);
}
void light() {
	float cloud = LIGHT_IS_DIRECTIONAL ? skykit_cloud_light_at(world_position, LIGHT, INV_VIEW_MATRIX) : 1.0;
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * cloud;
}
"""
	return shader


func _shot(name: String) -> Image:
	await _frames(8)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var file := _out.path_join("%s_00.00_%s.png" % [name, _renderer])
	image.save_png(file)
	print("SKY SHOT %s" % file)
	return image


# How much darker the lower half (the floor) got, and how uneven the darkening is (shadows, not a
# uniform dim).
func _measure(what: String, before: Image, after: Image) -> float:
	var sum := 0.0
	var squares := 0.0
	var count := 0
	for y in range(SIZE.y / 2, SIZE.y, 6):
		for x in range(0, SIZE.x, 6):
			var d := before.get_pixel(x, y).get_luminance() - after.get_pixel(x, y).get_luminance()
			sum += d
			squares += d * d
			count += 1
	var mean := sum / count
	var spread := sqrt(maxf(squares / count - mean * mean, 0.0))
	print("SHADOWS %s: %.4f %.4f" % [what, mean, spread])
	if mean < 0.01 or spread < 0.01:
		_fails.append("%s: no shadows (%.4f, %.4f)" % [what, mean, spread])
	return mean


# How much darker `after` is than `before` over the floor, on average.
func _mean_dark(before: Image, after: Image) -> float:
	var sum := 0.0
	var count := 0
	for y in range(SIZE.y / 2, SIZE.y, 6):
		for x in range(0, SIZE.x, 6):
			sum += before.get_pixel(x, y).get_luminance() - after.get_pixel(x, y).get_luminance()
			count += 1
	return sum / count


func _brightest(image: Image) -> float:
	var best := 0.0
	for y in range(0, SIZE.y / 2, 2):
		for x in range(0, SIZE.x, 2):
			best = maxf(best, image.get_pixel(x, y).get_luminance())
	return best


func _frames(count: int) -> void:
	for i in count:
		await process_frame
