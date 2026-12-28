extends Node3D

## A tree and a house next to their photos, and 4000 trees behind that are only photos. The camera goes from side to
## side: look at how the photos turn with it. Here they are taken when it starts, so there are no files to look at; in a
## game they are taken once, with the button of an ImpostorSet.

const TOYS := preload("toy_models.gd")
const HOW_MANY := 4000
## The field starts here, behind the models.
const CLEAR_M := 14.0
const FIELD_M := 260.0

@onready var _eye_pivot: Node3D = $EyePivot


func _ready() -> void:
	var models: Array[Node3D] = [TOYS.tree(1), TOYS.tree(2, Color(0.6, 0.62, 0.3)), TOYS.house()]
	var photos := ImpostorSet.new()
	photos.photo_px = Vector2i(192, 256)
	photos.from_m = 4.0
	photos.fade_m = 1.0
	if await photos.take_photos_of(models) != OK:
		return
	_put_side_by_side(photos, models[0], -9.0)
	_put_side_by_side(photos, models[2], 1.0)
	models[1].free()
	add_child(photos.make_field(_places(), _kinds()))


func _process(_delta: float) -> void:
	_eye_pivot.rotation.y = sin(Time.get_ticks_msec() * 0.0004) * 0.6


# The real one on the left, its photos on the right.
func _put_side_by_side(photos: ImpostorSet, real: Node3D, x: float) -> void:
	var impostor := Impostor3D.new()
	impostor.photos = photos
	impostor.model = real.name
	impostor.position.x = x + (7.5 if real.name == "House" else 4.5)
	add_child(impostor)
	real.position.x = x
	add_child(real)
	for each: Node3D in [real, impostor]:
		var label := Label3D.new()
		label.text = "model" if each == real else "photos"
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 96
		label.position = Vector3(0.0, 0.5, 3.0)
		each.add_child(label)


func _places() -> Array[Transform3D]:
	var luck := RandomNumberGenerator.new()
	luck.seed = 7
	var places: Array[Transform3D] = []
	for i in HOW_MANY:
		var at := Vector3(luck.randf_range(-FIELD_M, FIELD_M) * 0.5, 0.0, -CLEAR_M - luck.randf() * FIELD_M)
		var turn := Basis(Vector3.UP, luck.randf() * TAU).scaled(Vector3.ONE * luck.randf_range(0.8, 1.3))
		places.append(Transform3D(turn, at))
	return places


# Trees of both kinds: models 0 and 1 of the set.
func _kinds() -> PackedInt32Array:
	var kinds := PackedInt32Array()
	for i in HOW_MANY:
		kinds.append(i % 2)
	return kinds
