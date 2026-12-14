extends "res://addons/post_kit/tests/post_test.gd"

## The pass's files agree with the node, with no GPU: the rings' size is PostWaves.RING_COUNT, every uniform PostStack
## writes is declared once in post_feed.gdshaderinc, the effects' includes are all in the passes' body, which the
## main pass, the blur pass and the shade pass (unlit and lit) include with the same uniforms, the shade shaders
## carry the line a stencil test replaces, the presets nest (low inside medium inside high), the kicks and the look
## load as the kit ships them, and the glare's knobs (glare_blur, glare_taps) have their ranges and defaults.
## (Whether the shader compiles and draws is the lab's window checks: probe/shot.gd, checks/display_check.gd.)

const DIR := "res://addons/post_kit/shaders"
const FEED := DIR + "/post_feed.gdshaderinc"
const PASS := DIR + "/post.gdshader"
const SHADE := DIR + "/post_shade.gdshader"
const SHADE_LIT := DIR + "/post_shade_lit.gdshader"
const BLUR := DIR + "/post_blur.gdshader"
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
	var blur := FileAccess.get_file_as_string(BLUR)
	for text in [main, shade, lit, blur]:
		check(text.contains('#include "%s"' % BODY), "every shader is the passes' body")
		check(text.contains("blend_premul_alpha"), "they blend with premultiplied alpha")
		check(text.contains("depth_test_disabled"), "and cover the screen")
	check(not main.contains("#define"), "post.gdshader is the main pass")
	check(main.contains("unshaded") and main.contains("shadows_disabled"), "unlit")
	check(blur.contains("#define POSTKIT_BLUR") and not blur.contains("POSTKIT_SHADE"), "post_blur is the blur half")
	check(blur.contains("unshaded") and blur.contains("shadows_disabled"), "unlit too")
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
	check(PostStack.BLUR_SHADER.resource_path == BLUR, "its blur pass")
	var shades := PostStack.SHADE_SHADER.resource_path == SHADE and PostStack.SHADE_LIT_SHADER.resource_path == SHADE_LIT
	check(shades, "and shade pass")


func test_every_shader_has_the_same_uniforms() -> void:
	var main := _uniforms(PostStack.PASS_SHADER)
	check(main.size() > 40, "post.gdshader compiles with its uniforms: %d" % main.size())
	check(main == _uniforms(PostStack.SHADE_SHADER), "post_shade.gdshader has the same ones, in the same order")
	check(main == _uniforms(PostStack.SHADE_LIT_SHADER), "and post_shade_lit.gdshader")
	check(main == _uniforms(PostStack.BLUR_SHADER), "and post_blur.gdshader")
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


func test_the_glare_knobs() -> void:
	var found := {}
	for info in PostStack.PASS_SHADER.get_shader_uniform_list():
		found[info["name"]] = info
	check(found.has(&"glare_blur") and found.has(&"glare_taps"), "the look has glare_blur and glare_taps")
	if not (found.has(&"glare_blur") and found.has(&"glare_taps")):
		return
	var blur: Dictionary = found[&"glare_blur"]
	var taps: Dictionary = found[&"glare_taps"]
	check(blur["type"] == TYPE_FLOAT and _range(blur) == Vector2(0.0, 0.5), "glare_blur: 0 to 0.5")
	check(taps["type"] == TYPE_INT and _range(taps) == Vector2(3.0, 16.0), "glare_taps: 3 to 16")
	# The defaults, from the file (a headless run has no renderer to ask).
	var text := FileAccess.get_file_as_string(DIR + "/post_glare.gdshaderinc")
	var default_blur := RegEx.create_from_string("uniform float glare_blur :[^=]*= ([\\d.]+);").search(text)
	var default_taps := RegEx.create_from_string("uniform int glare_taps :[^=]*= (\\d+);").search(text)
	check(default_blur != null and default_blur.get_string(1) == "0.25", "copies spread by a quarter of their distance")
	check(default_taps != null and default_taps.get_string(1) == "8", "8 taps by default")
	# The look ships without them, so it follows the shader's defaults (read from the file: a renderer
	# fills a loaded look's parameters with the defaults).
	var look := FileAccess.get_file_as_string(LOOK.resource_path)
	check(not look.contains("glare_blur") and not look.contains("glare_taps"), "the default look keeps the defaults")
	var bounds := RegEx.create_from_string("clamp\\(glare_taps, (\\d+), (\\d+)\\)").search(text)
	var clamped := Vector2(-1.0, -1.0)
	if bounds != null:
		clamped = Vector2(bounds.get_string(1).to_float(), bounds.get_string(2).to_float())
	check(clamped == _range(taps), "the shader clamps glare_taps to the inspector's range")
	var stack := stack_in_tree()
	stack.set_look_value(&"glare_blur", 0.4)
	stack.set_look_value(&"glare_taps", 12)
	for copy: ShaderMaterial in [stack.material(), stack.shade_material(), stack.blur_material()]:
		check(is_equal_approx(copy.get_shader_parameter(&"glare_blur"), 0.4), "set_look_value: blur")
		check(copy.get_shader_parameter(&"glare_taps") == 12, "and taps")
	drop(stack)


# The first two numbers of a uniform's hint_range: its low and high ends.
func _range(info: Dictionary) -> Vector2:
	var parts := str(info["hint_string"]).split(",")
	return Vector2(parts[0].to_float(), parts[1].to_float()) if parts.size() >= 2 else Vector2(-1.0, -1.0)


# Each uniform's name, type and hint, in order.
func _uniforms(shader: Shader) -> Array[String]:
	var out: Array[String] = []
	for info in shader.get_shader_uniform_list():
		out.append("%s %d %d %s" % [info["name"], info["type"], info["hint"], info["hint_string"]])
	return out
