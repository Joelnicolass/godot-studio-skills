extends SceneTree

## The buttons of a TreeRecipe with no editor and no window:
##   godot --headless --path <game> --script res://addons/tree_kit/tools/make_trees.gd -- <recipe> [step] [tree ...]
## `step`: leaves, grow (the usual one) or check. After `grow`, import: godot --headless --path <game> --import


func _initialize() -> void:
	await process_frame
	var words := OS.get_cmdline_user_args()
	var recipe := load(words[0]) as TreeRecipe if not words.is_empty() else null
	if recipe == null:
		print("Give it a TreeRecipe: res://trees/forest.tres")
		quit(1)
		return
	var is_well := false
	match words[1] if words.size() > 1 else "grow":
		"leaves":
			is_well = await recipe.take_leaves()
			for scan in recipe.scans:
				print("TREES choose by eye in %s, and write their numbers in `branches`" % scan.sheet_path)
				# How much of its cell each one fills: over 0.2 it starts to read as a single leaf.
				var fills: Array[String] = []
				for i in scan.fills.size():
					fills.append("%d: %.2f" % [i, scan.fills[i]])
				print("TREES how full each one is: %s" % ", ".join(fills))
		"grow":
			is_well = await recipe.grow(words.slice(2))
			print("TREES now import: godot --headless --path <game> --import")
		"check":
			is_well = not (await recipe.check()).is_empty()
		var other:
			print("There is no step %s: leaves, grow or check." % other)
	quit(0 if is_well else 1)
