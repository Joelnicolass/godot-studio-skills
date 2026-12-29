@tool
extends EditorPlugin

## FilterKit in the editor: ScreenFilter and FilterStyle are classes with their icons, so they show in Create Node
## and in the FileSystem without the plugin. A ScreenFilter shows its style in the 2D and 3D views on its own. The
## plugin adds a **Load palette** button over a FilterStyle's colours: it reads an image (a Lospec PNG), a `.hex`, a
## paint.net `.txt` or a `.gpl` file into them, with undo; and a ScreenWarp3D's size in the 3D view, with a handle
## (editor/warp_gizmo_3d.gd).

var _inspector: EditorInspectorPlugin
var _gizmos: EditorNode3DGizmoPlugin


func _enter_tree() -> void:
	_inspector = PaletteButton.new()
	(_inspector as PaletteButton).plugin = self
	add_inspector_plugin(_inspector)
	_gizmos = preload("editor/warp_gizmo_3d.gd").new()
	add_node_3d_gizmo_plugin(_gizmos)


func _exit_tree() -> void:
	remove_inspector_plugin(_inspector)
	_inspector = null
	remove_node_3d_gizmo_plugin(_gizmos)
	_gizmos = null


## Puts the colours of the palette file at `path` in `style`, as one action Ctrl+Z undoes. False (and nothing changed)
## when the file holds no colour.
func load_palette(style: FilterStyle, path: String) -> bool:
	var colors := FilterStyle.read_palette(path)
	if colors.is_empty():
		push_warning("FilterKit: no colour in %s" % path)
		return false
	var undo := get_undo_redo()
	undo.create_action("Load palette", UndoRedo.MERGE_DISABLE, style)
	undo.add_do_property(style, &"palette_colors", colors)
	undo.add_undo_property(style, &"palette_colors", style.palette_colors)
	undo.commit_action()
	return true


## The button over FilterStyle.palette_colors and its file dialog.
class PaletteButton:
	extends EditorInspectorPlugin

	var plugin: EditorPlugin

	func _can_handle(object: Object) -> bool:
		return object is FilterStyle

	func _parse_property(
		object: Object,
		_type: Variant.Type,
		name: String,
		_hint: PropertyHint,
		_hint_string: String,
		_usage: int,
		_wide: bool,
	) -> bool:
		if name != "palette_colors":
			return false
		var button := Button.new()
		button.text = "Load palette…"
		button.tooltip_text = "Read the colours from an image (a Lospec PNG), a .hex, a paint.net .txt or a .gpl file."
		button.pressed.connect(_open.bind(object as FilterStyle))
		add_custom_control(button)
		return false

	func _open(style: FilterStyle) -> void:
		var dialog := EditorFileDialog.new()
		dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
		dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
		dialog.title = "Load palette"
		dialog.filters = PackedStringArray(
			["*.png, *.webp ; Images", "*.hex ; Hex lists", "*.txt ; paint.net", "*.gpl ; GIMP"]
		)
		dialog.file_selected.connect(
			func(path: String) -> void:
				plugin.call(&"load_palette", style, path)
				dialog.queue_free()
		)
		dialog.canceled.connect(dialog.queue_free)
		# On the editor itself: the inspector may rebuild the button while the dialog is open.
		EditorInterface.get_base_control().add_child(dialog)
		dialog.popup_file_dialog()
