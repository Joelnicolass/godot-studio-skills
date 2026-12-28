extends SceneTree

## Makes `ground/lumps.exr`, the clods and hollows that every `SoftGround3D` shares: red is the height, green and blue
## its slope across and along, and alpha another noise, to twist edges. It repeats without a seam.
##   godot --headless --path <project> --script res://addons/ground_kit/tools/make_lumps.gd

const OUT := "res://addons/ground_kit/ground/lumps.exr"
const SIDE := 512
const CLODS := 17


func _initialize() -> void:
	var heights := PackedFloat32Array()
	var others := PackedFloat32Array()
	for y in SIDE:
		for x in SIDE:
			var at := Vector2(x, y) / SIDE
			# Twisted by big and small noise, no clod is round.
			var twisted := at + Vector2(_noise(at, 6, 40), _noise(at, 6, 41)) * 0.05
			twisted += Vector2(_noise(at, 29, 42), _noise(at, 29, 43)) * 0.03
			twisted += Vector2(_noise(at, 67, 44), _noise(at, 67, 45)) * 0.012
			heights.append(_folds(at) * 0.75 + _clods(twisted) * 0.45)
			others.append(_noise(at, 5, 50) + _noise(at, 13, 51) * 0.5 + _noise(at, 31, 52) * 0.3)
	_center(heights)
	_center(others)
	var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBAF)
	for y in SIDE:
		for x in SIDE:
			var here := y * SIDE + x
			var across := heights[y * SIDE + (x + 1) % SIDE] - heights[y * SIDE + (x + SIDE - 1) % SIDE]
			var along := heights[(y + 1) % SIDE * SIDE + x] - heights[(y + SIDE - 1) % SIDE * SIDE + x]
			image.set_pixel(x, y, Color(heights[here], across * SIDE * 0.5, along * SIDE * 0.5, others[here]))
	image.convert(Image.FORMAT_RGBAH)
	print("lumps: ", error_string(image.save_exr(OUT)))
	quit()


# Soft swells with creases between them, as earth that was wet and dried many times.
func _folds(at: Vector2) -> float:
	var sum := _noise(at, 4, 1) * 0.8
	var size := 0.55
	var cells := 9
	for octave in 4:
		sum += (0.35 - absf(_noise(at, cells, 10 + octave)) * 1.6) * size
		cells = cells * 2 + 1
		size *= 0.5
	return sum


# Round clods of every size, some alone and some piled.
func _clods(at: Vector2) -> float:
	var cell := Vector2i((at * CLODS).floor())
	var top := 0.0
	for y in range(-1, 2):
		for x in range(-1, 2):
			var near := cell + Vector2i(x, y)
			var key := Vector2i(posmod(near.x, CLODS), posmod(near.y, CLODS))
			var radius := 0.25 + 0.7 * pow(_chance(key, 60), 2.0)
			if _chance(key, 61) < 0.45:
				continue
			var middle := Vector2(near) + Vector2(_chance(key, 62), _chance(key, 63))
			var away := (at * CLODS).distance_to(middle) / radius
			top = maxf(top, smoothstep(1.0, 0.25, away) * radius)
	return top


# Gradient noise on `cells` cells per side that repeats, from -0.7 to 0.7.
func _noise(at: Vector2, cells: int, key: int) -> float:
	var place := at * cells
	var corner := Vector2i(place.floor())
	var part := place - Vector2(corner)
	var ease := part * part * part * (part * (part * 6.0 - Vector2.ONE * 15.0) + Vector2.ONE * 10.0)
	var rows: Array[float] = []
	for y in 2:
		var pair: Array[float] = []
		for x in 2:
			var lattice := Vector2i(posmod(corner.x + x, cells), posmod(corner.y + y, cells))
			pair.append(Vector2.from_angle(_chance(lattice, key) * TAU).dot(part - Vector2(x, y)))
		rows.append(lerpf(pair[0], pair[1], ease.x))
	return lerpf(rows[0], rows[1], ease.y)


static func _chance(cell: Vector2i, key: int) -> float:
	return float(hash(Vector3i(cell.x, cell.y, key)) % 65536) / 65536.0


# Around 0, and almost all of it between -0.5 and 0.5.
static func _center(values: PackedFloat32Array) -> void:
	var sorted := values.duplicate()
	sorted.sort()
	var low := sorted[int(sorted.size() * 0.01)]
	var high := sorted[int(sorted.size() * 0.99)]
	for i in values.size():
		values[i] = (values[i] - low) / (high - low) - 0.5
