@tool
@icon("res://addons/hair_kit/icons/hair_card_mesh.svg")
class_name HairCardMesh
extends PrimitiveMesh

## One hair card, made in Godot: a ribbon the hair materials paint strands on, hanging from its root
## at the origin down -Y and facing +Z. Flat, folded down its middle (a V, fuller from the side), a
## tube (a ponytail, a braid, a dreadlock) or two ribbons crossed (a clump seen from any side); it
## narrows to its tip, bends forward, curls round and twists along its length. Its UVs cover one cell
## of a strands atlas (HairStrands), u across and v from the root (0) to the tip (1); its vertex
## colours carry what the hair shaders read: R a random value for this card (`card_seed`), G how far
## out its layer is (`layer`). Its tangents run across it and its binormals down it, to the tip.
## For a whole head of hair, lay many cards in Blender (the kit's blender/hair_cards.py) or by hand.

## The card's cross-section.
enum Shape {
	## One flat ribbon.
	FLAT,
	## A ribbon folded down its middle, its edges back: fuller seen from the side.
	FOLDED,
	## A tube, `sides` faces round.
	TUBE,
	## Two ribbons crossed at right angles.
	CROSS,
}

@export var shape := Shape.FLAT:
	set(value):
		shape = value
		request_update()
## Length from the root to the tip (m).
@export_range(0.005, 2.0, 0.001, "or_greater", "suffix:m") var length_m := 0.3:
	set(value):
		length_m = value
		request_update()
## Width at the root (m); a tube's width round.
@export_range(0.001, 0.5, 0.001, "or_greater", "suffix:m") var width_m := 0.04:
	set(value):
		width_m = value
		request_update()
## The tip's width, as a share of the root's.
@export_range(0.0, 2.0, 0.01) var taper := 0.6:
	set(value):
		taper = value
		request_update()
## Rows of faces from the root to the tip: more for a card that bends or curls.
@export_range(1, 64) var segments := 8:
	set(value):
		segments = value
		request_update()
## Faces round a tube.
@export_range(3, 16) var sides := 6:
	set(value):
		sides = value
		request_update()
## How far a folded card's halves turn back from flat.
@export_range(0.0, 85.0, 1.0, "suffix:°") var fold_deg := 35.0:
	set(value):
		fold_deg = value
		request_update()

@export_group("Lie")
## How far the card bends toward its front by its tip (negative: back).
@export_range(-180.0, 180.0, 1.0, "suffix:°") var bend_deg := 0.0:
	set(value):
		bend_deg = value
		request_update()
## How far its section turns round its length by its tip.
@export_range(-720.0, 720.0, 1.0, "suffix:°") var twist_deg := 0.0:
	set(value):
		twist_deg = value
		request_update()
## A curl: how many turns it makes round its length, and how wide (m). 0 turns: straight.
@export_range(0.0, 12.0, 0.05) var curl_turns := 0.0:
	set(value):
		curl_turns = value
		request_update()
@export_range(0.0, 0.2, 0.001, "suffix:m") var curl_radius_m := 0.02:
	set(value):
		curl_radius_m = value
		request_update()

@export_group("Atlas")
## The atlas's columns, side by side, each the whole height from root to tip (the kit's atlases
## have 4; the shaders read v as how far along the strands).
@export_range(1, 16) var atlas_columns := 4:
	set(value):
		atlas_columns = maxi(value, 1)
		request_update()
## The column this card shows, from 0 on the left (past the last: the last).
@export_range(0, 15) var atlas_cell := 0:
	set(value):
		atlas_cell = value
		request_update()
## A number for this card's random value (vertex colour R): cards with different numbers shade
## and sheen a little differently.
@export var card_seed := 0:
	set(value):
		card_seed = value
		request_update()
## How far out the card's layer is (vertex colour G): 0 next to the scalp (darker), 1 on top.
@export_range(0.0, 1.0, 0.01) var layer := 1.0:
	set(value):
		layer = value
		request_update()


## The UV rect of column `atlas_cell` of `atlas_columns`: its width, the whole height.
func cell_rect() -> Rect2:
	var cell := clampi(atlas_cell, 0, atlas_columns - 1)
	var width := 1.0 / atlas_columns
	return Rect2(cell * width, 0.0, width, 1.0)


## This card's random value (vertex colour R), from `card_seed`.
func card_value() -> float:
	return fposmod(sin(card_seed * 12.9898 + 4.1414) * 43758.5453, 1.0)


func _create_mesh_array() -> Array:
	var rows := _rows()
	var builder := _Built.new()
	match shape:
		Shape.FLAT:
			_ribbon(builder, rows, false)
		Shape.FOLDED:
			_folded(builder, rows)
		Shape.TUBE:
			_tube(builder, rows)
		Shape.CROSS:
			_ribbon(builder, rows, false)
			_ribbon(builder, rows, true)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(builder.vertices)
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(builder.normals)
	arrays[Mesh.ARRAY_TANGENT] = PackedFloat32Array(builder.tangents)
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(builder.uvs)
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray(builder.colors)
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(builder.indices)
	return arrays


# Each row from the root to the tip: its centre, the way down the card (to the tip), across it (to
# u = 1) and its front, its v (0 to 1) and its half width.
func _rows() -> Array[Dictionary]:
	var count := maxi(segments, 1)
	var bend := deg_to_rad(bend_deg)
	var step := length_m / count
	var spine := PackedVector3Array()
	var at := Vector3.ZERO
	for i in count + 1:
		spine.append(at)
		var angle := bend * (i + 0.5) / count
		at += Vector3(0.0, -cos(angle), sin(angle)) * step
	var rows: Array[Dictionary] = []
	for i in count + 1:
		var t := float(i) / count
		var angle := bend * t
		var down := Vector3(0.0, -cos(angle), sin(angle))
		var front := Vector3(0.0, sin(angle), cos(angle))
		var turn := deg_to_rad(twist_deg) * t + TAU * curl_turns * t
		var across := Vector3.RIGHT.rotated(down, -turn)
		var centre := spine[i]
		if curl_turns > 0.0:
			var round_turn := TAU * curl_turns * t
			centre += (Vector3.RIGHT * (cos(round_turn) - 1.0) + front * sin(round_turn)) * curl_radius_m
		rows.append({"centre": centre, "t": t, "half": 0.5 * width_m * lerpf(1.0, taper, t), "across": across})
	# The way down from the centres themselves (a curl turns it), and the front square to it.
	for i in rows.size():
		var before: Vector3 = rows[maxi(i - 1, 0)]["centre"]
		var after: Vector3 = rows[mini(i + 1, rows.size() - 1)]["centre"]
		var down := (after - before).normalized()
		var across: Vector3 = rows[i]["across"]
		across = (across - down * across.dot(down)).normalized()
		rows[i]["down"] = down
		rows[i]["across"] = across
		rows[i]["front"] = down.cross(across).normalized()
	return rows


func _ribbon(builder: _Built, rows: Array[Dictionary], crossed: bool) -> void:
	var first := builder.vertices.size()
	for row in rows:
		var across: Vector3 = row["front"] if crossed else row["across"]
		var front: Vector3 = -(row["across"] as Vector3) if crossed else row["front"]
		for side: float in [-1.0, 1.0]:
			_vertex(builder, row["centre"] + across * float(row["half"]) * side, front, across, row, 0.5 + 0.5 * side)
	_quads(builder, first, rows.size(), 2)


func _folded(builder: _Built, rows: Array[Dictionary]) -> void:
	var first := builder.vertices.size()
	var fold := deg_to_rad(fold_deg)
	for row in rows:
		var across: Vector3 = row["across"]
		var front: Vector3 = row["front"]
		var half: float = row["half"]
		var centre: Vector3 = row["centre"]
		var left_way := across * cos(fold) + front * sin(fold)
		var right_way := across * cos(fold) - front * sin(fold)
		_vertex(builder, centre - left_way * half, front * cos(fold) - across * sin(fold), left_way, row, 0.0)
		_vertex(builder, centre, front, across, row, 0.5)
		_vertex(builder, centre + right_way * half, front * cos(fold) + across * sin(fold), right_way, row, 1.0)
	_quads(builder, first, rows.size(), 3)


func _tube(builder: _Built, rows: Array[Dictionary]) -> void:
	var first := builder.vertices.size()
	var count := maxi(sides, 3)
	for row in rows:
		var across: Vector3 = row["across"]
		var front: Vector3 = row["front"]
		# Round, with the same width round as a flat card has across.
		var radius := float(row["half"]) * 2.0 / PI
		for k in count + 1:
			var angle := TAU * k / count
			var out := across * cos(angle) + front * sin(angle)
			var round_way := -across * sin(angle) + front * cos(angle)
			_vertex(builder, row["centre"] + out * radius, out, round_way, row, float(k) / count)
	_quads(builder, first, rows.size(), count + 1)


func _vertex(builder: _Built, at: Vector3, normal: Vector3, tangent: Vector3, row: Dictionary, u: float) -> void:
	var rect := cell_rect()
	var down: Vector3 = row["down"]
	builder.vertices.append(at)
	builder.normals.append(normal.normalized())
	# Godot's binormal is cross(normal, tangent) * w: down the card, to the tip.
	var w := 1.0 if normal.cross(tangent).dot(down) >= 0.0 else -1.0
	builder.tangents.append_array([tangent.x, tangent.y, tangent.z, w])
	builder.uvs.append(rect.position + Vector2(lerpf(0.01, 0.99, u), float(row["t"])) * rect.size)
	builder.colors.append(Color(card_value(), layer, 1.0, 1.0))


# Two triangles for each quad between rows and columns, wound so that their front faces the normal.
func _quads(builder: _Built, first: int, row_count: int, per_row: int) -> void:
	var vertices := builder.vertices
	var normals := builder.normals
	var indices := builder.indices
	for i in row_count - 1:
		for j in per_row - 1:
			var a := first + i * per_row + j
			var b := a + 1
			var c := a + per_row + 1
			var d := a + per_row
			# Godot's front faces wind clockwise as seen from the front: their cross product points away.
			if (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a]).dot(normals[a]) > 0.0:
				indices.append_array([a, c, b, a, d, c])
			else:
				indices.append_array([a, b, c, a, c, d])


# The card's vertices as they are made (typed arrays: shared, not copied, between the functions).
class _Built:
	var vertices: Array[Vector3] = []
	var normals: Array[Vector3] = []
	var tangents: Array[float] = []
	var uvs: Array[Vector2] = []
	var colors: Array[Color] = []
	var indices: Array[int] = []
