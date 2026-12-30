extends "res://addons/filter_kit/tests/filter_test.gd"

## FilterStyle: every stage is off at 0 and draws() says so, its uniforms are the shader's, the palette is prepared
## for each mode, palette files are read, and the 22 styles load and draw.

const NEUTRAL_LUT := preload("res://addons/filter_kit/luts/neutral.png")
const IDS: Array[String] = [
	"bloom",
	"cold",
	"crt",
	"diorama",
	"diorama_polished",
	"endesga_32",
	"film",
	"game_boy",
	"game_boy_color",
	"game_boy_pocket",
	"ink",
	"nes",
	"noir",
	"one_bit_classic",
	"one_bit_ink",
	"pico_8",
	"pixel_chunky",
	"pixel_fine",
	"sepia",
	"sweetie_16",
	"teal_orange",
	"warm",
]


func test_draws_only_with_a_stage_on() -> void:
	check(not FilterStyle.new().draws(), "a new style draws nothing")
	var stages := {
		"pixel_size": 4.0,
		"lens_curve": 0.08,
		"lens_fringe": 2.0,
		"lens_blur": 8.0,
		"lens_barrel": 0.4,
		"shutter_open": 0.01,
		"shutter_roll": 0.01,
		"warp_bend": 10.0,
		"warp_smear": 10.0,
		"spot_dim": 0.5,
		"spot_blur": 8.0,
		"compression_strength": 0.5,
		"blur_size": 4.0,
		"bloom_strength": 0.5,
		"outline_width": 1.0,
		"exposure": 1.2,
		"contrast": 1.1,
		"saturation": 0.5,
		"gamma": 1.2,
		"temperature": 0.3,
		"tint": -0.3,
		"split_strength": 0.5,
		"mono": 1.0,
		"fade": 0.1,
		"lut_picture": NEUTRAL_LUT,
		"palette_colors": PackedColorArray([Color.BLACK, Color.WHITE]),
		"levels": 8.0,
		"crt_curve": 0.05,
		"crt_scanlines": 0.4,
		"crt_mask": 0.2,
		"crt_fringe": 0.5,
		"crt_brightness": 1.2,
		"grain_strength": 0.1,
		"vignette_strength": 0.3,
	}
	for key: String in stages:
		check(style_with({key: stages[key]}).draws(), "%s on draws" % key)
	check(not style_with({"pixel_size": 4.0, "amount": 0.0}).draws(), "amount 0 draws nothing")
	# Settings of a stage that is off do not make it draw.
	check(not (style_with({"dither_strength": 1.0, "blur_center": 0.2, "bloom_threshold": 0.1}).draws()), "knobs alone")
	var camera_knobs := {
		"mono_keep": 1.0,
		"grain_shadows": 1.0,
		"compression_size": 16.0,
		"lens_sharp": 0.2,
		"warp_fringe": 1.0,
		"spot_warp": 1.0
	}
	check(not style_with(camera_knobs).draws(), "nor a camera's")
	check(not style_with({"spot_dim": 1.0}).draws(false), "nor a spot, while the filter's is off")
	check(style_with({"spot_dim": 1.0, "mono": 1.0}).draws(false), "but the rest does")
	check(style_with(camera_knobs).uniforms()[&"spot_warp"] == 0.0, "a spot does not boil with no warp")


func test_lut_size() -> void:
	check(FilterStyle.new().lut_size() == 0, "no LUT")
	check(style_with({"lut_picture": NEUTRAL_LUT}).lut_size() == 32, "the kit's strip is of 32 steps")
	var wrong := ImageTexture.create_from_image(Image.create(64, 32, false, Image.FORMAT_RGB8))
	var other := style_with({"lut_picture": wrong})
	check(other.lut_size() == 0 and not other.draws(), "a picture of another shape draws nothing")
	check(not style_with({"lut_picture": NEUTRAL_LUT, "lut_strength": 0.0}).draws(), "nor one at 0")


func test_uniforms_are_the_shaders() -> void:
	var shader_names := {}
	for info in ScreenFilter.SHADER.get_shader_uniform_list():
		shader_names[StringName(info["name"])] = true
	var fed := {&"linear_screen": true, &"grain_frame": true, &"turn": true}
	fed.merge({&"warps": true, &"warp_frays": true, &"warp_count": true, &"warp_time": true})
	fed.merge({&"spot": true, &"spot_stir": true, &"spot_reach": true, &"adrift": true, &"echoes": true})
	var style_names := FilterStyle.new().uniforms()
	for key: StringName in style_names:
		check(shader_names.has(key), "the shader has %s" % key)
	for key: StringName in shader_names:
		check(style_names.has(key) or fed.has(key), "the style writes %s" % key)


func test_lens_fov() -> void:
	check(FilterStyle.new().lens_fov(62.0, 16.0 / 9.0) == 62.0, "no curve: the camera as it is")
	var soft := style_with({"lens_curve": 0.08}).lens_fov(62.0, 16.0 / 9.0)
	check(soft > 66.0 and soft < 69.0, "0.08 opens 62 to about 67: %s" % soft)
	var strong := style_with({"lens_curve": 0.25}).lens_fov(62.0, 16.0 / 9.0)
	check(strong > soft, "a stronger curve opens it more: %s" % strong)


func test_changes_emit_changed() -> void:
	var style := FilterStyle.new()
	var count := [0]
	style.changed.connect(func() -> void: count[0] += 1)
	style.pixel_size = 3.0
	style.palette_colors = PackedColorArray([Color.RED])
	style.vignette_strength = 0.2
	check(count[0] == 3, "each value emits changed: %d" % count[0])


func test_palette_nearest_keeps_the_order() -> void:
	var colors := PackedColorArray([Color.WHITE, Color.RED, Color.BLACK])
	var style := style_with({"palette_colors": colors})
	check(style.palette_order() == colors, "NEAREST keeps the colours as they are")
	var values := style.uniforms()
	check(values[&"palette_count"] == 3, "3 colours: %s" % values[&"palette_count"])
	check((values[&"palette_rgb"] as PackedVector3Array).size() == FilterStyle.MAX_COLORS, "arrays of 64")
	var lab: Vector3 = (values[&"palette_lab"] as PackedVector3Array)[1]
	check(lab.distance_to(Vector3(0.62796, 0.22486, 0.12585)) < 0.001, "red in OKLab: %s" % lab)


func test_palette_brightness_sorts_by_lightness() -> void:
	var style := style_with(
		{"palette_colors": PackedColorArray([Color.WHITE, Color.BLACK, Color(0.5, 0.5, 0.5)]), "palette_mode": 1}
	)
	var order := style.palette_order()
	check(order == PackedColorArray([Color.BLACK, Color(0.5, 0.5, 0.5), Color.WHITE]), "dark to light: %s" % order)
	var luma := style.uniforms()[&"palette_luma"] as PackedFloat32Array
	check(is_equal_approx(luma[1], 0.5) and is_equal_approx(luma[2], 1.0), "and their lightness: %s" % luma)


func test_palette_zones_by_row() -> void:
	var colors := PackedColorArray()
	for value in [0.9, 0.1, 0.5, 0.3, 0.8, 0.2, 0.6, 0.4, 0.7]:
		colors.append(Color(value, value * 0.5, 0.0))
	var style := style_with({"palette_colors": colors, "palette_mode": 2, "palette_row_size": 4})
	var values := style.uniforms()
	check(values[&"palette_rows"] == 2 and values[&"palette_row_size"] == 4, "two rows of four: %s" % values)
	check(values[&"palette_count"] == 8, "the ninth colour, a row that is not full, is left out")
	var order := style.palette_order()
	check(order[0].r < order[3].r and order[4].r < order[7].r, "each row dark to light: %s" % order)
	check(is_equal_approx(order[0].r, 0.1) and is_equal_approx(order[4].r, 0.2), "rows keep their colours: %s" % order)
	style.palette_row_size = 5
	check(style.uniforms()[&"palette_rows"] == 1, "a new row length makes the rows again")


func test_palette_zones_shorter_than_a_row() -> void:
	var three := PackedColorArray([Color.BLACK, Color.GRAY, Color.WHITE])
	var style := style_with({"palette_colors": three, "palette_mode": 2, "palette_row_size": 4})
	check(style.uniforms()[&"palette_count"] == 0, "3 colours in rows of 4: no palette")
	check(not style.draws(), "and the style draws nothing")
	style.palette_row_size = 3
	check(style.draws() and style.uniforms()[&"palette_count"] == 3, "rows of 3: one row")


func test_palette_zones_up_to_16_rows() -> void:
	var colors := PackedColorArray()
	for i in 40:
		colors.append(Color(i / 40.0, 0.5, 0.0))
	var values := style_with({"palette_colors": colors, "palette_mode": 2, "palette_row_size": 2}).uniforms()
	check(values[&"palette_rows"] == 16 and values[&"palette_count"] == 32, "20 rows of 2: the first 16: %s" % values)


func test_palette_changed_in_place() -> void:
	var style := style_with({"palette_colors": PackedColorArray([Color.RED])})
	check(style.uniforms()[&"palette_count"] == 1, "one colour")
	style.palette_colors.append(Color.BLUE)
	check(style.uniforms()[&"palette_count"] == 2, "a colour appended in place is drawn at the next uniforms()")


func test_uniforms_are_copies() -> void:
	var style := style_with({"palette_colors": PackedColorArray([Color.RED])})
	var rgb := style.uniforms()[&"palette_rgb"] as PackedVector3Array
	rgb[0] = Vector3.ONE
	var again := style.uniforms()[&"palette_rgb"] as PackedVector3Array
	check(again[0] == Vector3(1.0, 0.0, 0.0), "changing what uniforms() gave does not change the style")


func test_amount_and_title() -> void:
	var style := FilterStyle.new()
	style.amount = 3.0
	check(style.amount == 1.0, "amount stops at 1")
	style.amount = -1.0
	check(style.amount == 0.0, "and at 0")
	var count := [0]
	style.changed.connect(func() -> void: count[0] += 1)
	style.title = "Menu"
	check(count[0] == 0, "a new title does not redraw")


func test_palette_up_to_64() -> void:
	var colors := PackedColorArray()
	for i in 70:
		colors.append(Color(i / 70.0, 0.0, 0.0))
	check(style_with({"palette_colors": colors}).uniforms()[&"palette_count"] == 64, "70 colours: the first 64")


func test_reads_palette_text() -> void:
	var hex := FilterStyle.palette_from_text("ff0000\n#00FF00\nnot a colour\n0000ff\n")
	check(hex == PackedColorArray([Color.RED, Color.GREEN, Color.BLUE]), ".hex: %s" % hex)
	var paint := FilterStyle.palette_from_text(";paint.net Palette File\n;Colors: 2\nFFFF0000\nff0000ff\n")
	check(paint == PackedColorArray([Color.RED, Color.BLUE]), "paint.net .txt (AARRGGBB): %s" % paint)
	var gpl := FilterStyle.palette_from_gpl("GIMP Palette\nName: test\n#\n255   0   0\tRed\n0 0 255 Blue\n")
	check(gpl == PackedColorArray([Color.RED, Color.BLUE]), ".gpl: %s" % gpl)


func test_reads_palette_image() -> void:
	var image := Image.create_empty(4, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	image.set_pixel(1, 0, Color.GREEN)
	image.set_pixel(2, 0, Color(0.0, 0.0, 1.0, 0.0))
	image.set_pixel(0, 1, Color.BLUE)
	var colors := FilterStyle.palette_from_image(image)
	check(colors == PackedColorArray([Color.RED, Color.GREEN, Color.BLUE]), "every colour once, in order: %s" % colors)
	check(FilterStyle.palette_from_image(null).is_empty(), "no image: none")
	check(FilterStyle.palette_from_image(image, 2).size() == 2, "up to a limit")


func test_reads_palette_files() -> void:
	var folder := "user://filter_kit_palettes/"
	DirAccess.make_dir_recursive_absolute(folder)
	var files := {
		"p.hex": "ff0000\n00ff00\n0000ff\n",
		"p.txt": ";paint.net Palette File\nFFFF0000\nFF00FF00\nFF0000FF\n",
		"p.gpl": "GIMP Palette\nName: p\n255 0 0\tRed\n0 255 0\n0 0 255\n",
	}
	var rgb := PackedColorArray([Color.RED, Color.GREEN, Color.BLUE])
	for file: String in files:
		var out := FileAccess.open(folder + file, FileAccess.WRITE)
		out.store_string(files[file])
		out.close()
		check(
			FilterStyle.read_palette(folder + file) == rgb, "%s: %s" % [file, FilterStyle.read_palette(folder + file)]
		)
	check(FilterStyle.read_palette(folder + "p.hex", 2).size() == 2, "up to a limit")
	var image := Image.create_empty(3, 1, false, Image.FORMAT_RGB8)
	for x in 3:
		image.set_pixel(x, 0, rgb[x])
	image.save_png(folder + "p.png")
	check(
		FilterStyle.read_palette(folder + "p.png") == rgb, "an image: %s" % FilterStyle.read_palette(folder + "p.png")
	)
	check(FilterStyle.read_palette(folder + "missing.png").is_empty(), "a file that is not there: none")
	for file in ["p.hex", "p.txt", "p.gpl", "p.png"]:
		DirAccess.remove_absolute(folder + file)
	DirAccess.remove_absolute(folder)


func test_the_styles() -> void:
	var found: Array[String] = []
	for file in ResourceLoader.list_directory(STYLES):
		if file.ends_with(".tres"):
			found.append(file.get_basename())
	found.sort()
	check(found == IDS, "the 22 styles: %s" % [found])
	for id in found:
		var style := load(STYLES + id + ".tres") as FilterStyle
		check(style != null and style.draws(), "%s loads and draws" % id)
		check(style != null and not style.title.is_empty(), "%s has a title" % id)
		check(style != null and style.palette_colors.size() <= FilterStyle.MAX_COLORS, "%s: 64 colours at most" % id)
