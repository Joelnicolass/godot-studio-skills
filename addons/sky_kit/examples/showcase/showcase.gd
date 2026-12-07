extends Node3D
## SkyKit's showcase: every recipe and every piece of the kit on one scene, each turned on and off
## from a panel on the left (F1 hides it). Run it (F6), pick a recipe, and fly with the right mouse
## button and WASD; the buttons under View take the camera into and over the clouds.
##
## The nodes are set up in the inspector; this script only builds the panel and writes what it
## changes. The panel's rows: the recipe; each layer of it (on or off, and each volumetric deck's
## quality); the day; the clouds' wind and how fast they change shape; the weather (its cover at 0.5
## leaves each recipe's clouds as they are, more dims the sun, a storm thickens the fog); the nodes
## beside the sky (cloud shadows, the pass that draws the clouds in front of the world, the buffer
## that marches them a little each frame, the mesh clouds).
## The volumetric recipes are volumetric in every renderer; in Compatibility "march them here" off
## draws 2D clouds instead (on_compatibility FALLBACK). A change to a recipe stays while
## the game runs and is not saved.

const FlyCamera := preload("res://addons/sky_kit/examples/showcase/fly_camera.gd")
const RECIPES := "res://addons/sky_kit/recipes"
const QUALITIES := ["Low", "Medium", "High", "Ultra", "Custom"]

@export var composer: SkyComposer
@export var cycle: SkyDayCycle
@export var weather: SkyWeather
@export var shadows: SkyCloudShadows
@export var cloud_pass: SkyCloudPass
@export var buffer: SkyCloudBuffer
@export var puffs: SkyCloudPuffs3D
@export var view: Camera3D
## Where the panel's rows go.
@export var rows: VBoxContainer
## Hidden and shown with F1.
@export var panel: Control

var _recipes: Array[String] = []
var _layer_rows: VBoxContainer
var _hour: HSlider
var _hour_label: Label
var _cover: HSlider
var _storm: HSlider
var _title: Label
var _shadow_darkness := 0.5
var _wind_speed := 0.0
var _wind_heading := 0.0
# Each node the panel takes out of the tree: where it goes back.
var _homes := {}


func _ready() -> void:
	# ResourceLoader, not DirAccess: an exported game keeps the recipes as .tres.remap files.
	for file in ResourceLoader.list_directory(RECIPES):
		if file.ends_with(".tres"):
			_recipes.append(RECIPES.path_join(file))
	_recipes.sort()
	_shadow_darkness = shadows.darkness if shadows.darkness > 0.0 else 0.5
	_build()


func _notification(what: int) -> void:
	# A node the panel took out of the tree is not freed with the scene.
	if what == NOTIFICATION_PREDELETE:
		for node: Node in _homes:
			if is_instance_valid(node) and not node.is_inside_tree():
				node.free()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F1:
		panel.visible = not panel.visible


func _process(_delta: float) -> void:
	if not panel.visible:
		return
	var method := RenderingServer.get_current_rendering_method()
	_title.text = "SkyKit  %s  %d fps" % [method, Engine.get_frames_per_second()]
	# The day and the weather move by themselves: the sliders follow.
	_hour.set_value_no_signal(cycle.hour)
	_hour_label.text = "%02d:%02d" % [int(cycle.hour), int(fposmod(cycle.hour, 1.0) * 60.0)]
	_cover.set_value_no_signal(weather.cover)
	_storm.set_value_no_signal(weather.storm)


func _build() -> void:
	_title = Label.new()
	rows.add_child(_title)
	_heading("Recipe")
	var recipe := OptionButton.new()
	for path in _recipes:
		recipe.add_item(path.get_file().get_basename())
	if composer.recipe != null:
		recipe.select(maxi(_recipes.find(composer.recipe.resource_path), 0))
	recipe.item_selected.connect(_pick_recipe)
	rows.add_child(recipe)
	_heading("Sky layers")
	_layer_rows = VBoxContainer.new()
	rows.add_child(_layer_rows)
	_fill_layers()

	_heading("Day")
	_check("The day runs", cycle.running, func(on: bool) -> void: cycle.running = on)
	var hour_row := HBoxContainer.new()
	_hour = _slider(0.0, 24.0, cycle.hour, func(value: float) -> void: cycle.hour = value)
	_hour_label = Label.new()
	_hour_label.custom_minimum_size.x = 48.0
	hour_row.add_child(_labelled("Hour", _hour))
	hour_row.add_child(_hour_label)
	rows.add_child(hour_row)

	_heading("Clouds")
	_wind_speed = composer.wind.length()
	_wind_heading = composer.wind.angle()
	var speed := _slider(0.0, 60.0, _wind_speed, func(value: float) -> void: _blow(value, -1.0))
	rows.add_child(_labelled("Wind", speed, "m/s"))
	var toward := _slider(
		0.0, 360.0, fposmod(rad_to_deg(_wind_heading), 360.0), func(value: float) -> void: _blow(-1.0, value)
	)
	rows.add_child(_labelled("Toward", toward, "°"))
	var change := _slider(
		0.0, 10.0, composer.cloud_evolution, func(value: float) -> void: composer.cloud_evolution = value
	)
	rows.add_child(_labelled("Change", change, "shape"))
	var pace := _slider(0.0, 30.0, composer.time_scale, func(value: float) -> void: composer.time_scale = value)
	rows.add_child(_labelled("Pace", pace, "× time"))

	_heading("Weather")
	_cover = _slider(0.0, 1.0, weather.cover, func(value: float) -> void: weather.cover = value)
	rows.add_child(_labelled("Cover", _cover, "0.5: as set"))
	_storm = _slider(0.0, 1.0, weather.storm, func(value: float) -> void: weather.storm = value)
	rows.add_child(_labelled("Storm", _storm))
	_check(
		"A covered sky dims the sun",
		cycle.weather != null,
		func(on: bool) -> void: cycle.weather = weather if on else null
	)
	var strike := Button.new()
	strike.text = "Lightning strike"
	strike.pressed.connect(func() -> void: weather.strike())
	rows.add_child(strike)

	_heading("Beside the sky")
	_check(
		"Cloud shadows on the ground",
		shadows.darkness > 0.0,
		func(on: bool) -> void: shadows.darkness = _shadow_darkness if on else 0.0
	)
	_check(
		"Clouds in front of the world (SkyCloudPass)",
		cloud_pass.is_inside_tree(),
		func(on: bool) -> void: _keep_in_tree(cloud_pass, on)
	)
	_check(
		"Clouds marched a little each frame (SkyCloudBuffer)",
		buffer.is_inside_tree(),
		func(on: bool) -> void: _keep_in_tree(buffer, on)
	)
	_check("Mesh clouds (SkyCloudPuffs3D)", puffs.visible, func(on: bool) -> void: puffs.visible = on)

	_heading("View")
	var places := HBoxContainer.new()
	_place(places, "Ground", Vector3(0.0, 6.0, 30.0), -8.0)
	_place(places, "In the clouds", Vector3(0.0, 2100.0, 30.0), 0.0)
	_place(places, "Over them", Vector3(0.0, 5200.0, 30.0), -14.0)
	rows.add_child(places)
	var help := Label.new()
	help.text = "Right mouse + WASD: fly. E / Q: up, down. Shift: faster.\nMouse wheel: speed. F1: hide this panel."
	help.add_theme_font_size_override(&"font_size", 11)
	rows.add_child(help)


# A row for each layer of the recipe the sky draws: on or off; a volumetric deck's quality, and in
# Compatibility whether it is marched there.
func _fill_layers() -> void:
	for child in _layer_rows.get_children():
		child.queue_free()
	var recipe := composer.recipe
	if recipe == null:
		return
	var compatibility := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	for layer: SkyLayer in recipe.layers:
		if layer == null:
			continue
		var row := HBoxContainer.new()
		var on := CheckBox.new()
		on.text = layer.sky_name().capitalize()
		on.button_pressed = layer.enabled
		on.toggled.connect(func(pressed: bool) -> void: layer.enabled = pressed)
		on.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(on)
		if layer is SkyVolumetric:
			_deck_controls(row, layer as SkyVolumetric, compatibility)
		_layer_rows.add_child(row)


func _deck_controls(row: HBoxContainer, deck: SkyVolumetric, compatibility: bool) -> void:
	var quality := OptionButton.new()
	for name: String in QUALITIES:
		quality.add_item(name)
	quality.select(deck.quality)
	quality.item_selected.connect(func(index: int) -> void: deck.quality = index as SkyVolumetric.Quality)
	row.add_child(quality)
	if not compatibility:
		return
	var here := CheckBox.new()
	here.text = "march them here"
	here.button_pressed = deck.on_compatibility == SkyVolumetric.OnCompatibility.DRAW
	here.toggled.connect(
		func(pressed: bool) -> void:
			var draw := SkyVolumetric.OnCompatibility.DRAW
			deck.on_compatibility = draw if pressed else SkyVolumetric.OnCompatibility.FALLBACK
	)
	row.add_child(here)


func _pick_recipe(index: int) -> void:
	composer.recipe = load(_recipes[index])
	_fill_layers()


# Takes a node out of the tree or puts it back where it was: what a game does to turn one off.
func _keep_in_tree(node: Node, on: bool) -> void:
	if on == node.is_inside_tree():
		return
	if on:
		var home: Array = _homes[node]
		var parent := home[0] as Node
		parent.add_child(node)
		parent.move_child(node, mini(home[1] as int, parent.get_child_count() - 1))
	else:
		_homes[node] = [node.get_parent(), node.get_index()]
		node.get_parent().remove_child(node)


func _place(row: HBoxContainer, text: String, where: Vector3, pitch: float) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(
		func() -> void:
			view.global_position = where
			(view as FlyCamera).look(deg_to_rad(pitch), view.rotation.y)
	)
	row.add_child(button)


func _heading(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", 15)
	label.add_theme_color_override(&"font_color", Color(1.0, 0.85, 0.55))
	rows.add_child(label)


func _check(text: String, on: bool, toggled: Callable) -> void:
	var box := CheckBox.new()
	box.text = text
	box.button_pressed = on
	box.toggled.connect(toggled)
	rows.add_child(box)


func _slider(from: float, to: float, value: float, changed: Callable) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = from
	slider.max_value = to
	slider.step = 0.01
	slider.value = value
	slider.custom_minimum_size.x = 180.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(changed)
	return slider


func _labelled(text: String, control: Control, unit := "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 56.0
	row.add_child(label)
	row.add_child(control)
	if not unit.is_empty():
		var after := Label.new()
		after.text = unit
		after.custom_minimum_size.x = 76.0
		after.add_theme_font_size_override(&"font_size", 11)
		row.add_child(after)
	return row


# The composer's wind from a speed (m/s) or a heading (degrees from +X toward +Z); negative: as it is
# (kept here: a wind of 0 has no heading).
func _blow(speed: float, heading: float) -> void:
	if speed >= 0.0:
		_wind_speed = speed
	if heading >= 0.0:
		_wind_heading = deg_to_rad(heading)
	composer.wind = Vector2.from_angle(_wind_heading) * _wind_speed
