extends "res://addons/hair_kit/tests/hair_test.gd"

## HairCardMesh: one card hanging from the origin down -Y, facing +Z, in each of its shapes, its UVs on one cell
## of the atlas from the root (v 0) to the tip (v 1), its colours what the shaders read, its triangles facing out,
## and its lie (taper, bend, twist, curl) moving the tip as its doc says.


## A card with these numbers.
func card_with(numbers: Dictionary) -> HairCardMesh:
	var card := HairCardMesh.new()
	for key: String in numbers:
		card.set(key, numbers[key])
	return card


## How far down the card a vertex is (0 the root, 1 the tip), from its UV and the card's cell.
func along(card: HairCardMesh, uv: Vector2) -> float:
	var rect := card.cell_rect()
	return (uv.y - rect.position.y) / rect.size.y


## The vertices `at` of the way down (0 the root, 1 the tip), each once.
func row_at(card: HairCardMesh, at: float) -> PackedVector3Array:
	var arrays := card.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var row := PackedVector3Array()
	for i in vertices.size():
		if not near(along(card, uvs[i]), at, 1e-4):
			continue
		var seen := false
		for other in row:
			seen = seen or other.is_equal_approx(vertices[i])
		if not seen:
			row.append(vertices[i])
	return row


func centre_of(points: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for point in points:
		sum += point
	return sum / maxf(points.size(), 1.0)


# Where the card's middle is, `at` of the way down: a folded card's fold, the others' centre.
func _spine(card: HairCardMesh, at: float) -> Vector3:
	var row := row_at(card, at)
	if card.shape == HairCardMesh.Shape.FOLDED and row.size() == 3:
		return row[1]
	return centre_of(row)


func test_counts_per_shape() -> void:
	# Rows from the root to the tip, segments + 1; each row 2 vertices flat, 3 folded, sides + 1 round a tube.
	var expected := {
		HairCardMesh.Shape.FLAT: [12, 30],
		HairCardMesh.Shape.FOLDED: [18, 60],
		HairCardMesh.Shape.TUBE: [48, 210],
		HairCardMesh.Shape.CROSS: [24, 60],
	}
	for shape: int in expected:
		var card := card_with({"shape": shape, "segments": 5, "sides": 7})
		var arrays := card.get_mesh_arrays()
		var vertices := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var indices := (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
		var counts: Array = expected[shape]
		check(
			vertices == counts[0] and indices == counts[1],
			"shape %d: %d vertices, %d indices" % [shape, vertices, indices]
		)
		var same := (
			(arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() == vertices
			and (arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() == vertices
			and (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).size() == vertices
			and (arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).size() == vertices * 4
		)
		check(same, "shape %d: a normal, a tangent, a UV and a colour for each vertex" % shape)
	var card := card_with({"segments": 1})
	check((card.get_mesh_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == 4, "1 segment: one quad")
	card.segments = 9
	check((card.get_mesh_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == 20, "a change rebuilds it")
	card.shape = HairCardMesh.Shape.TUBE
	card.sides = 3
	check((card.get_mesh_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == 40, "3 sides round")


func test_triangles_face_their_normals() -> void:
	# Godot's front faces wind clockwise seen from the front: their cross product points away from the normal.
	for shape: int in HairCardMesh.Shape.values():
		var card := card_with({"shape": shape, "segments": 6, "bend_deg": 30.0, "twist_deg": 40.0})
		var arrays := card.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var wrong := 0
		for t in range(0, indices.size(), 3):
			var a := indices[t]
			var b := indices[t + 1]
			var c := indices[t + 2]
			var facing := normals[a] + normals[b] + normals[c]
			if (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a]).dot(facing) >= 0.0:
				wrong += 1
		check(wrong == 0, "shape %d: every triangle faces its normals: %d do not" % [shape, wrong])


func test_hangs_from_the_origin() -> void:
	for shape: int in HairCardMesh.Shape.values():
		var card := card_with({"shape": shape, "length_m": 0.3, "width_m": 0.04, "segments": 4})
		var root := _spine(card, 0.0)
		var tip := _spine(card, 1.0)
		check(near_v(root, Vector3.ZERO, 1e-5), "shape %d: v 0 is the root, at the origin: %s" % [shape, root])
		check(near_v(tip, Vector3(0.0, -0.3, 0.0), 1e-5), "shape %d: v 1 the tip, down -Y: %s" % [shape, tip])
	var flat := card_with({"length_m": 0.25, "segments": 10})
	var arrays := flat.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var off := 0.0
	for i in vertices.size():
		off = maxf(off, absf(along(flat, uvs[i]) + vertices[i].y / 0.25))
	check(off < 1e-4, "v runs down the card with its length: %f off" % off)


func test_uvs_in_their_cell() -> void:
	var card := card_with({"atlas_columns": 4, "atlas_cell": 2})
	check(card.cell_rect() == Rect2(0.5, 0.0, 0.25, 1.0), "cell 2 of 4: %s" % card.cell_rect())
	var uvs: PackedVector2Array = card.get_mesh_arrays()[Mesh.ARRAY_TEX_UV]
	var low := Vector2.INF
	var high := -Vector2.INF
	for uv in uvs:
		low = low.min(uv)
		high = high.max(uv)
	check(near(low.x, 0.5 + 0.01 * 0.25) and near(high.x, 0.5 + 0.99 * 0.25), "u inside the cell: %s %s" % [low, high])
	check(near(low.y, 0.0) and near(high.y, 1.0), "v from 0 to 1: %s %s" % [low, high])
	card.atlas_columns = 3
	card.atlas_cell = 1
	var rect := card.cell_rect()
	var expected := Rect2(1.0 / 3.0, 0.0, 1.0 / 3.0, 1.0)
	check(rect.is_equal_approx(expected), "column 1 of 3, the whole height: %s" % rect)
	uvs = card.get_mesh_arrays()[Mesh.ARRAY_TEX_UV]
	var outside := 0
	for uv in uvs:
		if uv.x <= rect.position.x or uv.x >= rect.end.x or uv.y < rect.position.y - 1e-6 or uv.y > rect.end.y + 1e-6:
			outside += 1
	check(outside == 0, "every UV in it: %d outside" % outside)
	card.atlas_cell = 15
	check(card.cell_rect().is_equal_approx(Rect2(2.0 / 3.0, 0.0, 1.0 / 3.0, 1.0)), "past the last column: the last")
	card.atlas_columns = 0
	check(card.atlas_columns == 1 and card.cell_rect() == Rect2(0, 0, 1, 1), "at least one column")


func test_colours() -> void:
	var card := card_with({"card_seed": 3, "layer": 0.25})
	var colours: PackedColorArray = card.get_mesh_arrays()[Mesh.ARRAY_COLOR]
	var value := card.card_value()
	var off := 0
	for colour in colours:
		# Kept as 8 bits a channel, rounded down.
		var want := Color(value, 0.25, 1.0, 1.0)
		var step := 1.0 / 255.0 + 1e-4
		if (
			absf(colour.r - want.r) > step
			or absf(colour.g - want.g) > step
			or absf(colour.b - want.b) > step
			or absf(colour.a - want.a) > step
		):
			off += 1
	check(off == 0, "R the card's random value, G its layer: %d off" % off)
	check(value >= 0.0 and value < 1.0, "a value from 0 to 1: %f" % value)
	check(card_with({"card_seed": 3}).card_value() == value, "the same seed, the same value")
	var others := {}
	for seed_value in 8:
		others[snappedf(card_with({"card_seed": seed_value}).card_value(), 1e-4)] = true
	check(others.size() == 8, "other seeds, other values: %d of 8" % others.size())
	card.layer = 0.75
	colours = card.get_mesh_arrays()[Mesh.ARRAY_COLOR]
	check(near(colours[0].g, 0.75, 1.0 / 255.0 + 1e-4), "a new layer, a new G: %f" % colours[0].g)


func test_faces_front() -> void:
	var arrays := card_with({"segments": 3}).get_mesh_arrays()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var off := 0
	for i in normals.size():
		var tangent := Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])
		# Kept compressed (octahedral): near, not exact.
		if not near_v(normals[i], Vector3.BACK, 1e-3) or not near_v(tangent, Vector3.RIGHT, 1e-3):
			off += 1
	check(off == 0, "flat: facing +Z, its tangents across it (+X): %d off" % off)
	# Godot's binormal is cross(normal, tangent) * w: down the card, to the tip, in every shape.
	for shape: int in HairCardMesh.Shape.values():
		arrays = card_with({"shape": shape, "segments": 3}).get_mesh_arrays()
		normals = arrays[Mesh.ARRAY_NORMAL]
		tangents = arrays[Mesh.ARRAY_TANGENT]
		var up := 0
		for i in normals.size():
			var tangent := Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])
			if normals[i].cross(tangent).dot(Vector3.DOWN) * tangents[i * 4 + 3] < 0.9:
				up += 1
		check(up == 0, "shape %d: binormals down to the tip: %d not" % [shape, up])


func test_shapes_cross_section() -> void:
	var folded := row_at(card_with({"shape": HairCardMesh.Shape.FOLDED, "width_m": 0.04, "fold_deg": 35.0}), 0.0)
	var back := -sin(deg_to_rad(35.0)) * 0.02
	var edges := 0
	for point in folded:
		if not point.is_zero_approx() and near(point.z, back, 1e-5):
			edges += 1
	check(folded.size() == 3 and edges == 2, "folded: its two edges turned back: %s" % folded)
	var tube := row_at(card_with({"shape": HairCardMesh.Shape.TUBE, "width_m": 0.04, "sides": 6}), 0.0)
	var radius := 0.02 * 2.0 / PI
	var round_off := 0
	for point in tube:
		if not near(point.length(), radius, 1e-5) or not near(point.y, 0.0, 1e-6):
			round_off += 1
	check(tube.size() == 6 and round_off == 0, "a tube: %d points round its length: %s" % [tube.size(), tube])
	var crossed := row_at(card_with({"shape": HairCardMesh.Shape.CROSS, "width_m": 0.04}), 0.0)
	var expected := [Vector3(-0.02, 0, 0), Vector3(0.02, 0, 0), Vector3(0, 0, 0.02), Vector3(0, 0, -0.02)]
	var found := 0
	for want: Vector3 in expected:
		for point in crossed:
			if near_v(point, want, 1e-5):
				found += 1
	check(crossed.size() == 4 and found == 4, "crossed: two ribbons at right angles: %s" % crossed)


func test_taper_narrows_the_tip() -> void:
	for taper: float in [0.5, 0.0, 1.5]:
		var card := card_with({"width_m": 0.04, "taper": taper})
		var root := row_at(card, 0.0)
		var tip := row_at(card, 1.0)
		var root_width := root[0].distance_to(root[1]) if root.size() == 2 else 0.0
		var tip_width := tip[0].distance_to(tip[1]) if tip.size() == 2 else 0.0
		check(near(root_width, 0.04, 1e-5), "taper %.1f: the root as wide as width_m: %f" % [taper, root_width])
		check(near(tip_width, 0.04 * taper, 1e-5), "taper %.1f: the tip that share of it: %f" % [taper, tip_width])


func test_bend_twist_and_curl_move_the_tip() -> void:
	var length := 0.3
	var bent := centre_of(row_at(card_with({"length_m": length, "segments": 16, "bend_deg": 90.0}), 1.0))
	var arc := 2.0 * length / PI
	check(near_v(bent, Vector3(0.0, -arc, arc), 0.002), "bent 90°: the tip a quarter round, forward (+Z): %s" % bent)
	var back := centre_of(row_at(card_with({"length_m": length, "segments": 16, "bend_deg": -90.0}), 1.0))
	check(near_v(back, Vector3(0.0, -arc, -arc), 0.002), "-90°: back: %s" % back)
	var twisted := card_with({"length_m": length, "taper": 1.0, "twist_deg": 90.0})
	var root := row_at(twisted, 0.0)
	var tip := row_at(twisted, 1.0)
	var root_way := (root[1] - root[0]).abs()
	var tip_way := (tip[1] - tip[0]).abs()
	check(near(root_way.x, 0.04, 1e-5) and near(root_way.z, 0.0, 1e-5), "twisted: the root across X: %s" % root_way)
	check(
		near(tip_way.z, 0.04, 1e-5) and near(tip_way.x, 0.0, 1e-5), "the tip turned a quarter, across Z: %s" % tip_way
	)
	check(near_v(centre_of(tip), Vector3(0.0, -length, 0.0), 1e-5), "a twist turns the tip, not moves it")
	var curl := card_with({"length_m": length, "segments": 32, "curl_turns": 0.5, "curl_radius_m": 0.02})
	var half_way := centre_of(row_at(curl, 0.5))
	var curled := centre_of(row_at(curl, 1.0))
	check(near_v(half_way, Vector3(-0.02, -length / 2.0, 0.02), 1e-4), "half a curl: a quarter round: %s" % half_way)
	check(near_v(curled, Vector3(-0.04, -length, 0.0), 1e-4), "and the tip across it, 2 radii away: %s" % curled)
	check(near_v(centre_of(row_at(curl, 0.0)), Vector3.ZERO, 1e-5), "from the root at the origin")
