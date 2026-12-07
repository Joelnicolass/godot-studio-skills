extends SceneTree

## Saves frames of SkyCloudPuffs3D, to look at, and measures what it costs:
##   godot --path skykit_lab --script res://probe/puffs_shot.gd -- <out_dir> [--profiles=cumulus,toon,pixel,storm]
##       [--hours=9,12,18.4] [--views=ground,above,inside] [--deck] [--shadows] [--cost] [--clouds=100]
## Add --rendering-method forward_plus (or mobile). A SkyComposer (clear_day) and a SkyDayCycle with a sun and a moon
## light, a grey floor, the clouds with each profile. --deck: a layer that casts a cloud deck at 450 m, and the clouds
## follow it; otherwise their own cover. Frames are <profile>_<view>_<hour>_<renderer>.png. --cost prints the frame
## time with no vsync, the primitives and the draw calls with the clouds shown and hidden; --clouds=<n> sets how
## many clouds. Prints PUFF SHOT <file>, then PUFF SHOTS PASS.

const SIZE := Vector2i(640, 360)


## A layer that draws nothing and casts a cloud deck.
class CastingLayer:
	extends SkyLayer

	func _sky_deck() -> Array[Vector4]:
		return [Vector4(450.0, 900.0, 0.55, 0.5), Vector4(1.0, 0.0, 0.0, 0.0)]


var _out := ""
var _profiles: PackedStringArray = ["cumulus", "toon", "pixel", "storm"]
var _hours: PackedFloat32Array = [9.0, 12.0, 18.4]
var _views: PackedStringArray = ["ground", "above"]
var _deck := false
var _shadows := false
var _cost := false
var _clouds := 100


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--profiles="):
			_profiles = arg.get_slice("=", 1).split(",")
		elif arg.begins_with("--hours="):
			_hours = PackedFloat32Array()
			for h in arg.get_slice("=", 1).split(","):
				_hours.append(h.to_float())
		elif arg.begins_with("--views="):
			_views = arg.get_slice("=", 1).split(",")
		elif arg == "--deck":
			_deck = true
		elif arg == "--shadows":
			_shadows = true
		elif arg == "--cost":
			_cost = true
		elif arg.begins_with("--clouds="):
			_clouds = arg.get_slice("=", 1).to_int()
		elif _out.is_empty():
			_out = arg
	if _out.is_empty():
		print("usage: -- <out_dir> [--profiles=...] [--hours=...] [--views=...] [--deck] [--shadows] [--cost]")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	_run.call_deferred()


func _run() -> void:
	var renderer := RenderingServer.get_current_rendering_method()
	var holder := Node3D.new()
	root.add_child(holder)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	world.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	holder.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 3000.0
	holder.add_child(sun)
	var moon := DirectionalLight3D.new()
	holder.add_child(moon)
	var camera := Camera3D.new()
	camera.fov = 75.0
	camera.far = 20000.0
	holder.add_child(camera)
	var floor := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8000, 8000)
	floor.mesh = plane
	holder.add_child(floor)
	var composer := SkyComposer.new()
	if _deck:
		var recipe := (load("res://addons/sky_kit/recipes/clear_day.tres") as SkyRecipe).duplicate(true) as SkyRecipe
		var layers := recipe.layers.duplicate()
		layers.append(CastingLayer.new())
		recipe.layers = layers
		composer.recipe = recipe
	holder.add_child(composer)
	var cycle := SkyDayCycle.new()
	cycle.sun = sun
	cycle.moon = moon
	cycle.running = false
	holder.add_child(cycle)
	var puffs := SkyCloudPuffs3D.new()
	puffs.cover_from = SkyCloudPuffs3D.Cover.DECK if _deck else SkyCloudPuffs3D.Cover.OWN
	puffs.cover = 0.55
	puffs.cast_shadows = _shadows
	puffs.clouds = _clouds
	holder.add_child(puffs)
	camera.make_current()
	var viewport := root.get_viewport_rid()
	for name in _profiles:
		puffs.profile = _profile(name)
		for hour: float in _hours:
			cycle.hour = hour
			await process_frame
			var toward := cycle.clock.sun_direction()
			var yaw := rad_to_deg(atan2(-toward.x, -toward.z))
			for view in _views:
				match view:
					"ground":
						camera.position = Vector3(0.0, 1.6, 0.0)
						camera.rotation_degrees = Vector3(14.0, yaw, 0.0)
					"above":
						camera.position = Vector3(0.0, 900.0, 0.0)
						camera.rotation_degrees = Vector3(-28.0, yaw, 0.0)
					"inside":
						camera.position = Vector3(0.0, puffs.middle().y + 60.0, 0.0)
						camera.rotation_degrees = Vector3(0.0, yaw, 0.0)
				composer.refresh_reflections()
				for i in 10:
					await process_frame
				await RenderingServer.frame_post_draw
				var file := _out.path_join("%s_%s_%05.2f_%s.png" % [name, view, hour, renderer])
				root.get_texture().get_image().save_png(file)
				print("PUFF SHOT %s" % file)
				if _cost:
					await _measure(puffs, viewport, "%s %s %.2f" % [name, view, hour])
	print("PUFF SHOTS PASS")
	quit()


func _profile(name: String) -> SkyPuffProfile:
	match name:
		"toon":
			return SkyPuffProfile.toon()
		"pixel":
			return SkyPuffProfile.pixel()
		"storm":
			return SkyPuffProfile.storm()
	return SkyPuffProfile.cumulus()


func _measure(puffs: SkyCloudPuffs3D, viewport: RID, what: String) -> void:
	var shown := await _average(viewport)
	puffs.visible = false
	var hidden := await _average(viewport)
	puffs.visible = true
	await process_frame
	print(
		(
			"PUFF COST %s: %d puffs, frame %.2f ms (%.2f hidden), primitives %d (%d hidden), draw calls %d (%d hidden)"
			% [what, puffs.field.count(), shown.x, hidden.x, int(shown.y), int(hidden.y), int(shown.z), int(hidden.z)]
		)
	)


# The frame time with no vsync (ms), the primitives and the draw calls, averaged over 120 frames.
func _average(_viewport: RID) -> Vector3:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in 10:
		await process_frame
	var sum := Vector2.ZERO
	var start := Time.get_ticks_usec()
	for i in 120:
		await RenderingServer.frame_post_draw
		sum += Vector2(
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		)
	var ms := (Time.get_ticks_usec() - start) / 120.0 / 1000.0
	return Vector3(ms, sum.x / 120.0, sum.y / 120.0)
