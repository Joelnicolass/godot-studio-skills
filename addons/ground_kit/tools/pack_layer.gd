extends SceneTree

## Turns the maps of a scanned material into the three textures of a `GroundLayer`:
##   godot --headless --path <project> --script res://addons/ground_kit/tools/pack_layer.gd -- \
##     --out=res://ground/mud --size=2048 --color=/scans/mud_color.jpg --normal=/scans/mud_normal.jpg \
##     --height=/scans/mud_height.jpg --roughness=/scans/mud_roughness.jpg --ao=/scans/mud_ao.jpg
## Writes `<out>_color.jpg`, `<out>_normal.jpg` and `<out>_detail.png` (red height, green roughness, blue occlusion).
## `--roughness` and `--ao` can be left out. The height is stretched to use all of its range.

const JPG_QUALITY := 0.93


func _initialize() -> void:
	var given := {"size": "2048"}
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", true, 1)
		given[pair[0]] = pair[1] if pair.size() > 1 else ""
	for needed: String in ["out", "color", "normal", "height"]:
		if not given.has(needed):
			printerr("pack_layer: --%s is missing" % needed)
			quit(1)
			return
	var side := int(given["size"])
	var out: String = ProjectSettings.globalize_path(given["out"])
	_open(given["color"], side).save_jpg(out + "_color.jpg", JPG_QUALITY)
	_open(given["normal"], side).save_jpg(out + "_normal.jpg", JPG_QUALITY)
	var height := _stretched(_grey(given["height"], side))
	var roughness := _grey(given["roughness"], side) if given.has("roughness") else _filled(side, 217)
	var occlusion := _grey(given["ao"], side) if given.has("ao") else _filled(side, 255)
	var packed := PackedByteArray()
	packed.resize(side * side * 3)
	for i in side * side:
		packed[i * 3] = height[i]
		packed[i * 3 + 1] = roughness[i]
		packed[i * 3 + 2] = occlusion[i]
	Image.create_from_data(side, side, false, Image.FORMAT_RGB8, packed).save_png(out + "_detail.png")
	print("pack_layer: %s_{color,normal}.jpg and _detail.png, %d px" % [given["out"], side])
	quit()


func _open(path: String, side: int) -> Image:
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	image.convert(Image.FORMAT_RGB8)
	image.resize(side, side, Image.INTERPOLATE_LANCZOS)
	return image


func _grey(path: String, side: int) -> PackedByteArray:
	var image := _open(path, side)
	image.convert(Image.FORMAT_L8)
	return image.get_data()


func _filled(side: int, value: int) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(side * side)
	bytes.fill(value)
	return bytes


# The darkest and the lightest half percent go to 0 and 255.
func _stretched(bytes: PackedByteArray) -> PackedByteArray:
	var counts := PackedInt32Array()
	counts.resize(256)
	for value in bytes:
		counts[value] += 1
	var ends := [0, 255]
	for side in 2:
		var seen := 0
		for step in 256:
			var value: int = step if side == 0 else 255 - step
			seen += counts[value]
			if seen > bytes.size() / 200:
				ends[side] = value
				break
	var table := PackedByteArray()
	table.resize(256)
	for value in 256:
		table[value] = clampi(roundi(255.0 * (value - ends[0]) / maxf(ends[1] - ends[0], 1.0)), 0, 255)
	for i in bytes.size():
		bytes[i] = table[bytes[i]]
	return bytes
