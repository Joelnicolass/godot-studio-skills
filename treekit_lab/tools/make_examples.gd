extends SceneTree

## Makes the trees of the example again, from a scan that is not in the repo (tree_small_02 of Poly Haven, CC0: get it
## with addons/tree_kit/blender/fetch_scans.py):
##   godot --headless --path treekit_lab --script res://tools/make_examples.gd -- <tree_small_02_2k.gltf>
##   godot --headless --path treekit_lab --import
## The recipe is saved with no scan: the sheet stays, and with it the trees can be grown again.

const FOLDER := "res://addons/tree_kit/examples/minimal/trees"
const BRANCHES: Array[int] = [2, 5, 6, 15]
const BARK_PX := 1024
const SPECIES := {
	"tall":
	{"seed": 1, "tall": 20.0, "trunk": 13.0, "radius": 0.24, "wide": 4.6, "lobes": 10, "lobe": 1.7, "full": 0.84},
	"round":
	{
		"seed": 3,
		"tall": 12.0,
		"trunk": 7.0,
		"radius": 0.18,
		"crown": 0.35,
		"wide": 3.8,
		"lobes": 11,
		"lobe": 1.5,
		"lights": 1700,
		"step": 0.26,
		"full": 0.86
	},
	"small":
	{
		"seed": 8,
		"tall": 9.0,
		"trunk": 5.5,
		"radius": 0.14,
		"crown": 0.35,
		"wide": 3.0,
		"lobes": 10,
		"lobe": 1.3,
		"lights": 1400,
		"step": 0.24,
		"full": 0.86
	},
	"bush":
	{
		"seed": 6,
		"tall": 2.0,
		"trunk": 0.9,
		"stems": 5,
		"lean": 0.7,
		"radius": 0.025,
		"crown": 0.05,
		"wide": 1.0,
		"lobes": 9,
		"lobe": 0.6,
		"hang": 0.95,
		"lights": 600,
		"step": 0.13,
		"card": 0.5,
		"wave": 0.1,
		"solid": 0.0,
		"full": 0.86,
		"group": "bush"
	}
}


func _initialize() -> void:
	await process_frame
	var words := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var recipe := TreeRecipe.new()
	recipe.folder = FOLDER
	recipe.cell_px = 512
	for title: String in SPECIES:
		var each := TreeSpecies.new()
		each.title = title
		for number: String in SPECIES[title]:
			each.set(number, SPECIES[title][number])
		recipe.species.append(each)
	if not words.is_empty():
		var scan := TreeScan.new()
		scan.file = words[0]
		scan.branches = PackedInt32Array(BRANCHES)
		recipe.scans.append(scan)
	var is_well := await recipe.grow()
	if is_well:
		for part: String in ["color", "normal"]:
			var path := ProjectSettings.globalize_path(FOLDER.path_join("bark_%s.jpg" % part))
			var bark := Image.load_from_file(path)
			if bark.get_width() > BARK_PX:
				bark.resize(BARK_PX, BARK_PX, Image.INTERPOLATE_LANCZOS)
				bark.save_jpg(path, 0.88)
		recipe.scans.clear()
		ResourceSaver.save(recipe, FOLDER.path_join("grove.tres"))
		_drop_uid(FOLDER.path_join("grove.tres"))
	quit(0 if is_well else 1)


# People copy this one into their game: with its number, Godot would find two of the same.
func _drop_uid(path: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	var uid := RegEx.create_from_string(' uid="[^"]*"').search(text.get_slice("\n", 0))
	if uid:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(text.replace(uid.get_string(), ""))
