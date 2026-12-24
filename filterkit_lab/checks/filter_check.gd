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
	material.albedo_texture = ImageTexture.create_from_image(_stripes())
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	quad.material_override = material
	quad.position = Vector3(0.0, 0.0, -5.0)
	add_child(quad)
	# The 2D half on layer 0: patches and a ramp.
	_picture = TextureRect.new()
	_picture.texture = ImageTexture.create_from_image(_patches(Vector2i(size.x / 2, size.y)))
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


func _patches(size: Vector2i) -> Image:
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var band := y * 6 / size.y
			var t := float(x) / size.x
			var color := Color.from_hsv(band / 6.0, 0.7, 0.2 + 0.8 * t) if band < 5 else Color(t, t, t)
			image.set_pixel(x, y, color)
	return image


func _stripes() -> Image:
	var image := Image.create_empty(64, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 64:
			image.set_pixel(x, y, Color.from_hsv(x / 64.0, 0.6, 0.3 + 0.04 * y))
	return image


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
	await RenderingServer.frame_post_draw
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


func _frames(count: int) -> void:
	for i in count:
		await RenderingServer.frame_post_draw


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


func _renderer() -> String:
	return RenderingServer.get_current_rendering_method()
