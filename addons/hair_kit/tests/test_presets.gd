extends "res://addons/hair_kit/tests/hair_test.gd"

## The kit's presets load as what they are: the kinds and atlases its docs name, each atlas's PNGs exactly what it
## paints with its seed, each material on one of the kit's shaders with textures that exist, the strands and flow of
## one atlas, no parameter its shader does not have and none saved as null; dark hair lets less light through.

const PRESETS := "res://addons/hair_kit/presets"
const SHADERS := "res://addons/hair_kit/shaders/"
## The kinds HairStrandKind's doc names, and the atlases HairStrands' doc names.
const KINDS := [
	"straight",
	"straight_sparse",
	"wavy",
	"wavy_sparse",
	"curly",
	"coily",
	"clumped",
	"flyaway",
	"braid",
	"brow",
	"lash",
	"stubble",
	"fuzz",
]
const ATLASES := ["straight", "wavy", "curly", "braid", "face"]


func _files(folder: String, extension: String) -> Array[String]:
	var found: Array[String] = []
	for file in DirAccess.get_files_at(PRESETS.path_join(folder)):
		if file.get_extension() == extension:
			found.append(PRESETS.path_join(folder).path_join(file))
	return found


func test_every_preset_loads() -> void:
	var count := 0
	for path in _files("kinds", "tres"):
		check(load(path) is HairStrandKind, "%s is a HairStrandKind" % path.get_file())
		count += 1
	for path in _files("strands", "tres"):
		check(load(path) is HairStrands, "%s is a HairStrands" % path.get_file())
		count += 1
	for path in _files("materials", "tres"):
		check(load(path) is ShaderMaterial, "%s is a ShaderMaterial" % path.get_file())
		count += 1
	check(count >= 40, "every preset: %d" % count)
	for kind: String in KINDS:
		check(ResourceLoader.exists(PRESETS.path_join("kinds/%s.tres" % kind)), "the kind %s its doc names" % kind)
	for atlas: String in ATLASES:
		check(ResourceLoader.exists(PRESETS.path_join("strands/%s.tres" % atlas)), "the atlas %s its doc names" % atlas)
	var fur := load(HairShells3D.DEFAULT_FUR) as ShaderMaterial
	check(fur != null and fur.shader.resource_path == SHADERS + "hair_fur_shell.gdshader", "the default fur is fur")


func test_atlases_are_what_they_paint() -> void:
	for path in _files("strands", "tres"):
		var strands := load(path) as HairStrands
		var name := path.get_file().get_basename()
		var whole := strands.columns.size() == 4 and not strands.columns.has(null)
		check(whole, "%s: 4 columns, each a kind" % name)
		var base := path.get_basename()
		check(
			strands.strands_texture != null and strands.strands_texture.resource_path == base + ".png",
			"%s: its strands baked beside it" % name
		)
		check(
			strands.flow_texture != null and strands.flow_texture.resource_path == base + "_flow.png",
			"%s: and its flow" % name
		)
		if strands.strands_texture != null:
			var size := Vector2(strands.column_width * strands.columns.size(), strands.height)
			check(strands.strands_texture.get_size() == size, "%s: %s" % [name, strands.strands_texture.get_size()])
		var painted := strands.paint()
		check(_png(base + ".png").get_data() == (painted["strands"] as Image).get_data(), "%s.png is its paint" % name)
		check(_png(base + "_flow.png").get_data() == (painted["flow"] as Image).get_data(), "and %s_flow.png" % name)


func test_materials() -> void:
	for path in _files("materials", "tres"):
		var material := load(path) as ShaderMaterial
		var name := path.get_file()
		var text := FileAccess.get_file_as_string(path)
		# Its passes' uniforms: a toon material's outline is its next pass.
		var uniforms: Array[String] = []
		var pass_material := material
		while pass_material != null:
			var kit_shader := pass_material.shader != null and pass_material.shader.resource_path.begins_with(SHADERS)
			check(kit_shader, "%s: on one of the kit's shaders" % name)
			if kit_shader:
				for info: Dictionary in pass_material.shader.get_shader_uniform_list():
					uniforms.append(String(info["name"]))
			pass_material = pass_material.next_pass as ShaderMaterial
		if material.shader == null:
			continue
		var stale: Array[String] = []
		var nulls: Array[String] = []
		for found in RegEx.create_from_string("(?m)^shader_parameter/(\\w+) = (.*)$").search_all(text):
			if not uniforms.has(found.get_string(1)):
				stale.append(found.get_string(1))
			if found.get_string(2) == "null":
				nulls.append(found.get_string(1))
		# The editor takes a preset holding a sub-resource as edited when it loads it, and writes it again
		# at every scene save: a toon look's outline is a file of its own.
		check(not text.contains("[sub_resource"), "%s: no resource inside it" % name)
		check(stale.is_empty(), "%s: no parameter its shader lacks: %s" % [name, stale])
		check(nulls.is_empty(), "%s: no parameter saved as null: %s" % [name, nulls])
		var missing: Array[String] = []
		for uniform in uniforms:
			var value: Variant = material.get_shader_parameter(uniform)
			if value is Texture2D and not ResourceLoader.exists((value as Texture2D).resource_path):
				missing.append(uniform)
		check(missing.is_empty(), "%s: its textures exist: %s" % [name, missing])
		var strands := material.get_shader_parameter(&"strands") as Texture2D
		var flow := material.get_shader_parameter(&"flow") as Texture2D
		if strands != null or flow != null:
			var paired := (
				strands != null
				and flow != null
				and flow.resource_path == strands.resource_path.get_basename() + "_flow.png"
			)
			check(paired, "%s: the strands and flow of one atlas" % name)


func test_dark_hair_glows_less() -> void:
	var glow := {}
	for name in ["cards_black", "cards_brown", "cards_blonde"]:
		var material := load(PRESETS.path_join("materials/%s.tres" % name)) as ShaderMaterial
		# Unset, the shader's defaults (hair_cards_body.gdshaderinc).
		var colour_set: Variant = material.get_shader_parameter(&"backlight_color")
		var strength_set: Variant = material.get_shader_parameter(&"backlight_glow")
		var colour: Color = colour_set if colour_set is Color else Color(0.75, 0.6, 0.45)
		var strength: float = strength_set if strength_set is float else 1.5
		glow[name] = strength * maxf(colour.r, maxf(colour.g, colour.b))
	check(
		glow["cards_black"] < glow["cards_brown"] and glow["cards_brown"] < glow["cards_blonde"],
		"black hair glows less than brown from behind, brown less than blonde: %s" % glow
	)


func _png(path: String) -> Image:
	var image := Image.new()
	image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
	return image
