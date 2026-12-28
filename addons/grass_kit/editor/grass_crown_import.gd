@tool
extends EditorScenePostImport

## Editor only: bakes a tree's crown (GrassCrown.bake_node) every time its model is imported, so all its
## copies, in any scene, have it. Select the .glb, and in the Import dock put this file in Import
## Script > Path and press Reimport. Leaves with a crown material in a file of its own (Use External)
## get `crown_baked` turned on in that file. For clumps of another size, a script of yours that
## extends this one:
##   @tool
##   extends "res://addons/grass_kit/editor/grass_crown_import.gd"
##   func _init() -> void:
##       clump_m = 1.2

## How wide a clump of leaves is (m); 0: a quarter of the crown.
var clump_m := 0.0


func _post_import(scene: Node) -> Object:
	var unread: Array[ShaderMaterial] = []
	for leaves in GrassCrown.leaf_nodes(scene):
		for material in GrassCrown.materials_of(leaves):
			if not GrassCrown.reads_baked(material) and not unread.has(material):
				unread.append(material)
	var count := GrassCrown.bake_node(scene, clump_m)
	for material in unread:
		var path := material.resource_path
		if GrassCrown.reads_baked(material) and not path.is_empty() and not path.contains("::"):
			ResourceSaver.save(material, path)
			print("GrassKit: crown_baked turned on in %s" % path)
	print("GrassKit: %d crowns baked in %s" % [count, get_source_file().get_file()])
	return scene
