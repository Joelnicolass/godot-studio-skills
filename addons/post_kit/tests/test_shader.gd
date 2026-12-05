extends "res://addons/post_kit/tests/post_test.gd"

## The pass's files agree with the node, with no GPU: the rings' size is PostWaves.RING_COUNT, every uniform PostStack
## writes is declared once in post_feed.gdshaderinc, the effects' includes are all in post.gdshader, the presets nest
## (low inside medium inside high, the costly effects only in high), the kicks and the look load as the kit ships them.
## (Whether the shader compiles and draws is the lab's window checks: probe/shot.gd, checks/display_check.gd.)

const DIR := "res://addons/post_kit/shaders"
const FEED := DIR + "/post_feed.gdshaderinc"
const PASS := DIR + "/post.gdshader"


func test_the_ring_count_agrees() -> void:
	var text := FileAccess.get_file_as_string(FEED)
	var constant := RegEx.create_from_string("const int POSTKIT_RINGS = (\\d+);").search(text)
	check(constant != null and int(constant.get_string(1)) == PostWaves.RING_COUNT, "POSTKIT_RINGS is RING_COUNT")
	var array := RegEx.create_from_string("uniform vec4 rings\\[(\\d+)\\];").search(text)
	check(array != null and int(array.get_string(1)) == PostWaves.RING_COUNT, "rings[] holds RING_COUNT")


func test_every_fed_uniform_is_declared_once() -> void:
	var feed := FileAccess.get_file_as_string(FEED)
	var everything := ""
	for file in DirAccess.get_files_at(DIR):
		if file.ends_with(".gdshaderinc") or file.ends_with(".gdshader"):
			everything += FileAccess.get_file_as_string(DIR.path_join(file)) + "\n"
	for name in PostStack.FED:
		var declared := RegEx.create_from_string("uniform [\\w]+ %s\\b" % name)
		check(declared.search(feed) != null, "%s is in post_feed" % name)
		check(declared.search_all(everything).size() == 1, "%s is declared once" % name)
	for name in PostStack.SWITCHES:
		check(PostStack.FED.has(name), "the switch %s is fed" % name)
	check(PostStack.SWITCHES.size() == PostStack.Effect.size(), "one switch per effect")


func test_the_pass_includes_every_effect() -> void:
	var text := FileAccess.get_file_as_string(PASS)
	for file in DirAccess.get_files_at(DIR):
		if file.ends_with(".gdshaderinc"):
			check(text.contains('#include "%s"' % DIR.path_join(file)), "post.gdshader includes %s" % file)
	check(text.contains("blend_premul_alpha"), "it blends with premultiplied alpha")
	check(text.contains("depth_test_disabled") and text.contains("unshaded"), "it covers the screen, unlit")


func test_presets_nest() -> void:
	var low := LOW.switches()
	var medium := MEDIUM.switches()
	var high := HIGH.switches()
	for effect: int in PostStack.Effect.values():
		check(not low[effect] or medium[effect], "what low runs, medium runs: %s" % PostStack.SWITCHES[effect])
		check(not medium[effect] or high[effect], "what medium runs, high runs: %s" % PostStack.SWITCHES[effect])
		check(high[effect], "high runs everything: %s" % PostStack.SWITCHES[effect])
	check(PostPreset.new().switches() == high, "a new preset is everything on")
	check(not medium[PostStack.Effect.GOD_RAYS] and not medium[PostStack.Effect.AO], "the costly effects only in high")


func test_kicks_and_look_load() -> void:
	for kick: PostKick in [BLAST, HIT, BOOM]:
		check(
			kick.ring_bend > 0.0 and kick.ring_radius > 0.0 and kick.ring_s > 0.0, "%s has a ring" % kick.resource_path
		)
	check(HIT.ring_bend < BLAST.ring_bend and BLAST.ring_bend < BOOM.ring_bend, "hit, blast, boom: stronger each")
	check(BOOM.lens_pulse > 0.0 and BLAST.lens_pulse == 0.0, "only the boom pulses the lens")
	check(PostStack.DEFAULT_KICK == BLAST, "fire() with no kick plays the blast")
	check(LOOK.shader != null and LOOK.shader.resource_path == PASS, "the default look draws post.gdshader")
	check(LOOK.render_priority == Material.RENDER_PRIORITY_MAX, "after every other transparent thing")
	check(PostStack.DEFAULT_LOOK == LOOK, "a stack with no look uses it")
