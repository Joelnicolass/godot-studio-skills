extends "res://addons/roto_kit/tests/roto_test.gd"

## RotoBeat: on twos by default, its numbers kept in range, what each preset is, and the inspector showing only the
## fields of the holds it uses.

const PRESETS := "res://addons/roto_kit/presets"


func test_defaults_are_on_twos() -> void:
	var beat := RotoBeat.new()
	check(beat.fps == 24.0 and beat.holds == RotoBeat.Holds.PATTERN, "24 fps, by a pattern")
	check(beat.pattern == PackedInt32Array([2]), "each pose 2 steps")
	check(near(beat.average_hold(), 2.0) and near(beat.poses_per_second(), 12.0), "12 poses a second")
	check(not beat.is_random(), "on twos draws no random number")


func test_numbers_in_range_and_changed() -> void:
	var beat := RotoBeat.new()
	var changes := [0]
	beat.changed.connect(func() -> void: changes[0] += 1)
	beat.fps = -5.0
	check(beat.fps > 0.0, "fps never 0 or below: %f" % beat.fps)
	beat.hold_chance = 2.0
	check(beat.hold_chance == 1.0, "hold_chance at most 1")
	beat.max_hold = 0
	check(beat.max_hold == 1, "max_hold at least 1")
	beat.jitter = 0.9
	check(beat.jitter == 0.5, "jitter at most half a hold")
	beat.pattern = PackedInt32Array([1, 3])
	beat.holds = RotoBeat.Holds.RANDOM
	check(changes[0] == 6, "each change says so: %d" % changes[0])


func test_average_hold() -> void:
	var beat := RotoBeat.new()
	beat.pattern = PackedInt32Array([2, 2, 1, 3])
	check(near(beat.average_hold(), 2.0), "2, 2, 1, 3: 2 on average")
	beat.pattern = PackedInt32Array([0, 2])
	check(near(beat.average_hold(), 1.5), "a hold below 1 counts as 1")
	beat.pattern = PackedInt32Array()
	check(near(beat.average_hold(), 1.0), "an empty pattern: 1")
	beat.holds = RotoBeat.Holds.RANDOM
	beat.hold_chance = 0.35
	beat.max_hold = 2
	check(near(beat.average_hold(), 1.35), "35 %% for a second step: 1.35 (%f)" % beat.average_hold())
	beat.max_hold = 3
	check(near(beat.average_hold(), 1.0 + 0.35 + 0.35 * 0.35), "and a third: 1.4725")
	beat.hold_chance = 0.0
	check(near(beat.average_hold(), 1.0) and not beat.is_random(), "no chance: 1 step, nothing random")
	beat.jitter = 0.1
	check(beat.is_random(), "jitter draws numbers")


func test_presets() -> void:
	var expected := {
		"on_ones": [24.0, 24.0, false],
		"on_twos": [24.0, 12.0, false],
		"on_threes": [24.0, 8.0, false],
		"hand_drawn": [10.0, 10.0 / 1.35, true],
		"stop_motion": [12.0, 12.0 / 1.2, true],
	}
	for preset: String in expected:
		var beat := load(PRESETS.path_join(preset + ".tres")) as RotoBeat
		var values: Array = expected[preset]
		check(beat != null, "%s is a RotoBeat" % preset)
		if beat == null:
			continue
		check(beat.fps == values[0], "%s: %s fps (%f)" % [preset, values[0], beat.fps])
		check(
			near(beat.poses_per_second(), values[1] as float),
			"%s: %f poses a second (%f)" % [preset, values[1], beat.poses_per_second()]
		)
		check(beat.is_random() == values[2], "%s draws random numbers: %s" % [preset, values[2]])
	var stop := load(PRESETS.path_join("stop_motion.tres")) as RotoBeat
	check(near(stop.jitter, 0.15), "stop motion moves its steps a little")


func test_inspector_shows_the_fields_of_its_holds() -> void:
	var beat := RotoBeat.new()
	check(_shown(beat, "pattern") and not _shown(beat, "hold_chance"), "PATTERN: the pattern, not the chance")
	check(not _shown(beat, "max_hold"), "PATTERN: not max_hold")
	beat.holds = RotoBeat.Holds.RANDOM
	check(_shown(beat, "hold_chance") and _shown(beat, "max_hold"), "RANDOM: the chance and max_hold")
	check(not _shown(beat, "pattern"), "RANDOM: not the pattern")
	check(_stored(beat, "pattern"), "a hidden field is still saved")


func _shown(beat: RotoBeat, field: String) -> bool:
	for property in beat.get_property_list():
		if property["name"] == field:
			return (property["usage"] as int) & PROPERTY_USAGE_EDITOR != 0
	return false


func _stored(beat: RotoBeat, field: String) -> bool:
	for property in beat.get_property_list():
		if property["name"] == field:
			return (property["usage"] as int) & PROPERTY_USAGE_STORAGE != 0
	return false
