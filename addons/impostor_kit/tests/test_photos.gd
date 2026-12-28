extends "res://addons/impostor_kit/tests/impostor_test.gd"

## With a window: how much the photos look like the models. The numbers are the mean difference of each color, from 0 to
## 255, over the pixels that the model or its photos cover.

const PX := 256
const AWAY_M := 20.0

var _view: SubViewport
var _eye: Camera3D


func test_they_look_like_the_models() -> void:
	if is_blind():
		return
	var photos := await _photos_of([_still_tree(), TOYS.house()])
	for case: Array in [[_still_tree(), "Tree1", 25.0], [TOYS.house(), "House", 9.0]]:
		_stage()
		var real: Node3D = case[0]
		var fake := _impostor(photos, case[1])
		_view.add_child(real)
		# From between the photos: 24 sides are 15 degrees apart, and 4 heights 20.
		for from: Vector2 in [Vector2(8.0, 10.0), Vector2(98.0, 28.0), Vector2(217.0, 50.0)]:
			_look(from)
			var seen: Array[Image] = []
			for who in 3:
				real.visible = who == 0
				fake.visible = who == 1
				seen.append(await _shot())
			var apart := _difference(seen[0], seen[1], seen[2])
			print("  %s from %s: %.1f of 255, covers %.2f" % [case[1], from, apart.x, apart.y])
			check(apart.x < case[2], "%s from %s: %.1f is too different" % [case[1], from, apart.x])
			check(absf(apart.y - 1.0) < 0.06, "%s from %s covers %.2f of the model" % [case[1], from, apart.y])
		_view.free()


func test_nothing_jumps() -> void:
	if is_blind():
		return
	var photos := await _photos_of([_still_tree()])
	_stage()
	var real := _still_tree()
	var fake := _impostor(photos, "Tree1")
	_view.add_child(real)
	var biggest: Array[float] = []
	for who in 2:
		real.visible = who == 0
		fake.visible = who == 1
		var last: Image = null
		var most := 0.0
		for i in 60:
			_look(Vector2(i * 0.5, 5.0 + i * 0.5))
			var now := await _shot(4 if i == 0 else 1)
			if last != null:
				most = maxf(most, now.compute_image_metrics(last, false)["mean"])
			last = now
		biggest.append(most)
	print("  between two frames: model %.2f, photos %.2f" % biggest)
	check(biggest[1] < biggest[0] * 1.6, "the photos jump %.2f and the model %.2f" % [biggest[1], biggest[0]])
	_view.free()


func test_the_model_leaves_no_holes() -> void:
	if is_blind():
		return
	var photos := await _photos_of([_still_tree(), TOYS.house()])
	photos.from_m = AWAY_M
	photos.fade_m = 8.0
	for name: String in ["Tree1", "House"]:
		_stage()
		var plain := _still_tree() if name == "Tree1" else TOYS.house()
		var real := _still_tree() if name == "Tree1" else TOYS.house()
		_view.add_child(plain)
		_view.add_child(real)
		var fake := _impostor(photos, name)
		fake.real_model = real
		photos.hide_far(real)
		for away: float in [15.0, 18.0, 20.0, 22.0]:
			_look(Vector2(35.0, 12.0), away)
			var seen: Array[Image] = []
			for who in 3:
				plain.visible = who == 0
				real.visible = who == 1
				fake.visible = who == 1
				seen.append(await _shot())
			var apart := _difference(seen[0], seen[1], seen[2])
			check(absf(apart.y - 1.0) < 0.05, "%s at %d m covers %.2f" % [name, away, apart.y])
			if away < 16.0:
				check(apart.x < 1.5, "%s from close up is only the model, with its shadow: %.1f" % [name, apart.x])
		_view.free()


## With FSR or MetalFX in the project, a viewport that does not say otherwise has a solid background.
func test_the_scaling_of_the_project_does_not_get_in() -> void:
	if is_blind():
		return
	var settings := {
		"rendering/scaling_3d/mode": Viewport.SCALING_3D_MODE_FSR2,
		# This one wins in the system it names.
		"rendering/scaling_3d/mode." + OS.get_name().to_lower(): Viewport.SCALING_3D_MODE_FSR2,
		"rendering/scaling_3d/scale": 0.5,
		"rendering/anti_aliasing/quality/use_taa": true,
	}
	var before := {}
	for setting: String in settings:
		before[setting] = ProjectSettings.get_setting(setting) if ProjectSettings.has_setting(setting) else null
		ProjectSettings.set_setting(setting, settings[setting])
	var photos := await _photos_of([TOYS.house()])
	for setting: String in before:
		ProjectSettings.set_setting(setting, before[setting])
	var color: Image = photos.get("_color").get_layer_data(0)
	color.clear_mipmaps()
	check(ImpostorStudio.problem_with(color, photos.plan_photos()).is_empty(), "around the house there is nothing")
	color.fill(Color.WHITE)
	check(ImpostorStudio.problem_with(color, photos.plan_photos()).contains("nothing empty"), "a solid one is noticed")
	color.fill(Color.TRANSPARENT)
	check(
		ImpostorStudio.problem_with(color, photos.plan_photos()).contains("is empty"), "and so is one without a model"
	)


## A triangle without a tangent, or a normal of length zero, must not spread to the rest of the sheet.
func test_a_broken_normal_stays_where_it_is() -> void:
	if is_blind():
		return
	var model := Node3D.new()
	model.name = "Broken"
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = """shader_type spatial;
void fragment() {
	ALBEDO = vec3(0.5);
	if (UV.x < 0.3) {
		NORMAL = normalize(NORMAL * floor(UV.x));
	}
}"""
	ball.mesh.surface_set_material(0, material)
	model.add_child(ball)
	var photos := await _photos_of([model])
	var color: Image = photos.get("_color").get_layer_data(0)
	var shape: Image = photos.get("_shape").get_layer_data(0)
	var lost := 0
	for y in range(0, color.get_height(), 7):
		for x in range(0, color.get_width(), 7):
			var normal := shape.get_pixel(x, y)
			var length := Vector3(normal.r * 2.0 - 1.0, normal.g * 2.0 - 1.0, normal.b * 2.0 - 1.0).length()
			if color.get_pixel(x, y).a > 0.9 and absf(length - 1.0) > 0.2:
				lost += 1
	check(lost == 0, "%d pixels have no normal" % lost)


## Somebody else can draw in the middle of a frame, and cannot get into the photos.
func test_a_busy_game_does_not_spoil_them() -> void:
	if is_blind():
		return
	var draw := func() -> void: RenderingServer.force_draw(false)
	tree.process_frame.connect(draw)
	var photos := await _photos_of([TOYS.house()])
	tree.process_frame.disconnect(draw)
	var color: Image = photos.get("_color").get_layer_data(0)
	color.clear_mipmaps()
	var problem := ImpostorStudio.problem_with(color, photos.plan_photos())
	check(problem.is_empty(), "the photos are good: %s" % problem)


func test_a_set_is_saved_with_its_photos() -> void:
	if is_blind():
		return
	var path := "user://impostor_kit_test.res"
	check(ResourceSaver.save(await _photos_of([TOYS.house()]), path) == OK, "it is saved")
	var again: ImpostorSet = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	check(again.find_model("House") == 0, "and it knows what it has")
	check(again.material.get_shader_parameter(&"impostor_color") is TextureLayered, "photos and all")
	DirAccess.remove_absolute(path)


# Without wind, or two pictures of the same tree would not be the same.
func _still_tree() -> Node3D:
	var model := TOYS.tree()
	var leaves: MeshInstance3D = model.get_child(1)
	leaves.mesh.surface_get_material(0).set_shader_parameter(&"sway_m", 0.0)
	return model


func _photos_of(models: Array[Node3D]) -> ImpostorSet:
	var photos := ImpostorSet.new()
	photos.from_m = 1.0
	photos.fade_m = 0.1
	check(await photos.take_photos_of(models) == OK, "the photos are taken")
	for model in models:
		model.free()
	return photos


func _stage() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(PX, PX)
	_view.own_world_3d = true
	_view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	_view.scaling_3d_scale = 1.0
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var around := WorldEnvironment.new()
	around.environment = Environment.new()
	around.environment.background_mode = Environment.BG_COLOR
	around.environment.background_color = Color(0.55, 0.65, 0.75)
	around.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	around.environment.ambient_light_color = Color(0.6, 0.7, 0.9)
	around.environment.ambient_light_energy = 0.5
	_view.add_child(around)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45.0, 40.0, 0.0)
	sun.shadow_enabled = true
	_view.add_child(sun)
	_eye = Camera3D.new()
	_eye.fov = 32.0
	_view.add_child(_eye)
	tree.root.add_child(_view)


func _impostor(photos: ImpostorSet, model: String) -> Impostor3D:
	var fake := Impostor3D.new()
	fake.photos = photos
	fake.model = model
	_view.add_child(fake)
	return fake


func _look(from_deg: Vector2, away := AWAY_M) -> void:
	var side := deg_to_rad(from_deg.x)
	var height := deg_to_rad(from_deg.y)
	var way := Vector3(sin(side) * cos(height), sin(height), cos(side) * cos(height))
	_eye.position = Vector3(0.0, 2.7, 0.0) + way * away
	_eye.look_at(Vector3(0.0, 2.7, 0.0))


# Draws even if the window is hidden.
func _shot(frames := 4) -> Image:
	for i in frames:
		await tree.process_frame
		RenderingServer.force_draw(false)
	var image := _view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image


# How different they are, and how much `b` covers of what `a` covers.
func _difference(a: Image, b: Image, empty: Image) -> Vector2:
	var in_a := a.get_data()
	var in_b := b.get_data()
	var none := empty.get_data()
	var apart := 0
	var covered := Vector3i.ZERO
	for i in range(0, in_a.size(), 3):
		var by_a := 0
		var by_b := 0
		var here := 0
		for k in range(i, i + 3):
			by_a += absi(in_a[k] - none[k])
			by_b += absi(in_b[k] - none[k])
			here += absi(in_a[k] - in_b[k])
		covered += Vector3i(int(by_a > 12), int(by_b > 12), int(by_a > 12 or by_b > 12))
		apart += here if by_a > 12 or by_b > 12 else 0
	return Vector2(apart / 3.0 / maxi(covered.z, 1), float(covered.y) / maxi(covered.x, 1))
