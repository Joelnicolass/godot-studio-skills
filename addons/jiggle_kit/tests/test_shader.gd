extends "res://addons/jiggle_kit/tests/jiggle_test.gd"

## The bend's math, with no GPU: jiggle.gdshaderinc's sizes agree with JiggleLattice's, and a GDScript mirror of
## jiggle_offset_at() and of jiggle_bend()'s normal shows the math is right: the blend passes through every particle in
## the lattice's own index order, its gradient is the field's slope, and the cofactor turns a normal as the bend does.
## A change to the shader's math goes here too.

const INCLUDE := "res://addons/jiggle_kit/shaders/jiggle.gdshaderinc"
const BOX := AABB(Vector3(-0.3, 0.0, -0.2), Vector3(0.6, 0.5, 0.4))


func test_sizes_agree() -> void:
	var text := FileAccess.get_file_as_string(INCLUDE)
	var sizes := {
		"JIGGLE_MAX_PARTICLES": JiggleLattice.MAX_PARTICLES,
		"JIGGLE_MAX_PER_AXIS": JiggleLattice.MAX_PER_AXIS,
		"JIGGLE_MAX_SPHERES": JiggleLattice.MAX_SPHERES,
	}
	for constant: String in sizes:
		var found := RegEx.create_from_string("const int %s = (\\d+);" % constant).search(text)
		check(
			found != null and int(found.get_string(1)) == sizes[constant],
			"%s is %d, as in JiggleLattice" % [constant, sizes[constant]]
		)
	var arrays := RegEx.create_from_string("uniform \\w+ (jiggle_\\w+)\\[(\\d+)\\]")
	for found in arrays.search_all(text):
		var expected: int = (
			JiggleLattice.MAX_PARTICLES if found.get_string(1) == "jiggle_offsets" else JiggleLattice.MAX_SPHERES
		)
		check(int(found.get_string(2)) == expected, "%s holds %d" % [found.get_string(1), expected])
	var literal := RegEx.create_from_string("\\b(63|64)\\b|ivec3\\(8\\)|s < 4\\b")
	var code := text.get_slice("group_uniforms;", 1)
	check(literal.search(code) == null, "the functions use the constants, not their numbers")


func test_the_blend_passes_through_each_particle() -> void:
	for dims: Vector3i in [Vector3i(3, 3, 3), Vector3i(2, 4, 2), Vector3i(4, 2, 3)]:
		var lattice := JiggleLattice.new()
		lattice.build(BOX, dims)
		var offsets := _random_offsets(lattice.count(), dims.x * 100 + dims.y * 10 + dims.z)
		var worst := 0.0
		for i in lattice.count():
			var at := _offset_at(lattice.rest_of(i), dims, offsets)
			worst = maxf(worst, at[0].distance_to(offsets[i]))
		check(worst < 0.00001, "%s: at each particle, its own offset (%f)" % [dims, worst])


func test_the_gradient_is_the_slope() -> void:
	var dims := Vector3i(3, 4, 3)
	var offsets := _random_offsets(dims.x * dims.y * dims.z, 7)
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var worst := 0.0
	var e := 0.0001
	for k in 20:
		var p := BOX.position + BOX.size * Vector3(random.randf(), random.randf(), random.randf())
		var grad: Basis = _offset_at(p, dims, offsets)[1]
		for axis in 3:
			var step := Vector3.ZERO
			step[axis] = e
			var slope: Vector3 = (
				(_offset_at(p + step, dims, offsets)[0] - _offset_at(p - step, dims, offsets)[0]) / (2.0 * e)
			)
			worst = maxf(worst, slope.distance_to(grad[axis]))
	check(worst < 0.001, "the gradient matches the offsets' slope (%f)" % worst)


func test_normals_turn_with_the_bend() -> void:
	# Offsets that grow linearly (offset = m * p) bend every point the same way: the mesh-space Jacobian is
	# to_mesh * (1 + m) * to_lattice, and a normal must turn by its inverse transpose.
	var dims := Vector3i(3, 3, 3)
	var m := Basis(Vector3(0.2, 0.1, -0.05), Vector3(-0.15, 0.3, 0.1), Vector3(0.05, -0.2, 0.25))
	var lattice := JiggleLattice.new()
	lattice.build(BOX, dims)
	var offsets := PackedVector3Array()
	for i in lattice.count():
		offsets.append(m * lattice.rest_of(i))
	var to_lattice := Basis(Vector3(0.3, 1.0, -0.2).normalized(), 0.7).scaled(Vector3(1.5, 1.5, 1.5))
	var to_mesh := to_lattice.inverse()
	var p := BOX.get_center() + Vector3(0.05, -0.03, 0.02)
	var grad: Basis = _offset_at(p, dims, offsets)[1]
	check(_differ(grad, m) < 0.00001, "a linear field: the gradient is its matrix")
	var bend := Basis.IDENTITY
	bend.x += grad.x
	bend.y += grad.y
	bend.z += grad.z
	var cofactor := Basis(bend.y.cross(bend.z), bend.z.cross(bend.x), bend.x.cross(bend.y))
	var worst := 0.0
	for normal: Vector3 in [Vector3.UP, Vector3(1.0, 0.2, -0.4).normalized(), Vector3(-0.3, -0.5, 0.8).normalized()]:
		var shader := (to_lattice.transposed() * (cofactor * (to_mesh.transposed() * normal))).normalized()
		var jacobian := to_mesh * bend * to_lattice
		var exact := (jacobian.inverse().transposed() * normal).normalized()
		worst = maxf(worst, shader.distance_to(exact))
	check(worst < 0.0001, "the shader's normal is the bend's inverse transpose (%f)" % worst)


# The mirror of jiggle_offset_at(): [offset, gradient (columns: d offset / dx, dy, dz)] at lattice point `p`.
func _offset_at(p: Vector3, dims: Vector3i, offsets: PackedVector3Array) -> Array:
	var last := JiggleLattice.MAX_PARTICLES - 1
	var cells := Vector3(dims - Vector3i.ONE)
	var size := BOX.size.max(Vector3.ONE * 0.0001)
	var u := ((p - BOX.position) / size).clamp(Vector3.ZERO, Vector3.ONE) * cells
	var i0 := Vector3i(u.floor()).min(dims - Vector3i(2, 2, 2))
	var f := u - Vector3(i0)
	var sy := dims.x
	var sz := dims.x * dims.y
	var b := i0.x + i0.y * sy + i0.z * sz
	var c000 := offsets[mini(b, last)]
	var c100 := offsets[mini(b + 1, last)]
	var c010 := offsets[mini(b + sy, last)]
	var c110 := offsets[mini(b + sy + 1, last)]
	var c001 := offsets[mini(b + sz, last)]
	var c101 := offsets[mini(b + sz + 1, last)]
	var c011 := offsets[mini(b + sz + sy, last)]
	var c111 := offsets[mini(b + sz + sy + 1, last)]
	var c00 := c000.lerp(c100, f.x)
	var c10 := c010.lerp(c110, f.x)
	var c01 := c001.lerp(c101, f.x)
	var c11 := c011.lerp(c111, f.x)
	var c0 := c00.lerp(c10, f.y)
	var c1 := c01.lerp(c11, f.y)
	var dx := (c100 - c000).lerp(c110 - c010, f.y).lerp((c101 - c001).lerp(c111 - c011, f.y), f.z)
	var dy := (c10 - c00).lerp(c11 - c01, f.z)
	var dz := c1 - c0
	var per := cells / size
	return [c0.lerp(c1, f.z), Basis(dx * per.x, dy * per.y, dz * per.z)]


func _random_offsets(count: int, seed_value: int) -> PackedVector3Array:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var out := PackedVector3Array()
	for i in count:
		out.append(Vector3(random.randf_range(-0.1, 0.1), random.randf_range(-0.1, 0.1), random.randf_range(-0.1, 0.1)))
	return out


func _differ(a: Basis, b: Basis) -> float:
	return maxf(a.x.distance_to(b.x), maxf(a.y.distance_to(b.y), a.z.distance_to(b.z)))
