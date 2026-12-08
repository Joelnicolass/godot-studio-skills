class_name HairStrandPainter
extends RefCounted

## Paints the strands a hair card shows, as plain data: one column of an atlas at a time, for any
## HairStrandKind, with the RandomNumberGenerator it is given (the same seed, the same strands). Each
## strand is a line down the column from its start to its tip, laid as its kind says (lean, bend,
## clumps, waves, curls, frizz, a braid's bundles), thinner toward its tip, drawn over the strands
## behind it. The column keeps, for each pixel, how much strand covers it, which strand it is (a
## random value), how far in front that strand is, and which way it runs.
## Rows run from the card's root (row 0) to its tip, columns across it.

## How much strand covers each pixel (0 to 1), row by row.
var coverage := PackedFloat32Array()
## Which strand covers it: a random value per strand, for its shade and its sheen.
var strand := PackedFloat32Array()
## How far in front that strand is (0 at the back, 1 in front).
var depth := PackedFloat32Array()
## Which way the strand runs there, across (x) and down (y) the column, in pixels: two values a pixel.
var flow := PackedFloat32Array()
var width := 0
var height := 0


## Paints `kind` into a fresh column `column_width` by `column_height` pixels, drawing from `rng`.
## Sizes in the kind are for a column 128 by 1024 and scale with this one.
func paint(kind: HairStrandKind, rng: RandomNumberGenerator, column_width: int, column_height: int) -> void:
	width = maxi(column_width, 1)
	height = maxi(column_height, 2)
	coverage = PackedFloat32Array()
	coverage.resize(width * height)
	strand = coverage.duplicate()
	depth = coverage.duplicate()
	flow = PackedFloat32Array()
	flow.resize(width * height * 2)
	if kind == null or rng == null:
		return
	var px_scale := width / 128.0
	var clump_x := PackedFloat32Array()
	for k in maxi(kind.clumps, 1):
		clump_x.append(rng.randf_range(0.5 - 0.3 * kind.spread, 0.5 + 0.3 * kind.spread))
	# Back to front: each strand is drawn over those behind it.
	var strands: Array[Dictionary] = []
	for k in kind.count:
		strands.append(_strand(kind, rng, k, clump_x, px_scale))
	strands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["front"] < b["front"])
	for one in strands:
		_draw(kind, one)


## The column as an image: R coverage, G strand, B depth (RGB8). Rows from the root down.
func strands_image() -> Image:
	var bytes := PackedByteArray()
	bytes.resize(width * height * 3)
	for i in width * height:
		bytes[i * 3] = _byte(coverage[i])
		bytes[i * 3 + 1] = _byte(strand[i])
		bytes[i * 3 + 2] = _byte(depth[i])
	return Image.create_from_data(width, height, false, Image.FORMAT_RGB8, bytes)


## Which way the strands run, as an image: R and G the direction across and down (0.5 none), B how
## much strand there is to tell it (RGB8). Black where there is no strand.
func flow_image() -> Image:
	var bytes := PackedByteArray()
	bytes.resize(width * height * 3)
	for i in width * height:
		var cover := coverage[i]
		var dir := Vector2(flow[i * 2], flow[i * 2 + 1])
		var length := dir.length()
		if cover <= 0.0 or length < 1e-5:
			continue
		dir /= length
		bytes[i * 3] = _byte(dir.x * 0.5 + 0.5)
		bytes[i * 3 + 1] = _byte(dir.y * 0.5 + 0.5)
		bytes[i * 3 + 2] = _byte(cover)
	return Image.create_from_data(width, height, false, Image.FORMAT_RGB8, bytes)


## The share of the column some strand covers (coverage over half).
func covered_share() -> float:
	var covered := 0
	for value in coverage:
		if value > 0.5:
			covered += 1
	return covered / float(maxi(coverage.size(), 1))


# One strand's numbers, drawn from rng: where it starts and ends, its width, its lie.
func _strand(
	kind: HairStrandKind, rng: RandomNumberGenerator, k: int, clumps: PackedFloat32Array, px: float
) -> Dictionary:
	var start := rng.randf() * kind.start_spread * (1.0 - kind.shortest)
	var length := rng.randf_range(minf(kind.shortest, kind.longest), maxf(kind.shortest, kind.longest))
	if kind.spread_along():
		length = minf(length, 1.0 - start)
	var one := {
		"x0": rng.randf_range(0.5 - 0.5 * kind.spread, 0.5 + 0.5 * kind.spread),
		"start": start,
		"end": minf(start + length, 1.0),
		"width": kind.width_px * px * rng.randf_range(0.75, 1.25),
		"front": rng.randf_range(0.25, 1.0),
		"id": rng.randf(),
		"clump": clumps[rng.randi_range(0, clumps.size() - 1)] + rng.randfn(0.0, 0.03),
		"wave_phase": rng.randf() * TAU,
		"wave_turns": kind.waves * rng.randf_range(0.7, 1.3),
		"curl_phase": rng.randf() * TAU,
		"curl_turns": kind.curls * rng.randf_range(0.85, 1.15),
		"frizz":
		PackedFloat32Array(
			[rng.randfn(), rng.randfn(), rng.randf() * TAU, rng.randf() * TAU, rng.randf_range(3.0, 7.0)]
		),
		"bundle": k % 3,
		"in_bundle": rng.randfn(0.0, 0.35),
	}
	return one


# Where the strand crosses row v (0 root, 1 tip), across the column (0 to 1), and how far in front.
func _at(kind: HairStrandKind, one: Dictionary, v: float) -> Vector2:
	var start: float = one["start"]
	var t := (v - start) / maxf(float(one["end"]) - start, 1e-4)
	var x: float = one["x0"]
	var front: float = one["front"]
	# Slanted: across by the lean, in pixels down as in pixels across.
	x += tan(deg_to_rad(kind.lean_deg)) * (v - start) * height / float(width)
	x += kind.bend * t * t
	if kind.clumps > 0 and kind.clump_pull > 0.0:
		var pull := kind.clump_pull * pow(clampf((t - 0.15) / 0.85, 0.0, 1.0), 1.5)
		x = lerpf(x, one["clump"], pull)
	x += kind.wave * sin(TAU * float(one["wave_turns"]) * v + float(one["wave_phase"]))
	if kind.curl > 0.0 and kind.curls > 0.0:
		var turn := TAU * float(one["curl_turns"]) * v + float(one["curl_phase"])
		x += kind.curl * sin(turn)
		front *= 0.7 + 0.3 * cos(turn)
	if kind.frizz > 0.0:
		var f: PackedFloat32Array = one["frizz"]
		x += kind.frizz * t * (f[0] * sin(f[4] * TAU * v + f[2]) + 0.5 * f[1] * sin(f[4] * 2.3 * TAU * v + f[3]))
	if kind.braid_crossings > 0.0:
		var bundle: int = one["bundle"]
		var turn := PI * kind.braid_crossings * v + bundle * TAU / 3.0
		# Each bundle a third of the braid wide, swinging across it and over the others in turn.
		var reach := 0.24 * kind.spread
		x = 0.5 + reach * sin(turn) + float(one["in_bundle"]) * 0.2 * kind.spread * (0.6 + 0.4 * absf(cos(turn)))
		front = 0.5 + 0.5 * cos(turn)
	return Vector2(x, front)


# Draws one strand over the column, row by row.
func _draw(kind: HairStrandKind, one: Dictionary) -> void:
	var start: float = one["start"]
	var end: float = one["end"]
	var first_row := clampi(int(floor(start * height)), 0, height - 1)
	var last_row := clampi(int(ceil(end * height)), 0, height - 1)
	var id: float = one["id"]
	var dv := 1.0 / height
	for row in range(first_row, last_row + 1):
		var v := (row + 0.5) / height
		if v < start or v > end:
			continue
		var t := (v - start) / maxf(end - start, 1e-4)
		var here := _at(kind, one, v)
		var ahead := _at(kind, one, minf(v + dv, 1.0))
		var x := here.x * width
		var half := 0.5 * float(one["width"]) * lerpf(1.0, kind.taper, t)
		# Fades in at a strand that starts down the card, and out at its tip.
		var ends := clampf((end - v) / (0.12 * (end - start) + dv), 0.0, 1.0)
		if start > 0.0:
			ends *= clampf((v - start) / (0.05 * (end - start) + dv), 0.0, 1.0)
		var run := Vector2((ahead.x - here.x) * width, 1.0)
		var reach := int(ceil(half + 1.0))
		for column in range(int(floor(x)) - reach, int(floor(x)) + reach + 1):
			if column < 0 or column >= width:
				continue
			var cover := clampf(half + 0.5 - absf(column + 0.5 - x), 0.0, 1.0) * ends
			if cover <= 0.0:
				continue
			var i := row * width + column
			coverage[i] = coverage[i] + cover * (1.0 - coverage[i])
			strand[i] = lerpf(strand[i], id, cover)
			depth[i] = lerpf(depth[i], here.y, cover)
			flow[i * 2] = lerpf(flow[i * 2], run.x, cover)
			flow[i * 2 + 1] = lerpf(flow[i * 2 + 1], run.y, cover)


func _byte(value: float) -> int:
	return clampi(roundi(value * 255.0), 0, 255)
