@tool
extends EditorInspectorPlugin

## Editor only: on top of a Rotoscope's inspector, the poses of its beat over the next two seconds
## (editor/roto_beat_strip.gd), what it steps, and «Preview in steps», which plays in steps what the
## animation panel plays on an AnimationPlayer, nothing saved. A RotoBeat opened on its own (a
## preset, a .tres) gets the strip too; one unfolded inside a Rotoscope's inspector does not, the
## Rotoscope's strip shows it already. A random beat gets «Another take».

const STRIP := preload("res://addons/roto_kit/editor/roto_beat_strip.gd")
const PREVIEW := "Preview in steps"
const ANOTHER_TAKE := "Another take"
const NOTE_COLOR := Color(0.7, 0.7, 0.7)
## How often the lines over the strip look again at what the Rotoscope steps (s).
const REFRESH_S := 0.5


func _can_handle(object: Object) -> bool:
	if object is RotoBeat:
		return EditorInterface.get_inspector().get_edited_object() == object
	return object is Rotoscope


func _parse_begin(object: Object) -> void:
	var box := VBoxContainer.new()
	box.name = "RotoKitBeat"
	var strip: Control = STRIP.new()
	strip.name = "Strip"
	strip.set(&"source", object)
	var about := Label.new()
	about.name = "About"
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.add_theme_color_override(&"font_color", NOTE_COLOR)
	var row := HBoxContainer.new()
	var another := Button.new()
	another.name = "AnotherTake"
	another.text = ANOTHER_TAKE
	another.tooltip_text = "Draws another take of the random holds and jitter (only the strip; the run uses rng_seed)."
	another.pressed.connect(func() -> void: strip.set(&"take", (strip.get(&"take") as int) + 1))
	if object is Rotoscope:
		var preview := CheckButton.new()
		preview.name = "Preview"
		preview.text = PREVIEW
		preview.tooltip_text = (
			"Plays in steps what the animation panel plays, here in the editor (not held nor the root"
			+ " motion). Nothing is saved: each mixer gets its own process callback back before a save and"
			+ " when this is off."
		)
		preview.button_pressed = (object as Rotoscope).preview_in_editor
		var rotoscope := object as Rotoscope
		preview.toggled.connect(
			func(on: bool) -> void:
				if is_instance_valid(rotoscope):
					rotoscope.preview_in_editor = on
		)
		row.add_child(preview)
	row.add_child(another)
	box.add_child(about)
	box.add_child(strip)
	box.add_child(row)
	# The lines over the strip and the take button follow the beat as it changes, and what it steps
	# as mixers come and go.
	var refresh := func() -> void:
		if not is_instance_valid(about) or not is_instance_valid(object):
			return
		var beat: RotoBeat = strip.call(&"shown_beat")
		another.visible = beat != null and beat.is_random()
		about.text = describe(object)
	strip.draw.connect(refresh)
	var timer := Timer.new()
	timer.wait_time = REFRESH_S
	timer.autostart = true
	timer.timeout.connect(refresh)
	box.add_child(timer)
	add_custom_control(box)


## The lines over the strip: for a Rotoscope what it steps, then the beat's poses a second.
static func describe(object: Object) -> String:
	var lines := PackedStringArray()
	if object is Rotoscope:
		var rotoscope := object as Rotoscope
		var names := PackedStringArray()
		for mixer in rotoscope.found_mixers():
			names.append(mixer.name)
		for skeleton in rotoscope.found_skeletons():
			names.append("%s (modifiers)" % skeleton.name)
		var held := 0
		for node in rotoscope.held:
			held += 1 if node != null else 0
		if held > 0:
			names.append("%d held" % held)
		lines.append("Steps: %s." % (", ".join(names) if not names.is_empty() else "nothing yet"))
	var beat: RotoBeat = (object as Rotoscope).beat if object is Rotoscope else object as RotoBeat
	if beat == null:
		lines.append("No beat: everything moves every frame.")
	else:
		lines.append(
			(
				"%s poses a second on average (%s fps, each pose %s steps). The next %d s:"
				% [
					_number(beat.poses_per_second()),
					_number(beat.fps),
					_number(beat.average_hold()),
					int(STRIP.WINDOW_S)
				]
			)
		)
	return "\n".join(lines)


# A number as a person writes it: 12, 7.41.
static func _number(value: float) -> String:
	var text := String.num(value, 2)
	return text.trim_suffix(".0") if text.ends_with(".0") else text
