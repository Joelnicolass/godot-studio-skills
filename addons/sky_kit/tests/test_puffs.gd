extends "res://addons/sky_kit/tests/sky_test.gd"

## SkyCloudPuffs3D and its core, SkyPuffField: where the clouds are, the seed, the wrap, the deck.


## A layer that draws nothing and casts a cloud deck at 450 m.
class CastingLayer:
	extends SkyLayer

	func _sky_deck() -> Array[Vector4]:
		return [Vector4(450.0, 900.0, 0.55, 0.5), Vector4(1.0, 0.0, 0.0, 0.0)]


func warns(puffs: SkyCloudPuffs3D, start: String) -> bool:
	return Array(puffs._get_configuration_warnings()).any(func(w: String) -> bool: return w.contains(start))


func seeded(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = value
	return rng


func field_of(seed_value: int) -> SkyPuffField:
	var field := SkyPuffField.new()
	field.size = 2000.0
	field.clouds = 30
	field.build(seeded(seed_value))
	return field


func test_the_same_seed_the_same_clouds() -> void:
	var a := field_of(7)
	var b := field_of(7)
	check(a.puffs == b.puffs and a.customs == b.customs, "the same seed, the same clouds")
	check(field_of(8).customs != a.customs, "another seed, others")
	check(a.count() == 30 * SkyPuffProfile.cumulus().puffs, "every cloud has the profile's puffs: %d" % a.count())
	var inside := true
	var middles := 0
	for c in a.customs:
		var in_square := c.r >= 0.0 and c.r < 2000.0 and c.g >= 0.0 and c.g < 2000.0
		inside = inside and in_square and c.a >= 0.0 and c.a <= 1.0
		if c.a == 0.0:
			middles += 1
	check(inside, "every cloud in the square, every rank 0 to 1")
	check(middles == 30, "one middle puff per cloud: %d" % middles)
	var first := a.puffs[0].origin
	check(first.x == 0.0 and first.z == 0.0, "the middle puff in the middle of its cloud")
	var shape := SkyPuffProfile.toon()
	var toon := SkyPuffField.new()
	toon.clouds = 4
	toon.profile = shape
	toon.build(seeded(1))
	check(toon.count() == 4 * shape.puffs, "the profile's puffs: %d" % toon.count())


func test_wrapping_around_the_square() -> void:
	var middle := Vector2(100.0, -50.0)
	var side := 1000.0
	var at := SkyPuffField.wrapped(Vector2(200.0, 300.0), Vector2.ZERO, middle, side)
	check(at.distance_to(Vector2(200.0, 300.0)) < 1e-3, "in the square it stays where it is: %s" % at)
	var far := SkyPuffField.wrapped(Vector2(200.0, 300.0), Vector2(5000.0, -3700.0), middle, side)
	var in_square := absf(far.x - middle.x) <= side * 0.5 and absf(far.y - middle.y) <= side * 0.5
	check(in_square, "carried far, still in the square: %s" % far)
	var turned := SkyPuffField.wrapped(Vector2(200.0, 300.0), Vector2(side, -side * 3.0), middle, side)
	check(turned.distance_to(at) < 1e-3, "a whole square further it is back where it was")
	var before := SkyPuffField.wrapped(Vector2(10.0, 10.0), Vector2(30.0, 0.0), middle, side)
	var after := SkyPuffField.wrapped(Vector2(10.0, 10.0), Vector2(31.0, 0.0), middle, side)
	check(is_equal_approx(after.x - before.x, 1.0), "a metre of wind moves it a metre")
	var edge := SkyPuffField.wrapped(Vector2(599.5, 0.0), Vector2(1.0, 0.0), middle, side)
	check(is_equal_approx(edge.x, middle.x - side * 0.5 + 0.5), "off one side it comes in at the other: %s" % edge)


func test_grows_with_the_cover() -> void:
	check(SkyPuffField.grown(1.0, 1.0) == 1.0 and SkyPuffField.grown(1.0, 0.0) == 1.0, "all cloud: every puff whole")
	check(SkyPuffField.grown(0.0, 0.0) == 0.0, "no cloud: nothing")
	check(SkyPuffField.grown(0.3, 0.0) > SkyPuffField.grown(0.3, 0.6), "the middle shows before the edge")
	var last := -1.0
	var climbs := true
	for i in 21:
		var g := SkyPuffField.grown(i / 20.0, 0.5)
		climbs = climbs and g >= last
		last = g
	check(climbs, "more cover, bigger")


func test_the_puff_mesh() -> void:
	for detail in 4:
		var mesh := SkyPuffField.puff_mesh(detail)
		var arrays := mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var faces := indices.size() / 3
		check(faces == 20 * int(pow(4.0, detail)), "detail %d: %d faces" % [detail, faces])
		var round := true
		for v in vertices:
			round = round and is_equal_approx(v.length(), 1.0)
		check(round, "detail %d: a ball of radius 1" % detail)
		var outward := true
		for f in range(0, indices.size(), 3):
			var a := vertices[indices[f]]
			var b := vertices[indices[f + 1]]
			var c := vertices[indices[f + 2]]
			# Godot's front faces wind clockwise: their right-hand normal points in.
			outward = outward and (b - a).cross(c - a).dot(a + b + c) < 0.0
		check(outward, "detail %d: every face looks out" % detail)
	var first := SkyPuffField.puff_mesh(2)
	check(SkyPuffField.puff_mesh(2) == first, "shared")


func test_node_seeds_and_rng() -> void:
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var a := SkyCloudPuffs3D.new()
	var b := SkyCloudPuffs3D.new()
	a.rng_seed = 5
	b.rng_seed = 5
	a.clouds = 12
	b.clouds = 12
	holder.add_child(a)
	holder.add_child(b)
	await frames(2)
	check(a.field.count() == 12 * SkyPuffProfile.cumulus().puffs, "it builds on the first frame: %d" % a.field.count())
	check(a.field.customs == b.field.customs, "the same rng_seed, the same clouds")
	b.clouds = 13
	await frames(1)
	b.clouds = 12
	b.area = 6000.0
	await frames(1)
	b.area = a.area
	await frames(1)
	check(a.field.customs == b.field.customs, "grown again (count, area), still the same clouds")
	b.area = 6000.0
	await frames(1)
	check(is_equal_approx(b.material().get_shader_parameter(&"area_size"), 6000.0), "a new area reaches the shader")
	b.area = a.area
	b.rng_seed = 6
	await frames(1)
	check(a.field.customs != b.field.customs, "a new rng_seed grows others")
	var c := SkyCloudPuffs3D.new()
	var d := SkyCloudPuffs3D.new()
	c.rng_seed = 0
	d.rng_seed = 0
	c.clouds = 12
	d.clouds = 12
	holder.add_child(c)
	holder.add_child(d)
	await frames(2)
	check(c.field.customs != d.field.customs, "rng_seed 0: a seed of its own each")
	var game := seeded(99)
	c.rng = game
	await frames(1)
	var expected := SkyPuffField.new()
	expected.size = c.area
	expected.clouds = 12
	expected.build(seeded(seeded(99).randi()))
	check(c.field.customs == expected.customs, "the game's rng when assigned (one number from it)")
	check(c.rng == game, "and it keeps it")
	var state := game.state
	c.clouds = 11
	await frames(1)
	c.clouds = 12
	await frames(1)
	check(game.state == state and c.field.customs == expected.customs, "growing again takes no more from it")
	c.rng_seed = 3
	check(c.rng == game, "rng_seed does not touch an assigned rng")
	var shape := SkyPuffProfile.toon()
	a.profile = shape
	await frames(1)
	check(a.field.count() == 12 * shape.puffs, "a new profile grows them again")
	shape.puffs = 3
	await frames(1)
	check(a.field.count() == 12 * 3, "and so does a change in it")
	holder.get_parent().remove_child(holder)
	holder.free()


func test_node_follows_the_deck() -> void:
	var composer := composer_in_tree(recipe_of([SkyGradient.new()]))
	var holder := composer.get_parent()
	var puffs := SkyCloudPuffs3D.new()
	puffs.position = Vector3(10.0, 5.0, 20.0)
	puffs.height = 300.0
	holder.add_child(puffs)
	await frames(2)
	check(is_equal_approx(puffs.middle().y, 305.0), "no deck: its own height over the node: %s" % puffs.middle())
	check(puffs.middle().x == 10.0 and puffs.middle().z == 20.0, "around the node with no camera")
	check(warns(puffs, "No cloud layer"), "a warning without a deck")
	composer.recipe.layers = [SkyGradient.new(), CastingLayer.new()]
	await frames(2)
	check(is_equal_approx(puffs.middle().y, 450.0), "with a deck: the deck's height: %s" % puffs.middle())
	var cover_from: int = puffs.material().get_shader_parameter(&"cover_from")
	check(cover_from == SkyCloudPuffs3D.Cover.DECK, "the shader follows the deck")
	check(not warns(puffs, "No cloud layer"), "no warning then")
	puffs.cover_from = SkyCloudPuffs3D.Cover.OWN
	await frames(1)
	check(is_equal_approx(puffs.middle().y, 305.0), "OWN: its own height")
	cover_from = puffs.material().get_shader_parameter(&"cover_from")
	check(cover_from == SkyCloudPuffs3D.Cover.OWN, "and its own cover")
	var camera := Camera3D.new()
	camera.position = Vector3(500.0, 2.0, -300.0)
	holder.add_child(camera)
	camera.make_current()
	await frames(1)
	var around := puffs.middle()
	check(around.x == 500.0 and around.z == -300.0, "around the camera while the game runs: %s" % around)
	puffs.follow_camera = false
	check(puffs.middle().x == 10.0, "or not")
	drop(composer)


func test_node_look_and_cleanup() -> void:
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var puffs := SkyCloudPuffs3D.new()
	puffs.profile = SkyPuffProfile.pixel()
	holder.add_child(puffs)
	await frames(2)
	var m := puffs.material()
	check(m.shader != null and m.shader.code.contains("skykit_deck_at"), "the deck's shape in its shader")
	check(m.get_shader_parameter(&"style") == SkyPuffProfile.Style.PIXEL, "the profile's style")
	check(is_equal_approx(m.get_shader_parameter(&"pixel_size"), 4.0), "and its values")
	puffs.profile.rim = 2.0
	await frames(1)
	check(is_equal_approx(m.get_shader_parameter(&"rim"), 2.0), "a look change at once")
	check(puffs._instance.is_valid() and puffs._multimesh.is_valid(), "drawn through the RenderingServer")
	puffs.clouds = 100000
	check(warns(puffs, "heavy"), "too many puffs warns")
	puffs.clouds = 10
	holder.remove_child(puffs)
	check(not puffs._instance.is_valid() and not puffs._multimesh.is_valid(), "out of the tree, nothing left")
	puffs.free()
	holder.get_parent().remove_child(holder)
	holder.free()


func test_a_kit_profile_in_a_game_scene() -> void:
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var puffs := SkyCloudPuffs3D.new()
	holder.add_child(puffs)
	puffs.profile = load("res://addons/sky_kit/puffs/storm.tres") as SkyPuffProfile
	check(warns(puffs, "The profile is the kit's storm.tres"), "a game's scene with the kit's profile is warned")
	puffs.profile = puffs.profile.duplicate(true)
	check(not warns(puffs, "The profile"), "a copy is not")
	puffs.profile = SkyPuffProfile.cumulus()
	check(not warns(puffs, "The profile"), "nor one made in code")
	tree.root.remove_child(holder)
	holder.free()
