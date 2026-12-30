extends Node
## FilterKit's pixel check, with a window (the filter reads the screen):
##   godot --path filterkit_lab --resolution 1152x648 res://checks/filter_check.tscn [--rendering-method forward_plus]
## The left half of the screen is a 2D picture on layer 0, the right half a 3D picture behind it, and a HUD on layer 2
## covers the top left corner. Prints one line per case and FILTER CHECK PASS (exit 0) or FILTER CHECK FAIL (exit 1).
##   off         no style: the frame is the picture, to the bit.
##   identity    a style that changes nothing but draws (exposure 1.0001): the picture again, within 1 / 255, with
##               the screen in sRGB and with HDR 2D (a linear screen).
##   palette     NEAREST, BRIGHTNESS (dithered) and ZONES: every pixel it draws is one of the palette's colours (and
##               with HDR 2D, so the screen's values are read and written back as the screen shows them).
##   pixels      every big pixel is one colour, and as wide as the style says (whole screen pixels).
##   amount      half the amount: halfway between the picture and the style as the screen shows them, within 2 / 255
##               (3 / 255 with HDR 2D).
##   levels      levels 2: every channel is 0 or 1.
##   scanlines   lines 1 px tall at 1080 lines (under 1 here): still whole lines of 2, one row dark, one the picture.
##   outline     the same pixels are lines with bloom on as without (the outline compares the picture, not the glow).
##   alpha       in a transparent SubViewport, what nothing covers stays transparent (Compatibility: Forward+ and Mobile
##               read the screen's alpha as 1, so there only the covered half is checked).
##   two         two filters on one layer: the later in the tree draws over the other's result.
##   hud         the HUD on a higher layer is the same under every style.
##   layers      at layer -1 it draws the 3D half and leaves the 2D half (layer 0) alone.
##   lens        the picture where `lens_curve` says (the corners in their place, the middle bigger), and with a ZONES
##               palette the same as the palette over a picture the lens had already bent.
##   lens edges  `lens_blur` leaves the middle to the bit and softens the corners; `lens_barrel` 1 leaves the corners
##               black and the middle to the bit.
##   camera      every big pixel is still one colour under the lens's soft edges and the shutter's smear.
##   lut         the neutral strip leaves the picture as it is (with HDR 2D too); one that swaps the channels swaps
##               them; with a ZONES palette it is the same as the palette over a picture the LUT had already changed.
##   fringes     `lens_fringe` colours a black and white picture near the corners and not in the middle, and goes away
##               where the blur band blurs.
##   mono_keep   with `mono`, the red band keeps its colour and the cyan one turns grey.
##   shutter     still, the picture to the bit; turning, `shutter_open` smears it, and `shutter_roll` moves the top one
##               way and the bottom the other, and not the middle row.
##   compression the light parts stay as they are and the dark ones do not.
##   warp        around a ScreenWarp3D the picture moves; farther than its reach, inside with `warp_calm` 1, and
##               everywhere at strength 0, it is the picture to the bit; the same with HDR 2D; its whorls flow; with
##               `warp_fringe` it colours a black and white picture there; every big pixel is still one colour; a
##               strength of 2 pushes farther than 1. An even one moves every side of its outline; with `fray` 1 it
##               leaves some alone and not others, and nothing moves past its own reach. As big as `warp_full` it is
##               the same to the bit, and much smaller it is pushed less.
##   spot        inside a ScreenFilter's spot, in the place that is kept, and everywhere while it is off, the picture
##               to the bit; outside, as dark as `spot_dim` says and out of focus, up to a cut with `spot_soft` 0 and
##               all of it with the spot closed; the air boils from the rim outward, as far as `spot_reach` says and not
##               at all with 0, and `spot_stir` pushes it more; the blur has no colours of its own; the same with
##               HDR 2D; every big pixel is still one colour.
##   adrift      the whole picture moves, in every quarter of it, and farther with 2; not at all at 0, nor with a style
##               that does not warp; the same with HDR 2D.
##   echoes      the picture is seen again, with a style that does nothing too, and no pixel loses light; the same with
##               HDR 2D; their colours show in black and white. With both, the place a spot keeps is the picture to the
##               bit, and every big pixel is still one colour.

const Pictures := preload("res://checks/pictures.gd")
const TOLERANCE := 1.0 / 255.0 + 0.0001
const STEP := 3

var _fails := 0
var _picture: TextureRect
var _filter: ScreenFilter
var _hud: Rect2i


func _ready() -> void:
	var size := Vector2i(get_viewport().get_visible_rect().size)
	_build(size)
	await _frames(3)
	var reference := await _shot()

	_filter.style = null
	await _case("off", reference, func(img: Image) -> float: return _max_diff(img, reference, _all()), 0.0)

	_filter.style = _style({"exposure": 1.0001})
	await _case("identity", reference, func(img: Image) -> float: return _max_diff(img, reference, _all()), TOLERANCE)
	get_viewport().use_hdr_2d = true
	await _frames(3)
	var linear_reference := await _shot_without_filter()
	await _case(
		"identity, HDR 2D",
		linear_reference,
		func(img: Image) -> float: return _max_diff(img, linear_reference, _all()),
		2.0 * TOLERANCE
	)
	var four := PackedColorArray([Color("1a1c2c"), Color("b13e53"), Color("38b764"), Color("f4f4f4")])
	_filter.style = _style({"palette_colors": four})
	await _case("palette, HDR 2D", reference, func(img: Image) -> float: return _off_palette(img, four), TOLERANCE)
	get_viewport().use_hdr_2d = false
	await _frames(3)

	await _case("palette NEAREST", reference, func(img: Image) -> float: return _off_palette(img, four), TOLERANCE)
	_filter.style = _style({"palette_colors": four, "palette_mode": 1, "dither_strength": 1.0, "dither_size": 2.0})
	await _case("palette BRIGHTNESS", reference, func(img: Image) -> float: return _off_palette(img, four), TOLERANCE)
	var rows := PackedColorArray(
		[Color.BLACK, Color(0.4, 0.4, 0.4), Color.WHITE, Color("203010"), Color("40a030"), Color("c0f0a0")]
	)
	_filter.style = _style({"palette_colors": rows, "palette_mode": 2, "palette_row_size": 3, "dither_strength": 0.5})
	await _case("palette ZONES", reference, func(img: Image) -> float: return _off_palette(img, rows), TOLERANCE)

	_filter.style = _style({"pixel_size": 6.0})
	var cell := maxi(1, roundi(6.0 * size.y / 1080.0))
	await _case("pixels", reference, func(img: Image) -> float: return _cells_mixed(img, cell), 0.0)

	var full_style := _style({"mono": 1.0, "exposure": 0.8})
	_filter.style = full_style
	var full := await _shot()
	_filter.amount = 0.5
	await _case("amount", reference, func(img: Image) -> float: return _half_off(img, reference, full), 2.0 * TOLERANCE)
	_filter.amount = 1.0
	get_viewport().use_hdr_2d = true
	await _frames(3)
	var full_hdr := await _shot()
	var picture_hdr := await _shot_without_filter()
	_filter.amount = 0.5
	await _case(
		"amount, HDR 2D",
		reference,
		func(img: Image) -> float: return _half_off(img, picture_hdr, full_hdr),
		3.0 * TOLERANCE
	)
	_filter.amount = 1.0
	get_viewport().use_hdr_2d = false
	await _frames(3)

	_filter.style = _style({"levels": 2.0})
	await _case("levels 2", reference, func(img: Image) -> float: return _off_levels(img), TOLERANCE)

	_filter.style = _style({"crt_scanlines": 1.0, "crt_line_size": 1.0})
	await _frames(3)
	var lined := await _shot()
	var dark := 0 if _rows_light(lined, 0) < _rows_light(lined, 1) else 1
	_report("scanlines: every second row dark", _rows_light(lined, dark), 0.0)
	_report("scanlines: the rows between are the picture", _rows_diff(lined, reference, 1 - dark), TOLERANCE)

	var outline := {"outline_width": 2.0, "outline_threshold": 0.1, "outline_color": Color(1.0, 0.0, 1.0)}
	_filter.style = _style(outline)
	await _frames(3)
	var lines_alone := await _shot()
	var with_bloom := outline.duplicate()
	with_bloom["bloom_strength"] = 1.0
	with_bloom["bloom_threshold"] = 0.3
	_filter.style = _style(with_bloom)
	await _case("outline under bloom", reference, func(img: Image) -> float: return _lines_moved(img, lines_alone), 0.0)

	_report("alpha: a transparent SubViewport", await _alpha_off(), TOLERANCE)

	var second := ScreenFilter.new()
	second.layer = 1
	second.style = _style({"mono": 1.0})
	_filter.style = _style({"palette_colors": PackedColorArray([Color(0.8, 0.1, 0.1)])})
	add_child(second)
	await _case(
		"two filters: the later over the other", reference, func(img: Image) -> float: return _not_one_grey(img), 0.0
	)
	second.free()

	await _camera_cases(reference)
	await _warp_cases(reference)
	await _spot_cases(reference)
	await _adrift_cases(reference)

	var worst := 0.0
	for file in ResourceLoader.list_directory("res://addons/filter_kit/styles/"):
		if not file.ends_with(".tres"):
			continue
		_filter.style = load("res://addons/filter_kit/styles/" + file) as FilterStyle
		await _frames(3)
		var img := await _shot()
		worst = maxf(worst, _max_diff(img, reference, _hud))
	_report("hud, under the 22 styles", worst, 0.0)

	_filter.style = full_style
	_filter.layer = -1
	await _frames(3)
	var img := await _shot()
	var left := Rect2i(0, _hud.end.y, size.x / 2, size.y - _hud.end.y)
	var right := Rect2i(size.x / 2 + 8, 0, size.x / 2 - 8, size.y)
	_report("layers: the 2D half alone", _max_diff(img, reference, left), 0.0)
	_report("layers: the 3D half drawn", -_max_diff(img, reference, right), -0.05)

	print("FILTER CHECK %s (%s, %dx%d)" % ["PASS" if _fails == 0 else "FAIL", _renderer(), size.x, size.y])
	get_tree().quit(0 if _fails == 0 else 1)


# What a camera does to the picture.
func _camera_cases(reference: Image) -> void:
	var bent := _style({"lens_curve": 0.25})
	_filter.style = bent
	await _case("lens", reference, func(img: Image) -> float: return _off_lens(img, reference, bent), 0.02)

	var rows := PackedColorArray(
		[Color.BLACK, Color(0.4, 0.4, 0.4), Color.WHITE, Color("203010"), Color("40a030"), Color("c0f0a0")]
	)
	var zones := {"palette_colors": rows, "palette_mode": 2, "palette_row_size": 3, "palette_zone_size": 32.0}
	var second := ScreenFilter.new()
	second.layer = 1
	second.style = _style(zones)
	add_child(second)
	await _frames(3)
	var in_two := await _shot()
	second.free()
	zones["lens_curve"] = 0.25
	_filter.style = _style(zones)
	await _case("lens under ZONES", reference, func(img: Image) -> float: return _share_off(img, in_two, _all()), 0.03)

	var size := reference.get_size()
	var middle := Rect2i(size * 3 / 8, size / 4)
	# Where two patches meet, by the left edge: the corners themselves are smooth.
	var seam := Rect2i(0, size.y * 5 / 6 - 8, size.x / 16, 16)
	_filter.style = _style({"lens_blur": 24.0, "lens_sharp": 0.4})
	await _frames(3)
	var soft := await _shot()
	_report("lens_blur: the middle", _max_diff(soft, reference, middle), 0.0)
	_report("lens_blur: a seam near the corner", -_max_diff(soft, reference, seam), -0.05)
	_filter.style = _style({"lens_barrel": 1.0})
	await _frames(3)
	var round_shot := await _shot()
	_report("lens_barrel: the middle", _max_diff(round_shot, reference, middle), 0.0)
	_report("lens_barrel: the corner", round_shot.get_pixel(size.x - 1, size.y - 1).get_luminance(), 0.0)

	await _lut_cases(reference)
	_filter.style = _style({"mono": 1.0, "lens_fringe": 16.0})
	await _frames(3)
	var fringed := await _shot()
	_report("fringes: the middle in grey", _most_colour(fringed, middle), 2.0 * TOLERANCE)
	_report("fringes: colour near the corner", -_most_colour(fringed, seam), -0.05)
	var blurred := {"blur_size": 24.0, "blur_center": 0.0, "blur_band": 0.0, "blur_falloff": 0.3}
	_filter.style = _style(blurred)
	await _frames(3)
	var blur_alone := await _shot()
	blurred["lens_fringe"] = 16.0
	_filter.style = _style(blurred)
	await _case(
		"fringes: none in a blur", reference, func(img: Image) -> float: return _max_diff(img, blur_alone, seam), 0.02
	)

	_filter.style = _style({"mono": 1.0, "mono_keep": 1.0, "mono_keep_color": Color(1.0, 0.1, 0.1)})
	await _frames(3)
	var kept := await _shot()
	var red := Rect2i(size.x / 4 + 8, 4, size.x / 4 - 16, size.y / 6 - 8)
	var cyan := Rect2i(8, size.y / 2 + 4, size.x / 2 - 16, size.y / 6 - 8)
	_report("mono_keep: the red band stays", _max_diff(kept, reference, red), 2.0 * TOLERANCE)
	_report("mono_keep: the cyan one turns grey", _most_colour(kept, cyan), 2.0 * TOLERANCE)

	_filter.style = _style({"shutter_open": 0.05, "shutter_roll": 0.05})
	await _case("shutter, still", reference, func(img: Image) -> float: return _max_diff(img, reference, _all()), 0.0)
	# The check's camera stands: the turn is written by hand, and the filter does not write its own.
	_filter.set_process(false)
	_filter.style = _style({"shutter_open": 0.05})
	_filter.set_process(false)
	_filter.material().set_shader_parameter(&"turn", Vector3(1.0, 0.0, 0.0))
	await _frames(3)
	# The picture is smooth: only the edges of its patches and stripes change.
	_report("shutter_open: smeared", -_share_off(await _shot(), reference, _all()), -0.02)
	_filter.style = _style({"pixel_size": 6.0, "shutter_open": 0.05, "lens_blur": 24.0, "lens_sharp": 0.0})
	_filter.set_process(false)
	await _frames(3)
	_report("camera: big pixels", _cells_mixed(await _shot(), maxi(1, roundi(6.0 * size.y / 1080.0))), 0.0)
	_filter.style = _style({"shutter_roll": 0.05})
	_filter.set_process(false)
	await _frames(3)
	var rolled := await _shot()
	# The picture goes right: at the top it has not moved so far, at the bottom it has moved on.
	var shift := roundi(size.x * 0.05 * 0.4)
	_report("shutter_roll: the top", _share_shifted(rolled, reference, size.y / 10, -shift), 0.02)
	_report("shutter_roll: the middle", _share_shifted(rolled, reference, size.y / 2, 0), 0.02)
	_report("shutter_roll: the bottom", _share_shifted(rolled, reference, size.y * 9 / 10, shift), 0.02)
	_filter.material().set_shader_parameter(&"turn", Vector3.ZERO)
	_filter.set_process(true)

	_filter.style = _style({"compression_strength": 1.0})
	await _frames(3)
	var packed := await _shot()
	var light := Rect2i(size.x * 3 / 8, size.y / 6 + 16, size.x / 16, size.y / 6 - 32)
	var dark := Rect2i(8, size.y * 2 / 6 + 16, size.x / 8, size.y * 3 / 6 - 32)
	_report("compression: the light parts", _max_diff(packed, reference, light), 2.0 * TOLERANCE)
	_report("compression: the dark ones", -_max_diff(packed, reference, dark), -0.01)


# A ScreenWarp3D in the middle of the 3D half.
func _warp_cases(reference: Image) -> void:
	var size := Vector2(reference.get_size())
	var camera := get_viewport().get_camera_3d()
	var warp := ScreenWarp3D.new()
	warp.radius = 0.6
	add_child(warp)
	warp.global_position = camera.project_position(size * Vector2(0.75, 0.5), 4.0)
	var middle := size * Vector2(0.75, 0.5)
	var rim := camera.unproject_position(warp.global_position + Vector3.UP * warp.radius).distance_to(middle)
	var values := {"warp_bend": 60.0, "warp_smear": 60.0, "warp_calm": 1.0, "warp_speed": 0.0}
	_filter.style = _style(values)
	await _frames(3)
	var still := await _shot()
	_report("warp: the picture moves at the rim", -_ring_off(still, reference, middle, rim, rim * 1.5), -0.1)
	_report("warp: not past its reach", _ring_off(still, reference, middle, rim * 2.05, size.x), 0.0)
	_report("warp: nor inside, all calm", _ring_off(still, reference, middle, 0.0, rim * 0.8), 0.0)
	get_viewport().use_hdr_2d = true
	await _frames(3)
	var linear := await _shot()
	_report("warp, HDR 2D: the same", _share_off(linear, still, _all()), 0.02)
	get_viewport().use_hdr_2d = false
	await _frames(3)

	values["warp_speed"] = 4.0
	_filter.style = _style(values)
	# By the clock, not by frames: a fast machine draws many in no time.
	var since := Time.get_ticks_msec()
	while Time.get_ticks_msec() - since < 300:
		await _frames(1)
	_report("warp: it flows", -_ring_off(await _shot(), still, middle, rim, rim * 1.5), -0.1)

	values["warp_speed"] = 0.0
	values["mono"] = 1.0
	_filter.style = _style(values)
	var around := Rect2i(Vector2i(middle - Vector2(rim, rim) * 1.5), Vector2i(Vector2(rim, rim) * 3.0))
	# A white post by the rim: the picture is smooth, and colours come apart at an edge.
	var post := MeshInstance3D.new()
	post.mesh = QuadMesh.new()
	(post.mesh as QuadMesh).size = Vector2(0.15, 3.0)
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	post.material_override = white
	add_child(post)
	post.global_position = warp.global_position + Vector3.RIGHT * warp.radius * 1.2
	await _case("warp: grey", reference, func(img: Image) -> float: return _most_colour(img, around), 2.0 * TOLERANCE)
	values["warp_fringe"] = 1.0
	_filter.style = _style(values)
	await _case("warp: colours apart", reference, func(img: Image) -> float: return -_most_colour(img, around), -0.05)
	values["pixel_size"] = 6.0
	_filter.style = _style(values)
	var cell := maxi(1, roundi(6.0 * size.y / 1080.0))
	await _case("warp: big pixels", reference, func(img: Image) -> float: return _cells_mixed(img, cell), 0.0)

	post.free()
	values.erase("mono")
	values.erase("pixel_size")
	_filter.style = _style(values)
	warp.strength = 2.0
	await _case(
		"warp: strength 2 pushes farther",
		reference,
		func(img: Image) -> float: return -_ring_off(img, still, middle, rim, rim * 1.5),
		-0.1
	)
	warp.strength = 0.0
	await _case("warp: strength 0", reference, func(img: Image) -> float: return _max_diff(img, reference, _all()), 0.0)
	await _ragged_cases(warp, middle, rim)
	warp.free()


# A ScreenWarp3D's `fray` and the style's `warp_full`, over a board of squares: every side of the outline shows.
func _ragged_cases(warp: ScreenWarp3D, middle: Vector2, rim: float) -> void:
	var height := get_viewport().get_visible_rect().size.y
	var camera := get_viewport().get_camera_3d()
	var board := MeshInstance3D.new()
	board.mesh = QuadMesh.new()
	(board.mesh as QuadMesh).size = Vector2(8.0, 8.0)
	board.material_override = Pictures.squares()
	add_child(board)
	board.global_basis = camera.global_basis
	board.global_position = warp.global_position - camera.global_basis.z
	var values := {"warp_bend": 60.0, "warp_calm": 1.0, "warp_speed": 0.0}
	_filter.style = _style(values)
	# The cases before this one let it flow by the clock: the same swells in every run.
	_filter._warp_time = 3.0
	warp._swells = 0.0
	await _frames(3)
	var still := await _shot()
	warp.strength = 1.0
	await _frames(3)
	var even := await _shot()
	var sides := _sides_off(even, still, middle, rim, rim * 1.4)
	_report("warp: even, on every side", -sides[0], -0.1)
	warp.fray = 1.0
	await _frames(3)
	var ragged := await _shot()
	var ragged_sides := _sides_off(ragged, still, middle, rim, rim * 1.4)
	_report("warp: ragged, it leaves a side alone", ragged_sides[0], sides[0] * 0.5)
	_report("warp: ragged, and not another", -ragged_sides[7], -0.1)
	var past := rim * (1.0 + ScreenWarp3D.FRAY_REACH) + 2.0
	_report("warp: ragged, nothing past its reach", _ring_off(ragged, still, middle, past, height * 4.0), 0.0)
	warp.fray = 0.0
	values["warp_full"] = rim / height * 1080.0 * 0.9
	_filter.style = _style(values)
	await _case(
		"warp: bigger than warp_full, the same",
		still,
		func(img: Image) -> float: return _max_diff(img, even, _all()),
		0.0
	)
	values["warp_full"] = rim / height * 1080.0 * 8.0
	_filter.style = _style(values)
	await _frames(3)
	var around := Rect2i(Vector2i(middle - Vector2(rim, rim) * 2.0), Vector2i(Vector2(rim, rim) * 4.0))
	var pushed := _mean_off(await _shot(), still, around)
	_report("warp: an eighth of warp_full, pushed less", pushed, _mean_off(even, still, around) * 0.5)
	board.free()


# A ScreenFilter's spot, over both halves.
func _spot_cases(reference: Image) -> void:
	var size := Vector2(reference.get_size())
	var middle := size * Vector2(0.55, 0.55)
	var rim := size.y * 0.2
	_filter.spot_center = middle / size
	_filter.spot_radius = rim / size.y
	_filter.style = _style({"spot_dim": 0.5, "spot_blur": 24.0, "spot_soft": 0.0})
	await _case("spot: off", reference, func(img: Image) -> float: return _max_diff(img, reference, _all()), 0.0)

	_filter.spot_strength = 1.0
	await _frames(3)
	var cut := await _shot()
	_report("spot: inside, the picture", _ring_off(cut, reference, middle, 0.0, rim - 1.0), 0.0)
	get_viewport().use_hdr_2d = true
	await _frames(3)
	_report("spot, HDR 2D: the same", _share_off(await _shot(), cut, _all()), 0.02)
	get_viewport().use_hdr_2d = false
	_filter.style = _style({"spot_dim": 0.5, "spot_soft": 0.0})
	await _case(
		"spot: outside, half as light",
		reference,
		func(img: Image) -> float: return _dimmed_off(img, reference, middle, rim + 2.0, 0.5),
		2.0 * TOLERANCE
	)
	_filter.spot_radius = 0.0
	await _case(
		"spot: closed, all of it",
		reference,
		func(img: Image) -> float: return _dimmed_off(img, reference, middle, 0.0, 0.5),
		2.0 * TOLERANCE
	)
	_filter.spot_radius = rim / size.y
	_filter.style = _style({"spot_blur": 24.0, "spot_soft": 0.0})
	await _case(
		"spot: outside, out of focus",
		reference,
		func(img: Image) -> float: return -_ring_off(img, reference, middle, rim * 1.1, rim * 2.0),
		-0.1
	)

	# Black and white, and a warp too weak to be seen: its colours are for what it smears, not for the blur.
	var grey := {"mono": 1.0, "spot_blur": 24.0, "spot_warp": 1.0, "warp_bend": 0.01, "warp_fringe": 1.0}
	_filter.style = _style(grey)
	await _case(
		"spot: a blur with no colours",
		reference,
		func(img: Image) -> float: return _most_colour(img, Rect2i(_hud.end, Vector2i(size) - _hud.end)),
		2.0 * TOLERANCE
	)

	var boil := {"spot_warp": 1.0, "spot_soft": 0.5, "warp_bend": 60.0, "warp_smear": 60.0, "warp_speed": 0.0}
	_filter.style = _style(boil)
	_filter.spot_reach = 0.0
	await _case(
		"spot: no reach, no boil", reference, func(img: Image) -> float: return _max_diff(img, reference, _all()), 0.0
	)
	_filter.spot_reach = 0.4
	await _frames(3)
	var calm := await _shot()
	_report("spot: it boils from the rim", -_ring_off(calm, reference, middle, rim, rim * 1.4), -0.1)
	_report("spot: not in the middle", _ring_off(calm, reference, middle, 0.0, rim * 0.85), 0.0)
	_report("spot: nor far out", _ring_off(calm, reference, middle, rim * 1.9, size.x), 0.0)
	_filter.spot_stir = 2.0
	await _case(
		"spot: stirred, harder",
		reference,
		func(img: Image) -> float: return -_ring_off(img, calm, middle, rim, rim * 1.4),
		-0.1
	)
	_filter.spot_reach = 2.0
	await _case(
		"spot: farther with more reach",
		reference,
		func(img: Image) -> float: return -_ring_off(img, reference, middle, rim * 1.9, rim * 2.1),
		-0.02
	)
	var hands := middle + Vector2(rim, 0.0)
	boil.merge({"spot_dim": 0.5, "spot_blur": 24.0, "spot_keep_radius": 0.15, "spot_keep_center": hands / size})
	_filter.style = _style(boil)
	await _case(
		"spot: the kept place",
		reference,
		func(img: Image) -> float: return _ring_off(img, reference, hands, 0.0, 0.15 * 0.69 * size.y),
		0.0
	)
	boil["pixel_size"] = 6.0
	_filter.style = _style(boil)
	var cell := maxi(1, roundi(6.0 * size.y / 1080.0))
	await _case("spot: big pixels", reference, func(img: Image) -> float: return _cells_mixed(img, cell), 0.0)
	_filter.spot_strength = 0.0
	_filter.spot_stir = 1.0
	_filter.spot_reach = 1.0


# The whole picture adrift, and seen again over itself.
func _adrift_cases(reference: Image) -> void:
	var size := Vector2(reference.get_size())
	var under_hud := Rect2i(Vector2i(0, _hud.end.y), Vector2i(size) - Vector2i(0, _hud.end.y))
	var values := {"warp_bend": 60.0, "warp_smear": 60.0, "warp_speed": 0.0}
	# The cases before this one let it flow by the clock: the same swells in every run.
	_filter._warp_time = 3.0
	_filter.style = _style(values)
	await _case("adrift: off", reference, func(img: Image) -> float: return _max_diff(img, reference, _all()), 0.0)
	_filter.adrift = 1.0
	await _frames(3)
	var once := await _shot()
	var least := 1.0
	for quarter: Vector2 in [Vector2(0.25, 0.3), Vector2(0.75, 0.3), Vector2(0.25, 0.75), Vector2(0.75, 0.75)]:
		least = minf(least, _ring_off(once, reference, size * quarter, 0.0, size.y * 0.25))
	_report("adrift: in every quarter of the picture", -least, -0.1)
	get_viewport().use_hdr_2d = true
	await _frames(3)
	_report("adrift, HDR 2D: the same", _share_off(await _shot(), once, _all()), 0.02)
	get_viewport().use_hdr_2d = false
	_filter.adrift = 2.0
	await _case(
		"adrift: 2 goes farther",
		reference,
		func(img: Image) -> float:
			return _share_off(once, reference, under_hud) - _share_off(img, reference, under_hud),
		-0.02
	)
	_filter.style = _style({"exposure": 1.0001})
	await _case(
		"adrift: a style that does not warp",
		reference,
		func(img: Image) -> float: return _max_diff(img, reference, _all()),
		TOLERANCE
	)

	_filter.adrift = 0.0
	_filter.echoes = 1.0
	_filter.style = _style({"warp_speed": 0.0})
	await _frames(3)
	var twice := await _shot()
	var seen := _ring_off(twice, reference, size * 0.5, 0.0, size.x)
	_report("echoes: seen, with a style that does nothing", -seen, -0.1)
	_report("echoes: they take no light away", _most_darker(twice, reference), TOLERANCE)
	get_viewport().use_hdr_2d = true
	await _frames(3)
	_report("echoes, HDR 2D: the same", _share_off(await _shot(), twice, _all()), 0.02)
	get_viewport().use_hdr_2d = false
	_filter.style = _style({"warp_speed": 0.0, "mono": 1.0})
	await _case(
		"echoes: their colours in black and white",
		reference,
		func(img: Image) -> float: return -_most_colour(img, under_hud),
		-0.03
	)

	# Both, with a spot: what it keeps stays as it is.
	var hands := size * Vector2(0.75, 0.55)
	values.merge({"spot_dim": 0.5, "spot_keep_radius": 0.15, "spot_keep_center": hands / size})
	_filter.style = _style(values)
	_filter.adrift = 2.0
	_filter.spot_strength = 1.0
	await _case(
		"adrift, echoes: the place a spot keeps",
		reference,
		func(img: Image) -> float: return _ring_off(img, reference, hands, 0.0, 0.15 * 0.69 * size.y),
		0.0
	)
	_filter.spot_strength = 0.0
	values["pixel_size"] = 6.0
	_filter.style = _style(values)
	var cell := maxi(1, roundi(6.0 * size.y / 1080.0))
	await _case("adrift, echoes: big pixels", reference, func(img: Image) -> float: return _cells_mixed(img, cell), 0.0)
	_filter.adrift = 0.0
	_filter.echoes = 0.0


# The most light any pixel lost.
func _most_darker(img: Image, picture: Image) -> float:
	var worst := 0.0
	var area := _all()
	for y in range(area.position.y, area.end.y, STEP):
		for x in range(area.position.x, area.end.x, STEP):
			var p := img.get_pixel(x, y)
			var q := picture.get_pixel(x, y)
			worst = maxf(worst, maxf(q.r - p.r, maxf(q.g - p.g, q.b - p.b)))
	return worst


# The farthest a pixel, more than `from` pixels from `middle`, is from that share of the picture's light.
func _dimmed_off(img: Image, picture: Image, middle: Vector2, from: float, share: float) -> float:
	var worst := 0.0
	var area := _all()
	for y in range(area.position.y, area.end.y, STEP):
		for x in range(area.position.x, area.end.x, STEP):
			if _hud.has_point(Vector2i(x, y)) or (Vector2(x, y) + Vector2(0.5, 0.5)).distance_to(middle) < from:
				continue
			var p := img.get_pixel(x, y)
			var q := picture.get_pixel(x, y) * share
			worst = maxf(worst, maxf(absf(p.r - q.r), maxf(absf(p.g - q.g), absf(p.b - q.b))))
	return worst


# The share of pixels more than a step away from another image's, from `from` to `to` pixels of `middle`.
func _ring_off(a: Image, b: Image, middle: Vector2, from: float, to: float) -> float:
	var off := 0
	var count := 0
	var area := _all()
	for y in range(area.position.y, area.end.y, STEP):
		for x in range(area.position.x, area.end.x, STEP):
			var away := (Vector2(x, y) + Vector2(0.5, 0.5)).distance_to(middle)
			if away >= from and away <= to and not _hud.has_point(Vector2i(x, y)):
				count += 1
				off += int(_apart(a.get_pixel(x, y), b.get_pixel(x, y), TOLERANCE))
	return float(off) / maxi(count, 1)


# _ring_off() of each of 8 sides of the ring, the least first.
func _sides_off(a: Image, b: Image, middle: Vector2, from: float, to: float) -> PackedFloat32Array:
	var off := PackedFloat32Array()
	var count := PackedFloat32Array()
	off.resize(8)
	count.resize(8)
	var area := _all()
	for y in range(area.position.y, area.end.y, STEP):
		for x in range(area.position.x, area.end.x, STEP):
			var away := Vector2(x, y) + Vector2(0.5, 0.5) - middle
			if away.length() < from or away.length() > to:
				continue
			var side := int((away.angle() + PI) / TAU * 8.0) % 8
			count[side] += 1.0
			off[side] += float(_apart(a.get_pixel(x, y), b.get_pixel(x, y), TOLERANCE))
	for side in 8:
		off[side] /= maxf(count[side], 1.0)
	off.sort()
	return off


# How far apart the pixels of an area are, on average.
func _mean_off(a: Image, b: Image, area: Rect2i) -> float:
	var sum := 0.0
	var count := 0
	for y in range(area.position.y, area.end.y, STEP):
		for x in range(area.position.x, area.end.x, STEP):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			sum += absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b)
			count += 3
	return sum / count


func _lut_cases(reference: Image) -> void:
	var neutral := load("res://addons/filter_kit/luts/neutral.png") as Texture2D
	_filter.style = _style({"lut_picture": neutral})
	await _case("lut: neutral", reference, func(img: Image) -> float: return _max_diff(img, reference, _all()), 0.01)
	get_viewport().use_hdr_2d = true
	await _frames(3)
	var linear := await _shot_without_filter()
	await _case("lut: neutral, HDR 2D", linear, func(img: Image) -> float: return _max_diff(img, linear, _all()), 0.015)
	get_viewport().use_hdr_2d = false
	await _frames(3)

	# Red into green, green into blue, blue into red.
	var strip := Image.create_empty(256, 16, false, Image.FORMAT_RGB8)
	for y in 16:
		for x in 256:
			strip.set_pixel(x, y, Color((x / 16) / 15.0, (x % 16) / 15.0, y / 15.0))
	var swap := ImageTexture.create_from_image(strip)
	_filter.style = _style({"lut_picture": swap})
	await _case("lut: channels swapped", reference, func(img: Image) -> float: return _off_swap(img, reference), 0.01)

	var rows := PackedColorArray([Color.BLACK, Color(0.9, 0.2, 0.2), Color.BLACK, Color(0.2, 0.9, 0.2)])
	var zones := {"palette_colors": rows, "palette_mode": 2, "palette_row_size": 2, "palette_zone_size": 32.0}
	var second := ScreenFilter.new()
	second.layer = 1
	second.style = _style(zones)
	add_child(second)
	await _frames(3)
	var in_two := await _shot()
	second.free()
	zones["lut_picture"] = swap
	_filter.style = _style(zones)
	await _case("lut under ZONES", reference, func(img: Image) -> float: return _share_off(img, in_two, _all()), 0.03)


func _build(size: Vector2i) -> void:
	# The 3D half: an unshaded quad with stripes of colour, in front of the camera.
	var camera := Camera3D.new()
	add_child(camera)
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(40.0, 20.0)
	quad.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = ImageTexture.create_from_image(Pictures.stripes())
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	quad.material_override = material
	quad.position = Vector3(0.0, 0.0, -5.0)
	add_child(quad)
	# The 2D half on layer 0: patches and a ramp.
	_picture = TextureRect.new()
	_picture.texture = ImageTexture.create_from_image(Pictures.patches(Vector2i(size.x / 2, size.y)))
	_picture.position = Vector2.ZERO
	_picture.size = Vector2(size.x / 2, size.y)
	add_child(_picture)
	# The HUD on layer 2.
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 2
	add_child(hud_layer)
	_hud = Rect2i(0, 0, size.x / 4, size.y / 5)
	var hud := ColorRect.new()
	hud.color = Color("e0b050")
	hud.position = _hud.position
	hud.size = _hud.size
	hud_layer.add_child(hud)
	_filter = ScreenFilter.new()
	_filter.layer = 1
	add_child(_filter)


func _style(values: Dictionary) -> FilterStyle:
	var style := FilterStyle.new()
	for key: String in values:
		style.set(key, values[key])
	return style


func _case(what: String, _reference: Image, measure: Callable, limit: float) -> void:
	await _frames(3)
	var img := await _shot()
	_report(what, measure.call(img), limit)


func _report(what: String, value: float, limit: float) -> void:
	var ok := value <= limit
	if not ok:
		_fails += 1
	print("%s %s: %.4f (limit %.4f)" % ["PASS" if ok else "FAIL", what, value, limit])


# The frame as the screen shows it. With HDR 2D, Forward+ and Mobile keep the 2D in linear light: encoded here.
func _shot() -> Image:
	RenderingServer.force_draw(false, 0.016)
	var img := get_viewport().get_texture().get_image()
	if ScreenFilter.linear_screen(get_viewport()):
		img.convert(Image.FORMAT_RGBAF)
		for y in img.get_height():
			for x in img.get_width():
				img.set_pixel(x, y, img.get_pixel(x, y).linear_to_srgb())
	img.convert(Image.FORMAT_RGBA8)
	return img


func _shot_without_filter() -> Image:
	var keep := _filter.style
	_filter.style = null
	await _frames(3)
	var img := await _shot()
	_filter.style = keep
	return img


# Drawn by hand: macOS stops drawing a window that another one covers.
func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
		RenderingServer.force_draw(false, 0.016)


# The whole screen but the HUD, whose pixels never change.
func _all() -> Rect2i:
	return Rect2i(Vector2i.ZERO, get_viewport().get_visible_rect().size)


func _max_diff(a: Image, b: Image, area: Rect2i) -> float:
	var worst := 0.0
	for y in range(area.position.y, area.end.y, STEP):
		for x in range(area.position.x, area.end.x, STEP):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			worst = maxf(worst, maxf(absf(p.r - q.r), maxf(absf(p.g - q.g), absf(p.b - q.b))))
	return worst


# How far the drawn pixels (outside the HUD) are from the nearest palette colour, at worst.
func _off_palette(img: Image, colors: PackedColorArray) -> float:
	var worst := 0.0
	var area := _all()
	for y in range(area.position.y, area.end.y, STEP):
		for x in range(area.position.x, area.end.x, STEP):
			if _hud.has_point(Vector2i(x, y)):
				continue
			var p := img.get_pixel(x, y)
			var best := 1.0
			for c in colors:
				best = minf(best, maxf(absf(p.r - c.r), maxf(absf(p.g - c.g), absf(p.b - c.b))))
			worst = maxf(worst, best)
	return worst


# The biggest difference inside one big pixel (a cell of `cell` × `cell` screen pixels from the top left corner).
func _cells_mixed(img: Image, cell: int) -> float:
	var worst := 0.0
	var size := img.get_size()
	for cy in range(0, size.y / cell, 2):
		for cx in range(0, size.x / cell, 2):
			var origin := Vector2i(cx * cell, cy * cell)
			if _hud.intersects(Rect2i(origin, Vector2i(cell, cell))):
				continue
			var first := img.get_pixelv(origin)
			for dy in cell:
				for dx in cell:
					var p := img.get_pixel(origin.x + dx, origin.y + dy)
					worst = maxf(worst, maxf(absf(p.r - first.r), maxf(absf(p.g - first.g), absf(p.b - first.b))))
	return worst


# How far a channel of the drawn pixels is from 0 or 1, at worst.
func _off_levels(img: Image) -> float:
	var worst := 0.0
	var area := _all()
	for y in range(area.position.y, area.end.y, STEP):
		for x in range(area.position.x, area.end.x, STEP):
			if not _hud.has_point(Vector2i(x, y)):
				var p := img.get_pixel(x, y)
				for v in [p.r, p.g, p.b]:
					worst = maxf(worst, minf(v, 1.0 - v))
	return worst


# The brightest channel on the rows of one parity (0 even, 1 odd), outside the HUD.
func _rows_light(img: Image, parity: int) -> float:
	var worst := 0.0
	var area := _all()
	for y in range(area.position.y + parity, area.end.y, 2):
		for x in range(area.position.x, area.end.x, STEP):
			if not _hud.has_point(Vector2i(x, y)):
				var p := img.get_pixel(x, y)
				worst = maxf(worst, maxf(p.r, maxf(p.g, p.b)))
	return worst


func _rows_diff(img: Image, picture: Image, parity: int) -> float:
	var worst := 0.0
	var area := _all()
	for y in range(area.position.y + parity, area.end.y, 2):
		for x in range(area.position.x, area.end.x, STEP):
			if not _hud.has_point(Vector2i(x, y)):
				var p := img.get_pixel(x, y)
				var q := picture.get_pixel(x, y)
				worst = maxf(worst, maxf(absf(p.r - q.r), maxf(absf(p.g - q.g), absf(p.b - q.b))))
	return worst


# The share of pixels that are a line (the outline's magenta) in one image and not in the other; 1 with no lines.
func _lines_moved(img: Image, before: Image) -> float:
	var lines := 0
	var moved := 0
	var area := _all()
	for y in range(area.position.y, area.end.y, STEP):
		for x in range(area.position.x, area.end.x, STEP):
			if _hud.has_point(Vector2i(x, y)):
				continue
			var a := _is_magenta(img.get_pixel(x, y))
			var b := _is_magenta(before.get_pixel(x, y))
			lines += int(b)
			moved += int(a != b)
	return 1.0 if lines == 0 else float(moved) / lines


func _is_magenta(p: Color) -> bool:
	return p.r > 0.99 and p.g < 0.01 and p.b > 0.99


# A SubViewport with a transparent background, half covered, under a filter: the alpha where nothing is drawn (0),
# where the patch is (1), and the patch drawn in grey.
func _alpha_off() -> float:
	var view := SubViewport.new()
	view.size = Vector2i(64, 64)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var patch := ColorRect.new()
	patch.color = Color(0.8, 0.3, 0.2)
	patch.size = Vector2(32.0, 64.0)
	view.add_child(patch)
	var filter := ScreenFilter.new()
	filter.layer = 1
	filter.style = _style({"mono": 1.0})
	view.add_child(filter)
	add_child(view)
	await _frames(4)
	var img := view.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var empty := img.get_pixel(48, 32)
	var covered := img.get_pixel(16, 32)
	view.queue_free()
	var drawn := maxf(1.0 - covered.a, absf(covered.r - covered.b))
	return maxf(empty.a, drawn) if _renderer() == "gl_compatibility" else drawn


# Two filters, a one-colour palette (red) and then grey: one grey everywhere when the grey reads the red. Red when
# the order is the other way; many greys when the second reads the picture, not the first one's result.
func _not_one_grey(img: Image) -> float:
	var first := img.get_pixel(_all().end.x - 4, _all().end.y - 4)
	var worst := absf(first.r - first.b)
	var area := _all()
	for y in range(area.position.y, area.end.y, STEP * 4):
		for x in range(area.position.x, area.end.x, STEP * 4):
			if not _hud.has_point(Vector2i(x, y)):
				var p := img.get_pixel(x, y)
				worst = maxf(worst, maxf(absf(p.r - first.r), maxf(absf(p.g - first.g), absf(p.b - first.b))))
	return worst


# How far each pixel is from halfway between the picture and the full style.
func _half_off(img: Image, picture: Image, full: Image) -> float:
	var worst := 0.0
	var area := _all()
	for y in range(area.position.y, area.end.y, STEP):
		for x in range(area.position.x, area.end.x, STEP):
			if _hud.has_point(Vector2i(x, y)):
				continue
			var p := img.get_pixel(x, y)
			var half := picture.get_pixel(x, y).lerp(full.get_pixel(x, y), 0.5)
			worst = maxf(worst, maxf(absf(p.r - half.r), maxf(absf(p.g - half.g), absf(p.b - half.b))))
	return worst


# The share of pixels in `area` more than a few steps away from another image's (outside the HUD).
func _share_off(a: Image, b: Image, area: Rect2i) -> float:
	var off := 0
	var count := 0
	for y in range(area.position.y, area.end.y, STEP):
		for x in range(area.position.x, area.end.x, STEP):
			if not _hud.has_point(Vector2i(x, y)):
				count += 1
				off += int(_apart(a.get_pixel(x, y), b.get_pixel(x, y)))
	return float(off) / count


# The share of pixels that are not what the lens reads there in the picture.
func _off_lens(img: Image, picture: Image, style: FilterStyle) -> float:
	var size := Vector2(img.get_size())
	var aspect := size.x / size.y
	var corner := style._lens_bend((aspect * aspect + 1.0) * 0.25)
	var off := 0
	var count := 0
	for y in range(0, int(size.y), STEP):
		for x in range(0, int(size.x), STEP):
			if _hud.has_point(Vector2i(x, y)):
				continue
			var from_middle := (Vector2(x, y) + Vector2(0.5, 0.5)) / size - Vector2(0.5, 0.5)
			var bend := style._lens_bend((from_middle * Vector2(aspect, 1.0)).length_squared()) / corner
			var there := Vector2i(((from_middle * bend + Vector2(0.5, 0.5)) * size).floor())
			if _hud.has_point(there):
				continue
			count += 1
			off += int(_apart(img.get_pixel(x, y), picture.get_pixelv(there)))
	return float(off) / count


# The share of pixels of one row of the 2D half that are not the picture's `shift` pixels to the left.
func _share_shifted(img: Image, picture: Image, row: int, shift: int) -> float:
	var off := 0
	var count := 0
	for x in range(img.get_width() / 8, img.get_width() * 3 / 8, STEP):
		if _hud.has_point(Vector2i(x, row)) or _hud.has_point(Vector2i(x - shift, row)):
			continue
		count += 1
		var there := picture.get_pixel(x - shift, row)
		off += int(_apart(img.get_pixel(x, row), there, 2.0 * TOLERANCE))
	return float(off) / maxi(count, 1)


func _apart(p: Color, q: Color, limit := 0.05) -> bool:
	return maxf(absf(p.r - q.r), maxf(absf(p.g - q.g), absf(p.b - q.b))) > limit


# How far each pixel is from the picture's with its channels moved one place on.
func _off_swap(img: Image, picture: Image) -> float:
	var worst := 0.0
	var area := _all()
	for y in range(area.position.y, area.end.y, STEP):
		for x in range(area.position.x, area.end.x, STEP):
			if not _hud.has_point(Vector2i(x, y)):
				var p := img.get_pixel(x, y)
				var q := picture.get_pixel(x, y)
				worst = maxf(worst, maxf(absf(p.r - q.b), maxf(absf(p.g - q.r), absf(p.b - q.g))))
	return worst


func _most_colour(img: Image, area: Rect2i) -> float:
	var worst := 0.0
	for y in range(area.position.y, area.end.y, STEP):
		for x in range(area.position.x, area.end.x, STEP):
			var p := img.get_pixel(x, y)
			worst = maxf(worst, maxf(p.r, maxf(p.g, p.b)) - minf(p.r, minf(p.g, p.b)))
	return worst


func _renderer() -> String:
	return RenderingServer.get_current_rendering_method()
