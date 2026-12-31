extends SceneTree
## Loads all the code in res://code and tries what can be tried of it. tools/check_skill_code.py runs it, in a project
## it makes.

var _fails := 0


func _initialize() -> void:
	await process_frame
	for file in DirAccess.get_files_at("res://code"):
		if file.ends_with(".gd"):
			var script := load("res://code".path_join(file)) as GDScript
			_check(script != null and script.can_instantiate(), "%s loads" % file)
	_try_snap_shut()
	await _try_heat_tongues()
	if DisplayServer.get_name() != "headless":
		await _try_heat_air()
	print("SKILL CODE %s" % ("PASS" if _fails == 0 else "FAIL: %d" % _fails))
	quit(mini(_fails, 1))


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL %s" % what)


func _try_snap_shut() -> void:
	var snap := SnapShut.new()
	var hit := snap.hits_at()
	var farthest := snap.gather_s + snap.travel_s
	_check(snap.at(-1.0) == 0.0 and snap.at(0.0) == 0.0, "SnapShut begins open")
	_check(snap.at(snap.gather_s * 0.5) < 0.0, "it opens first")
	_check(is_equal_approx(snap.at(hit), 1.0), "it hits as it gets there")
	_check(is_equal_approx(snap.at(farthest), 1.0 + snap.overshoot), "it goes past")
	_check(absf(snap.at(hit + 1.0) - 1.0) < 0.001, "it ends shut")
	for seam: float in [snap.gather_s, farthest]:
		_check(absf(snap.at(seam + 0.00001) - snap.at(seam - 0.00001)) < 0.001, "no jump at %.2f s" % seam)
	var early := snap.at(snap.gather_s + 0.02) - snap.at(snap.gather_s)
	var late := snap.at(hit) - snap.at(hit - 0.02)
	_check(late > early * 5.0, "it is fastest as it hits")
	_check(snap.tremble_at(hit - 0.01) == 0.0 and snap.tremble_at(hit) == 1.0, "the other one trembles from the hit")
	_try_hitting_once(snap, "as it comes")
	snap.overshoot = 0.0
	for i in 200:
		_check(snap.at(i * 0.01) <= 1.0, "with no overshoot it never goes past")
	_try_hitting_once(snap, "with no overshoot")
	snap.overshoot = 0.2
	snap.gather_s = 0.0
	_check(snap.at(0.0001) >= 0.0, "it can skip the gathering")
	_try_hitting_once(snap, "with no gathering")
	snap.travel_s = 0.0
	_check(is_finite(snap.at(0.0001)), "and the travel")
	_try_hitting_once(snap, "with no travel")


## It hits on the first frame that finds it shut, and on no other, whatever the frames last.
func _try_hitting_once(snap: SnapShut, how: String) -> void:
	for step: float in [1.0 / 144.0, 1.0 / 60.0, 1.0 / 30.0, 0.1, 0.5]:
		var hits := 0
		var first_shut := -1.0
		var hit_on := -1.0
		var now := 0.0
		while now < 2.0:
			if snap.hits_between(now, now + step):
				hits += 1
				hit_on = now + step
			now += step
			if first_shut < 0.0 and snap.at(now) >= 0.9999:
				first_shut = now
		_check(hits == 1, "%s, frames of %.3f s: it hits once, not %d" % [how, step, hits])
		# In a longer frame it may be trembling back by the time it is looked at.
		if step < 0.05:
			_check(hit_on == first_shut, "%s, %.3f s: shut at %.3f, hit at %.3f" % [how, step, first_shut, hit_on])


func _try_heat_tongues() -> void:
	var air := HeatTongues.new()
	root.add_child(air)
	var strongest := 0.0
	var highest := 0.0
	for i in 40:
		await process_frame
		for tongue: ScreenWarp3D in air.get_children():
			strongest = maxf(strongest, tongue.strength)
			highest = maxf(highest, tongue.position.y)
	_check(air.get_child_count() == air.count, "as many tongues as it says")
	_check(strongest > 1.0 and strongest <= air.strength, "they bend, up to its strength")
	_check(highest <= air.height + 0.001, "none gets over its height")
	air.heat = 0.0
	await process_frame
	await process_frame
	for tongue: ScreenWarp3D in air.get_children():
		_check(tongue.strength == 0.0, "with no heat they cost nothing")
	air.free()


## A sheet with the include's two functions in front of a wall that is half dark and half bright.
func _try_heat_air() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	camera.position.z = 3.0
	world.add_child(camera)
	for side: float in [-1.0, 1.0]:
		var wall := _plane(Vector2(6.0, 8.0), Vector3(side * 3.0, 0.0, -1.0))
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = Color.BLACK if side < 0.0 else Color.WHITE
		wall.material_override = paint
		world.add_child(wall)
	var sheet := _plane(Vector2(8.0, 8.0), Vector3.ZERO)
	var heat := ShaderMaterial.new()
	heat.shader = load("res://checks/heat_sheet.gdshader") as Shader
	sheet.material_override = heat
	world.add_child(sheet)

	# Between the two colours, a little to the bright side: bent, red reads farther than blue.
	heat.set_shader_parameter(&"bend", 0.0)
	var still := (await _picture()).get_pixel(164, 90)
	_check(still.r > 0.9 and still.b > 0.9, "with no bend it shows what is behind: %s" % still)
	heat.set_shader_parameter(&"bend", -0.03)
	var bent := (await _picture()).get_pixel(164, 90)
	_check(bent.r < 0.1 and bent.b > 0.9, "bent, the colours come apart: %s" % bent)
	heat.set_shader_parameter(&"show_room", true)
	var picture := await _picture()
	var dark := picture.get_pixel(30, 90).r
	var bright := picture.get_pixel(290, 90).r
	_check(dark > 0.9 and bright < 0.1, "there is room for light over the dark only: %.2f, %.2f" % [dark, bright])
	world.free()


func _plane(size: Vector2, at: Vector3) -> MeshInstance3D:
	var plane := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	plane.mesh = quad
	plane.position = at
	return plane


func _picture() -> Image:
	for i in 3:
		await process_frame
		# macOS does not draw a window that is covered.
		RenderingServer.force_draw()
	return root.get_texture().get_image()
