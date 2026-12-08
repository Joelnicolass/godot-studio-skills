@tool
@icon("res://addons/hair_kit/icons/hair_strands.svg")
class_name HairStrands
extends Resource

## The strands painted on hair cards: an atlas of columns side by side, each a HairStrandKind (dense,
## clumped, curly, a braid, a brow), that a card's UVs pick one of. **Bake** (in the inspector)
## paints it into two PNGs next to this resource and loads them into `strands_texture` and
## `flow_texture`:
## - the strands: R how much strand covers the pixel, G which strand (a random value, for its shade
##   and its sheen), B how far in front it is; the channels of the hair cards of most engines;
## - the flow: which way the strands run (R across, G down, 0.5 none; B how much strand), so the
##   sheen follows a curl or a braid.
## Down a card, the atlas runs from the root (the top row) to the tip. The kit's presets/strands/ has
## straight, wavy, curly, braid and face (brow, lash, stubble, fuzz) atlases.

# Hands out the seeds of atlases left at rng_seed 0.
static var _seeds := RandomNumberGenerator.new()

## The atlas's columns, left to right.
@export var columns: Array[HairStrandKind] = []:
	set(value):
		_watch(false)
		columns = value
		_watch(true)
		emit_changed()
## One column's width and the atlas's height (pixels).
@export_range(16, 1024, 1, "suffix:px") var column_width := 128:
	set(value):
		column_width = value
		emit_changed()
@export_range(32, 4096, 1, "suffix:px") var height := 1024:
	set(value):
		height = value
		emit_changed()
## The seed of the strands: the same seed, the same atlas. 0: a seed of its own at each bake.
@export var rng_seed := 1:
	set(value):
		rng_seed = value
		emit_changed()
## The baked strands (written by Bake). A material's `strands` texture.
@export var strands_texture: Texture2D
## The baked flow (written by Bake). A material's `flow` texture.
@export var flow_texture: Texture2D
## Paints the atlas and saves this resource (it has to be saved as its own .tres first).
@export_tool_button("Bake", "ImageTexture") var bake_button := _bake_in_editor


## The UV rect of column `index` (for a card's UVs).
func column_rect(index: int) -> Rect2:
	var count := maxi(columns.size(), 1)
	return Rect2(float(clampi(index, 0, count - 1)) / count, 0.0, 1.0 / count, 1.0)


## Paints every column with `rng` (null: one made from `rng_seed`) and returns the two images,
## {"strands": Image, "flow": Image}, RGB8, columns side by side, the root on top.
func paint(rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.seed = rng_seed if rng_seed != 0 else (_seeds.randi() << 32) | _seeds.randi()
	var count := maxi(columns.size(), 1)
	var strands := Image.create_empty(column_width * count, height, false, Image.FORMAT_RGB8)
	var flow := Image.create_empty(column_width * count, height, false, Image.FORMAT_RGB8)
	var painter := HairStrandPainter.new()
	for index in columns.size():
		painter.paint(columns[index], rng, column_width, height)
		var at := Vector2i(index * column_width, 0)
		strands.blit_rect(painter.strands_image(), Rect2i(0, 0, column_width, height), at)
		flow.blit_rect(painter.flow_image(), Rect2i(0, 0, column_width, height), at)
	return {"strands": strands, "flow": flow}


## Paints the atlas and writes it next to this resource (its name .png and _flow.png), then loads the
## textures into `strands_texture` and `flow_texture`. In the editor, Bake in the inspector calls it
## and saves this resource. Returns OK, or why not (this resource not saved yet, a file it cannot write).
func bake(rng: RandomNumberGenerator = null) -> Error:
	if resource_path.is_empty() or not resource_path.begins_with("res://") or resource_path.contains("::"):
		push_error("HairStrands: save it as its own .tres first; Bake writes the atlas next to it.")
		return ERR_FILE_BAD_PATH
	var images := paint(rng)
	var base := resource_path.get_basename()
	var paths := {"strands": base + ".png", "flow": base + "_flow.png"}
	for key: String in paths:
		var path: String = paths[key]
		var error := (images[key] as Image).save_png(path)
		if error != OK:
			push_error("HairStrands: cannot write %s (%s)." % [path, error_string(error)])
			return error
		_write_import(path)
	# The editor's own singleton by name: the class does not exist in an exported game.
	if Engine.is_editor_hint() and Engine.has_singleton(&"EditorInterface"):
		var files: Object = Engine.get_singleton(&"EditorInterface").call(&"get_resource_filesystem")
		files.call(&"update_file", paths["strands"])
		files.call(&"update_file", paths["flow"])
		files.call(&"reimport_files", PackedStringArray([paths["strands"], paths["flow"]]))
	strands_texture = _load_texture(paths["strands"], images["strands"])
	flow_texture = _load_texture(paths["flow"], images["flow"])
	emit_changed()
	return OK


# The import settings the shaders expect: mipmaps (strands far away), compressed for the GPU (VRAM,
# a quarter of the memory; its small drift in each channel does not show in strands), no channel
# read as a normal map or a roughness.
func _write_import(png: String) -> void:
	var path := png + ".import"
	if FileAccess.file_exists(path):
		return
	var text := (
		"\n"
		. join(
			[
				"[remap]",
				"",
				'importer="texture"',
				'type="CompressedTexture2D"',
				"",
				"[params]",
				"",
				"compress/mode=2",
				"compress/high_quality=false",
				"compress/normal_map=2",
				"compress/channel_pack=1",
				"mipmaps/generate=true",
				"roughness/mode=1",
				"process/fix_alpha_border=false",
				"detect_3d/compress_to=0",
				"",
			]
		)
	)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(text)


# The imported texture in the editor (it has just imported the file), or one made from the image
# where nothing imports it (a run with no editor).
func _load_texture(path: String, image: Image) -> Texture2D:
	if Engine.is_editor_hint() and Engine.has_singleton(&"EditorInterface") and ResourceLoader.exists(path):
		var texture := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as Texture2D
		if texture != null:
			return texture
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _watch(on: bool) -> void:
	for kind in columns:
		if kind == null:
			continue
		if on and not kind.changed.is_connected(emit_changed):
			kind.changed.connect(emit_changed)
		elif not on and kind.changed.is_connected(emit_changed):
			kind.changed.disconnect(emit_changed)


# Bake from the inspector: bake, then save this resource with its new textures.
func _bake_in_editor() -> void:
	if bake() == OK:
		ResourceSaver.save(self)
