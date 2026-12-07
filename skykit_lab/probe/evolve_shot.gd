extends SceneTree

## Saves frames of SkyKit's clouds as they change shape and as the weather's cover moves them:
##   godot --path skykit_lab [--rendering-method forward_plus] --script res://probe/evolve_shot.gd -- <out_dir>
##       [look ...] (volumetric_day, cumulus, storm, ...: recipes in addons/sky_kit/recipes/; default volumetric_day
##       and cumulus) [--fallback] (2D clouds for the volumetric ones in Compatibility)
## With no wind, from the ground looking up: the same view at 0, 30, 60, 120 and 240 seconds of the sky's time (the
## clouds change shape: each frame differs more from the first), 300 seconds later with cloud_evolution 0 (the same
## as at 240), then at 0 seconds under a SkyWeather's cover 0, 0.25, 0.5, 0.75 and 1 (more of the sky covered each
## time) and with the SkyWeather out of the tree (the same as 0.5). Mesh clouds (SkyCloudPuffs3D) follow the deck.
## Prints EVOLVE <look> ... with the mean difference from the first frame and the share of the sky covered, then
## EVOLVE PASS or EVOLVE FAIL.

const TIMES: Array[float] = [0.0, 30.0, 60.0, 120.0, 240.0]
const COVERS: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]

var _out := ""
var _looks: Array[String] = []
var _fallback := false
var _failed := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg == "--fallback":
			_fallback = true
		elif _out.is_empty():
			_out = arg
		else:
			_looks.append(arg)
	if _out.is_empty():
		print("EVOLVE FAIL: give an output folder after --")
		quit(1)
		return
	if _looks.is_empty():
		_looks = ["volumetric_day", "cumulus"]
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var renderer := RenderingServer.get_current_rendering_method()
	for look in _looks:
		await _shoot(look, renderer)
	print("EVOLVE FAIL" if _failed else "EVOLVE PASS")
	quit(1 if _failed else 0)


func _shoot(look: String, renderer: String) -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	holder.add_child(world)
	var sun := DirectionalLight3D.new()
	holder.add_child(sun)
	var cycle := SkyDayCycle.new()
	cycle.sun = sun
	cycle.running = false
	cycle.hour = 11.0
	holder.add_child(cycle)
	var camera := Camera3D.new()
	camera.fov = 75.0
	camera.far = 200000.0
	camera.position = Vector3(0.0, 2.0, 0.0)
	camera.rotation_degrees = Vector3(28.0, 200.0, 0.0)
	holder.add_child(camera)
	camera.make_current()
	var recipe := (load("res://addons/sky_kit/recipes/%s.tres" % look) as SkyRecipe).duplicate(true) as SkyRecipe
	if _fallback:
		for layer in recipe.layers:
			if layer is SkyVolumetric:
				(layer as SkyVolumetric).on_compatibility = SkyVolumetric.OnCompatibility.FALLBACK
	var composer := SkyComposer.new()
	composer.recipe = recipe
	composer.time_scale = 0.0
	composer.wind = Vector2.ZERO
	holder.add_child(composer)
	var puffs := SkyCloudPuffs3D.new()
	holder.add_child(puffs)
	var weather := SkyWeather.new()
	weather.running = false
	for i in 30:
		await process_frame
	var tag := "%s_%s" % [look, renderer]

	# The clouds change shape.
	var first: Image = null
	var last: Image = null
	var differences: Array[float] = []
	for seconds in TIMES:
		last = await _frame(composer, seconds, "%s_t%03d" % [tag, int(seconds)])
		if first == null:
			first = last
		differences.append(_difference(first, last))
	# Stopped at the last time: the shapes stay as they are, however long it runs.
	composer.cloud_evolution = 0.0
	var still := _difference(last, await _frame(composer, TIMES[-1] + 300.0, "%s_still" % tag))
	composer.cloud_evolution = 1.0
	print(
		(
			"EVOLVE %s changed from the first frame at %s s: %s; 300 s later with no evolution: %.4f"
			% [tag, TIMES, differences.map(func(d: float) -> String: return "%.4f" % d), still]
		)
	)
	_expect(differences[1] > 0.002, "%s: 30 s change the clouds" % tag)
	_expect(differences[3] > differences[1], "%s: 120 s change them more than 30 s" % tag)
	_expect(still < 0.0005, "%s: with cloud_evolution 0 they keep their shape" % tag)

	# The weather's cover moves them.
	holder.add_child(weather)
	var clear: Image = null
	var covered: Array[float] = []
	var cloud: Array[float] = []
	var at_half: Image = null
	for cover in COVERS:
		weather.cover = cover
		var image := await _frame(composer, 0.0, "%s_cover%03d" % [tag, int(cover * 100.0)])
		if clear == null:
			clear = image
		if is_equal_approx(cover, 0.5):
			at_half = image
		covered.append(_covered(clear, image))
		cloud.append(_difference(clear, image))
	holder.remove_child(weather)
	var without := _difference(at_half, await _frame(composer, 0.0, "%s_noweather" % tag))
	print(
		(
			"EVOLVE %s at weather cover %s: sky covered %s, cloud %s; without a SkyWeather vs 0.5: %.4f"
			% [
				tag,
				COVERS,
				covered.map(func(c: float) -> String: return "%.3f" % c),
				cloud.map(func(c: float) -> String: return "%.3f" % c),
				without,
			]
		)
	)
	# Once the sky is all cloud (an overcast deck), more cover only evens it out.
	for i in range(1, covered.size()):
		var full := covered[i - 1] > 0.95
		_expect(
			cloud[i] > cloud[i - 1] or full, "%s: cover %.2f has more cloud than %.2f" % [tag, COVERS[i], COVERS[i - 1]]
		)
		_expect(covered[i] >= covered[i - 1], "%s: and covers as much of the sky at least" % tag)
	_expect(without < 0.0005, "%s: without a SkyWeather the decks are as set (as cover 0.5)" % tag)
	weather.free()
	holder.queue_free()
	await process_frame


func _frame(composer: SkyComposer, seconds: float, name: String) -> Image:
	composer.time = seconds
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.save_png(_out.path_join(name + ".png"))
	return image


# The mean difference of two frames, 0 to 1, over the sky (the upper two thirds).
static func _difference(a: Image, b: Image) -> float:
	var sum := 0.0
	var count := 0
	for y in range(0, a.get_height() * 2 / 3, 4):
		for x in range(0, a.get_width(), 4):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			sum += (absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)) / 3.0
			count += 1
	return sum / maxf(count, 1.0)


# The share of the sky (the upper two thirds) that differs from the clear frame: the clouds.
static func _covered(clear: Image, image: Image) -> float:
	var hit := 0
	var count := 0
	for y in range(0, clear.get_height() * 2 / 3, 4):
		for x in range(0, clear.get_width(), 4):
			var a := clear.get_pixel(x, y)
			var b := image.get_pixel(x, y)
			if (absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)) / 3.0 > 0.03:
				hit += 1
			count += 1
	return float(hit) / maxf(count, 1.0)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed = true
		print("EVOLVE FAIL %s" % what)
