extends "res://addons/grass_kit/tests/grass_test.gd"

## GrassKit's wind on props and particles: a GrassSway packs its numbers for the shaders, prepares a
## MultiMesh and writes its materials; the shader's way back to model space holds for any scale; a
## GrassWindTicker moves a wind with no field; the wind particles take their box and how many show from
## their root, each copy on its own.

const SOLID := "res://addons/grass_kit/wind/sway_solid.gdshader"
const LEAVES := "res://addons/grass_kit/wind/sway_leaves.gdshader"
const MOVED: Array[String] = [
	SOLID,
	"res://addons/grass_kit/wind/sway_leaves_body.gdshaderinc",
	"res://addons/grass_kit/field/grass_body.gdshaderinc",
]
const PARTICLES := "res://addons/grass_kit/wind/wind_particles.tscn"


func test_a_sway_packs_its_numbers() -> void:
	var sway := GrassSway.new()
	sway.bend_m = 0.5
	sway.height_m = 3.5
	sway.wobble_m = 0.1
	sway.wobble_hz = 0.4
	var data := sway.custom_data()
	check(
		near(data.r, 0.1) and near(data.g, 0.4) and near(data.b, 0.5) and near(data.a, 3.5),
		"x wobble, y rate, z bend, w height (%s)" % data
	)
	var changes := [0]
	sway.changed.connect(func() -> void: changes[0] += 1)
	sway.bend_m = 0.6
	check(changes[0] == 1, "a change says so (what draws with it can build again)")
	check(GrassSway.new().custom_data() != Color(0, 0, 0, 0), "a new sway is not «no data»: its height is 1 m")


func test_a_sway_prepares_a_multimesh_and_writes_its_materials() -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	GrassSway.prepare(multimesh)
	check(multimesh.use_custom_data and multimesh.use_colors, "custom data, and colours for Compatibility")
	multimesh.instance_count = 2
	var sway := GrassSway.new()
	sway.bend_m = 0.7
	sway.write_to(multimesh, 1)
	# The values live in the RenderingServer: only a run with a display can read them back.
	if DisplayServer.get_name() != "headless":
		check(near(multimesh.get_instance_custom_data(1).b, 0.7), "instance 1 carries the sway")
		check(multimesh.get_instance_color(1) == Color.WHITE, "and a white colour")
	var material := ShaderMaterial.new()
	material.shader = load(SOLID) as Shader
	sway.apply_to(material)
	check(near(float(material.get_shader_parameter(&"sway_bend_m")), 0.7), "a material gets the bend")
	check(near(float(material.get_shader_parameter(&"sway_height_m")), 1.0), "and the rest")
	var listed := ShaderMaterial.new()
	listed.shader = load(SOLID) as Shader
	sway.materials = [listed]
	check(near(float(listed.get_shader_parameter(&"sway_bend_m")), 0.7), "a listed material gets it at once")
	sway.wobble_hz = 1.2
	check(near(float(listed.get_shader_parameter(&"sway_wobble_hz")), 1.2), "and on every change")
	var bare := ShaderMaterial.new()
	sway.apply_to(bare)
	sway.apply_to(null)
	check(true, "a material with no sway shader, or none: nothing breaks")


## The wood and the leaves of a crown are different materials: one place says how their branches move.
func test_a_sway_moves_the_branches_of_all_its_materials() -> void:
	var wood := ShaderMaterial.new()
	wood.shader = load(SOLID) as Shader
	var leaves := ShaderMaterial.new()
	leaves.shader = load(LEAVES) as Shader
	leaves.set_shader_parameter(&"branch_sway", 0.12)
	var sway := GrassSway.new()
	sway.materials = [wood, leaves]
	check(near(float(leaves.get_shader_parameter(&"branch_sway")), 0.12), "untouched, a material keeps its own")
	sway.branch_sway = 0.4
	sway.branch_hz = 0.55
	sway.branch_reach_m = 3.0
	for material: ShaderMaterial in [wood, leaves]:
		check(near(float(material.get_shader_parameter(&"branch_sway")), 0.4), "how far they sway")
		check(near(float(material.get_shader_parameter(&"branch_hz")), 0.55), "their beat")
		check(near(float(material.get_shader_parameter(&"branch_reach_m")), 3.0), "and from where")


## Godot tells the renderer that a mesh moves only when its own vertex() names TIME: without that, TAA and MetalFX
## leave a trail behind the leaves.
func test_every_shader_that_the_wind_moves_says_so() -> void:
	for path in MOVED:
		var code := FileAccess.get_file_as_string(path)
		var body := code.substr(code.find("void vertex() {"))
		body = body.substr(0, body.find("\n}"))
		check("float now = TIME;" in body, "%s names TIME in vertex()" % path.get_file())


## Drawn the plain way no shader names TIME, and its clock is the wind's: the gusts stay in step with the sharp ones.
func test_a_sway_draws_its_materials_sharp_or_plain() -> void:
	var leaves := ShaderMaterial.new()
	leaves.shader = load(LEAVES) as Shader
	var twin := ShaderMaterial.new()
	twin.shader = leaves.shader
	var sway := GrassSway.new()
	sway.bend_m = 0.6
	sway.materials = [leaves, twin]
	check(leaves.shader.resource_path == LEAVES, "sharp unless asked")
	sway.sharp_in_wind = false
	check(leaves.shader.resource_path != LEAVES, "plain: another shader")
	check(leaves.shader == twin.shader, "the same one for the materials that shared theirs")
	check(leaves.shader.code.begins_with("#define TIME grasskit_wind_flow.z"), "with the wind's clock in place of TIME")
	check(not leaves.shader.get_shader_uniform_list().is_empty(), "it compiles, with its uniforms")
	check(near(float(leaves.get_shader_parameter(&"sway_bend_m")), 0.6), "a material keeps its numbers")
	sway.wobble_hz = 1.1
	sway.sharp_in_wind = true
	check(leaves.shader.resource_path == LEAVES and twin.shader == leaves.shader, "and back to its own")


## A shader of the game's own: saved in a file next to what it includes, inside of a scene, or nowhere.
func test_any_shader_with_the_sway_can_be_drawn_plain() -> void:
	const CODE := """shader_type spatial;
#include "%sgrass_sway.gdshaderinc"
void vertex() {
	float now = TIME;
	float gust = 0.0;
	VERTEX = grasskit_sway(VERTEX, COLOR, MODEL_MATRIX, INSTANCE_CUSTOM, gust);
}"""
	const WIND := "res://addons/grass_kit/wind/"
	for path: String in [WIND + "own.gdshader", WIND + "own.tscn::Shader_1", ""]:
		var own := Shader.new()
		own.resource_path = path
		own.code = CODE % ("" if path else WIND)
		var material := ShaderMaterial.new()
		material.shader = own
		var sway := GrassSway.new()
		sway.sharp_in_wind = false
		sway.apply_to(material)
		check(material.shader != own, "'%s': plain" % path)
		check(own.resource_path == path, "it keeps its path")
		check(not material.shader.get_shader_uniform_list().is_empty(), "and the plain one compiles")
		sway.sharp_in_wind = true
		sway.apply_to(material)
		check(material.shader == own, "and back")
	var still := ShaderMaterial.new()
	still.shader = Shader.new()
	still.shader.code = "shader_type spatial;\nvoid fragment() { ALBEDO = vec3(sin(TIME)); }"
	var before := still.shader
	var plain_sway := GrassSway.new()
	plain_sway.sharp_in_wind = false
	plain_sway.apply_to(still)
	check(still.shader == before, "a shader with no sway is left alone")


func test_the_clock_waits_for_a_display() -> void:
	var wind := GrassWind.new()
	wind.tick(0.1)
	check(GrassGlobals.ALL.has(&"grasskit_wind_flow"), "the shaders have where to read the flow")
	if DisplayServer.get_name() == "headless":
		check(GrassClock.time < 0.0 and GrassClock.missed == 0.0, "with no display there is no TIME, and no harm")


## The shader turns a world offset into model space as (M^T d) / scale², per axis: the same as M^-1 d
## for a basis turned and scaled differently on each axis.
func test_the_way_back_to_model_space_holds_for_any_scale() -> void:
	# A node turned and scaled on its own axes: R S (Basis.scaled would scale in the parent's space).
	var basis := Basis(Vector3(0.3, 1.0, -0.2).normalized(), 0.8) * Basis.from_scale(Vector3(1.0, 2.5, 0.6))
	var offset := Vector3(0.4, -0.1, 0.25)
	var scale2 := Vector3(basis.x.length_squared(), basis.y.length_squared(), basis.z.length_squared())
	var shader_way := (basis.transposed() * offset) / scale2
	check(shader_way.is_equal_approx(basis.inverse() * offset), "(M^T d) / s² = M^-1 d (%s)" % shader_way)


func test_a_ticker_moves_a_wind_with_no_field() -> void:
	var wind := GrassWind.new()
	wind.speed = 5.0
	var ticker := GrassWindTicker.new()
	ticker.wind = wind
	root.add_child(ticker)
	var other := GrassWindTicker.new()
	other.wind = wind
	root.add_child(other)
	var before := Engine.get_process_frames()
	for i in 5:
		await tree.process_frame
	var frames := Engine.get_process_frames() - before
	check(wind.time > 0.0 and wind.offset.length() > 0.0, "the wind moved (%.3f s, %s)" % [wind.time, wind.offset])
	check(frames >= 4, "over a few frames (%d)" % frames)
	var fresh := GrassWind.new()
	fresh.tick(0.5)
	var after_first := fresh.time
	fresh.tick(0.5)
	check(after_first > 0.0 and near(fresh.time, after_first), "once a frame, however many tick it")
	var calm := GrassWindTicker.new()
	root.add_child(calm)
	check(calm._get_configuration_warnings().size() == 1, "no wind: the editor says the world is calm")


func test_the_wind_particles_take_their_box_and_amount_from_their_root() -> void:
	var first := (load(PARTICLES) as PackedScene).instantiate() as GrassWindParticles
	var second := (load(PARTICLES) as PackedScene).instantiate() as GrassWindParticles
	root.add_child(first)
	root.add_child(second)
	var names: Array[String] = []
	var ok := true
	for particles in first.emitters():
		names.append(String(particles.name))
		var process := particles.process_material as ShaderMaterial
		ok = ok and not particles.local_coords and process != null
		ok = ok and process.shader.resource_path.ends_with("wind/wind_drift.gdshader")
		ok = ok and particles.gi_mode == GeometryInstance3D.GI_MODE_DISABLED
	check(names == ["Pollen", "Leaves", "Streaks"], "pollen, leaves and streaks (%s)" % [names])
	check(ok, "each in world space, driven by wind_drift.gdshader, out of global illumination")
	first.box_center_m = Vector3(0.0, 1.0, -8.0)
	first.amount_ratio = 0.5
	var applied := true
	for particles in first.emitters():
		var process := particles.process_material as ShaderMaterial
		applied = applied and process.get_shader_parameter(&"box_center_m") == Vector3(0.0, 1.0, -8.0)
		applied = applied and near(particles.amount_ratio, 0.5)
	check(applied, "the box and the amount reach every emitter")
	var other := second.emitters()[0].process_material as ShaderMaterial
	check(
		other.get_shader_parameter(&"box_center_m") == Vector3(0.0, 3.0, -20.0),
		"another copy keeps its own box (each copy has its own materials)"
	)


## A wave is shown in every frame while it runs. A level left halfway stops showing it, and the next one starts without.
func test_a_wave_no_one_shows_ends() -> void:
	check(GrassGlobals.ALL.has(&"grasskit_wave") and GrassGlobals.ALL.has(&"grasskit_wave_shape"), "two more globals")
	var ticker := GrassWindTicker.new()
	ticker.wind = GrassWind.new()
	root.add_child(ticker)
	var until := Time.get_ticks_msec() + 400
	while Time.get_ticks_msec() < until:
		GrassWind.show_wave(Vector3.ZERO, 5.0, 10.0, 1.2)
		await tree.process_frame
	check(near(GrassWind.wave_height, 1.2), "it stays while it is shown")
	await tree.process_frame
	check(near(GrassWind.wave_height, 1.2), "a frame without it does not end it: physics runs at its own pace")
	until = Time.get_ticks_msec() + 400
	while Time.get_ticks_msec() < until:
		await tree.process_frame
	check(GrassWind.wave_height == 0.0, "and it ends on its own once no one does")
	GrassWind.show_wave(Vector3.ZERO, 5.0, 10.0, -2.0, 0.0)
	check(GrassWind.wave_height == 0.0, "less than nothing is nothing")
