extends "res://addons/prop_kit/tests/prop_test.gd"

## The solid props of PropField3D: they stop bodies and rays just like the same scenes planted as nodes, with no node.
## It runs with the physics engine of the project: see the README of the lab to try both.

const TREE := "res://addons/prop_kit/trees/stems_a.tscn"


# A scene with a mesh and one body for each layer, with these shapes one above the other, a bit out of its foot.
func _model(shapes: Array[Shape3D], layers: Array[int] = [1]) -> PackedScene:
	var top := Node3D.new()
	var seen := MeshInstance3D.new()
	seen.mesh = BoxMesh.new()
	top.add_child(seen)
	for layer in layers:
		var body := StaticBody3D.new()
		body.collision_layer = layer
		body.collision_mask = 0
		body.position = Vector3(0.3, 0.0, -0.2)
		top.add_child(body)
		for i in shapes.size():
			var part := CollisionShape3D.new()
			part.shape = shapes[i]
			part.transform = Transform3D(Basis(Vector3(1.0, 0.0, 1.0).normalized(), 0.4), Vector3(0.0, 0.8 + i, 0.0))
			body.add_child(part)
	for node in top.find_children("*", "", true, false):
		node.owner = top
	var scene := PackedScene.new()
	scene.pack(top)
	top.free()
	return scene


func _capsule(radius := 0.3, height := 1.6) -> CapsuleShape3D:
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height
	return capsule


func _field(square_m := 0.0) -> PropField3D:
	var field := PropField3D.new()
	field.square_m = square_m
	field.is_solid = true
	root.add_child(field)
	return field


func _space() -> PhysicsDirectSpaceState3D:
	return tree.root.world_3d.direct_space_state


func _ray(from: Vector3, to: Vector3, mask := 0xFFFFFFFF) -> Dictionary:
	return _space().intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))


# From above, at the foot of the prop: whether something is there.
func _is_solid_at(at: Vector3, mask := 0xFFFFFFFF) -> bool:
	return not _ray(at + Vector3(0.0, 9.0, 0.0), at + Vector3(0.0, -1.0, 0.0), mask).is_empty()


# Where many rays and a walking capsule stop around `at`: INF where nothing stops them.
func _touch(at: Vector3) -> PackedVector3Array:
	var stops := PackedVector3Array()
	for i in 48:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
		var from := at + way * 5.0 + Vector3.UP * (0.3 + 0.5 * (i / 16)) + way.cross(Vector3.UP) * 0.2
		stops.append(_ray(from, from - way * 10.0).get("position", Vector3.INF))
	var walker := PhysicsShapeQueryParameters3D.new()
	walker.shape = _capsule(0.3, 1.8)
	for i in 16:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0)
		walker.transform.origin = at + way * 5.0 + Vector3.UP * 0.95
		walker.motion = -way * 10.0
		stops.append(Vector3(_space().cast_motion(walker)[0], 0.0, 0.0))
	return stops


func test_as_solid_as_the_nodes() -> void:
	var points := PackedVector3Array(
		[Vector3(-0.4, -0.4, -0.4), Vector3(0.5, -0.4, -0.3), Vector3(0.0, -0.4, 0.5), Vector3(0.0, 0.6, 0.0)]
	)
	var convex := ConvexPolygonShape3D.new()
	convex.points = points
	var sphere := SphereShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.3
	var kinds: Dictionary[String, Shape3D] = {
		"capsule": _capsule(),
		"sphere": sphere,
		"cylinder": cylinder,
		"box": BoxShape3D.new(),
		"convex": convex,
		"mesh": BoxMesh.new().create_trimesh_shape(),
	}
	for kind in kinds:
		var model := _model([kinds[kind], _capsule(0.2, 1.0)])
		for size: float in [0.85, 1.0, 1.3]:
			var place := Transform3D(Basis(Vector3.UP, 1.1).scaled(Vector3.ONE * size), Vector3(100.0, 2.0, -37.0))
			var planted: Node3D = model.instantiate()
			planted.transform = place
			root.add_child(planted)
			await physics()
			var hoped := _touch(place.origin)
			planted.free()
			await physics()
			for square_m: float in [0.0, 10.0]:
				var field := _field(square_m)
				field.add(model, place)
				field.build()
				await physics()
				var stops := _touch(place.origin)
				var worst := 0.0
				var hits := 0
				for i in stops.size():
					hits += int(hoped[i].is_finite())
					if hoped[i].is_finite() or stops[i].is_finite():
						worst = maxf(worst, stops[i].distance_to(hoped[i]))
				check(hits > 24, "%s x%.2f: the nodes stop them (%d)" % [kind, size, hits])
				check(worst < 0.005, "%s x%.2f, square %d: %.4f m from the node" % [kind, size, square_m, worst])
				field.free()
				await physics()


func test_what_hits_one_gets_the_field() -> void:
	var field := _field()
	for i in 5:
		field.add(_model([_capsule()]), Transform3D(Basis.IDENTITY, Vector3(40.0 * i, 0.0, 0.0)))
	field.build()
	var walker := CharacterBody3D.new()
	var feet := CollisionShape3D.new()
	feet.shape = _capsule(0.3, 1.8)
	walker.add_child(feet)
	walker.position = Vector3(83.0, 0.95, -0.2)
	root.add_child(walker)
	await physics()
	var hit := walker.move_and_collide(Vector3(-6.0, 0.0, 0.0))
	check(hit != null and hit.get_collider() == field, "a character bumps into the field")
	check(walker.position.x > 80.3, "and stays on its side (%.2f)" % walker.position.x)
	var ray := _ray(Vector3(3.0, 0.8, -0.2), Vector3(-3.0, 0.8, -0.2))
	check(ray.get("collider") == field, "so does a ray")
	check(field.get_child_count(true) == 0, "with no nodes")


func test_each_body_of_the_scene() -> void:
	var field := _field()
	var model := _model([_capsule()], [2, 8])
	field.add(model, Transform3D.IDENTITY)
	field.add(_model([]), Transform3D(Basis.IDENTITY, Vector3(30.0, 0.0, 0.0)))
	field.build()
	await physics()
	check(field.solid_count() == 1 and field.prop_count() == 2, "one prop has a body, the other has none")
	var foot := Vector3(0.3, 0.0, -0.2)
	check(_is_solid_at(foot, 2) and _is_solid_at(foot, 8), "each body keeps its layer")
	check(not _is_solid_at(foot, 1), "and no other")
	check(not _is_solid_at(foot + Vector3(30.0, 0.0, 0.0)), "a scene with no body is not solid")


func test_a_disabled_shape_is_not_solid() -> void:
	var open := _model([_capsule()]).instantiate()
	for part: CollisionShape3D in open.find_children("*", "CollisionShape3D", true, false):
		part.disabled = true
	var scene := PackedScene.new()
	scene.pack(open)
	open.free()
	var field := _field()
	field.add(scene, Transform3D.IDENTITY)
	field.add(_model([_capsule()]), Transform3D(Basis.IDENTITY, Vector3(5.0, 0.0, 0.0)))
	field.build()
	await physics()
	check(field.solid_count() == 1, "only the other one is solid (%d)" % field.solid_count())
	check(not _is_solid_at(Vector3(0.3, 0.0, -0.2)), "the disabled one lets a ray go by")


func test_fewer_props_are_fewer_solids() -> void:
	PropBatch3D.draw_anywhere = true
	var model := _model([_capsule()])
	var field := _field()
	for i in 60:
		field.add(model, Transform3D(Basis.IDENTITY, Vector3(3.0 * i, 0.0, 0.0)))
	field.amount_ratio = 0.4
	field.build()
	for ratio: float in [0.4, 1.0, 0.0, 0.7]:
		field.amount_ratio = ratio
		await physics()
		var wrong := 0
		for i in 60:
			var is_drawn := field._lucks[i][0] < ratio
			wrong += int(_is_solid_at(Vector3(3.0 * i + 0.3, 0.0, -0.2)) != is_drawn)
		check(wrong == 0, "%.1f: what is drawn is solid, and nothing else (%d wrong)" % [ratio, wrong])
	PropBatch3D.draw_anywhere = false


func test_nothing_is_left() -> void:
	var model := _model([_capsule()])
	var foot := Vector3(0.3, 0.0, -0.2)
	var field := _field()
	for i in 3:
		field.add(model, Transform3D.IDENTITY)
		field.build()
		field.build()
		await physics()
		check(_is_solid_at(foot), "built: solid")
		field.clear()
		await physics()
		check(not _is_solid_at(foot) and field.solid_count() == 0, "cleared: nothing")
	field.add(model, Transform3D.IDENTITY)
	field.build()
	root.remove_child(field)
	await physics()
	check(not _is_solid_at(foot), "out of the tree: nothing")
	root.add_child(field)
	await physics()
	check(_is_solid_at(foot), "back in it: solid")
	field.visible = false
	await physics()
	check(_is_solid_at(foot), "hidden, as solid as any body")
	field.is_solid = false
	await tree.process_frame
	await tree.process_frame
	await physics()
	check(not _is_solid_at(foot), "is_solid can go off in play")
	field.is_solid = true
	await tree.process_frame
	await tree.process_frame
	await physics()
	check(_is_solid_at(foot), "and on again")
	field.free()
	await physics()
	check(not _is_solid_at(foot), "freed: nothing")


func test_they_follow_the_field() -> void:
	var field := _field()
	field.position = Vector3(7.0, 0.0, 0.0)
	field.add(_model([_capsule()]), Transform3D(Basis.IDENTITY, Vector3(20.0, 0.0, 0.0)))
	field.build()
	await physics()
	check(_is_solid_at(Vector3(27.3, 0.0, -0.2)), "it stands where the field says")
	field.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 2.0), Vector3(0.0, 0.0, 50.0))
	await physics()
	check(not _is_solid_at(Vector3(27.3, 0.0, -0.2)), "it left")
	check(_is_solid_at(Vector3(-40.6, 0.0, 50.4)), "and went with it, turned and twice as big")
	var ray := _ray(Vector3(-40.6, 1.6, 60.0), Vector3(-40.6, 1.6, 40.0))
	check(not ray.is_empty() and absf(ray.position.z - 51.0) < 0.12, "%s: its shape too" % ray.get("position"))


func test_with_no_display() -> void:
	var field := _field()
	field.add(load(TREE) as PackedScene, Transform3D.IDENTITY)
	field.build()
	await physics()
	check(field.draw_count() == 0, "a server draws nothing")
	check(_is_solid_at(Vector3.ZERO, 2), "and a tree of the kit is there, in its layer")


func test_a_body_for_each_square() -> void:
	var model := _model([_capsule()])
	var field := _field()
	for i in 400:
		field.add(model, Transform3D(Basis.IDENTITY, Vector3(i % 20, 0.0, i / 20) * 3.0))
	field.build()
	var bodies := field._solids._lots.size()
	check(field.solid_count() == 400 and bodies <= 25, "400 props in %d bodies" % bodies)


func test_the_physics_material_of_the_scene() -> void:
	var open := _model([_capsule()]).instantiate()
	var body := open.find_children("*", "StaticBody3D", true, false)[0] as StaticBody3D
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = 0.2
	body.physics_material_override.rough = true
	body.physics_material_override.bounce = 0.7
	var scene := PackedScene.new()
	scene.pack(open)
	root.add_child(open)
	var field := _field()
	field.add(scene, Transform3D.IDENTITY)
	field.build()
	var lot: RefCounted = field._solids._lots.values()[0]
	for param: int in [PhysicsServer3D.BODY_PARAM_FRICTION, PhysicsServer3D.BODY_PARAM_BOUNCE]:
		var hoped: float = PhysicsServer3D.body_get_param(body.get_rid(), param)
		var its: float = PhysicsServer3D.body_get_param(lot.body, param)
		check(near(its, hoped), "parameter %d is %.2f, like in a node (%.2f)" % [param, its, hoped])


func test_the_shapes_can_be_seen() -> void:
	tree.debug_collisions_hint = true
	var field := _field()
	field.add(_model([_capsule(), BoxShape3D.new()]), Transform3D.IDENTITY)
	field.build()
	field.position.x = 4.0
	field.amount_ratio = 0.0
	var lot: RefCounted = field._solids._lots.values()[0]
	check(lot.outlines.size() == 2, "one outline for each shape (%d)" % lot.outlines.size())
	tree.debug_collisions_hint = false
	field.build()
	lot = field._solids._lots.values()[0]
	check(lot.outlines.is_empty(), "and none without Visible Collision Shapes")


func test_a_field_with_no_body_says_so() -> void:
	var field := _field()
	field.add(_model([]), Transform3D.IDENTITY)
	field.build()
	check(field.solid_count() == 0, "nothing is solid: the kit warns in the console")
