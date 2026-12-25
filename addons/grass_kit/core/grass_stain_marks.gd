@tool
class_name GrassStainMarks
extends RefCounted

## The stains of a GrassStainMap3D, in the order they fell: where each one is, its size, and how it
## grows, dries and fades with time. Pure data, no nodes. A stain's shape and turn come from its own
## numbers (`seed_of()`), so the same stains look the same on every machine; nothing here is random.


## One stain.
class Mark:
	extends RefCounted

	var kind: GrassStain
	## Where it is (x, z), its radius once grown (m) and how much it covers (0..1).
	var at := Vector2.ZERO
	var radius_m := 0.5
	var strength := 1.0
	## Which way it points (rad), and how much longer than wide it is (0 = round).
	var turn := 0.0
	var stretch := 0.0
	## Its own number (0..1): the shape of its edge.
	var shape_seed := 0.0
	## Seconds it takes to reach its radius, and when it fell (`GrassStainMarks.now`).
	var grow_s := 0.0
	var born_s := 0.0


## The floats of one stain in `buffer()`: a 2D transform and a colour, as a MultiMesh keeps them.
const STRIDE := 12
## A growing stain starts at this part of its radius.
const GROW_FROM := 0.25
## The stain is drawn on a square this many times its radius, so its loose drops fit
## (grass_stain_map.gdshader's REACH).
const REACH := 1.7
## Kinds of stain on the ground at the same time (the arrays of grass_stain_map.gdshader).
const MAX_KINDS := 16

## The stains, oldest first. Past `limit` the oldest goes.
var list: Array[Mark] = []
var limit := 256:
	set(value):
		limit = value
		_trim()
## The clock (s): `advance()` moves it.
var now := 0.0


## Adds a stain of `kind` at `at` (x, z) and returns it. `along` is the way it flew over the ground: it
## points that way and is `along.length()` times longer than wide on top of round. `grow_s`: seconds it
## takes to spread to its radius. Null when there are already MAX_KINDS other kinds.
func add(kind: GrassStain, at: Vector2, radius_m: float, strength := 1.0, along := Vector2.ZERO, grow_s := 0.0) -> Mark:
	var used := kinds()
	if used.size() >= MAX_KINDS and not used.has(kind):
		return null
	var mark := Mark.new()
	mark.kind = kind
	mark.at = at
	mark.radius_m = radius_m
	mark.strength = clampf(strength, 0.0, 1.0)
	mark.shape_seed = seed_of(at, radius_m)
	mark.stretch = along.length()
	mark.turn = along.angle() if mark.stretch > 0.001 else mark.shape_seed * TAU
	mark.grow_s = maxf(grow_s, 0.0)
	mark.born_s = now
	list.append(mark)
	_trim()
	return mark


func clear() -> void:
	list.clear()
	now = 0.0


## Moves the clock and drops the stains that have faded away.
func advance(delta: float) -> void:
	now += delta
	var left: Array[Mark] = []
	for mark in list:
		if mark.kind.left_at(now - mark.born_s) > 0.0:
			left.append(mark)
	if left.size() < list.size():
		list = left


## True while a stain is spreading.
func growing() -> bool:
	for mark in list:
		if now - mark.born_s < mark.grow_s:
			return true
	return false


## True while a stain still changes with time (spreads, dries or fades).
func changing() -> bool:
	for mark in list:
		if now - mark.born_s < maxf(mark.grow_s, mark.kind.settles_at()):
			return true
	return false


## The kinds on the ground, in the order they first show in `list`.
func kinds() -> Array[GrassStain]:
	var out: Array[GrassStain] = []
	for mark in list:
		if not out.has(mark.kind):
			out.append(mark.kind)
	return out


## The radius of `mark` now (m): it spreads fast at first and slows down, as a liquid does.
func radius_of(mark: Mark) -> float:
	if mark.grow_s <= 0.0:
		return mark.radius_m
	var grown := clampf((now - mark.born_s) / mark.grow_s, 0.0, 1.0)
	return mark.radius_m * lerpf(GROW_FROM, 1.0, 1.0 - pow(1.0 - grown, 2.0))


## What a 2D MultiMesh of `capacity` instances draws: every stain in texels of a map whose corner is
## `origin` (x, z, in m), `texel_m` metres a texel. The colour carries how much it covers now, how dry
## it is, its shape's seed and its kind's index in `kinds()`.
func buffer(origin: Vector2, texel_m: float, capacity: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(capacity * STRIDE)
	var used := kinds()
	for index in mini(list.size(), capacity):
		var mark := list[index]
		var age := now - mark.born_s
		var half := radius_of(mark) * REACH / texel_m
		var forward := Vector2.from_angle(mark.turn)
		# It lands where it hit and stretches ahead of there, not back towards where it came from.
		var centre := (mark.at + forward * radius_of(mark) * mark.stretch * 0.5 - origin) / texel_m
		var long := forward * half * (1.0 + mark.stretch)
		# A quarter turn from x to y, as the map's axes go: a silhouette is never mirrored.
		var wide := Vector2(-forward.y, forward.x) * half
		var i := index * STRIDE
		out[i] = long.x
		out[i + 1] = wide.x
		out[i + 3] = centre.x
		out[i + 4] = long.y
		out[i + 5] = wide.y
		out[i + 7] = centre.y
		out[i + 8] = mark.strength * mark.kind.left_at(age)
		out[i + 9] = mark.kind.dryness_at(age)
		out[i + 10] = mark.shape_seed
		out[i + 11] = float(used.find(mark.kind))
	return out


## A stain's own number (0..1), from where it is and its size: the same stain, the same shape.
static func seed_of(at: Vector2, radius_m: float) -> float:
	return float(hash(Vector3(at.x, at.y, radius_m)) % 1021) / 1021.0


func _trim() -> void:
	if list.size() > limit:
		list = list.slice(list.size() - limit)
