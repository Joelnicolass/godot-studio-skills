extends SceneTree

## Makes the kit's presets: the strand kinds, the strand atlases and the materials. Two passes, as an
## atlas has to be imported before a material can point at it:
##   godot --headless --path hairkit_lab --script res://tools/make_presets.gd -- paint
##   godot --headless --path hairkit_lab --import
##   godot --headless --path hairkit_lab --script res://tools/make_presets.gd -- materials
## Run it again only to change the presets; it overwrites them.

const PRESETS := "res://addons/hair_kit/presets/"

# Each kind's numbers (the rest as HairStrandKind's defaults).
const KINDS := {
	"straight": {"count": 80, "width_px": 1.8, "taper": 0.4, "shortest": 0.8, "spread": 0.9, "wave": 0.004},
	"straight_sparse": {"count": 40, "width_px": 2.0, "taper": 0.35, "shortest": 0.6, "spread": 0.75, "wave": 0.006},
	"wavy": {"count": 70, "width_px": 2.0, "shortest": 0.8, "spread": 0.85, "wave": 0.045, "waves": 2.5},
	"wavy_sparse": {"count": 36, "width_px": 2.2, "shortest": 0.6, "spread": 0.75, "wave": 0.05, "waves": 2.2},
	"curly": {"count": 70, "width_px": 2.0, "shortest": 0.7, "spread": 0.75, "curl": 0.07, "curls": 9.0, "frizz": 0.01},
	"coily":
	{"count": 120, "width_px": 1.4, "shortest": 0.75, "spread": 0.9, "curl": 0.05, "curls": 26.0, "frizz": 0.03},
	"clumped":
	{"count": 80, "width_px": 1.8, "shortest": 0.65, "spread": 0.9, "clumps": 3, "clump_pull": 0.75, "wave": 0.01},
	"flyaway":
	{
		"count": 14,
		"width_px": 1.2,
		"taper": 0.2,
		"shortest": 0.35,
		"spread": 1.0,
		"lean_deg": 6.0,
		"frizz": 0.06,
		"wave": 0.02,
	},
	"braid": {"count": 96, "width_px": 2.0, "shortest": 0.95, "spread": 0.9, "braid_crossings": 9.0},
	"stubble":
	{
		"count": 260,
		"width_px": 1.6,
		"taper": 0.5,
		"shortest": 0.015,
		"longest": 0.04,
		"start_spread": 1.0,
		"spread": 1.0,
		"lean_deg": 25.0,
		"wave": 0.0,
	},
	"brow":
	{
		"count": 150,
		"width_px": 2.4,
		"taper": 0.2,
		"shortest": 0.16,
		"longest": 0.3,
		"start_spread": 1.0,
		"spread": 0.5,
		"lean_deg": 10.0,
		"bend": -0.06,
		"wave": 0.0,
	},
	"lash": {"count": 34, "width_px": 2.4, "taper": 0.15, "shortest": 0.7, "spread": 0.95, "bend": 0.25, "wave": 0.0},
	"fuzz":
	{
		"count": 90,
		"width_px": 0.9,
		"taper": 0.3,
		"shortest": 0.03,
		"longest": 0.08,
		"start_spread": 1.0,
		"spread": 1.0,
		"lean_deg": 15.0,
		"frizz": 0.03,
		"wave": 0.0,
	},
}

# Each atlas: its four columns (the roles the kit's Blender script lays its cards on).
const ATLASES := {
	"straight": ["straight", "straight_sparse", "clumped", "flyaway"],
	"wavy": ["wavy", "wavy_sparse", "clumped", "flyaway"],
	"curly": ["curly", "coily", "curly", "flyaway"],
	"braid": ["braid", "braid", "clumped", "flyaway"],
	"face": ["brow", "lash", "stubble", "fuzz"],
}

# Each material: its shader, its atlas and its numbers.
const MATERIALS := {
	"cards_black":
	{
		"shader": "hair_cards",
		"atlas": "straight",
		"root_color": Color(0.012, 0.01, 0.009),
		"tip_color": Color(0.05, 0.042, 0.035),
		"primary_sheen": Color(0.16, 0.16, 0.155),
		"secondary_sheen": Color(0.08, 0.065, 0.06),
		"backlight_color": Color(0.3, 0.24, 0.2),
		"backlight_glow": 0.6,
	},
	"cards_brown":
	{
		"shader": "hair_cards",
		"atlas": "straight",
		"root_color": Color(0.035, 0.018, 0.009),
		"tip_color": Color(0.16, 0.085, 0.04),
		"secondary_sheen": Color(0.34, 0.22, 0.12),
		"backlight_color": Color(0.7, 0.42, 0.2),
		"backlight_glow": 1.0,
	},
	"cards_blonde":
	{
		"shader": "hair_cards",
		"atlas": "wavy",
		"root_color": Color(0.22, 0.14, 0.065),
		"tip_color": Color(0.55, 0.42, 0.24),
		"primary_sheen": Color(0.5, 0.48, 0.44),
		"secondary_sheen": Color(0.5, 0.38, 0.2),
		"backlight_color": Color(1.0, 0.8, 0.5),
	},
	"cards_ginger":
	{
		"shader": "hair_cards",
		"atlas": "curly",
		"root_color": Color(0.12, 0.03, 0.008),
		"tip_color": Color(0.42, 0.13, 0.035),
		"secondary_sheen": Color(0.5, 0.2, 0.06),
		"backlight_color": Color(1.0, 0.5, 0.25),
	},
	"cards_grey":
	{
		"shader": "hair_cards",
		"atlas": "straight",
		"root_color": Color(0.25, 0.25, 0.25),
		"tip_color": Color(0.5, 0.5, 0.5),
		"strand_shade": 0.7,
		"secondary_sheen": Color(0.35, 0.35, 0.36),
		"backlight_color": Color(0.7, 0.7, 0.72),
	},
	"cards_soft_face":
	{
		"shader": "hair_cards_soft",
		"atlas": "face",
		"root_color": Color(0.02, 0.014, 0.01),
		"tip_color": Color(0.05, 0.035, 0.025),
		"root_fade": 0.0,
	},
	"physical_black": {"shader": "hair_physical", "atlas": "straight", "melanin": 0.85, "redness": 0.05},
	"physical_brown": {"shader": "hair_physical", "atlas": "straight", "melanin": 0.45, "redness": 0.15},
	"physical_blonde": {"shader": "hair_physical", "atlas": "wavy", "melanin": 0.28, "redness": 0.25},
	"physical_platinum":
	{"shader": "hair_physical", "atlas": "straight", "melanin": 0.12, "redness": 0.05, "roughness": 0.35},
	"physical_auburn": {"shader": "hair_physical", "atlas": "curly", "melanin": 0.55, "redness": 0.9},
	"physical_ginger": {"shader": "hair_physical", "atlas": "wavy", "melanin": 0.3, "redness": 1.0},
	"physical_salt_pepper":
	{"shader": "hair_physical", "atlas": "straight", "melanin": 0.6, "redness": 0.05, "grey": 0.45},
	"physical_dyed_teal":
	{"shader": "hair_physical", "atlas": "straight", "melanin": 0.18, "redness": 0.0, "dye": Color(0.35, 0.85, 0.8)},
	"physical_coily": {"shader": "hair_physical", "atlas": "curly", "melanin": 0.75, "redness": 0.1, "roughness": 0.6},
	"physical_braid": {"shader": "hair_physical", "atlas": "braid", "melanin": 0.5, "redness": 0.3},
	"physical_soft_face":
	{"shader": "hair_physical_soft", "atlas": "face", "melanin": 0.7, "redness": 0.1, "root_fade": 0.0},
	"toon_violet": {"shader": "hair_toon", "atlas": "", "outline": true},
	"toon_blonde":
	{
		"shader": "hair_toon",
		"atlas": "",
		"outline": true,
		"lit_color": Color(0.95, 0.78, 0.42),
		"shade_color": Color(0.72, 0.45, 0.25),
		"ring_color": Color(1.0, 0.97, 0.85),
		"rim_color": Color(1.0, 0.95, 0.8),
	},
	"toon_black":
	{
		"shader": "hair_toon",
		"atlas": "",
		"outline": true,
		"lit_color": Color(0.12, 0.12, 0.17),
		"shade_color": Color(0.04, 0.04, 0.08),
		"ring_color": Color(0.55, 0.6, 0.75),
		"rim_color": Color(0.5, 0.55, 0.7),
	},
	"toon_cards": {"shader": "hair_toon", "atlas": "straight"},
	"toon_face":
	{
		"shader": "hair_toon",
		"atlas": "face",
		"lit_color": Color(0.1, 0.06, 0.12),
		"shade_color": Color(0.05, 0.03, 0.07),
		"ring_width": 0.0,
		"rim_strength": 0.0,
	},
	"fur_short": {"shader": "hair_fur_shell"},
	"fur_long":
	{
		"shader": "hair_fur_shell",
		"length_m": 0.04,
		"density": 160.0,
		"thickness": 0.9,
		"comb": Vector3(0.0, -0.02, 0.0),
		"root_color": Color(0.16, 0.14, 0.12),
		"tip_color": Color(0.75, 0.7, 0.64),
	},
	"fur_stubble":
	{
		"shader": "hair_fur_shell",
		"length_m": 0.0015,
		"density": 700.0,
		"thickness": 0.45,
		"length_variation": 0.3,
		"comb": Vector3.ZERO,
		"sway_m": 0.0,
		"root_color": Color(0.03, 0.022, 0.018),
		"tip_color": Color(0.06, 0.045, 0.035),
	},
	"fur_velvet":
	{
		"shader": "hair_fur_shell",
		"length_m": 0.003,
		"density": 900.0,
		"thickness": 0.9,
		"taper": 0.6,
		"length_variation": 0.15,
		"comb": Vector3.ZERO,
		"sway_m": 0.0,
		"root_color": Color(0.28, 0.05, 0.08),
		"tip_color": Color(0.62, 0.14, 0.2),
		"sheen_color": Color(0.6, 0.35, 0.4),
	},
}


func _initialize() -> void:
	var step := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else ""
	if step == "paint":
		_paint()
	elif step == "materials":
		_materials()
	else:
		printerr("make_presets: say paint or materials after --")
	quit()


func _paint() -> void:
	for name: String in KINDS:
		var kind := HairStrandKind.new()
		var numbers: Dictionary = KINDS[name]
		for key: String in numbers:
			kind.set(key, numbers[key])
		_save(kind, PRESETS + "kinds/%s.tres" % name)
	for name: String in ATLASES:
		var strands := HairStrands.new()
		var columns: Array[HairStrandKind] = []
		for kind_name: String in ATLASES[name]:
			columns.append(load(PRESETS + "kinds/%s.tres" % kind_name) as HairStrandKind)
		strands.columns = columns
		strands.rng_seed = 1 + ATLASES.keys().find(name)
		var path := PRESETS + "strands/%s.tres" % name
		_save(strands, path)
		strands.take_over_path(path)
		var error := strands.bake()
		print("painted ", path, " ", error_string(error))


func _materials() -> void:
	for name: String in ATLASES:
		var path := PRESETS + "strands/%s.tres" % name
		var strands := load(path) as HairStrands
		strands.strands_texture = load(path.get_basename() + ".png") as Texture2D
		strands.flow_texture = load(path.get_basename() + "_flow.png") as Texture2D
		_save(strands, path)
	# The toon looks' outline, a file of its own that they share: a preset holding it inside (a
	# sub-resource) is taken as edited when the editor loads it, so every scene save wrote it again.
	var outline_path := PRESETS + "materials/toon_outline.tres"
	var outline := ShaderMaterial.new()
	outline.shader = load("res://addons/hair_kit/shaders/hair_toon_outline.gdshader") as Shader
	_save(outline, outline_path)
	outline = ResourceLoader.load(outline_path, "", ResourceLoader.CACHE_MODE_REPLACE) as ShaderMaterial
	for name: String in MATERIALS:
		var numbers: Dictionary = MATERIALS[name]
		var material := ShaderMaterial.new()
		material.shader = load("res://addons/hair_kit/shaders/%s.gdshader" % numbers["shader"]) as Shader
		var atlas: String = numbers.get("atlas", "")
		if not atlas.is_empty():
			var strands := load(PRESETS + "strands/%s.tres" % atlas) as HairStrands
			material.set_shader_parameter(&"strands", strands.strands_texture)
			material.set_shader_parameter(&"flow", strands.flow_texture)
		for key: String in numbers:
			if key in ["shader", "atlas", "outline"]:
				continue
			material.set_shader_parameter(key, numbers[key])
		if numbers.get("outline", false):
			material.next_pass = outline
		_save(material, PRESETS + "materials/%s.tres" % name)


func _save(resource: Resource, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var error := ResourceSaver.save(resource, path)
	if error != OK:
		printerr("make_presets: cannot save ", path, ": ", error_string(error))
		return
	# With no renderer the shaders give no defaults, and every parameter left alone is saved as null:
	# leave those out, so each one takes its shader's default.
	var text := FileAccess.get_file_as_string(path)
	var kept := PackedStringArray()
	for line in text.split("\n"):
		if not (line.begins_with("shader_parameter/") and line.ends_with(" = null")):
			kept.append(line)
	FileAccess.open(path, FileAccess.WRITE).store_string("\n".join(kept))
