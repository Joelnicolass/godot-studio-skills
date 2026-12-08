extends SceneTree

# A build script, run once from the command line: it sets the lab's own scripts' properties on
# nodes typed as their engine class, so the strict warnings stay off here.
@warning_ignore_start("untyped_declaration", "unsafe_property_access", "unsafe_method_access", "unsafe_call_argument", "unsafe_cast")

# Builds meadow.tscn from code: the light and the sky, the camera, the ground, the grass and its
# painted maps (grass/meadow_grass_ground.res), the clock, the woods (where each fir stands, from
# SEED) and the forest floor's mask (ground/forest_mask.png); it fits the firs' crowns too.
#   godot --headless --path meadow_lab -s res://tools/build_meadow.gd
# A changed mask is read on the next import: when the woods change, import and run it again.
# Then bake the colour the blades' roots take, with a window (tools/bake_ground_color.gd).
# The scene it writes is the lab's; edit the scene in the editor, or the numbers here and build
# again (the editor's changes are lost then).

const SEED := 20261206
const GROUND_PATH := "res://grass/meadow_grass_ground.res"
# The forest floor round a young fir, per metre of its size: in a meadow the grass grows up to it.
const YOUNG_FLOOR := 0.5
# Firs on the rim, all round the valley.
const RIM_FIRS := 200

var rng := RandomNumberGenerator.new()
var scene_root: Node3D
var ground_node


func _init() -> void:
	rng.seed = SEED
	_build()
	quit()


func _own(node: Node, parent: Node, unique := false) -> Node:
	parent.add_child(node)
	node.owner = scene_root
	if unique:
		node.unique_name_in_owner = true
	return node


# The candles round the clock (its face looks to +z), in the clearing (_paint_grass_maps): two big
# candelabra at its sides, three of three candles round it and single candles in an arc in front.
# None casts a shadow in the scene (about 4 ms at night); the five candelabra are the ones the
# settings panel can turn on (of the clock and the candleholders only). Model, x, z, turn (°), can
# cast.
const CANDLES := [
	["03", -1.05, -0.1, 90.0, true],
	["03", 1.05, -0.1, 90.0, true],
	["02", -1.55, 0.7, 35.0, true],
	["02", 1.55, 0.7, -35.0, true],
	["02", 0.0, -1.4, 0.0, true],
	["01", -1.35, 1.25, 0.0, false],
	["01", -0.8, 1.6, 0.0, false],
	["01", -0.25, 1.8, 0.0, false],
	["01", 0.3, 1.75, 0.0, false],
	["01", 0.85, 1.55, 0.0, false],
	["01", 1.3, 1.2, 0.0, false],
	["01", -0.7, -1.2, 0.0, false],
	["01", 0.75, -1.15, 0.0, false],
]


func _place_candles(parent: Node) -> void:
	var candles := Node3D.new()
	candles.name = "Candles"
	_own(candles, parent)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in CANDLES.size():
		var entry: Array = CANDLES[i]
		var x: float = entry[1]
		var z: float = entry[2]
		var holder := CandleHolder.new()
		holder.name = "CandleHolder%d" % (i + 1)
		var turn := deg_to_rad(entry[3] + rng.randf_range(-8.0, 8.0))
		holder.transform = Transform3D(Basis(Vector3.UP, turn), Vector3(x, _height(x, z), z))
		# Off: the candles' shadows cost about 4 ms at night. The panel turns on the ones marked here.
		holder.shadows = false
		holder.set_meta(&"casts", entry[4])
		# Out of SDFGI: a candle is thinner than its smallest cell and goes dark in it.
		holder.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_own(holder, candles)
		var model: Node3D = (load("res://candles/candleholder_%s.glb" % entry[0]) as PackedScene).instantiate()
		model.name = "Model"
		_own(model, holder)
		# The low mist goes round it (see the mist, further down).
		var stirrer := MistStirrer3D.new()
		stirrer.name = "MistStirrer3D"
		stirrer.effect = load("res://mist/candle_push.tres")
		stirrer.min_speed = 0.0
		_own(stirrer, holder)


func _height(x: float, z: float) -> float:
	return ground_node.height_at(x, z)


func _fit_crowns() -> void:
	for path in ["res://trees/fir_tree_b.glb", "res://trees/fir_tree_c.glb", "res://trees/fir_sapling_a.glb", "res://trees/fir_sapling_b.glb", "res://trees/fir_sapling_c.glb"]:
		var tree: Node = (load(path) as PackedScene).instantiate()
		var fitted := GrassCrown.fit_node(tree)
		var aabb := AABB()
		for mi in tree.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			aabb = aabb.merge(m.transform * m.mesh.get_aabb()) if aabb.has_volume() else m.transform * m.mesh.get_aabb()
			for s in m.mesh.get_surface_count():
				var mat := m.get_active_material(s)
				if GrassCrown.is_crown(mat) and mat.resource_path != "":
					print("  crown ", mat.resource_path, " ", GrassCrown.box_of(mat))
					ResourceSaver.save(mat)
		print(path, " fitted ", fitted, " aabb ", aabb)
		tree.free()


func _build() -> void:
	scene_root = Node3D.new()
	var meadow = scene_root
	scene_root.name = "Meadow"
	scene_root.set_script(load("res://meadow.gd"))

	# --- Light and sky ---
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	# No SSAO: it costs about 6 ms here even at its lowest (it draws the grass once more for its
	# normals), and the grass shades its own roots.
	env.ssao_enabled = false
	# Light bounced on screen at its best (project.godot sets their quality to the top): SSIL adds
	# the light bounced between what is on screen (the grass, the candles' light on the clock); SSR
	# the reflections on the brass, the wax and the wet wood. SDFGI is off: it costs about 20 ms
	# here, and by day its sky light is colder and weaker than the sky's own ambient. The settings
	# panel turns it on, with these values.
	env.sdfgi_enabled = false
	env.sdfgi_use_occlusion = true
	env.sdfgi_read_sky_light = true
	env.sdfgi_cascades = 6
	env.sdfgi_min_cell_size = 0.15
	env.ssil_enabled = true
	env.ssil_radius = 6.0
	env.ssil_intensity = 1.0
	env.ssr_enabled = true
	env.ssr_max_steps = 128
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.2
	# A lens's halo round what is brighter than white (the flames, the sun): tight, as a camera
	# shows it, with no wide veil and no bloom over the whole picture.
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.5
	for level in 7:
		env.set_glow_level(level, [0.5, 0.6, 0.4, 0.0, 0.0, 0.0, 0.0][level])
	# The haze: its colour is the sky's in each direction (aerial perspective 1), so the far ground
	# melts into the horizon at every hour and weather. Thicker in the low ground (height fog).
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.002
	env.fog_aerial_perspective = 1.0
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.1
	env.fog_height = 1.0
	env.fog_height_density = 0.02
	# Most of the haze near the camera is the volumetric fog, lit by the sun more than by the sky:
	# the trees' shadows show in it and it glows round the sun (anisotropy), the shafts a camera
	# sees in a wood. The plain fog above carries the distance past its 64 m.
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.85, 0.85, 0.85)
	env.volumetric_fog_anisotropy = 0.7
	env.volumetric_fog_length = 64.0
	env.volumetric_fog_gi_inject = 0.5
	env.volumetric_fog_ambient_inject = 0.2
	env.volumetric_fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.0
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = env
	_own(world, scene_root)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-30.0), deg_to_rad(160.0), 0.0)), Vector3(0, 20, 0))
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.2
	# No soft edge from the sun's size (light_angular_distance): its search costs about 2 ms over the
	# grass, and shadow_blur already softens the edges as much.
	sun.light_angular_distance = 0.0
	sun.directional_shadow_max_distance = 130.0
	# Two splits: the near one sharp around the clock, the far one for the woods.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.22
	sun.directional_shadow_blend_splits = true
	sun.light_volumetric_fog_energy = 1.0
	_own(sun, scene_root)

	var flash := DirectionalLight3D.new()
	flash.name = "Flash"
	flash.light_color = Color(0.78, 0.84, 1.0)
	flash.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	flash.visible = false
	_own(flash, scene_root)

	var camera = Camera3D.new()
	camera.name = "Camera"
	camera.set_script(load("res://orbit_camera.gd"))
	camera.fov = 36.0
	camera.near = 0.05
	camera.far = 6000.0
	camera.transform = Transform3D(Basis.IDENTITY, Vector3(2.4, 1.6, 6.6))
	var practical := CameraAttributesPractical.new()
	practical.dof_blur_far_enabled = true
	practical.dof_blur_far_distance = 10.0
	practical.dof_blur_far_transition = 20.0
	practical.dof_blur_near_enabled = true
	practical.dof_blur_near_distance = 5.5
	practical.dof_blur_near_transition = 2.4
	practical.dof_blur_amount = 0.025
	camera.attributes = practical

	_own(camera, scene_root, true)
	var wind_particles: Node3D = (load("res://wind/meadow_wind_particles.tscn") as PackedScene).instantiate()
	wind_particles.name = "WindParticles"
	_own(wind_particles, camera, true)
	var near_blades: Node3D = (load("res://wind/near_blades.tscn") as PackedScene).instantiate()
	near_blades.name = "NearBlades"
	_own(near_blades, camera, true)
	var rain = (load("res://wind/rain_particles.tscn") as PackedScene).instantiate()
	rain.name = "RainParticles"
	rain.amount_ratio = 0.0
	_own(rain, camera, true)

	var composer = Node.new()
	composer.name = "SkyComposer"
	composer.set_script(load("res://addons/sky_kit/nodes/sky_composer.gd"))
	# The lab's copy of the kit's volumetric_day: the kit's own recipe is shared by every project.
	var sky_recipe = load("res://sky/meadow_sky.tres")
	if sky_recipe == null:
		push_error("build_meadow: res://sky/meadow_sky.tres is missing; the sky would be the kit's clear_day")
	composer.recipe = sky_recipe
	composer.sun = sun
	composer.camera = camera
	composer.world_environment = world
	composer.wind = Vector2(0.9, -0.44) * 14.0
	# A time-lapse with the day: the clouds drift 6 times as fast and change shape about once in
	# two hours of the day (20 s). At the day's own pace (360 times) they would only flicker.
	composer.time_scale = 6.0
	# The sun moves 1.5° a second: the reflections and the sky's light follow it four times a second
	# (no cost measured against once a second).
	composer.reflections_every = 0.25
	composer.cloud_evolution = 2.0
	_own(composer, scene_root)

	var day = Node.new()
	day.name = "SkyDayCycle"
	day.set_script(load("res://addons/sky_kit/nodes/sky_day_cycle.gd"))
	# No palette: its own copy of the kit's earth.
	day.sun = sun
	day.world_environment = world
	day.hour = 17.1
	day.north = 80.0
	# An hour every 10 s, from the start (Y stops it).
	day.running = true
	day.day_length = 240.0
	_own(day, scene_root, true)

	var weather = Node.new()
	weather.name = "SkyWeather"
	weather.set_script(load("res://addons/sky_kit/nodes/sky_weather.gd"))
	weather.cover = 0.6
	weather.flash_light = flash
	weather.rng_seed = 7
	_own(weather, scene_root, true)

	var shadows = Node.new()
	shadows.name = "SkyCloudShadows"
	shadows.set_script(load("res://addons/sky_kit/nodes/sky_cloud_shadows.gd"))
	shadows.darkness = 0.3
	shadows.camera = camera
	_own(shadows, scene_root)

	var buffer = Node.new()
	buffer.name = "SkyCloudBuffer"
	buffer.set_script(load("res://addons/sky_kit/nodes/sky_cloud_buffer.gd"))
	buffer.camera = camera
	_own(buffer, scene_root)

	# --- Ground ---
	ground_node = StaticBody3D.new()
	ground_node.name = "Ground"
	ground_node.set_script(load("res://ground/meadow_ground.gd"))
	_own(ground_node, scene_root)

	# --- Grass ---
	var grass_ground := GrassGround.new()
	grass_ground.area = Rect2(-100.0, -100.0, 200.0, 200.0)
	grass_ground.texel_size = 2.0
	grass_ground.paint_texel_size = 0.5
	# «Bake ground colour» sees the ground's own layer only (MeadowGround.layers).
	grass_ground.color_layers = 2
	grass_ground.set_heights(grass_ground.area, _height)
	_paint_grass_maps(grass_ground)
	# The colour the blades' roots take is baked from the ground (tools/bake_ground_color.gd, with a
	# window): keep the last bake.
	if ResourceLoader.exists(GROUND_PATH):
		var baked := ResourceLoader.load(GROUND_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as GrassGround
		if baked != null and baked.area == grass_ground.area:
			grass_ground.color_texture = baked.color_texture
	ResourceSaver.save(grass_ground, GROUND_PATH)
	var field := GrassField3D.new()
	field.name = "GrassField3D"
	field.ground = load(GROUND_PATH)
	field.look = load("res://grass/meadow_look.tres")
	field.quality = load("res://grass/meadow_quality.tres")
	field.wind = load("res://grass/meadow_wind.tres")
	field.camera = camera
	_own(field, scene_root, true)

	# --- The clock ---
	var clock: Node3D = (load("res://clock/grandfather_clock.tscn") as PackedScene).instantiate()
	clock.name = "GrandfatherClock"
	clock.transform = Transform3D(Basis.IDENTITY, Vector3(0, _height(0, 0), 0))
	_own(clock, scene_root, true)
	var clear := GrassClear3D.new()
	clear.name = "GrassClear3D"
	clear.radius = 0.4
	clear.soft = 0.35
	_own(clear, clock)

	# --- The candles round the clock ---
	_place_candles(scene_root)

	# --- Low mist over the meadow ---
	# Banks of mist among the grass, round the clock and fading out among the trees, where the haze
	# takes over: every view looks at the clock, so the window stays on it. It moves on its own, not
	# to the grass's beat: a wind of its own, across the grass's, and banks that change shape as they
	# go, broken into wisps. Warm grey, so the candles and the low sun tint it. 512 cells over 48 m:
	# about 9 cm a cell, fine enough for the mist to go round a candleholder's foot. The clock and
	# each candleholder clear it where they stand and leave a wake (a stirrer at each foot, with an
	# effect of the lab's own in mist/), so the mist goes round them instead of through them; with no
	# motion of their own they stir in calm air too.
	var mist := MistField3D.new()
	mist.name = "MistField3D"
	mist.position = Vector3(0.0, _height(0.0, 0.0), 0.0)
	mist.size = Vector2(48.0, 48.0)
	mist.resolution = 512
	mist.steps = 23
	mist.height = 1.2
	mist.density = 0.55
	mist.color = Color(0.75, 0.725, 0.6)
	mist.coverage = 0.5
	mist.bank_size = 20.0
	mist.breakup = 1.0
	mist.evolve = 0.68
	mist.wind = Vector2(0.336, 0.942)
	mist.glow = 0.4
	mist.edge_fade = 10.0
	_own(mist, scene_root, true)
	var stirrer := MistStirrer3D.new()
	stirrer.name = "MistStirrer3D"
	stirrer.effect = load("res://mist/clock_push.tres")
	stirrer.min_speed = 0.0
	_own(stirrer, clock)

	# --- The woods ---
	var woods := Node3D.new()
	woods.name = "Woods"
	_own(woods, scene_root)
	_plant_woods(woods)
	_thin_under_trees(grass_ground)
	ResourceSaver.save(grass_ground, GROUND_PATH)
	# The material reads the forest mask the woods just baked (imported on a second run).
	if ResourceLoader.exists("res://ground/forest_mask.png"):
		ground_node.material = load("res://ground/ground_material.tres")

	# --- Camera target, help ---
	camera.target = clock
	camera.ground = ground_node

	var post = Node.new()
	post.name = "PostStack"
	post.set_script(load("res://addons/post_kit/nodes/post_stack.gd"))
	post.preset = load("res://post/meadow_preset.tres")
	post.look = load("res://post/meadow_look.tres")
	# The shafts follow the sun a little past the edge of the picture.
	post.rays_offscreen_margin = 0.7
	post.camera = camera
	post.sun = sun
	_own(post, scene_root)

	var hud := CanvasLayer.new()
	hud.name = "Hud"
	_own(hud, scene_root)
	var help := Label.new()
	help.name = "Help"
	var settings := LabelSettings.new()
	settings.font_size = 14
	settings.outline_size = 5
	settings.outline_color = Color(0, 0, 0, 0.55)
	help.label_settings = settings
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.offset_left = 18.0
	help.offset_top = -78.0
	help.offset_right = 900.0
	help.offset_bottom = -16.0
	help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	help.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_own(help, hud, true)

	# The settings panel (tuning/), hidden until P.
	var panel := TuningPanel.new()
	panel.name = "TuningPanel"
	panel.layer = 2
	panel.meadow = scene_root
	_own(panel, scene_root)

	var sways: Array[GrassSway] = [load("res://trees/fir_tree_sway.tres"), load("res://trees/fir_sapling_sway.tres")]
	meadow.sways = sways
	var crowns: Array[ShaderMaterial] = []
	for name in ["fir_tree_b_twigs", "fir_tree_c_twigs", "fir_sapling_a_twigs", "fir_sapling_b_twigs", "fir_sapling_c_twigs"]:
		crowns.append(load("res://trees/materials/%s.tres" % name))
	meadow.crown_materials = crowns

	var scene := PackedScene.new()
	var err := scene.pack(scene_root)
	print("pack ", err)
	print("save ", ResourceSaver.save(scene, "res://meadow.tscn"))
	scene_root.free()


func _near(points: Array[Vector2], at: Vector2, distance: float) -> bool:
	for p in points:
		if p.distance_to(at) < distance:
			return true
	return false


func _plant(scene: PackedScene, at: Vector2, size: float, floor_m: float) -> void:
	var y := _height(at.x, at.y)
	# Sink a little on a slope so no tree floats.
	y -= 0.05 * size
	var place := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * size), Vector3(at.x, y, at.y))
	# Keep the line of the far view (+z, up to 48 m) clear: the camera of key 4 stands there.
	if absf(atan2(at.x, at.y)) < deg_to_rad(20.0) and at.length() < 48.0:
		return
	if not planted.has(scene.resource_path):
		planted[scene.resource_path] = [] as Array[Transform3D]
	planted[scene.resource_path].append(place)
	trees_planted.append(Vector3(at.x, at.y, floor_m))


var planted := {}  # model path -> Array[Transform3D]


# One MeadowTrees per model, each with its far version and its card (tools/bake_impostors.gd).
func _make_tree_nodes(woods: Node3D) -> void:
	var names := {
		"res://trees/fir_tree_b.glb": "FirB", "res://trees/fir_tree_c.glb": "FirC",
		"res://trees/fir_sapling_a.glb": "YoungFirA", "res://trees/fir_sapling_b.glb": "YoungFirB",
		"res://trees/fir_sapling_c.glb": "YoungFirC",
	}
	for path in names:
		if not planted.has(path):
			continue
		var node := Node3D.new()
		node.set_script(load("res://trees/meadow_trees.gd"))
		node.name = names[path]
		node.model = load(path)
		node.far_model = load(path.replace(".glb", "_far.glb"))
		node.impostor = load(path.replace(".glb", ".tres").replace("res://trees/", "res://trees/impostors/"))
		var list: Array[Transform3D] = []
		list.assign(planted[path])
		node.trees = list
		# Out of SDFGI: it would take each crown's cards for a solid wall and shut the sky out.
		node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_own(node, woods)
		print("trees ", names[path], " ", list.size())


# Less grass at the foot of each tree, where the forest floor shows.
func _thin_under_trees(grass_ground: GrassGround) -> void:
	var image := (grass_ground.density_texture as ImageTexture).get_image()
	var area := grass_ground.area
	var texel := area.size.x / image.get_width()
	for t in trees_planted:
		var reach := t.z * 0.55
		var lo := ((Vector2(t.x, t.y) - Vector2(reach, reach) - area.position) / texel).floor()
		var hi := ((Vector2(t.x, t.y) + Vector2(reach, reach) - area.position) / texel).ceil()
		for y in range(maxi(int(lo.y), 0), mini(int(hi.y), image.get_height())):
			for x in range(maxi(int(lo.x), 0), mini(int(hi.x), image.get_width())):
				var at := area.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * texel
				var keep := lerpf(0.3, 1.0, smoothstep(reach * 0.25, reach, at.distance_to(Vector2(t.x, t.y))))
				var d := image.get_pixel(x, y).r * keep
				image.set_pixel(x, y, Color(d, d, d))
	grass_ground.density_texture = ImageTexture.create_from_image(image)


var trees_planted: Array[Vector3] = []  # x, z, radius of forest floor


func _plant_woods(woods: Node3D) -> void:
	var firs: Array[PackedScene] = [load("res://trees/fir_tree_b.glb"), load("res://trees/fir_tree_c.glb")]
	var young: Array[PackedScene] = [load("res://trees/fir_sapling_a.glb"), load("res://trees/fir_sapling_b.glb"), load("res://trees/fir_sapling_c.glb")]
	var placed: Array[Vector2] = []
	# Groves: a few dense ones close behind the clock, looser ones farther round.
	var groves: Array[Vector4] = []  # x, z, spread, count
	var tries := 0
	while groves.size() < 13 and tries < 5000:
		tries += 1
		var angle := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(34.0, 112.0)
		var at := Vector2(sin(angle), cos(angle)) * r
		# Fewer straight behind the camera's front view (+z), more behind the clock (-z).
		if at.y > 0.0 and rng.randf() < 0.45:
			continue
		var ok := true
		for g in groves:
			if Vector2(g.x, g.y).distance_to(at) < 26.0:
				ok = false
		if ok:
			var dense := rng.randf() < 0.5
			groves.append(Vector4(at.x, at.y, 7.0 if dense else 13.0, rng.randi_range(6, 11) if dense else rng.randi_range(3, 6)))
	var big := 0
	for g in groves:
		var made := 0
		tries = 0
		while made < int(g.w) and tries < 200:
			tries += 1
			var at := Vector2(g.x, g.y) + Vector2(rng.randfn(0.0, g.z), rng.randfn(0.0, g.z))
			if at.length() < 26.0 or _near(placed, at, 7.5):
				continue
			placed.append(at)
			var size := rng.randf_range(2.2, 3.4)
			_plant(firs[rng.randi() % 2], at, size, 2.2 * size)
			big += 1
			made += 1
	tries = 0
	var lone := 0
	while lone < 7 and tries < 2000:
		tries += 1
		var angle := rng.randf_range(0.0, TAU)
		var at := Vector2(sin(angle), cos(angle)) * rng.randf_range(28.0, 90.0)
		if _near(placed, at, 14.0):
			continue
		placed.append(at)
		var size := rng.randf_range(2.6, 3.4)
		_plant(firs[rng.randi() % 2], at, size, 2.2 * size)
		big += 1
		lone += 1
	# The wood behind the clock (-z): rows deep enough to read as a forest, not a line.
	var back := 0
	tries = 0
	while back < 150 and tries < 20000:
		tries += 1
		var angle := rng.randf_range(-1.35, 1.35)
		var r := rng.randf_range(44.0, 126.0)
		var at := Vector2(sin(angle), -cos(angle)) * r
		if _near(placed, at, 6.5):
			continue
		placed.append(at)
		var size := rng.randf_range(2.0, 3.4)
		_plant(firs[rng.randi() % 2], at, size, 2.0 * size)
		back += 1
	print("backdrop firs ", back)
	# Young firs: under the groves' edges and a few out in the meadow, every size.
	var small := 0
	tries = 0
	while small < 80 and tries < 8000:
		tries += 1
		var at: Vector2
		var roll := rng.randf()
		if roll < 0.35:
			var angle := rng.randf_range(-1.3, 1.3)
			at = Vector2(sin(angle), -cos(angle)) * rng.randf_range(30.0, 110.0)
		elif roll < 0.8:
			var g := groves[rng.randi() % groves.size()]
			var angle := rng.randf_range(0.0, TAU)
			at = Vector2(g.x, g.y) + Vector2(sin(angle), cos(angle)) * rng.randf_range(g.z + 4.0, g.z + 16.0)
		else:
			var angle := rng.randf_range(0.0, TAU)
			at = Vector2(sin(angle), cos(angle)) * rng.randf_range(13.0, 70.0)
		if at.length() < 12.0 or _near(placed, at, 4.0):
			continue
		placed.append(at)
		var size := rng.randf_range(0.8, 2.3)
		_plant(young[rng.randi() % 3], at, size, YOUNG_FLOOR * size)
		small += 1
	print("firs ", big, " young firs ", small, " groves ", groves.size())
	# Near the clock: firs on every side but the cameras' (+z), none straight behind the clock, so
	# the meadow sits inside the woods instead of in front of them.
	var near := 0
	tries = 0
	while near < 16 and tries < 8000:
		tries += 1
		var angle := rng.randf_range(-PI, PI)
		var at := Vector2(sin(angle), cos(angle)) * rng.randf_range(13.0, 30.0)
		if absf(angle) < deg_to_rad(55.0) or (absf(at.x) < 4.5 and at.y < 0.0) or _near(placed, at, 6.5):
			continue
		placed.append(at)
		var size := rng.randf_range(1.6, 2.8)
		_plant(firs[rng.randi() % 2], at, size, 2.0 * size)
		near += 1
	var near_young := 0
	tries = 0
	while near_young < 20 and tries < 8000:
		tries += 1
		var angle := rng.randf_range(-PI, PI)
		var at := Vector2(sin(angle), cos(angle)) * rng.randf_range(8.0, 26.0)
		if absf(angle) < deg_to_rad(45.0) or (absf(at.x) < 3.5 and at.y < 0.0) or _near(placed, at, 3.5):
			continue
		placed.append(at)
		var size := rng.randf_range(0.7, 1.8)
		_plant(young[rng.randi() % 3], at, size, YOUNG_FLOOR * size)
		near_young += 1
	print("near firs ", near, " near young firs ", near_young)
	# The rim all round: a wood on the slopes that close the valley, so the horizon is a treeline in
	# the haze, not a bare hill. They are past 88 m from the clock (no shadow) and drawn with the far
	# model from most views. Planted last, so every other tree keeps its place.
	var rim := 0
	tries = 0
	while rim < RIM_FIRS and tries < 40000:
		tries += 1
		var angle := rng.randf_range(-PI, PI)
		var at := Vector2(sin(angle), cos(angle)) * rng.randf_range(98.0, 126.0)
		if _near(placed, at, 5.5):
			continue
		placed.append(at)
		var size := rng.randf_range(2.2, 3.4)
		_plant(firs[rng.randi() % 2], at, size, 2.0 * size)
		rim += 1
	print("rim firs ", rim)
	_make_tree_nodes(woods)
	_bake_forest_mask()


func _bake_forest_mask() -> void:
	var size := 256
	var area := Rect2(-130.0, -130.0, 260.0, 260.0)
	var image := Image.create(size, size, false, Image.FORMAT_L8)
	var texel := area.size.x / size
	for t in trees_planted:
		var lo := ((Vector2(t.x, t.y) - Vector2(t.z, t.z) - area.position) / texel).floor()
		var hi := ((Vector2(t.x, t.y) + Vector2(t.z, t.z) - area.position) / texel).ceil()
		for y in range(maxi(int(lo.y), 0), mini(int(hi.y), size)):
			for x in range(maxi(int(lo.x), 0), mini(int(hi.x), size)):
				var at := area.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * texel
				var v := 1.0 - smoothstep(t.z * 0.5, t.z, at.distance_to(Vector2(t.x, t.y)))
				if v > image.get_pixel(x, y).r:
					image.set_pixel(x, y, Color(v, v, v))
	print("forest mask ", image.save_png("res://ground/forest_mask.png"))


func _noise(seed_value: int, size_m: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.0 / size_m
	noise.fractal_octaves = 3
	return noise


# The grass's painted maps, made from noises: as the brushes would leave them, and they can paint
# over them in the editor.
func _paint_grass_maps(grass_ground: GrassGround) -> void:
	var area := grass_ground.area
	var size := 200
	var texel := area.size.x / size
	var density := Image.create(size, size, false, Image.FORMAT_L8)
	var height := Image.create(size, size, false, Image.FORMAT_L8)
	var tall := Image.create(size, size, false, Image.FORMAT_L8)
	var dry := Image.create(size, size, false, Image.FORMAT_L8)
	var n_density := _noise(11, 9.0)
	var n_height := _noise(12, 22.0)
	var n_tall := _noise(14, 18.0)
	var n_dry := _noise(15, 26.0)
	for y in size:
		for x in size:
			var at := area.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * texel
			var d := 0.86 + 0.14 * (n_density.get_noise_2dv(at) * 0.5 + 0.5)
			# A clearing round the clock, where the candles stand on the bare ground.
			d *= smoothstep(1.9, 3.0, at.length())
			density.set_pixel(x, y, Color(d, d, d))
			var h := 0.5 * (0.72 + 0.8 * (n_height.get_noise_2dv(at) * 0.5 + 0.5))
			h = lerpf(0.4, h, smoothstep(1.5, 5.0, at.length()))
			height.set_pixel(x, y, Color(h, h, h))
			var t := smoothstep(0.22, 0.5, n_tall.get_noise_2dv(at))
			tall.set_pixel(x, y, Color(t, t, t))
			var k := smoothstep(0.3, 0.6, n_dry.get_noise_2dv(at))
			dry.set_pixel(x, y, Color(k, k, k))
	grass_ground.density_texture = ImageTexture.create_from_image(density)
	grass_ground.size_texture = ImageTexture.create_from_image(height)
	var kinds: Dictionary[StringName, Texture2D] = {
		&"tall": ImageTexture.create_from_image(tall), &"dry": ImageTexture.create_from_image(dry)
	}
	grass_ground.kind_maps = kinds
