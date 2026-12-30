extends "res://addons/stroke_kit/tests/stroke_test.gd"

## StrokeStyle: what it draws, how far it reaches, and that every value gets to the shader.

const SHADERS: Array[String] = ["stroke_canvas", "stroke_canvas_air", "stroke_world", "stroke_world_air"]
const NAMES: Array[String] = ["claw", "blade", "crescent", "fire_whip", "magic_circle", "ink", "ice_crack", "gust"]


func test_a_new_one_draws_nothing() -> void:
	var style := StrokeStyle.new()
	check(not style.draws() and not style.bends(), "everything is off")
	style.fill = gradient(Color.RED)
	check(style.draws() and not style.bends(), "a fill draws and does not read the picture")
	for value: String in ["air_drag", "air_boil", "air_slip", "air_part", "wave_push"]:
		var bends := StrokeStyle.new()
		bends.set(value, 0.5)
		check(bends.bends() and bends.draws(), "%s bends it" % value)


func test_every_value_is_in_the_shader() -> void:
	for file in SHADERS:
		var shader := load("res://addons/stroke_kit/shaders/%s.gdshader" % file) as Shader
		var known := {}
		for info in shader.get_shader_uniform_list():
			known[info["name"]] = true
		if known.is_empty():
			# Headless, Godot does not compile shaders: the names are read from the file.
			var text := FileAccess.get_file_as_string("res://addons/stroke_kit/shaders/stroke.gdshaderinc")
			for found in RegEx.create_from_string("uniform \\w+ (\\w+)").search_all(text):
				known[found.get_string(1)] = true
		for key: StringName in style_with().uniforms():
			check(known.has(String(key)), "%s: %s" % [file, key])


func test_every_value_is_used() -> void:
	var sent := style_with().uniforms()
	var beat := ["title", "hit_at", "stays_open", "flow", "real_time"]
	for info in StrokeStyle.new().get_property_list():
		if not info["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE or not info["usage"] & PROPERTY_USAGE_STORAGE:
			continue
		var name: String = info["name"]
		var is_beat := beat.has(name) or name.ends_with("_time") or name == "arrive_ease"
		check(is_beat or name.begins_with("wave_") or sent.has(StringName(name)), "%s gets to the shader" % name)


func test_it_says_when_it_changes() -> void:
	var style := style_with({"edge": gradient(Color.WHITE), "profile": Curve.new()})
	var said := [0]
	style.changed.connect(func() -> void: said[0] += 1)
	for info in style.get_property_list():
		if info["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and info["type"] == TYPE_FLOAT:
			var before: int = said[0]
			style.set(info["name"], 0.5)
			check(said[0] == before + 1, "%s" % info["name"])
	for part: Resource in [style.fill, style.edge, style.profile]:
		var before: int = said[0]
		part.emit_changed()
		check(said[0] == before + 1, "a point of its %s moved" % part.get_class())
	var old := style.fill
	style.fill = null
	var before: int = said[0]
	old.emit_changed()
	check(said[0] == before, "one it no longer has does not count")


func test_reach_covers_what_it_draws() -> void:
	check(StrokeStyle.new().reach() >= 0.5, "half a width to each side, at least")
	check(style_with({"wander": 1.0}).reach() > 1.4, "and what it wanders")
	check(style_with({"air_drag": 0.2, "air_reach": 2.0}).reach() > 3.5, "and its air")
	check(style_with({"air_reach": 2.0}).reach() < 1.0, "but not an air it does not have")


func test_the_styles_of_the_kit() -> void:
	var files: Array[String] = []
	for file in DirAccess.get_files_at(STYLES):
		files.append(file.get_basename())
	files.sort()
	var wanted := NAMES.duplicate()
	wanted.sort()
	check(files == wanted, "the eight are there: %s" % [files])
	for name in NAMES:
		var style := load(STYLES + name + ".tres") as StrokeStyle
		check(style != null and style.draws() and not style.title.is_empty(), "%s draws and has a name" % name)
		check(style.beat_time() > 0.1 and style.beat_time() < 2.5, "%s lasts %s s" % [name, style.beat_time()])
	for name: String in ["crescent", "magic_circle", "ink"]:
		check(not (load(STYLES + name + ".tres") as StrokeStyle).bends(), "%s never reads the picture" % name)
