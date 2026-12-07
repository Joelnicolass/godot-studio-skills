extends SceneTree

# Bakes the colour the blades' roots take: GrassKit's «Bake ground colour» on the meadow's field
# (GrassField3D.bake_ground_color()), a render of the ground from above as it shows under the drawn
# grass, kept in grass/meadow_grass_ground.res. Run it after build_meadow.gd and after changing the
# ground, the woods or the look's under_grass, with a window on top (on a Mac a covered window is
# not drawn):
#   godot --always-on-top --path meadow_lab -s res://tools/bake_ground_color.gd
# The editor's GrassKit ▸ Bake ground colour does the same.


func _initialize() -> void:
	var scene := (load("res://meadow.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	_bake.call_deferred(scene)


func _bake(scene: Node) -> void:
	for i in 5:
		await process_frame
	var field := scene.get_node("%GrassField3D") as GrassField3D
	var image: Image = await field.bake_ground_color()
	if image == null:
		push_error("bake_ground_color: nothing rendered (it needs a window)")
		quit(1)
		return
	var path := field.ground.resource_path
	var saved := ResourceSaver.save(field.ground, path)
	print("BAKED GROUND COLOUR %s -> %s (%s)" % [image.get_size(), path, error_string(saved)])
	quit()
