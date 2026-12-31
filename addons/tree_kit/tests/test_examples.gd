extends "res://addons/tree_kit/tests/tree_test.gd"

## The example, as a game has it: its trees come in whole, solid and with their materials.

const TREES: Array[String] = ["tall", "round", "small", "bush"]


func test_trees() -> void:
	for title in TREES:
		var made := (load(EXAMPLE + "trees/%s.glb" % title) as PackedScene).instantiate()
		var crown := made.find_child("Crown") as MeshInstance3D
		var wood := made.find_child("Wood") as MeshInstance3D
		check(crown != null and wood != null, "%s has its crown and its wood" % title)
		var group := "bush" if title == "bush" else "tree"
		var paint := crown.mesh.surface_get_material(0)
		check(paint.resource_path == EXAMPLE + "trees/%s_leaves.tres" % group, "%s: %s" % [title, paint.resource_path])
		check(wood.mesh.surface_get_material(0) is ShaderMaterial, "%s has its bark" % title)
		check(crown.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2] != null, "%s is painted for the wind" % title)
		var bodies := made.find_children("*", "StaticBody3D", true, false)
		check(bodies.is_empty() == (title == "bush"), "%s: %d solid pieces" % [title, bodies.size()])
		made.free()
	check(TreeImports.problems(EXAMPLE + "trees").is_empty(), "%s" % [TreeImports.problems(EXAMPLE + "trees")])


func test_recipe_of_the_example() -> void:
	var recipe := load(EXAMPLE + "trees/grove.tres") as TreeRecipe
	check(recipe != null and recipe.species.size() == TREES.size(), "it has its four trees")
	check(recipe.problem().is_empty(), "nothing is wrong: %s" % recipe.problem())
	check(FileAccess.file_exists(EXAMPLE + "trees/leaves.json"), "with the sheet they can be grown again")


func test_one_bumps_into_the_trees() -> void:
	var world := (load(EXAMPLE + "minimal.tscn") as PackedScene).instantiate() as Node3D
	tree.root.add_child(world)
	for i in 3:
		await tree.physics_frame
	var space := world.get_world_3d().direct_space_state
	var hit := 0
	var trees := world.get_node("Trees").get_children()
	for each: Node3D in trees:
		var from := each.position + Vector3(2.5, 1.2, 0.0)
		var ray := PhysicsRayQueryParameters3D.create(from, each.position + Vector3.UP * 1.2)
		hit += 1 if not space.intersect_ray(ray).is_empty() else 0
	check(hit == trees.size(), "%d of %d trunks stop a ray" % [hit, trees.size()])
	world.set(&"night", 1.0)
	var leaves := load(EXAMPLE + "trees/tree_leaves.tres") as ShaderMaterial
	check(leaves.get_shader_parameter(&"night") == 1.0, "the hour of the example gets to the leaves")
	world.set(&"night", 0.0)
	tree.root.remove_child(world)
	world.free()
