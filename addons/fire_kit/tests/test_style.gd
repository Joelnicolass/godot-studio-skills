extends "res://addons/fire_kit/tests/fire_test.gd"

## The styles that come with the kit, and one of the game's.


func test_every_style_is_whole() -> void:
	var files: Array[String] = []
	for file in ResourceLoader.list_directory(STYLES):
		files.append(file.get_basename())
	files.sort()
	var names := NAMES.duplicate()
	names.sort()
	check(files == names, "the six: %s" % [files])
	for name in NAMES:
		var style := load(STYLES + name + ".tres") as FlameStyle
		check(style != null and style.colors != null and style.fuel > 0.0 and style.energy > 0.0, name)
		check(style.colors.sample(0.8).a > 0.1, "%s: its hottest flames hide something of what is behind" % name)


func test_it_tells_what_changed() -> void:
	var style := FlameStyle.new()
	var told: Array[int] = [0]
	style.changed.connect(func() -> void: told[0] += 1)
	var silent: Array[String] = []
	for property in style.get_property_list():
		if not property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE or property["name"].begins_with("_"):
			continue
		var before := told[0]
		var name: String = property["name"]
		style.set(name, Gradient.new() if name == "colors" else style.get(name))
		if told[0] == before:
			silent.append(name)
	check(silent.is_empty(), "every value tells it, so the editor shows it: %s" % [silent])


func test_its_colours() -> void:
	var style := FlameStyle.new()
	check(style.ramp() != null, "with no colours, it does not break")
	style.colors = Gradient.new()
	var first := style.ramp()
	check(style.ramp() == first, "one texture, not one each time")
	style.colors.set_color(0, Color.RED)
	check(style.ramp() != first, "a colour moved: another")
