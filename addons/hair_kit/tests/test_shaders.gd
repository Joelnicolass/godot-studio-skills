extends "res://addons/hair_kit/tests/hair_test.gd"

## Every shader of the kit compiles, with no GPU: a shader that compiles lists its uniforms, one that does not lists
## none and logs a shader error (the runner fails a test on one). Each lists (at least) the uniforms its doc names,
## its includes resolved; every include is used; the soft variants blend and drop the dithered edge; the fur reads the
## UV2.x HairShells3D writes.

const DIR := "res://addons/hair_kit/shaders"
## What every card shader shares (hair_card_surface.gdshaderinc).
const CARD := ["strands", "flow", "density", "keep_far", "strand_shade", "occlusion", "flutter_m", "flutter_hz"]
## The dithered or cut edge, which the soft variants leave out.
const EDGE := ["edge", "cut"]
const KAJIYA_KAY := [
	"root_color",
	"tip_color",
	"primary_sheen",
	"primary_shift",
	"primary_sharpness",
	"secondary_sheen",
	"secondary_shift",
	"secondary_sharpness",
	"shift_jitter",
	"wrap",
	"backlight_glow",
	"backlight_color",
	"backlight_tightness",
]
const MARSCHNER := [
	"melanin", "redness", "dye", "tip_lighten", "grey", "roughness", "cuticle_tilt_deg", "shine", "backlit"
]
const FUR := [
	"length_m",
	"density",
	"thickness",
	"taper",
	"length_variation",
	"mask",
	"comb",
	"sway_m",
	"sway_hz",
	"root_color",
	"tip_color",
	"pattern",
	"occlusion",
	"strand_shade",
	"sheen_color",
	"sheen_shift",
	"sheen_sharpness",
	"wrap",
]
const TOON := [
	"strands",
	"flow",
	"cut",
	"lit_color",
	"shade_color",
	"shade_at",
	"softness",
	"strand_shade",
	"ring_color",
	"ring_shift",
	"ring_width",
	"ring_breakup",
	"rim_color",
	"rim_width",
	"rim_strength",
]
const OUTLINE := ["outline_color", "outline_px"]


func _expected() -> Dictionary:
	return {
		"hair_cards.gdshader": CARD + EDGE + KAJIYA_KAY,
		"hair_cards_soft.gdshader": CARD + KAJIYA_KAY,
		"hair_physical.gdshader": CARD + EDGE + MARSCHNER,
		"hair_physical_soft.gdshader": CARD + MARSCHNER,
		"hair_fur_shell.gdshader": FUR,
		"hair_toon.gdshader": TOON,
		"hair_toon_outline.gdshader": OUTLINE,
	}


## The names of the uniforms `shader` lists, sorted: none when it does not compile.
func uniforms_of(shader: Shader) -> Array[String]:
	var names: Array[String] = []
	for info: Dictionary in shader.get_shader_uniform_list():
		names.append(String(info["name"]))
	names.sort()
	return names


func _sorted(names: Array) -> Array[String]:
	var sorted: Array[String] = []
	for name: String in names:
		sorted.append(name)
	sorted.sort()
	return sorted


func test_every_shader_compiles() -> void:
	var expected := _expected()
	var files: Array[String] = []
	for file in DirAccess.get_files_at(DIR):
		if file.ends_with(".gdshader"):
			files.append(file)
	check(files.size() == expected.size(), "the kit's %d shaders: %s" % [expected.size(), files])
	for file in files:
		var shader := load(DIR.path_join(file)) as Shader
		check(shader != null and shader.get_mode() == Shader.MODE_SPATIAL, "%s: a spatial shader" % file)
		if shader == null or not expected.has(file):
			check(false, "%s: a shader the test does not know" % file)
			continue
		var found := uniforms_of(shader)
		var missing: Array[String] = []
		for name in _sorted(expected[file] as Array):
			if not found.has(name):
				missing.append(name)
		check(
			not found.is_empty() and missing.is_empty(), "%s compiles with its uniforms; missing: %s" % [file, missing]
		)
		if file.ends_with("_soft.gdshader"):
			check(not found.has("edge") and not found.has("cut"), "%s: no dithered edge" % file)
	check(logged_shader_errors() <= 0, "and no shader error")


func test_a_broken_shader_says_so() -> void:
	# The proof above means something: a shader that does not compile lists no uniform, and says so in the log.
	var toon := load(DIR.path_join("hair_toon.gdshader")) as Shader
	var broken := Shader.new()
	broken.code = toon.code.replace("ALPHA = s.r;", "ALPHA = s.r + not_a_name;")
	check(broken.code != toon.code, "a typo put in")
	check(uniforms_of(broken).is_empty(), "it lists no uniform")
	var logged := logged_shader_errors()
	check(logged != 0, "and logs a shader error: %d" % logged)
	var cards := load(DIR.path_join("hair_cards.gdshader")) as Shader
	var copy := Shader.new()
	copy.code = cards.code
	check(uniforms_of(copy) == uniforms_of(cards) and uniforms_of(copy).has("strands"), "a copy finds its includes too")


func test_includes_and_variants() -> void:
	var everything := ""
	for file in DirAccess.get_files_at(DIR):
		if file.ends_with(".gdshader") or file.ends_with(".gdshaderinc"):
			everything += FileAccess.get_file_as_string(DIR.path_join(file)) + "\n"
	for file in DirAccess.get_files_at(DIR):
		if file.ends_with(".gdshaderinc"):
			check(everything.contains('#include "%s"' % DIR.path_join(file)), "%s is included" % file)
	for soft: String in ["hair_cards_soft", "hair_physical_soft"]:
		var text := FileAccess.get_file_as_string(DIR.path_join(soft + ".gdshader"))
		check(text.contains("#define HAIR_SOFT") and text.contains("depth_prepass_alpha"), "%s blends" % soft)
	for solid: String in ["hair_cards", "hair_physical", "hair_toon"]:
		var text := FileAccess.get_file_as_string(DIR.path_join(solid + ".gdshader"))
		var both := text.contains("cull_disabled") and text.contains("depth_draw_opaque")
		check(both and not text.contains("HAIR_SOFT"), "%s: both faces, solid to the depth buffer" % solid)
	var fur := FileAccess.get_file_as_string(DIR.path_join("hair_fur_shell.gdshader"))
	check(fur.contains("shell = UV2.x;"), "the fur reads how far out each copy is from UV2.x")
	var outline := FileAccess.get_file_as_string(DIR.path_join("hair_toon_outline.gdshader"))
	check(outline.contains("cull_front") and outline.contains("unshaded"), "the outline: an inverted hull, unlit")
