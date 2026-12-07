extends "res://addons/post_kit/tests/post_test.gd"

## The pass's files agree with the node, with no GPU: the rings' size is PostWaves.RING_COUNT, every uniform PostStack
## writes is declared once in post_feed.gdshaderinc, the effects' includes are all in the passes' body, which the
## main pass and the shade pass (unlit and lit) include with the same uniforms, the shade shaders carry the line a
## stencil test replaces, the presets nest (low inside medium inside high), the kicks and the look load as the kit
## ships them.
## (Whether the shader compiles and draws is the lab's window checks: probe/shot.gd, checks/display_check.gd.)

const DIR := "res://addons/post_kit/shaders"
const FEED := DIR + "/post_feed.gdshaderinc"
const PASS := DIR + "/post.gdshader"
const SHADE := DIR + "/post_shade.gdshader"
const SHADE_LIT := DIR + "/post_shade_lit.gdshader"
const BODY := DIR + "/post_pass.gdshaderinc"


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
	var body := FileAccess.get_file_as_string(BODY)
	for file in DirAccess.get_files_at(DIR):
		if file.ends_with(".gdshaderinc") and DIR.path_join(file) != BODY:
			check(body.contains('#include "%s"' % DIR.path_join(file)), "the pass's body includes %s" % file)
	var main := FileAccess.get_file_as_string(PASS)
	var shade := FileAccess.get_file_as_string(SHADE)
	var lit := FileAccess.get_file_as_string(SHADE_LIT)
	for text in [main, shade, lit]:
		check(text.contains('#include "%s"' % BODY), "every shader is the passes' body")
		check(text.contains("blend_premul_alpha"), "they blend with premultiplied alpha")
		check(text.contains("depth_test_disabled"), "and cover the screen")
	check(not main.contains("#define"), "post.gdshader is the main pass")
	check(main.contains("unshaded") and main.contains("shadows_disabled"), "unlit")
	for text: String in [shade, lit]:
		check(text.contains("#define POSTKIT_SHADE"), "the shade shaders are the body's shade half")
		var mark := text.find(PostStack.STENCIL_MARK)
		var once := text.count(PostStack.STENCIL_MARK) == 1
		check(mark > text.find("render_mode") and once, "with the stencil line after the render modes")
	check(shade.contains("unshaded") and not shade.contains("#define POSTKIT_LIT"), "post_shade.gdshader is unlit")
	check(not lit.contains("unshaded") and not lit.contains("shadows_disabled"), "post_shade_lit is lit, with shadows")
	check(lit.contains("ambient_light_disabled") and lit.contains("specular_disabled"), "by the sun's light() alone")
	check(lit.contains("#define POSTKIT_LIT"), "the shade half's lit part")
	check(PostStack.PASS_SHADER.resource_path == PASS, "the stack's main pass")
	var shades := PostStack.SHADE_SHADER.resource_path == SHADE and PostStack.SHADE_LIT_SHADER.resource_path == SHADE_LIT
	check(shades, "and shade pass")


func test_every_shader_has_the_same_uniforms() -> void:
	var main := _uniforms(PostStack.PASS_SHADER)
	check(main.size() > 40, "post.gdshader compiles with its uniforms: %d" % main.size())
	check(main == _uniforms(PostStack.SHADE_SHADER), "post_shade.gdshader has the same ones, in the same order")
	check(main == _uniforms(PostStack.SHADE_LIT_SHADER), "and post_shade_lit.gdshader")
	var stencil := Shader.new()
	var test := "stencil_mode read, compare_not_equal, 9;"
	stencil.code = PostStack.SHADE_LIT_SHADER.code.replace(PostStack.STENCIL_MARK, test)
	check(main == _uniforms(stencil), "and a copy with a stencil test")


func test_presets_nest() -> void:
	var low := LOW.switches()
	var medium := MEDIUM.switches()
	var high := HIGH.switches()
	for effect: int in PostStack.Effect.values():
		check(not low[effect] or medium[effect], "what low runs, medium runs: %s" % PostStack.SWITCHES[effect])
		check(not medium[effect] or high[effect], "what medium runs, high runs: %s" % PostStack.SWITCHES[effect])
		check(high[effect], "high runs everything: %s" % PostStack.SWITCHES[effect])
	check(PostPreset.new().switches() == high, "a new preset is everything on")
	check(not medium[PostStack.Effect.GOD_RAYS] and not medium[PostStack.Effect.AO], "god rays and AO only in high")
	check(medium[PostStack.Effect.CONTACT_SHADOWS] and not low[PostStack.Effect.CONTACT_SHADOWS], "contact from medium")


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


# Each uniform's name, type and hint, in order.
func _uniforms(shader: Shader) -> Array[String]:
	var out: Array[String] = []
	for info in shader.get_shader_uniform_list():
		out.append("%s %d %d %s" % [info["name"], info["type"], info["hint"], info["hint_string"]])
	return out
