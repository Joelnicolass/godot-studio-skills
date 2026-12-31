@tool
@icon("res://addons/tree_kit/icons/tree_recipe.svg")
class_name TreeRecipe
extends Resource

## The trees of a game and what they are made of. Its three buttons run the program of the kit in Blender: «Take leaves»
## cuts branches out of the scans, to choose some by eye; «Grow» makes the sheet of leaves and the trees, ready to be
## planted; «Check» says what gives them away.
##
## Without the editor: `godot --headless --path <game> --script res://addons/tree_kit/tools/make_trees.gd -- <recipe>`.

## A step has begun (`is_busy`) or ended.
signal state_changed
## What the program says while it works.
signal said(line: String)

## Where leaves come from, in the order of the rows of the sheet. With none, the sheet that is in `folder` stays, and
## if there is none, the leaves of the kit go there.
@export var scans: Array[TreeScan] = []
@export var species: Array[TreeSpecies] = []
## The sheet, the trees and the materials go here.
@export_dir var folder := "res://trees"
@export_group("Leaves")
## How long the branches are that are taken out of the scans. With shorter ones it takes too many; longer ones show
## their card.
@export_range(0.1, 5.0, 0.05, "suffix:m") var shortest := 0.6
@export_range(0.1, 5.0, 0.05, "suffix:m") var longest := 1.5
## The pixels of each branch in the sheet: 512 is enough for crowns that are far up, 1024 for bushes seen up close.
@export_range(64, 2048, 64) var cell_px := 1024
@export_group("")
@export_tool_button("Take leaves", "Load") var take_leaves_button: Callable = take_leaves
@export_tool_button("Grow", "Tree") var grow_button: Callable = grow
@export_tool_button("Check", "NodeInfo") var check_button: Callable = check

var is_busy := false


## Cuts the branches out of the scans: each TreeScan gets its small sheet. Returns whether it went well.
func take_leaves() -> bool:
	var result := await _run("leaves")
	var made: Array = result.get("leaves", [])
	for i in made.size():
		scans[i].sheet_path = made[i].sheet
		scans[i].fills = PackedFloat32Array(made[i].fills)
		scans[i].emit_changed()
	return not result.is_empty()


## Makes the sheet and the trees, or only `some` of them by their titles, with their materials. Returns whether it went
## well. In the editor they are imported at once.
func grow(some: PackedStringArray = []) -> bool:
	if scans.is_empty():
		TreeImports.borrow_leaves(folder)
	if await _run("grow", some) == {}:
		return false
	TreeImports.prepare(folder, species)
	if Engine.is_editor_hint():
		await TreeImports.import_now(folder, species)
	return true


## What gives each tree away, by its title: see README.md. An empty dictionary if it could not look.
func check() -> Dictionary:
	var found: Dictionary = (await _run("check")).get("checked", {})
	for problem in TreeImports.problems(folder):
		_say(problem)
	return found


## What the program reads: the paths, whole; and the trees by their titles.
func to_dict() -> Dictionary:
	var from: Array[Dictionary] = []
	for scan in scans:
		from.append({"file": ProjectSettings.globalize_path(scan.file), "branches": Array(scan.branches)})
	var trees := {}
	for each in species:
		trees[each.title] = each.numbers()
	return {
		"scans": from,
		"folder": ProjectSettings.globalize_path(folder),
		"branch_m": [shortest, longest],
		"cell_px": cell_px,
		"trees": trees
	}


## What is missing or wrong, before anything runs. Empty: nothing.
func problem() -> String:
	var titles: Dictionary[String, bool] = {}
	for each in species:
		if each == null:
			return "There is an empty place in the species."
		if not each.title.is_valid_filename():
			return '"%s" can\'t be the name of a file.' % each.title
		if each.title in titles:
			return "There are two trees named %s." % each.title
		titles[each.title] = true
	for scan in scans:
		if scan == null or scan.file.is_empty():
			return "There is a scan with no file."
	return ""


func _run(step: String, some: PackedStringArray = []) -> Dictionary:
	if is_busy:
		return {}
	var wrong := problem()
	if not wrong.is_empty():
		push_error("TreeKit: " + wrong)
		return {}
	is_busy = true
	state_changed.emit()
	var maker := TreeMaker.new()
	maker.said.connect(_say)
	var result := await maker.run(step, to_dict(), some)
	is_busy = false
	state_changed.emit()
	return result


func _say(line: String) -> void:
	print("TreeKit: ", line)
	said.emit(line)
