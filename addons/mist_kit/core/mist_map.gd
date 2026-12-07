@tool
@icon("res://addons/mist_kit/icons/mist_map.svg")
class_name MistMap
extends Resource
## Where the mist can lie, over an area of the ground: a grey image, white where the mist lies as
## thick as the field says, black where there is none. A MistField3D reads it ([member
## MistField3D.mask]); paint it in the 3D view with the field selected (MistKit's brush), or make it
## from an image of your own ([method grey_of]). Outside its area the field's
## [member MistField3D.mask_outside] counts.

## The area it covers, in the field's space: x and z from its corner, metres.
@export var area := Rect2(-12.0, -12.0, 24.0, 24.0):
	set(value):
		area = Rect2(value.position, value.size.max(Vector2(0.1, 0.1)))
		emit_changed()
## The image (one channel, L8): where the mist can lie.
@export var image: Image:
	set(value):
		image = value
		_texture = null
		emit_changed()

var _texture: ImageTexture
# The image changed since the texture last took it: the texture takes it once at the end of the
# frame (a stroke paints many dabs a frame), or at once when asked for.
var _stale := false


## A new map over `over` (the field's space, x and z), a texel every `metres` (at most 2048 across),
## every texel `level` (0 to 1). With no area (as when it is loaded from a file) it has no image yet.
func _init(over := Rect2(), metres := 0.25, level := 1.0) -> void:
	if not over.has_area():
		return
	var texels := Vector2i((over.size / maxf(metres, 0.01)).ceil()).clamp(Vector2i(2, 2), Vector2i(2048, 2048))
	var made := Image.create_empty(texels.x, texels.y, false, Image.FORMAT_L8)
	made.fill(Color(level, level, level))
	area = over
	image = made


## A copy of `source` as a mask's image: its grey, one channel, uncompressed. Set it
## as the [member image] of a map to make the map from a picture.
static func grey_of(source: Image) -> Image:
	var made := source.duplicate() as Image
	if made.is_compressed():
		made.decompress()
	made.clear_mipmaps()
	made.convert(Image.FORMAT_L8)
	return made


## The image as a texture for the field's shader (the same one each call; painting updates it).
func texture() -> ImageTexture:
	if image == null:
		return null
	if _texture == null:
		_texture = ImageTexture.create_from_image(image)
		_stale = false
	elif _stale:
		_upload()
	return _texture


## How much mist can lie at `at` (the field's space, x and z), 0 to 1, between its four nearest
## texels; `outside` off the area.
func value_at(at: Vector2, outside := 1.0) -> float:
	if image == null or not area.has_point(at):
		return outside
	var texels := Vector2(image.get_size())
	var p := ((at - area.position) / area.size * texels - Vector2(0.5, 0.5)).clamp(Vector2.ZERO, texels - Vector2.ONE)
	# An image a texel wide (or high) reads that texel on both sides.
	var x0 := clampi(int(p.x), 0, maxi(image.get_width() - 2, 0))
	var y0 := clampi(int(p.y), 0, maxi(image.get_height() - 2, 0))
	var x1 := mini(x0 + 1, image.get_width() - 1)
	var y1 := mini(y0 + 1, image.get_height() - 1)
	var f := (p - Vector2(x0, y0)).clamp(Vector2.ZERO, Vector2.ONE)
	var low := lerpf(image.get_pixel(x0, y0).r, image.get_pixel(x1, y0).r, f.x)
	var high := lerpf(image.get_pixel(x0, y1).r, image.get_pixel(x1, y1).r, f.x)
	return lerpf(low, high, f.y)


## Paints a round dab at `at` (the field's space, x and z), `radius` metres: toward white, or toward
## black when `erase`, by `strength` (0 to 1) in the middle, fading over the outer `falloff` share of
## the radius. Returns the texels it changed (empty when none).
func paint(at: Vector2, radius: float, strength: float, erase := false, falloff := 0.5) -> Rect2i:
	if image == null:
		return Rect2i()
	var texels := Vector2(image.get_size())
	var per_metre := texels / area.size
	var middle := (at - area.position) * per_metre
	var reach := radius * per_metre
	var box := Rect2i(Vector2i((middle - reach).floor()), Vector2i((reach * 2.0).ceil()) + Vector2i.ONE)
	box = box.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if not box.has_area():
		return Rect2i()
	var target := 0.0 if erase else 1.0
	var soft := clampf(falloff, 0.001, 1.0)
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var away := ((Vector2(x, y) + Vector2(0.5, 0.5) - middle) / per_metre).length() / maxf(radius, 0.001)
			if away >= 1.0:
				continue
			var weight := clampf((1.0 - away) / soft, 0.0, 1.0) * clampf(strength, 0.0, 1.0)
			var old := image.get_pixel(x, y).r
			var value := lerpf(old, target, weight)
			image.set_pixel(x, y, Color(value, value, value))
	_refresh()
	return box


## Every texel to `value` (0 to 1).
func fill(value: float) -> void:
	if image == null:
		return
	image.fill(Color(value, value, value))
	_refresh()


## A copy of the texels in `rect` (for the editor's history); null with no image.
func region(rect: Rect2i) -> Image:
	if image == null:
		return null
	return image.get_region(rect)


## Puts `part` back at `at` (the editor's history: undo and redo a stroke).
func put(part: Image, at: Vector2i) -> void:
	if image == null or part == null:
		return
	image.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), at)
	_refresh()


func _refresh() -> void:
	if _texture != null and not _stale:
		_stale = true
		_upload.call_deferred()
	emit_changed()


func _upload() -> void:
	if _stale and _texture != null and image != null:
		_texture.update(image)
	_stale = false
