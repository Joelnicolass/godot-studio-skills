@tool
class_name SkyPuffField
extends RefCounted
## Where the puffs of a field of clouds are, as pure data: clouds on a jittered grid over a square
## that tiles the world every [member size] metres, each one a heap of puffs from the middle out.
## Give [method build] a RandomNumberGenerator: the same seed gives the same clouds on every machine.
## A SkyCloudPuffs3D keeps one (its core) and draws it; its shader carries the clouds with the wind,
## wraps them around the square and grows each one as much as the cloud deck has cloud over it
## ([method wrapped] and [method grown] are the same math, to use from a game's code).

static var _meshes := {}

## The side of the square the clouds tile, in metres.
var size := 3000.0
## How many clouds there are in the square.
var clouds := 100
## The shape of a cloud. Null: a cumulus.
var profile: SkyPuffProfile

## Per puff: where it sits in its cloud (origin, metres, the base of the cloud at y 0) and how big
## it is (the basis scales a ball of radius 1).
var puffs: Array[Transform3D] = []
## Per puff, as Color(x, z, random, rank): where its cloud sits in the square (0 to size), its
## cloud's random number (0 to 1) and its rank, 0 for the middle puff (it shows first) up to 1 for
## the ones at the edge (they need more cloud to show).
var customs := PackedColorArray()


## Places the clouds and their puffs again, taking every random number from `rng`.
func build(rng: RandomNumberGenerator) -> void:
	var shape := profile if profile != null else SkyPuffProfile.cumulus()
	puffs.clear()
	customs.clear()
	var count := maxi(clouds, 0)
	var side := maxi(ceili(sqrt(float(count))), 1)
	var cell := size / side
	# Which cells hold a cloud: all of them for a square number, a random choice otherwise.
	var cells: Array[int] = []
	for i in side * side:
		cells.append(i)
	for i in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := cells[i]
		cells[i] = cells[j]
		cells[j] = swap
	for c in count:
		var at := cells[c]
		var column := at % side + rng.randf_range(0.15, 0.85)
		var row := at / side + rng.randf_range(0.15, 0.85)
		var spot := Vector2(column, row) * cell
		var chance := rng.randf()
		var scale := rng.randf_range(0.75, 1.25)
		var reach := shape.width * 0.5 * scale
		var tall := shape.height * scale
		for p in maxi(shape.puffs, 1):
			var out := 0.0 if p == 0 else pow(rng.randf_range(0.1, 1.0), 0.7)
			var angle := rng.randf() * TAU
			var radius := (
				lerpf(shape.puff_size, shape.puff_size * shape.edge_size, out) * scale * rng.randf_range(0.85, 1.15)
			)
			# A dome: the middle piles highest.
			var rise := rng.randf() * tall * (1.0 - out * out) * 0.7
			var where := Vector3(cos(angle) * out * reach, radius * 0.5 + rise, sin(angle) * out * reach)
			var turn := Basis(Vector3.UP, rng.randf() * TAU)
			puffs.append(Transform3D(turn.scaled(Vector3.ONE * radius), where))
			var rank := clampf(out * 0.8 + rise / maxf(tall, 1.0) * 0.2 + rng.randf() * 0.1, 0.0, 1.0) if p > 0 else 0.0
			customs.append(Color(spot.x, spot.y, chance, rank))


## How many puffs there are.
func count() -> int:
	return puffs.size()


## Where a cloud that sits at `spot` in the square is, once the wind carried it `carried` metres and
## it wrapped around the square of side `side` around `middle`: always within side / 2 of it.
static func wrapped(spot: Vector2, carried: Vector2, middle: Vector2, side: float) -> Vector2:
	var half := side * 0.5
	var moved := spot + carried - middle + Vector2(half, half)
	return middle + Vector2(fposmod(moved.x, side), fposmod(moved.y, side)) - Vector2(half, half)


## How big a puff of `rank` grows with `cover` cloud over it (0 hidden, 1 whole).
static func grown(cover: float, rank: float) -> float:
	return smoothstep(rank * 0.8, rank * 0.8 + 0.2, cover)


## The kit's puff: a ball of radius 1 made of a subdivided icosahedron (detail 0 is 20 faces, each
## step four times more), shared by every field.
static func puff_mesh(detail: int) -> ArrayMesh:
	detail = clampi(detail, 0, 3)
	if _meshes.has(detail):
		return _meshes[detail]
	var t := (1.0 + sqrt(5.0)) * 0.5
	var points: Array[Vector3] = [
		Vector3(-1, t, 0),
		Vector3(1, t, 0),
		Vector3(-1, -t, 0),
		Vector3(1, -t, 0),
		Vector3(0, -1, t),
		Vector3(0, 1, t),
		Vector3(0, -1, -t),
		Vector3(0, 1, -t),
		Vector3(t, 0, -1),
		Vector3(t, 0, 1),
		Vector3(-t, 0, -1),
		Vector3(-t, 0, 1),
	]
	for i in points.size():
		points[i] = points[i].normalized()
	var faces := PackedInt32Array(
		[
			0,
			11,
			5,
			0,
			5,
			1,
			0,
			1,
			7,
			0,
			7,
			10,
			0,
			10,
			11,
			1,
			5,
			9,
			5,
			11,
			4,
			11,
			10,
			2,
			10,
			7,
			6,
			7,
			1,
			8,
			3,
			9,
			4,
			3,
			4,
			2,
			3,
			2,
			6,
			3,
			6,
			8,
			3,
			8,
			9,
			4,
			9,
			5,
			2,
			4,
			11,
			6,
			2,
			10,
			8,
			6,
			7,
			9,
			8,
			1,
		]
	)
	for step in detail:
		var middles := {}
		var finer := PackedInt32Array()
		for f in range(0, faces.size(), 3):
			var a := faces[f]
			var b := faces[f + 1]
			var c := faces[f + 2]
			var ab := _middle(points, middles, a, b)
			var bc := _middle(points, middles, b, c)
			var ca := _middle(points, middles, c, a)
			finer.append_array([a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca])
		faces = finer
	var vertices := PackedVector3Array(points)
	var normals := PackedVector3Array(points)
	# Godot's front faces wind clockwise.
	var indices := PackedInt32Array()
	for f in range(0, faces.size(), 3):
		indices.append_array([faces[f], faces[f + 2], faces[f + 1]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.resource_name = "sky_puff_%d" % detail
	_meshes[detail] = mesh
	return mesh


static func _middle(points: Array[Vector3], middles: Dictionary, a: int, b: int) -> int:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if middles.has(key):
		return middles[key]
	points.append(((points[a] + points[b]) * 0.5).normalized())
	middles[key] = points.size() - 1
	return points.size() - 1
