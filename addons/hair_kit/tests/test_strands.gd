extends "res://addons/hair_kit/tests/hair_test.gd"

## HairStrands: an atlas of columns side by side, each painted as its kind says, the same seed the same atlas, a
## card's UV rect for each column, a change to a column passed on, and Bake writing two PNGs beside the resource
## (into a folder of its own under .godot, never into presets/).

const BAKE_DIR := "res://.godot/hairkit_tests"
const PRESETS := "res://addons/hair_kit/presets"


func _kinds() -> Array[HairStrandKind]:
	return [
		kind_with({"count": 20}),
		kind_with({"count": 30, "curl": 0.05, "curls": 6.0}),
		kind_with({"count": 12, "start_spread": 1.0, "shortest": 0.1, "longest": 0.2}),
	]


func _same(a: Dictionary, b: Dictionary) -> bool:
	return (
		(a["strands"] as Image).get_data() == (b["strands"] as Image).get_data()
		and (a["flow"] as Image).get_data() == (b["flow"] as Image).get_data()
	)


func test_sizes() -> void:
	var images := strands_of(_kinds(), 1, 32, 128).paint()
	var strands := images["strands"] as Image
	var flow := images["flow"] as Image
	check(strands.get_size() == Vector2i(96, 128), "3 columns of 32 by 128: %s" % strands.get_size())
	check(flow.get_size() == Vector2i(96, 128), "and its flow: %s" % flow.get_size())
	check(strands.get_format() == Image.FORMAT_RGB8 and flow.get_format() == Image.FORMAT_RGB8, "RGB8 both")
	var empty := strands_of([], 1, 24, 64).paint()
	var bare := empty["strands"] as Image
	check(bare.get_size() == Vector2i(24, 64), "no column: one column wide")
	check(_black(bare) and _black(empty["flow"] as Image), "with nothing on it")


func _black(image: Image) -> bool:
	for byte in image.get_data():
		if byte != 0:
			return false
	return true


func test_columns_side_by_side() -> void:
	var kinds := _kinds()
	var atlas := strands_of(kinds, 5, 32, 128).paint()["strands"] as Image
	# One rng for the whole atlas, column after column.
	var rng := rng_of(5)
	var painter := HairStrandPainter.new()
	for index in kinds.size():
		painter.paint(kinds[index], rng, 32, 128)
		var region := atlas.get_region(Rect2i(index * 32, 0, 32, 128))
		check(region.get_data() == painter.strands_image().get_data(), "column %d is its kind's strands" % index)


func test_column_rect() -> void:
	var strands := strands_of([kind_with({}), kind_with({}), kind_with({}), kind_with({})])
	check(strands.column_rect(0) == Rect2(0.0, 0.0, 0.25, 1.0), "column 0: %s" % strands.column_rect(0))
	check(strands.column_rect(2) == Rect2(0.5, 0.0, 0.25, 1.0), "column 2: %s" % strands.column_rect(2))
	check(strands.column_rect(9) == strands.column_rect(3), "past the last: the last")
	check(strands.column_rect(-1) == strands.column_rect(0), "before the first: the first")
	check(strands_of([]).column_rect(0) == Rect2(0.0, 0.0, 1.0, 1.0), "no column: the whole atlas")


func test_seeds() -> void:
	var one := strands_of(_kinds(), 4).paint()
	var again := strands_of(_kinds(), 4).paint()
	var other := strands_of(_kinds(), 5).paint()
	check(_same(one, again), "the same seed paints the same atlas")
	check(not _same(one, other), "another seed paints another")
	var given := strands_of(_kinds(), 9).paint(rng_of(4))
	check(_same(given, one), "an rng it is given paints, its seed not rng_seed")
	var own := strands_of(_kinds(), 0)
	var first := own.paint()
	var second := own.paint()
	var elsewhere := strands_of(_kinds(), 0).paint()
	check(not _same(first, second), "rng_seed 0: a seed of its own at each paint")
	check(not _same(first, elsewhere) and not _same(second, elsewhere), "and each atlas its own")
	check(not _same(first, one) and not _same(first, strands_of(_kinds(), 1).paint()), "not a fixed seed")


func test_changes_pass_on() -> void:
	var kinds := _kinds()
	var strands := strands_of(kinds)
	var seen: Array[int] = [0]
	strands.changed.connect(func() -> void: seen[0] += 1)
	kinds[0].count = 5
	check(seen[0] == 1, "a column's change is the atlas's: %d" % seen[0])
	strands.column_width = 16
	strands.height = 64
	strands.rng_seed = 3
	check(seen[0] == 4, "and its own numbers: %d" % seen[0])
	var fresh := kind_with({})
	strands.columns = [fresh]
	check(seen[0] == 5, "new columns: %d" % seen[0])
	kinds[0].count = 6
	check(seen[0] == 5, "a column taken out no longer counts: %d" % seen[0])
	fresh.lean_deg = 3.0
	check(seen[0] == 6, "the new one does: %d" % seen[0])


func test_bake_needs_a_saved_resource() -> void:
	var strands := strands_of(_kinds())
	check(strands.bake() == ERR_FILE_BAD_PATH, "not saved: no bake")
	strands.resource_path = "res://addons/hair_kit/presets/strands/straight.tres::Resource_x"
	check(strands.bake() == ERR_FILE_BAD_PATH, "a resource inside another: no bake")
	check(strands.strands_texture == null and strands.flow_texture == null, "and no texture")
	logged_errors()


func test_bake_writes_beside_it() -> void:
	var before := _md5s(PRESETS)
	var strands := _baked("atlas")
	check(strands != null, "it bakes into a folder of its own")
	if strands == null:
		return
	var base := BAKE_DIR.path_join("atlas")
	for path: String in [base + ".png", base + "_flow.png", base + ".png.import", base + "_flow.png.import"]:
		check(FileAccess.file_exists(path), "it wrote %s" % path.get_file())
	var painted := strands.paint(rng_of(11))
	check(_png(base + ".png").get_data() == (painted["strands"] as Image).get_data(), "the strands PNG is the atlas")
	check(_png(base + "_flow.png").get_data() == (painted["flow"] as Image).get_data(), "the flow PNG its flow")
	var settings := FileAccess.get_file_as_string(base + ".png.import")
	for line: String in [
		'importer="texture"', "mipmaps/generate=true", "compress/channel_pack=1", "process/fix_alpha_border=false"
	]:
		check(settings.contains(line), "imported as the shaders read it: %s" % line)
	check(strands.strands_texture != null and strands.flow_texture != null, "it loads both textures")
	if strands.strands_texture != null and strands.flow_texture != null:
		check(strands.strands_texture.get_size() == Vector2(96, 128), "the atlas's size")
		check(strands.flow_texture.get_size() == Vector2(96, 128), "both")
	check(_md5s(PRESETS) == before, "presets/ untouched")
	_clean()
	logged_errors()


func test_bake_with_no_editor_is_quiet() -> void:
	# With no editor nothing imports the PNGs: Bake falls back to textures made from the images, with no error.
	logged_errors()
	var strands := _baked("quiet")
	var logged := logged_errors()
	check(strands != null and strands.strands_texture is ImageTexture, "the textures come from the images")
	check(logged <= 0, "and no error is logged on the way: %d" % logged)
	_clean()


# An atlas saved under BAKE_DIR as `file_name`.tres and baked with seed 11, or null when it cannot be.
func _baked(file_name: String) -> HairStrands:
	var made := DirAccess.make_dir_recursive_absolute(BAKE_DIR)
	if made != OK:
		return null
	var strands := strands_of(_kinds(), 1, 32, 128)
	strands.resource_path = BAKE_DIR.path_join(file_name + ".tres")
	var error := strands.bake(rng_of(11))
	return strands if error == OK else null


func _png(path: String) -> Image:
	var image := Image.new()
	image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
	return image


# Every file the bakes wrote, and their folder.
func _clean() -> void:
	for file in DirAccess.get_files_at(BAKE_DIR):
		DirAccess.remove_absolute(BAKE_DIR.path_join(file))
	DirAccess.remove_absolute(BAKE_DIR)


# Each file under `dir_path` and its MD5.
func _md5s(dir_path: String) -> Dictionary:
	var found := {}
	for sub in DirAccess.get_directories_at(dir_path):
		found.merge(_md5s(dir_path.path_join(sub)))
	for file in DirAccess.get_files_at(dir_path):
		found[dir_path.path_join(file)] = FileAccess.get_md5(dir_path.path_join(file))
	return found
