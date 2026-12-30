class_name StrokeLine
extends RefCounted
## The line a stroke is drawn on: up to 64 places, and how far along each one is. In 2D the places have z 0.

## The most places the shader takes (line[64] in stroke.gdshaderinc).
const MOST := 64

var places := PackedVector3Array()
## How far along each place is, in the world's units.
var far := PackedFloat32Array()
## Its end is its start.
var loops := false


## A line through `points`. `begins` is how far along its first point already is (a trace that lost its tail).
static func through(points: PackedVector3Array, begins := 0.0) -> StrokeLine:
	var line := StrokeLine.new()
	var kept := points if points.size() <= MOST else _thinned(points)
	var at := begins
	for i in kept.size():
		if i > 0:
			var step := kept[i - 1].distance_to(kept[i])
			if step <= 0.0:
				continue
			at += step
		line.places.append(kept[i])
		line.far.append(at)
	line.loops = line.places.size() > 3 and line.places[0].is_equal_approx(line.places[-1])
	return line


## The line of a drawn curve: more places where it turns, and its corners in their place.
static func of_curve_3d(curve: Curve3D) -> StrokeLine:
	if curve == null or curve.point_count < 2:
		return StrokeLine.new()
	var tolerance := 2.0
	var points := curve.tessellate(5, tolerance)
	while points.size() > MOST and tolerance < 30.0:
		tolerance *= 1.5
		points = curve.tessellate(5, tolerance)
	return through(points)


## The same in 2D.
static func of_curve_2d(curve: Curve2D) -> StrokeLine:
	if curve == null or curve.point_count < 2:
		return StrokeLine.new()
	var tolerance := 2.0
	var points := curve.tessellate(5, tolerance)
	while points.size() > MOST and tolerance < 30.0:
		tolerance *= 1.5
		points = curve.tessellate(5, tolerance)
	var flat := PackedVector3Array()
	for point in points:
		flat.append(Vector3(point.x, point.y, 0.0))
	return through(flat)


## A 2D node's transform as the line takes it.
static func flat_transform(placed: Transform2D) -> Transform3D:
	var x := Vector3(placed.x.x, placed.x.y, 0.0)
	var y := Vector3(placed.y.x, placed.y.y, 0.0)
	return Transform3D(Basis(x, y, Vector3.BACK), Vector3(placed.origin.x, placed.origin.y, 0.0))


func is_empty() -> bool:
	return places.size() < 2


## How long it is, in the world's units.
func length() -> float:
	return far[-1] - far[0] if not is_empty() else 0.0


## The place `share` of the way along it (0 its start, 1 its end).
func at(share: float) -> Vector3:
	if places.is_empty():
		return Vector3.ZERO
	var wanted := far[0] + length() * clampf(share, 0.0, 1.0)
	for i in range(1, places.size()):
		if far[i] >= wanted:
			return places[i - 1].lerp(places[i], inverse_lerp(far[i - 1], far[i], wanted))
	return places[-1]


## The same line moved by `placed`.
func moved(placed: Transform3D) -> StrokeLine:
	return StrokeLine.through(placed * places)


## The box its places fit in.
func bounds() -> AABB:
	if places.is_empty():
		return AABB()
	var box := AABB(places[0], Vector3.ZERO)
	for place in places:
		box = box.expand(place)
	return box


## Where the line has to be put so that it goes from `from` to `to`: turned and scaled, with the side it was drawn on
## (its +Z) toward `eye`. A line with no way from its start to its end (a circle) stays as it is, in `from`.
func between(from: Vector3, to: Vector3, eye: Vector3) -> Transform3D:
	var start := places[0] if not places.is_empty() else Vector3.ZERO
	var drawn := places[-1] - start if not places.is_empty() else Vector3.ZERO
	var wanted := to - from
	if drawn.length() < 0.00001 or wanted.length() < 0.00001:
		return Transform3D(Basis.IDENTITY, from - start)
	var out := _facing(drawn, Vector3.BACK)
	var into := _facing(wanted, eye - (from + to) * 0.5)
	var turned := into * out.inverse() * Basis.from_scale(Vector3.ONE * wanted.length() / drawn.length())
	return Transform3D(turned, from - turned * start)


# Axes with x along `along` and z as near to `toward` as it can.
static func _facing(along: Vector3, toward: Vector3) -> Basis:
	var x := along.normalized()
	var z := toward - x * toward.dot(x)
	if z.length() < 0.0001 * maxf(toward.length(), 1.0):
		z = Vector3.UP.cross(x) if absf(x.y) < 0.9 else Vector3.RIGHT.cross(x)
	z = z.normalized()
	return Basis(x, z.cross(x), z)


static func _thinned(points: PackedVector3Array) -> PackedVector3Array:
	var kept := PackedVector3Array()
	for i in MOST:
		kept.append(points[roundi(i * (points.size() - 1) / float(MOST - 1))])
	return kept
