@tool
extends Control

## The small sheet of a TreeScan: a click puts a branch in, or takes it out. Each change can be undone.

const COLUMNS := 8
const MARK := Color(0.35, 0.85, 0.4)
const WAITING := "Its branches show up here after «Take leaves» in the TreeRecipe."

var _scan: TreeScan
var _sheet: ImageTexture


func _init(scan: TreeScan = null) -> void:
	_scan = scan
	if scan == null:
		return
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	scan.changed.connect(_show_sheet)
	_show_sheet()


func _get_minimum_size() -> Vector2:
	if _sheet == null:
		return Vector2(0.0, 40.0)
	return Vector2(0.0, size.x * _sheet.get_height() / _sheet.get_width())


## Which branch is at a point of the control; -1 if there is none.
func branch_at(point: Vector2) -> int:
	if _sheet == null or not Rect2(Vector2.ZERO, _sheet_size()).has_point(point):
		return -1
	var cell := Vector2i(point / _cell_size())
	var branch := cell.y * COLUMNS + cell.x
	return branch if branch < _scan.fills.size() else -1


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var branch := branch_at(click.position)
	if branch < 0:
		return
	accept_event()
	var undo: Object = Engine.get_singleton(&"EditorInterface").call(&"get_editor_undo_redo")
	undo.call(&"create_action", "Choose a branch")
	undo.call(&"add_do_method", _scan, &"toggle", branch)
	undo.call(&"add_undo_property", _scan, &"branches", _scan.branches.duplicate())
	undo.call(&"commit_action")


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		update_minimum_size()


func _draw() -> void:
	if _sheet == null:
		draw_string(get_theme_default_font(), Vector2(0.0, 24.0), WAITING, HORIZONTAL_ALIGNMENT_LEFT, size.x, 13)
		return
	draw_texture_rect(_sheet, Rect2(Vector2.ZERO, _sheet_size()), false)
	var cell := _cell_size()
	for place in _scan.branches.size():
		var branch := _scan.branches[place]
		var at := Vector2(branch % COLUMNS, branch / COLUMNS) * cell
		draw_rect(Rect2(at, cell).grow(-1.5), MARK, false, 3.0)


func _show_sheet() -> void:
	if not _scan.sheet_path.is_empty():
		var image := Image.load_from_file(_scan.sheet_path)
		_sheet = ImageTexture.create_from_image(image) if image else null
	update_minimum_size()
	queue_redraw()


func _sheet_size() -> Vector2:
	return Vector2(size.x, size.x * _sheet.get_height() / _sheet.get_width())


func _cell_size() -> Vector2:
	var columns := mini(COLUMNS, _scan.fills.size())
	return Vector2.ONE * size.x / maxi(columns, 1)
