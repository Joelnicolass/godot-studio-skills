extends SceneTree
## Runs SkyKit's showcase in a window and works its panel: every recipe, every toggle off and on
## again, the sliders (the clouds' must reach the composer), the strike and the three places, saving
## frames on the way:
##   godot --path skykit_lab --rendering-method forward_plus --script res://probe/showcase_shot.gd -- <out_dir>
## Prints SHOWCASE PASS at the end; an error in between shows in the log.

const SCENE := "res://addons/sky_kit/examples/showcase/showcase.tscn"

var _out := ""
var _show: Node3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else "user://"
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_show = (load(SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(_show)
	current_scene = _show
	await _frames(40)
	await _save("default")
	var rows: VBoxContainer = _show.get(&"rows")
	var recipe := _find(rows, OptionButton) as OptionButton
	for index in recipe.item_count:
		recipe.select(index)
		recipe.item_selected.emit(index)
		await _frames(8)
	var day := recipe.get_item_index(recipe.item_count - 1)
	for index in recipe.item_count:
		if recipe.get_item_text(index) == "volumetric_day":
			day = index
	recipe.select(day)
	recipe.item_selected.emit(day)
	await _frames(20)
	# Every check box off and on again.
	var boxes := rows.find_children("*", "CheckBox", true, false)
	for box: CheckBox in boxes:
		box.button_pressed = not box.button_pressed
		await _frames(3)
		box.button_pressed = not box.button_pressed
		await _frames(3)
	print("SHOWCASE toggled %d check boxes" % boxes.size())
	# The weather's box gives the day cycle its weather, and takes it away.
	var cycle: SkyDayCycle = _show.get(&"cycle")
	var weather: SkyWeather = _show.get(&"weather")
	for box: CheckBox in boxes:
		if box.text == "A covered sky dims the sun":
			box.button_pressed = false
			var off := cycle.weather == null
			box.button_pressed = true
			if not off or cycle.weather != weather:
				print("SHOWCASE FAIL the weather's check box: off %s, on %s" % [off, cycle.weather])
				quit(1)
				return
	for slider: HSlider in rows.find_children("*", "HSlider", true, false):
		slider.value = slider.min_value + (slider.max_value - slider.min_value) * 0.7
		await _frames(3)
	# The clouds' sliders reach the composer: the wind (42 m/s toward 252°), how fast they change, the pace.
	var composer: SkyComposer = _show.get(&"composer")
	var wind := composer.wind
	if (
		not is_equal_approx(wind.length(), 42.0)
		or absf(fposmod(rad_to_deg(wind.angle()), 360.0) - 252.0) > 0.01
		or not is_equal_approx(composer.cloud_evolution, 7.0)
		or not is_equal_approx(composer.time_scale, 21.0)
	):
		print(
			(
				"SHOWCASE FAIL the clouds' sliders: wind %s, evolution %s, pace %s"
				% [wind, composer.cloud_evolution, composer.time_scale]
			)
		)
		quit(1)
		return
	composer.time_scale = 1.0
	for button: Button in rows.find_children("*", "Button", true, false):
		if button.text == "Lightning strike":
			button.pressed.emit()
	await _frames(10)
	(_show.get(&"weather") as SkyWeather).cover = 0.5
	(_show.get(&"weather") as SkyWeather).storm = 0.0
	(_show.get(&"cycle") as SkyDayCycle).hour = 16.5
	for place in ["Ground", "In the clouds", "Over them"]:
		for button: Button in rows.find_children("*", "Button", true, false):
			if button.text == place:
				button.pressed.emit()
		await _frames(30)
		await _save(place.to_snake_case())
	# The buffer off, the same view.
	for box: CheckBox in boxes:
		if box.text.contains("SkyCloudBuffer"):
			box.button_pressed = false
	await _frames(20)
	await _save("over_them_no_buffer")
	print("SHOWCASE PASS")
	quit()


func _find(node: Node, type: Variant) -> Node:
	for child in node.get_children():
		if is_instance_of(child, type):
			return child
	return null


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var method := RenderingServer.get_current_rendering_method()
	var file := _out.path_join("showcase_%s_%s.png" % [name, method])
	root.get_texture().get_image().save_png(file)
	print("SHOWCASE SHOT %s" % file)
