@tool
extends EditorPlugin

## StrokeKit in the editor: Stroke3D, Stroke2D and StrokeStyle are classes with their icons, and a stroke shows in the
## 3D and 2D views on its own, without the plugin. Its line is drawn with Godot's own tools for a Path3D or a Path2D.
## The plugin adds a row of buttons over a stroke's values: a line to start from (an arc, an S, a zigzag, a circle),
## as long as the one it had, with undo.

var _inspector: EditorInspectorPlugin


func _enter_tree() -> void:
	_inspector = ShapeButtons.new()
	(_inspector as ShapeButtons).plugin = self
	add_inspector_plugin(_inspector)


func _exit_tree() -> void:
	remove_inspector_plugin(_inspector)
	_inspector = null


## Gives `stroke` a line of that shape ("Arc", "S", "Zigzag" or "Circle"), as one action Ctrl+Z undoes.
func give_shape(stroke: Node, shape: String) -> void:
	var is_flat := stroke is Stroke2D
	var unit := 200.0 if is_flat else 1.0
	var old: Resource = stroke.get(&"curve")
	var line := StrokeLine.of_curve_2d(old as Curve2D) if is_flat else StrokeLine.of_curve_3d(old as Curve3D)
	var span := line.bounds().get_longest_axis_size() / unit
	var curve := shape_of(shape, span if span > 0.0 else 1.0)
	var undo := get_undo_redo()
	undo.create_action("%s line" % shape, UndoRedo.MERGE_DISABLE, stroke)
	undo.add_do_property(stroke, &"curve", StrokeShapes.flat(curve, unit) if is_flat else curve)
	undo.add_undo_property(stroke, &"curve", old)
	undo.commit_action()


static func shape_of(shape: String, span: float) -> Curve3D:
	match shape:
		"S":
			return StrokeShapes.ess(span)
		"Zigzag":
			return StrokeShapes.zigzag(span, span * 0.25)
		"Circle":
			return StrokeShapes.circle(span * 0.5)
	return StrokeShapes.arc(span)


## The row of buttons.
class ShapeButtons:
	extends EditorInspectorPlugin

	var plugin: EditorPlugin

	func _can_handle(object: Object) -> bool:
		return object is Stroke3D or object is Stroke2D

	func _parse_begin(object: Object) -> void:
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = "Line"
		row.add_child(label)
		for shape: String in ["Arc", "S", "Zigzag", "Circle"]:
			var button := Button.new()
			button.text = shape
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.tooltip_text = "Start from this line, and move its handles from there."
			button.pressed.connect(func() -> void: plugin.call(&"give_shape", object as Node, shape))
			row.add_child(button)
		add_custom_control(row)
