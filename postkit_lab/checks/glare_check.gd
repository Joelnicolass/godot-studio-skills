extends Node
## Checks that PostKit's glare draws a soft streak and not sharp copies of the light: a small white
## light on a dark wall, only the glare on, and the light it adds measured along its arms.
## With a window, once per renderer:
##   godot --path postkit_lab res://checks/glare_check.tscn -- [dir]
##   godot --path postkit_lab --rendering-method forward_plus res://checks/glare_check.tscn -- [dir]
## (and mobile). The light and the streak follow the screen's height, so any window size works. It
## saves the frames in [dir] (the glare off, with the look's numbers, with glare_blur at 0 and with
## 16 taps), prints a GLARE line for each and ends with GLARE CHECK PASS or GLARE CHECK FAIL:
## - with the look's numbers each copy of the light spreads across the streak by about what
##   glare_blur says (its height past the light's own, against glare_blur times its distance), the
##   streak has no gap (three columns in a row far darker than the columns around them), its last
##   tenth holds little of its light (it fades to nothing), it draws nothing past its length, and
##   the vertical arm draws its light up to its own length and no farther;
## - with glare_blur at 0 each copy keeps the light's height;
## - with 16 taps the streak is less grainy than with the look's 8;
## - the light the glare adds in all is the same in the three (the knobs move it, not add to it).

## The light's size, in pixels at 1080 lines (like the streak's length, it follows the screen's
## height). Rounded to an even count, so its edges fall between pixels.
const LIGHT_PX_1080 := 10.0
## How far the measured spread may be from glare_blur's (a share of it, each way).
const MIN_SPREAD := 0.6
const MAX_SPREAD := 1.6
## The spread with glare_blur at 0, as a share of the look's glare_blur's.
const MAX_SHARP_SPREAD := 0.45
## The light of the streak's last tenth, against its middle's (0.2.0's falloff gave about 0.5).
const MAX_TAIL := 0.15
## How grainy 16 taps may be, as a share of 8 taps' grain.
const MAX_GRAIN_RATIO := 0.8
## How far the light added in all may move between the frames.
const MAX_TOTAL_CHANGE := 0.1

## The light's size on this screen, in pixels.
var _light_px := 6


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := "user://glare_check" if args.is_empty() else args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var renderer := RenderingServer.get_current_rendering_method()
	var size := get_viewport().get_visible_rect().size
	_light_px = maxi(int(roundf(LIGHT_PX_1080 * size.y / 2160.0)) * 2, 2)
	var camera := _stage()
	var center := Vector2(roundf(size.x * 0.25), roundf(size.y * 0.5))
	_add_light(camera, center, size)
	var post := PostStack.new()
	post.camera = camera
	add_child(post)
	for effect in PostStack.Effect.values():
		post.set_effect(effect, false)
	var look := post.material()
	var blur: float = look.get_shader_parameter(&"glare_blur")
	var length_1080: float = look.get_shader_parameter(&"glare_length_px")
	var ratio: float = look.get_shader_parameter(&"glare_vertical_ratio")
	var frames := {}
	frames["off"] = await _frame()
	post.set_effect(PostStack.Effect.GLARE, true)
	frames["default"] = await _frame()
	post.set_look_value(&"glare_blur", 0.0)
	frames["sharp"] = await _frame()
	post.set_look_value(&"glare_blur", blur)
	post.set_look_value(&"glare_taps", 16)
	frames["taps_16"] = await _frame()
	for key: String in frames:
		(frames[key] as Image).save_png(out_dir.path_join("glare_%s_%s.png" % [renderer, key]))
	var off: Image = frames["off"]
	var length := length_1080 * size.y / 1080.0
	var light_rows := _light_rows(off, center)
	var line := "GLARE renderer: %s, %dx%d, streak %.0f px and light %d px (%d rows drawn), glare_blur %.2f"
	print(line % [renderer, size.x, size.y, length, _light_px, light_rows, blur])
	var sharp := _measure("blur 0", _added(off, frames["sharp"]), center, length, ratio)
	var soft := _measure("default", _added(off, frames["default"]), center, length, ratio)
	var dense := _measure("16 taps", _added(off, frames["taps_16"]), center, length, ratio)
	# Each copy's height past the light's own (the frame with glare_blur at 0), against a tent as
	# wide as glare_blur of its distance each way (its spread squared is a sixth of its half-width's).
	var expected: float = blur * blur / 6.0 * soft.distance2
	var spread := sqrt(maxf(soft.width2 - sharp.width2, 0.0) / maxf(expected, 0.0001))
	# With glare_blur at 0: its height past the light's (a band of light_rows rows).
	var own: float = (light_rows * light_rows - 1.0) / 12.0 * sharp.count
	var sharp_spread := sqrt(maxf(sharp.width2 - own, 0.0) / maxf(expected, 0.0001))
	var change := maxf(absf(sharp.total / soft.total - 1.0), absf(dense.total / soft.total - 1.0))
	var grain_ratio: float = dense.grain / maxf(soft.grain, 0.0001)
	line = "GLARE spread %.2f of glare_blur's (blur 0: %.2f), grain 16 taps / 8 %.2f, light in all moves %.3f"
	print(line % [spread, sharp_spread, grain_ratio, change])
	var ok := spread >= MIN_SPREAD and spread <= MAX_SPREAD and sharp_spread <= MAX_SHARP_SPREAD
	ok = ok and soft.gaps == 0 and dense.gaps == 0 and soft.tail <= MAX_TAIL and soft.past < 0.01
	ok = ok and soft.v_present > 0.0 and soft.v_past < 0.01
	ok = ok and grain_ratio <= MAX_GRAIN_RATIO and change <= MAX_TOTAL_CHANGE
	print("GLARE CHECK %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


# A dark wall (the background) seen by an orthogonal camera, with the linear tonemapper.
func _stage() -> Camera3D:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.0
	camera.position = Vector3(0.0, 0.0, 10.0)
	add_child(camera)
	camera.make_current()
	return camera


# A white square _light_px wide at center (screen pixels), far over the glare's threshold.
func _add_light(camera: Camera3D, center: Vector2, size: Vector2) -> void:
	# World units per screen pixel (the camera's size is the screen's height).
	var unit := camera.size / size.y
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * _light_px * unit
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.BLACK
	mat.emission_enabled = true
	mat.emission = Color.WHITE
	mat.emission_energy_multiplier = 6.0
	quad.material = mat
	var light := MeshInstance3D.new()
	light.mesh = quad
	light.position = Vector3((center.x - size.x * 0.5) * unit, (size.y * 0.5 - center.y) * unit, 0.0)
	add_child(light)


func _frame() -> Image:
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image


# How many rows the light covers in the frame with the glare off, down its middle column.
func _light_rows(off: Image, center: Vector2) -> int:
	var rows := 0
	for y in off.get_height():
		if _luma(off.get_pixel(int(center.x), y)) > 0.5:
			rows += 1
	return maxi(rows, 1)


# The light the glare added at each pixel (linear luma), row by row.
func _added(off: Image, on: Image) -> Array[PackedFloat32Array]:
	var rows: Array[PackedFloat32Array] = []
	for y in off.get_height():
		var row := PackedFloat32Array()
		row.resize(off.get_width())
		for x in off.get_width():
			var a := _luma(on.get_pixel(x, y).srgb_to_linear()) - _luma(off.get_pixel(x, y).srgb_to_linear())
			row[x] = maxf(a, 0.0)
		rows.append(row)
	return rows


# Measures the arm to the right of the light, by the distance d of each column from the light's
# centre: its height (the light's spread down each column, squared and summed over 0.5 to 0.8 of
# the length, with the distances squared summed over the same columns), the columns without light,
# how grainy it is, and how much light its last tenth and the pixels past its end hold. Also the
# vertical arm above the light, and the light added in all.
func _measure(
	label: String, added: Array[PackedFloat32Array], center: Vector2, length: float, ratio: float
) -> Dictionary:
	var height := added.size()
	var width := added[0].size()
	var cx := int(center.x)
	var cy := int(center.y)
	var half := _light_px * 0.5
	var reach := mini(int(half + length * 0.6) + 2, mini(cy, height - 1 - cy))
	var sums := PackedFloat32Array()
	var moments := PackedFloat32Array()
	for d in mini(int(length * 1.25 + half) + 3, width - cx):
		var total := 0.0
		var moment := 0.0
		for y in range(cy - reach, cy + reach + 1):
			var a: float = added[y][cx + d]
			var off_center := y - center.y + 0.5
			total += a
			moment += a * off_center * off_center
		sums.append(total)
		moments.append(moment / total if total > 0.0 else 0.0)
	var width2 := 0.0
	var distance2 := 0.0
	var count := 0
	for d in range(int(length * 0.5), mini(int(length * 0.8), moments.size())):
		width2 += moments[d]
		distance2 += (d + 0.5) * (d + 0.5)
		count += 1
	# Gaps past the light, where the streak is its own (the vertical arm adds its light by the light).
	var first := int(half) + 2
	var around := maxi(int(length * 0.1), 3)
	var gaps := 0
	for d in range(first, mini(int(length * 0.8), sums.size() - 1)):
		var local := _mean(sums, d - around, d + around + 1)
		if sums[d - 1] + sums[d] + sums[d + 1] < local * 3.0 * 0.15:
			gaps += 1
	var peak := 0.0
	for d in range(first, mini(int(length * 0.9), sums.size())):
		peak = maxf(peak, sums[d])
	var past_from := length + half + 2.0
	var out := {
		"width2": width2,
		"distance2": distance2,
		"count": count,
		"gaps": gaps,
		"grain": _grain(added, cx + first, cx + int(length * 0.7), cy, int(half) + 1),
		"tail": _mean(sums, length * 0.9, length) / maxf(_mean(sums, length * 0.45, length * 0.55), 0.0001),
		"past": _mean(sums, past_from, past_from + length * 0.15) / maxf(peak, 0.0001),
		"total": _total(added),
	}
	# The vertical arm, above the light: its rows summed over the light's columns and a few more.
	var v_length := length * ratio
	var v_sums := PackedFloat32Array()
	for d in mini(int(v_length + half + length * 0.15) + 3, cy):
		var total := 0.0
		for x in range(maxi(cx - int(half) - 3, 0), mini(cx + int(half) + 4, width)):
			total += added[cy - 1 - d][x]
		v_sums.append(total)
	var v_from := v_length + half + 2.0
	out["v_present"] = _mean(v_sums, half + 1.0, half + 1.0 + v_length * 0.5)
	out["v_past"] = _mean(v_sums, v_from, v_from + length * 0.1) / maxf(out.v_present, 0.0001)
	var line := "GLARE %s: height %.2f px at %.1f px, gaps %d, grain %.3f, tail %.3f, past %.4f, vertical past %.4f"
	var height_px := sqrt(width2 / maxf(count, 1))
	var distance_px := sqrt(distance2 / maxf(count, 1))
	print(line % [label, height_px, distance_px, gaps, out.grain, out.tail, out.past, out.v_past])
	return out


# How far a pixel of the band (rows within `rows` of cy) is from the mean of its 3 x 3
# neighbourhood, as a share of the band's light.
func _grain(added: Array[PackedFloat32Array], from_x: int, to_x: int, cy: int, rows: int) -> float:
	var diff := 0.0
	var total := 0.0
	for y in range(cy - rows, cy + rows + 1):
		for x in range(from_x, mini(to_x, added[0].size() - 1)):
			var around := 0.0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					around += added[y + dy][x + dx]
			diff += absf(added[y][x] - around / 9.0)
			total += added[y][x]
	return diff / maxf(total, 0.0001)


func _total(added: Array[PackedFloat32Array]) -> float:
	var sum := 0.0
	for row in added:
		for a in row:
			sum += a
	return sum


func _mean(values: PackedFloat32Array, from: float, to: float) -> float:
	var sum := 0.0
	var count := 0
	for i in range(maxi(int(from), 0), mini(int(to), values.size())):
		sum += values[i]
		count += 1
	return sum / maxf(count, 1)


static func _luma(color: Color) -> float:
	return color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722
