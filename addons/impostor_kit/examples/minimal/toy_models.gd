extends RefCounted

## A tree and a house made of code, so that the example and the tests need no files. The tree has a shader of its own;
## the house, only StandardMaterial3D.

const LEAVES := preload("toy_leaves.gdshader")


## About 6 m high and 7000 triangles.
static func tree(random_seed: int = 1, leaves_color := Color(0.5, 0.68, 0.38)) -> Node3D:
	var luck := RandomNumberGenerator.new()
	luck.seed = random_seed
	var model := Node3D.new()
	model.name = "Tree%d" % random_seed
	var trunk := CylinderMesh.new()
	trunk.height = 3.6
	trunk.bottom_radius = 0.28
	trunk.top_radius = 0.1
	trunk.material = _plain(Color(0.36, 0.26, 0.19), 0.9)
	_add(model, trunk, Vector3(0.0, 1.8, 0.0))
	var clumps: Array[Vector3] = [Vector3(0.0, 4.6, 0.0)]
	for i in 6:
		var around := TAU * (i + luck.randf() * 0.7) / 6.0
		clumps.append(Vector3(cos(around) * 1.2, 3.4 + luck.randf() * 1.2, sin(around) * 1.2))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3400:
		var way := Vector3(luck.randfn(), luck.randfn(), luck.randfn()).normalized()
		var out := pow(luck.randf(), 0.4)
		var center := clumps[i % clumps.size()] + way * out * Vector3(1.1, 0.85, 1.1)
		var turn := Basis.from_euler(Vector3(luck.randf(), luck.randf(), luck.randf()) * TAU).scaled(Vector3.ONE * 0.2)
		for corner: Vector2 in [
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)
		]:
			tool.set_color(Color(lerpf(0.35, 1.0, out), 0.0, 0.0))
			tool.set_normal(way)
			tool.set_uv(corner)
			tool.add_vertex(center + turn * Vector3(corner.x * 2.0 - 1.0, corner.y * 2.0 - 1.0, 0.0))
	var crown := tool.commit()
	var material := ShaderMaterial.new()
	material.shader = LEAVES
	material.set_shader_parameter(&"color", leaves_color)
	crown.surface_set_material(0, material)
	_add(model, crown, Vector3.ZERO)
	return model


## 6 m wide, with a roof, a metal chimney and a window with light.
static func house() -> Node3D:
	var model := Node3D.new()
	model.name = "House"
	_add(model, _box(Vector3(6.0, 3.0, 4.0), _plain(Color(0.82, 0.76, 0.64), 0.95)), Vector3(0.0, 1.5, 0.0))
	var roof := PrismMesh.new()
	roof.size = Vector3(4.8, 1.8, 6.8)
	roof.material = _plain(Color(0.6, 0.24, 0.16), 0.7)
	_add(model, roof, Vector3(0.0, 3.9, 0.0), Vector3(0.0, PI * 0.5, 0.0))
	_add(model, _box(Vector3(1.0, 2.1, 0.12), _plain(Color(0.27, 0.17, 0.11), 0.6)), Vector3(-1.5, 1.05, 2.0))
	var window := _plain(Color(0.2, 0.2, 0.22), 0.1)
	window.emission_enabled = true
	window.emission = Color(1.0, 0.75, 0.35)
	window.emission_energy_multiplier = 1.5
	_add(model, _box(Vector3(1.4, 1.1, 0.12), window), Vector3(1.2, 1.7, 2.0))
	var chimney := _plain(Color(0.75, 0.75, 0.78), 0.35)
	chimney.metallic = 1.0
	_add(model, _box(Vector3(0.6, 1.8, 0.6), chimney), Vector3(1.8, 4.3, -0.8))
	return model


static func _plain(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


static func _box(size: Vector3, material: Material) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	return box


static func _add(model: Node3D, mesh: Mesh, at: Vector3, turn := Vector3.ZERO) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.rotation = turn
	model.add_child(part)
