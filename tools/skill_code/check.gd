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
	await _try_hit_recoil()
	await _try_hit_camera()
	await _try_hit_burst()
	if DisplayServer.get_name() != "headless":
		await _try_heat_air()
		await _try_over_ground()
		await _try_burst_light()
		await _try_struck_screen()
		await _try_looking_around()
		# None of these count real seconds: they do not wait for the screen.
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		await _try_tree("res://code")
		await _try_tree("res://code_with_kits")
		await _try_leaf_axes()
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


## A person's bones, facing +Z.
func _body(folded := 0.0, centimetres := false) -> Skeleton3D:
	var units := 100.0 if centimetres else 1.0
	var body := Skeleton3D.new()
	body.scale = Vector3.ONE / units
	var places := {
		&"hips": Vector3(0.0, 1.0, 0.0),
		&"chest": Vector3(0.0, 0.35, 0.0),
		&"head": Vector3(0.0, 0.3, 0.0),
		&"upper_arm.L": Vector3(0.2, 0.1, 0.0),
		&"foot": Vector3(0.0, -1.0, 0.0),
	}
	for bone: StringName in places:
		var id := body.add_bone(bone)
		if id > 0:
			body.set_bone_parent(id, 0 if bone in [&"chest", &"foot"] else 1)
		body.set_bone_rest(id, Transform3D(Basis.IDENTITY, places[bone] * units))
	body.reset_bone_poses()
	body.set_bone_pose_rotation(1, Quaternion(Vector3.RIGHT, deg_to_rad(folded)))
	return body


## Where each bone is seen from now on.
func _watch(body: Skeleton3D, recoil: HitRecoil) -> Dictionary[StringName, Transform3D]:
	var now: Dictionary[StringName, Transform3D] = {}
	recoil.modification_processed.connect(
		func() -> void:
			for bone in body.get_bone_count():
				now[body.get_bone_name(bone)] = body.global_transform * body.get_bone_global_pose(bone)
	)
	return now


## How far the chest is from where it stood, on each frame since a hit. `speed` is what the hit slows the game down to:
## from a node that runs after all the others, with `late`.
func _recoil(way: Vector3, strength := 1.0, body: Skeleton3D = null, speed := 1.0, late := false) -> Array[Vector3]:
	if body == null:
		body = _body()
	var recoil := HitRecoil.new()
	body.add_child(recoil)
	root.add_child(body)
	var now := _watch(body, recoil)
	await process_frame
	await process_frame
	var stood := now[&"chest"].origin
	var hit := func() -> void:
		recoil.hit(way, strength)
		Engine.time_scale = speed
	if late:
		var game := LateCall.new()
		game.process_priority = 3000
		game.calls = hit
		body.add_child(game)
	else:
		hit.call()
	var path: Array[Vector3] = []
	var goes := way.normalized()
	for i in 150:
		await process_frame
		var chest := now[&"chest"].origin - stood
		path.append(chest)
		_check(chest.is_finite(), "the body is somewhere")
		_check(chest.dot(goes) > -0.01, "it never bounces: %s, hit towards %s" % [chest, way])
	Engine.time_scale = 1.0
	body.free()
	return path


func _farthest(path: Array[Vector3]) -> float:
	return path.map(func(at: Vector3) -> float: return at.length()).max()


func _try_hit_recoil() -> void:
	for strength: float in [0.0, 0.5, 1.0]:
		var path := await _recoil(Vector3(1.0, 0.0, -1.0), strength)
		var said := "a hit of %.1f, chest in cm: " % strength
		for frame: int in [0, 1, 2, 3, 5, 8, 13, 24, 34, 60, 90, 149]:
			said += "%d: %.0f  " % [frame, path[frame].length() * 100.0]
		print(said)
		var most := _farthest(path)
		_check(path[1].length() < most * 0.3, "it sticks first")
		_check(path[6].length() > most * 0.7, "and is thrown at once")
		_check(path[23].length() > most * 0.9 or strength < 1.0, "it stays")
		_check(path[149].length() < 0.01, "it comes back all the way")
	# From behind, from the side, and to a body that looks the other way: it always goes the way of the blow.
	for way: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT]:
		for turned: float in [0.0, 90.0, 180.0]:
			var body := _body()
			body.rotation_degrees.y = turned
			var path := await _recoil(way * 7.0, 1.0, body)
			var went := path[13].dot(way)
			_check(went > 0.3, "hit towards %s, turned %.0f, it goes there: %.2f" % [way, turned, went])
	var hook := Vector3(1.0, 0.0, -1.0)
	var usual := await _recoil(hook)
	for late: bool in [false, true]:
		var slowed := await _recoil(hook, 1.0, null, 0.02, late)
		for frame: int in [2, 5, 13, 24, 60]:
			_check(slowed[frame].distance_to(usual[frame]) < 0.03, "slowed down, the same: %s" % slowed[frame])
	# With time stopped it goes by the frames per second, which are not these: it only has to get there and come back.
	var stopped := await _recoil(hook, 1.0, null, 0.0)
	_check(absf(_farthest(stopped) - _farthest(usual)) < 0.05, "with time stopped, as far: %.2f" % _farthest(stopped))
	_check(stopped[149].length() < _farthest(stopped) * 0.3, "and back: %s" % stopped[149])
	var small := await _recoil(hook, 1.0, _body(0.0, true))
	_check(small[13].distance_to(usual[13]) < 0.01, "in centimetres it moves as much: %s" % small[13])
	await _try_hits_in_a_row()


func _try_hits_in_a_row() -> void:
	var body := _body()
	var recoil := HitRecoil.new()
	body.add_child(recoil)
	root.add_child(body)
	var now := _watch(body, recoil)
	await process_frame
	await process_frame
	# Three a second: each one has to be seen.
	for jab in 3:
		var from := now[&"chest"].origin
		recoil.hit(Vector3.FORWARD, 0.0)
		var moved := 0.0
		for i in 20:
			await process_frame
			moved = maxf(moved, from.distance_to(now[&"chest"].origin))
		_check(moved > 0.1, "jab %d moves it: %.2f" % [jab + 1, moved])
	for i in 60:
		await process_frame
	# Hit while it stands, and again when it was already folding by itself: it is not flipped over in one frame.
	var standing := now[&"chest"].basis.y
	recoil.hit(Vector3.FORWARD)
	for i in 20:
		await process_frame
	_check(standing.angle_to(now[&"chest"].basis.y) > 0.5, "it folds")
	body.set_bone_pose_rotation(1, Quaternion(Vector3.RIGHT, deg_to_rad(50.0)))
	await process_frame
	await process_frame
	recoil.hit(Vector3.FORWARD)
	var before := now[&"chest"].basis.y
	var sharpest := 0.0
	for i in 20:
		await process_frame
		sharpest = maxf(sharpest, rad_to_deg(before.angle_to(now[&"chest"].basis.y)))
		before = now[&"chest"].basis.y
	_check(sharpest < 45.0, "no jump: %.0f degrees in a frame" % sharpest)
	_check(rad_to_deg(before.angle_to(Vector3.UP)) < 60.0, "and it ends up straighter: %s" % before)
	body.free()


## Calls something from its `_process`, once or on every frame.
class LateCall:
	extends Node
	var calls: Callable
	var always := false

	func _process(_delta: float) -> void:
		calls.call()
		set_process(always)


## Moves the lens on every frame, in the ways a game does.
class LensMover:
	extends Node
	var camera: Camera3D
	var eases := false
	var saw := 0.0

	func _process(_delta: float) -> void:
		saw = maxf(saw, absf(camera.fov - 75.0))
		camera.fov = lerpf(camera.fov, 75.0, 0.1) if eases else 75.0


## Looks at what is about to be drawn.
class LastLook:
	extends Node
	var camera: Camera3D
	var fovs: Array[float] = []
	var leans: Array[float] = []

	func _process(_delta: float) -> void:
		fovs.append(camera.fov)
		leans.append(camera.rotation_degrees.z)


func _try_hit_camera() -> void:
	for speed: float in [1.0, 0.02, 0.0]:
		for eases: bool in [false, true]:
			var camera := Camera3D.new()
			camera.h_offset = 0.4
			var hits := HitCamera.new()
			camera.add_child(hits)
			var mover := LensMover.new()
			var look := LastLook.new()
			for node: Node in [mover, look]:
				node.set("camera", camera)
				root.add_child(node)
			mover.eases = eases
			look.process_priority = 2000
			root.add_child(camera)
			await process_frame
			await process_frame
			Engine.time_scale = speed
			look.fovs.clear()
			look.leans.clear()
			hits.hit(Vector3(1.0, 0.0, -1.0))
			for i in 20:
				await process_frame
			var how := "at %.2f, %s" % [speed, "easing" if eases else "setting"]
			_check(absf(look.fovs[0] - 61.0) < 0.1, "%s: the lens closes at once: %.1f" % [how, look.fovs[0]])
			_check(look.fovs[1] < 63.0, "%s: and stays closed: %.1f" % [how, look.fovs[1]])
			_check(look.leans.min() < (-4.0 if speed > 0.0 else -2.0), "%s: it leans: %.1f" % [how, look.leans.min()])
			_check(mover.saw < 0.001, "%s: whatever moves the lens sees nothing: %.3f" % [how, mover.saw])
			Engine.time_scale = 1.0
			for i in 200:
				await process_frame
			_check(absf(camera.fov - 75.0) < 0.01 and absf(camera.rotation.z) < 0.001, "%s: it comes back" % how)
			_check(is_equal_approx(camera.h_offset, 0.4), "%s: to where it was" % how)
			hits.amount = 0.0
			hits.hit(Vector3(1.0, 0.0, -1.0))
			await process_frame
			await process_frame
			_check(absf(look.fovs[-1] - 75.0) < 0.01, "%s: turned down, it is still" % how)
			for node: Node in [mover, look, camera]:
				node.free()


## Turns the camera from the input, setting all of its rotation, as many games do.
class Looker:
	extends Node
	var camera: Camera3D
	var saw := 0.0

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			saw = maxf(saw, absf(camera.fov - 75.0))
			camera.rotation = Vector3(0.1, 0.2, 0.0)
			camera.fov = 75.0


## Only with a window: with none nothing is drawn, and it is after drawing that the camera is given back.
func _try_looking_around() -> void:
	var camera := Camera3D.new()
	var hits := HitCamera.new()
	camera.add_child(hits)
	var looker := Looker.new()
	looker.camera = camera
	# macOS does not draw a window that is covered: this one is drawn, where a frame is.
	var drawer := LateCall.new()
	drawer.process_priority = 5000
	drawer.calls = func() -> void: RenderingServer.force_draw()
	drawer.always = true
	for node: Node in [looker, camera, drawer]:
		root.add_child(node)
	hits.hit(Vector3(1.0, 0.0, -1.0))
	for i in 200:
		if i < 60:
			var moves := InputEventMouseMotion.new()
			moves.relative = Vector2(3.0, 0.0)
			Input.parse_input_event(moves)
		await process_frame
	_check(looker.saw < 0.001, "the input doesn't see it either: %.3f" % looker.saw)
	_check(camera.rotation.is_equal_approx(Vector3(0.1, 0.2, 0.0)), "it ends up straight: %s" % camera.rotation)
	_check(is_equal_approx(camera.fov, 75.0), "with its own lens: %.2f" % camera.fov)
	for node: Node in [looker, camera, drawer]:
		node.free()


func _try_hit_burst() -> void:
	var never_used := HitBurst.new()
	never_used.free()
	var camera := Camera3D.new()
	camera.position.z = 3.0
	var body := Node3D.new()
	var burst := HitBurst.new()
	for node: Node in [camera, body, burst]:
		root.add_child(node)
	_check(not burst.visible and burst.glare == 0.0, "there is no light before the hit")
	for speed: float in [1.0, 0.02, 0.0]:
		Engine.time_scale = speed
		burst.strike(body, body, Vector3.LEFT)
		_check(burst.visible, "it is there on the frame of the hit")
		for i in 5:
			await process_frame
		_check(burst.visible and burst.glare > 0.8, "at %.2f it outshines the rest: %.2f" % [speed, burst.glare])
		Engine.time_scale = 1.0
		for i in 60:
			await process_frame
		_check(not burst.visible and burst.glare == 0.0, "after %.2f it goes out" % speed)
	burst.strike(body, body, Vector3.LEFT)
	await process_frame
	body.free()
	await process_frame
	await process_frame
	_check(not burst.visible and burst.glare == 0.0, "it goes out with the body")
	burst.free()
	camera.free()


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


## A white sheet half buried in a black floor, with a black pillar in front of one side.
func _try_over_ground() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.5, 4.0), Vector3.ZERO)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color.BLACK
	for box: AABB in [
		AABB(Vector3(-10.0, -0.1, -10.0), Vector3(20.0, 0.1, 20.0)),
		AABB(Vector3(-1.0, 0.0, 1.0), Vector3(0.6, 2.0, 0.2))
	]:
		var solid := MeshInstance3D.new()
		var shape := BoxMesh.new()
		shape.size = box.size
		solid.mesh = shape
		solid.position = box.get_center()
		solid.material_override = paint
		world.add_child(solid)
	var sheet := _plane(Vector2(3.0, 2.0), Vector3.ZERO)
	var white := ShaderMaterial.new()
	white.shader = load("res://checks/buried_sheet.gdshader") as Shader
	sheet.material_override = white
	world.add_child(sheet)

	var above := Vector3(0.6, 0.6, 0.0)
	var buried := Vector3(0.6, -0.5, 0.0)
	var hidden := Vector3(-0.95, 0.6, 0.0)
	var picture := await _picture()
	_check(_light_at(picture, camera, above) > 0.9, "the part over the ground is seen")
	_check(_light_at(picture, camera, buried) > 0.9, "and the buried one too")
	_check(_light_at(picture, camera, hidden) < 0.1, "what stands in front hides it")
	white.set_shader_parameter(&"ground", Vector4(0.0, 1.0, 0.0, -1000.0))
	picture = await _picture()
	_check(_light_at(picture, camera, buried) < 0.1, "with no ground there, the floor hides it")
	world.free()


## A black body in front of the camera, with nothing behind it but the light of a hit.
func _try_burst_light() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	world.add_child(air)
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 1.0, 2.0)
	world.add_child(camera)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color.BLACK
	var body := _plane(Vector2(0.5, 1.8), Vector3(0.0, 0.9, 0.0))
	body.material_override = paint
	world.add_child(body)
	var wound := Node3D.new()
	wound.position = Vector3(0.0, 1.3, 0.1)
	world.add_child(wound)
	var burst := HitBurst.new()
	world.add_child(burst)
	burst.strike(wound, body, Vector3.LEFT)
	var picture := await _picture()
	_check(_light_in(picture, camera, Vector3(0.0, 1.3, 0.1), 0.05) > 0.5, "the contact is white")
	while burst._age < 0.1:
		picture = await _picture()
	var on_body := _light_in(picture, camera, Vector3(0.0, 0.6, 0.0), 0.12)
	var beside := _light_in(picture, camera, Vector3(0.5, 0.9, 0.0), 0.12)
	_check(on_body < 0.1 and beside > on_body + 0.2, "the body is cut out: %.2f against %.2f" % [on_body, beside])
	world.free()


## Grey all over, with a white bar and a black one near the edge.
func _try_struck_screen() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	for part: Array in [
		[Rect2(0, 0, 320, 180), Color(0.4, 0.4, 0.4)],
		[Rect2(20, 0, 30, 180), Color.WHITE],
		[Rect2(270, 0, 30, 180), Color.BLACK]
	]:
		var bar := ColorRect.new()
		bar.position = part[0].position
		bar.size = part[0].size
		bar.color = part[1]
		layer.add_child(bar)
	var struck := ColorRect.new()
	struck.size = Vector2(320, 180)
	var look := ShaderMaterial.new()
	look.shader = load("res://code/struck_screen.gdshader") as Shader
	struck.material = look
	layer.add_child(struck)
	var still := await _picture()
	_check(absf(still.get_pixel(160, 90).r - 0.4) < 0.02, "at 0 it changes nothing: %s" % still.get_pixel(160, 90))
	look.set_shader_parameter(&"much", 1.0)
	var hit := await _picture()
	_check(hit.get_pixel(160, 90).r < 0.25, "what doesn't burn goes dark: %s" % hit.get_pixel(160, 90))
	_check(hit.get_pixel(35, 90).g > 0.9, "what burns doesn't: %s" % hit.get_pixel(35, 90))
	var dragged := false
	for x in range(300, 312):
		dragged = dragged or hit.get_pixel(x, 90).g < still.get_pixel(x, 90).g * 0.35
	_check(dragged, "the edges are dragged outwards")
	layer.free()


## A red trunk with a blue leaf on top, seen from the front with no light but the sky's.
func _try_tree(folder: String) -> void:
	var has_kits := folder.ends_with("kits")
	var world := Node3D.new()
	root.add_child(world)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color.WHITE
	world.add_child(air)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.6
	camera.position = Vector3(0.0, 1.1, 5.0)
	world.add_child(camera)
	var wind := GrassWind.new()
	var sway := GrassSway.new()
	if has_kits:
		var ticker := GrassWindTicker.new()
		ticker.wind = wind
		world.add_child(ticker)
	var bark := ShaderMaterial.new()
	var leaves := ShaderMaterial.new()
	var white := GradientTexture2D.new()
	white.gradient = Gradient.new()
	white.gradient.colors = [Color.WHITE, Color.WHITE]
	bark.shader = load(folder.path_join("bark.gdshader")) as Shader
	leaves.shader = load(folder.path_join("leaves.gdshader")) as Shader
	leaves.set_shader_parameter(&"leaf_color", white)
	bark.set_shader_parameter(&"tint", Color.RED)
	leaves.set_shader_parameter(&"tint", Color.BLUE)
	for part: ShaderMaterial in [bark, leaves]:
		part.set_shader_parameter(&"wind_dir", Vector2(1.0, 0.0))
		part.set_shader_parameter(&"tall_m", 2.0)
		part.set_shader_parameter(&"lean_m", 0.5)
	wind.direction = Vector2(1.0, 0.0)
	sway.bend_m = 0.5
	sway.height_m = 2.0
	sway.materials = [bark, leaves]
	world.add_child(_strip(0.0, 1.6, 0.0, bark))
	var held := _strip(1.6, 2.0, 0.0, leaves)
	world.add_child(held)
	var loose := _strip(1.6, 2.0, 1.0, leaves)
	world.add_child(loose)

	var still := await _tree_moves(world, held, loose, wind, 0.0, [bark, leaves])
	_check(still.lean < 1.0 and still.own < 1.0, "%s: with no wind the tree is still: %s" % [folder, still])
	var windy := await _tree_moves(world, held, loose, wind, 1.0, [bark, leaves])
	_check(windy.lean > 6.0, "%s: the wind leans it: %s" % [folder, windy])
	# It is a bit higher than the trunk's end, so it leans a bit more.
	_check(windy.apart < 1.0 + windy.lean * 0.15, "%s: the leaf stays on its trunk: %s" % [folder, windy])
	_check(windy.own > 3.0, "%s: the tip of a branch moves on its own: %s" % [folder, windy])

	loose.hide()
	var day := (await _picture()).get_pixelv(camera.unproject_position(Vector3(0.0, 0.3, 0.0)))
	bark.set_shader_parameter(&"night", 1.0)
	var night := (await _picture()).get_pixelv(camera.unproject_position(Vector3(0.0, 0.3, 0.0)))
	_check(
		day.s > 0.9 and night.s < 0.8 and night.v < day.v, "%s: at night, less colour: %s, %s" % [folder, day, night]
	)
	if has_kits and RenderingServer.get_current_rendering_method() == "forward_plus":
		# Its photos are missing: it is here to be compiled.
		var far := ShaderMaterial.new()
		far.shader = load(folder.path_join("far_trees.gdshader")) as Shader
		held.material_override = far
		await _picture()
	world.free()


## A card whose normals look up, as those of a clump, with a photo of leaves that lean to its right. It is the photo
## that says which side is lit, however the card is turned.
func _try_leaf_axes() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	camera.position.z = 2.0
	world.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.4
	world.add_child(sun)
	# No light but the sun's.
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	world.add_child(air)
	var leaves := ShaderMaterial.new()
	leaves.shader = load("res://code/leaves.gdshader") as Shader
	for sheet: Array in [[&"leaf_color", Color.WHITE], [&"leaf_normal", Color(0.9, 0.5, 0.8)]]:
		var plain := GradientTexture2D.new()
		plain.gradient = Gradient.new()
		plain.gradient.colors = [sheet[1], sheet[1]]
		leaves.set_shader_parameter(sheet[0], plain)
	leaves.set_shader_parameter(&"wind_strength", 0.0)
	leaves.set_shader_parameter(&"see_through", 0.0)
	leaves.set_shader_parameter(&"bumps", 1.0)
	# From behind, one sees the back of a leaf that leans away: on the screen it leans to the same side. A mirrored card
	# is that very one.
	for turn: Array in [
		["as it is", Vector3.ZERO, false, Vector3.RIGHT],
		["on its side", Vector3(0.0, 0.0, PI * 0.5), false, Vector3.UP],
		["from behind", Vector3(0.0, PI, 0.0), false, Vector3.RIGHT],
		["mirrored", Vector3.ZERO, true, Vector3.RIGHT]
	]:
		var card := _strip(-0.5, 0.5, 0.0, leaves, turn[2])
		card.rotation = turn[1]
		card.scale.x = 5.0
		world.add_child(card)
		var lit: Array[float] = []
		for from: float in [1.0, -1.0]:
			var way: Vector3 = turn[3] * from + Vector3(0.0, 0.0, 0.3)
			sun.look_at_from_position(way, Vector3.ZERO, Vector3.BACK)
			lit.append(_light_in(await _picture(), camera, Vector3.ZERO, 0.1))
		_check(lit[0] > lit[1] * 1.5, "a card %s, lit from where its leaves lean and against: %s" % [turn[0], lit])
		card.free()
	world.free()


## While a gust goes by, in pixels: how much the top of the trunk moves, how far from it the leaf that is held goes, and
## how far from that one goes the tip of a branch.
func _tree_moves(
	world: Node3D, held: Node3D, loose: Node3D, wind: GrassWind, strength: float, parts: Array[ShaderMaterial]
) -> Dictionary[String, float]:
	wind.strength = strength
	for part in parts:
		part.set_shader_parameter(&"wind_strength", strength)
	# GrassKit's wind takes a while to change.
	for i in 90:
		await process_frame
	var camera := world.get_viewport().get_camera_3d()
	var trunk_row := int(camera.unproject_position(Vector3(0.0, 1.55, 0.0)).y)
	var leaf_row := int(camera.unproject_position(Vector3(0.0, 1.65, 0.0)).y)
	var least := INF
	var most := -INF
	var moves: Dictionary[String, float] = {"lean": 0.0, "apart": 0.0, "own": 0.0}
	for i in 12:
		for j in 24:
			await process_frame
		# In a covered window nothing is drawn, and the clock of the shaders stands still.
		RenderingServer.force_draw(true, 0.4)
		held.show()
		loose.hide()
		var one := await _picture()
		var trunk := _middle_of(one, trunk_row, 0)
		least = minf(least, trunk)
		most = maxf(most, trunk)
		moves.apart = maxf(moves.apart, absf(_middle_of(one, leaf_row, 2) - trunk))
		var top := int(camera.unproject_position(Vector3(0.0, 1.85, 0.0)).y)
		var with_trunk := _middle_of(one, top, 2)
		held.hide()
		loose.show()
		moves.own = maxf(moves.own, absf(_middle_of(await _picture(), top, 2) - with_trunk))
	held.show()
	moves.lean = maxf(most - least, absf(most - camera.unproject_position(Vector3.ZERO).x))
	return moves


## The middle of what has more of a colour (0 red, 2 blue) in a row of the picture.
func _middle_of(picture: Image, row: int, channel: int) -> float:
	var sum := 0.0
	var count := 0
	for x in picture.get_width():
		var pixel := picture.get_pixel(x, row)
		if pixel[channel] > 0.05 and pixel[channel] > pixel[2 - channel] * 2.0:
			sum += x
			count += 1
	return sum / count if count > 0 else NAN


## A strip that stands from one height to another, painted like the leaves of grow_tree.py. A low one has normals that
## look up, like those of a clump.
func _strip(low: float, high: float, tip: float, material: ShaderMaterial, is_mirrored := false) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		for corner: Vector2 in [
			Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)
		]:
			var up := (i + corner.y) / 12.0
			tool.set_color(Color(1.0, 1.0, 0.3))
			tool.set_uv(Vector2(1.0 - corner.x if is_mirrored else corner.x, 1.0 - up))
			tool.set_uv2(Vector2(tip, 0.0))
			tool.set_normal(Vector3.UP if high < 1.0 else Vector3.BACK)
			tool.add_vertex(Vector3((corner.x - 0.5) * 0.2, lerpf(low, high, up), 0.0))
	tool.generate_tangents()
	var strip := MeshInstance3D.new()
	strip.mesh = tool.commit()
	strip.material_override = material
	return strip


## How bright a square of the picture is, on average.
func _light_in(picture: Image, camera: Camera3D, where: Vector3, half_m: float) -> float:
	var sum := 0.0
	for x in 5:
		for y in 5:
			var off := Vector3(x - 2, y - 2, 0.0) * half_m * 0.5
			sum += picture.get_pixelv(Vector2i(camera.unproject_position(where + off))).get_luminance()
	return sum / 25.0


func _light_at(picture: Image, camera: Camera3D, where: Vector3) -> float:
	return picture.get_pixelv(Vector2i(camera.unproject_position(where))).r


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
