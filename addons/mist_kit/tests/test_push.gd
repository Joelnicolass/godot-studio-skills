extends "res://addons/mist_kit/tests/mist_test.gd"

## An effect is a resource: what it packs for the simulation, and the kit's presets.

const PRESETS := "res://addons/mist_kit/presets"


func test_packed() -> void:
	var push := MistPush.new()
	push.radius = 2.0
	push.clear = 1.0
	push.thicken = 2.0
	push.lift = 3.0
	push.drag = 0.4
	push.outward = 5.0
	push.swirl = -6.0
	push.heap = 0.7
	push.wake = 0.8
	var packed := push.packed(Vector2(0.25, 0.75), Vector2(1.0, -1.0), 0.5)
	check(packed[0] == Vector4(0.25, 0.75, 2.0, 0.5), "where: %s" % packed[0])
	check(packed[1] == Vector4(1.0, -1.0, 5.0, -6.0), "motion: %s" % packed[1])
	check(packed[2].is_equal_approx(Vector4(1.0, 2.0, 3.0, 0.4)), "change: %s" % packed[2])
	check(packed[3].is_equal_approx(Vector4(0.7, 0.8, 0.0, 0.0)), "trail: %s" % packed[3])


func test_presets() -> void:
	var found := {}
	for file in DirAccess.get_files_at(PRESETS):
		if file.ends_with(".tres"):
			found[file.get_basename()] = load(PRESETS.path_join(file)) as MistPush
	check(found.size() == 5, "five presets: %s" % [found.keys()])
	for name: String in found:
		check(found[name] != null and found[name].radius > 0.0, "%s is a MistPush with a radius" % name)
	var walk: MistPush = found["walk"]
	check(walk.clear > 0.0 and walk.heap > 0.0 and walk.wake > 0.0, "walk: a furrow, heaps at its sides, eddies behind")
	check(walk.drag == 0.0, "walk drags nothing (it would fill its own furrow)")
	check(found["sweep"].drag > 0.0, "a sweep drags the mist along")
	check(found["gust"].outward > 0.0, "a gust pushes out")
	check(found["whirl"].swirl != 0.0, "a whirl turns")
	check(found["plume"].lift > 0.0 and found["plume"].thicken > 0.0, "a plume thickens and lifts")
	check(MistField3D.WALK == found["walk"], "the field's default effect is the walk preset")
