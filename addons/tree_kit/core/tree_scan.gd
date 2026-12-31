@tool
@icon("res://addons/tree_kit/icons/tree_scan.svg")
class_name TreeScan
extends Resource

## A scanned tree that leaves are taken from, and which of its branches. It can be out of the game: only the sheet of
## leaves goes in.

## A .gltf with its leaves as loose pieces, in materials with "leaves" in their name, like those of Poly Haven.
@export_global_file("*.gltf") var file := ""
## The numbers of the branches, from the small sheet that «Take leaves» makes: click on them.
@export var branches: PackedInt32Array = []:
	set(value):
		branches = value
		emit_changed()

## The small sheet, once it is made, and how much of its cell each branch fills. They are not saved.
var sheet_path := ""
var fills: PackedFloat32Array = []


## Puts a branch in, or takes it out.
func toggle(branch: int) -> void:
	var now := branches.duplicate()
	if branch in now:
		now.remove_at(now.find(branch))
	else:
		now.append(branch)
	branches = now
