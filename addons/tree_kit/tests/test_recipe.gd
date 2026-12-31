extends "res://addons/tree_kit/tests/tree_test.gd"

## What a recipe hands to the program, and what it takes back.


func test_species_has_the_numbers_of_the_program() -> void:
	var source := FileAccess.get_file_as_string("res://addons/tree_kit/blender/tree_grow.py")
	var block := source.get_slice("SETTINGS = {", 1).get_slice("}", 0)
	var program: Dictionary[String, float] = {}
	for found in RegEx.create_from_string('"(\\w+)": ([\\d.]+)').search_all(block):
		program[found.get_string(1)] = found.get_string(2).to_float()
	var here := TreeSpecies.new().numbers()
	check(program.size() > 15, "the program's numbers are read: %d" % program.size())
	check(here.keys().size() == program.size(), "both have the same: %s, %s" % [here.keys(), program.keys()])
	for number in program:
		check(is_equal_approx(here.get(number, -1.0), program[number]), "%s is worth the same in both" % number)


func test_to_dict() -> void:
	var recipe := TreeRecipe.new()
	recipe.folder = "res://trees"
	var scan := TreeScan.new()
	scan.file = "/scans/oak.gltf"
	scan.branches = [3, 1]
	recipe.scans = [scan]
	recipe.species = [species("tall", 24.0), species("bush", 2.0, "bush")]
	var made := recipe.to_dict()
	check(made.scans == [{"file": "/scans/oak.gltf", "branches": [3, 1]}], "the scans: %s" % [made.scans])
	check(made.folder == ProjectSettings.globalize_path("res://trees"), "a whole path: %s" % made.folder)
	check((made.trees as Dictionary).keys() == ["tall", "bush"], "the trees by their titles")
	check(is_equal_approx(made.trees.tall.tall, 24.0), "with their numbers")
	check(not (made.trees.tall as Dictionary).has("group"), "and without what is only for the game")
	check(JSON.parse_string(JSON.stringify(made)) is Dictionary, "it goes into a file")


func test_problems_are_told_before_running() -> void:
	var recipe := TreeRecipe.new()
	check(recipe.problem().is_empty(), "an empty one has none")
	recipe.species = [species("oak"), species("oak")]
	check(recipe.problem().contains("two trees named oak"), "two of the same name: %s" % recipe.problem())
	recipe.species = [species("a/b")]
	check(recipe.problem().contains("name of a file"), "a name that is no file: %s" % recipe.problem())
	recipe.species = [null]
	check(not recipe.problem().is_empty(), "an empty place")
	recipe.species = []
	recipe.scans = [TreeScan.new()]
	check(recipe.problem().contains("no file"), "a scan with no file: %s" % recipe.problem())


func test_toggle() -> void:
	var scan := TreeScan.new()
	var changes := [0]
	scan.changed.connect(func() -> void: changes[0] += 1)
	scan.toggle(4)
	scan.toggle(2)
	check(scan.branches == PackedInt32Array([4, 2]), "they go in, in order: %s" % scan.branches)
	scan.toggle(4)
	check(scan.branches == PackedInt32Array([2]), "and out: %s" % scan.branches)
	check(changes[0] == 3, "each time it says so: %d" % changes[0])


func test_maker_reads_the_program() -> void:
	if OS.get_name() == "Windows":
		check(true, "the stand-in for Blender is a shell script")
		return
	var folder := new_folder("maker")
	var fake := ProjectSettings.globalize_path(folder.path_join("blender"))
	var before := OS.get_environment("BLENDER")
	OS.set_environment("BLENDER", fake)
	var maker := TreeMaker.new()
	var said: Array[String] = []
	maker.said.connect(func(line: String) -> void: said.append(line))
	_write_program(fake, "echo noise; echo 'TREES grown oak'; sleep 0.2; echo 'RESULT {\"trees\": [\"oak\"]}'")
	check(TreeMaker.blender_path() == fake, "BLENDER goes first: %s" % TreeMaker.blender_path())
	var result := await maker.run("grow", {"trees": {}})
	check(result.get("trees", []) == ["oak"], "what it made: %s" % result)
	check(said == ["grown oak"], "what it said on the way, and no noise: %s" % [said])
	_write_program(
		fake, "cat \"$7\" | tr -d '\\n\\t' | sed 's/^/TREES /'; echo; echo \"TREES $6 $8\"; echo 'RESULT {\"a\": 1}'"
	)
	said.clear()
	await maker.run("check", {"folder": "here"}, ["oak"])
	check(said.size() == 2 and said[0].contains('"folder": "here"'), "it is handed the recipe: %s" % [said])
	check(said.size() == 2 and said[1] == "check oak", "the step and the trees: %s" % [said])
	OS.set_environment("BLENDER", before)
	drop_folder(folder)


func _write_program(path: String, line: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("#!/bin/sh\n%s\n" % line)
	file.close()
	FileAccess.set_unix_permissions(path, 0x1ED)
