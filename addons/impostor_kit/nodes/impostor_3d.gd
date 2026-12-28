@tool
@icon("../icons/impostor_3d.svg")
class_name Impostor3D
extends MeshInstance3D

## The photos of one model, in place of the model when it is far away. Put it next to the real one, with the same
## transform (inside its scene, for instance), and choose it in `real_model`.

## Where the photos are, and from how far they show.
@export var photos: ImpostorSet:
	set(value):
		if photos != null:
			photos.changed.disconnect(_refresh)
		photos = value
		if photos != null:
			photos.changed.connect(_refresh)
		notify_property_list_changed()
		_refresh()
## Which model of `photos`: the name of its file. Empty is the first one.
@export var model: String = "":
	set(value):
		model = value
		_refresh()
## The real model. It leaves where the photos come, pixel by pixel. Without one, there are only the photos.
@export var real_model: Node3D


func _ready() -> void:
	_refresh()


func _validate_property(property: Dictionary) -> void:
	match property["name"]:
		"model" when photos != null:
			property["hint"] = PROPERTY_HINT_ENUM_SUGGESTION
			property["hint_string"] = ",".join(photos.model_names())
		"mesh", "visibility_range_begin":
			# The set says these.
			property["usage"] = PROPERTY_USAGE_NONE


func _refresh() -> void:
	if not is_node_ready():
		return
	var number := photos.find_model(model) if photos != null and not model.is_empty() else 0
	if photos == null or photos.model_names().is_empty() or number < 0:
		mesh = null
		if number < 0:
			push_error(
				"ImpostorKit: there are no photos of `%s`, only of %s." % [model, ", ".join(photos.model_names())]
			)
		return
	mesh = photos.quad_of(number)
	var box := photos.box_of(number)
	visibility_range_begin = maxf(photos.from_m - photos.fade_m * 0.5 - box.end.length(), 0.0)
	if real_model != null and not Engine.is_editor_hint():
		photos.hide_far(real_model)
