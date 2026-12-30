class_name FlameFluid
extends RefCounted
## A fire that is a small fluid: heat that is born where something burns, rises, turns with the air and cools. This one
## keeps its time, and draws its steps in two textures that take turns. Flames3D and Flames2D have one each (`fluid`);
## use it by hand to burn something of your own shader with `texture()`.

## Nothing of it is left.
signal went_out

## What burns: a straight line, a ring, a drawing, or the shape of some bodies.
enum Shape { LINE, RING, IMAGE, BODIES }
## Which way the fire goes over it as `lit` rises: the way of its shape (a ring clockwise from the top, a line from left
## to right, a drawing and a body from the bottom up), one of them, or what the green of the drawing says.
enum Catches { BY_SHAPE, AROUND, LEFT_TO_RIGHT, BOTTOM_UP, FROM_IMAGE }

const STEP := preload("res://addons/fire_kit/shaders/fire_step.gdshader")
const NOISE := preload("res://addons/fire_kit/textures/fire_noise.png")
## How long it is still drawn after it stops burning, in seconds: by then the last flame is gone.
const LASTS_S := 2.0
# A longer step tears the flames.
const LONGEST_S := 0.034
# After so many seconds every noise of the shaders is where it began: each one goes a whole number of hundredths of its
# texture a second. Without this, hours of fire would run out of decimals.
const ROUND_S := 100.0

## How much it burns: 0 nothing.
var strength := 1.0
## Whether it burns at all.
var burning := true
## How many steps a second, at most one a frame.
var hz := 60.0

var _style: FlameStyle
var _left := 0.0
var _owed := 0.0
# Its own seconds, as fast as the style says.
var _time := 0.0
var _flare := 0.0
var _flare_much := 0.0
var _flare_s := 1.0
var _views: Array[SubViewport] = []
var _steps: Array[ShaderMaterial] = []
var _looks: Array[ShaderMaterial] = []
var _next := 0
var _drawn := 0
var _eight_bits := -1


## How much it burns now, the flare too.
func heat() -> float:
	return strength * (1.0 + _flare_much * _flare) if burning else 0.0


## Whether there is still something to see.
func is_alive() -> bool:
	return heat() > 0.0 or _left > 0.0


## It burns `much` times more, all of it at once, and calms down in `seconds`.
func flare(much := 1.0, seconds := 0.6) -> void:
	_flare = 1.0
	_flare_much = much
	_flare_s = maxf(seconds, 0.01)


## How much light it gives now, trembling: 1 is a steady fire at its `strength`.
func glow() -> float:
	var trembles := _style.flicker if _style != null else 0.0
	var wave := sin(_time * 11.0) * sin(_time * 6.7) * 0.7 + sin(_time * 23.0) * 0.3
	return heat() * (1.0 - trembles * 0.5 + trembles * 0.5 * wave)


## Lets `delta` seconds go by. Returns the seconds of the step to draw now, or 0 if it is not time yet.
func advance(delta: float) -> float:
	_flare = maxf(_flare - delta / _flare_s, 0.0)
	if heat() > 0.0:
		_left = LASTS_S
	elif _left > 0.0:
		_left -= delta
		if _left <= 0.0:
			_left = 0.0
			_drawn = 0
			went_out.emit()
	if not is_alive():
		return 0.0
	_owed += delta
	# A frame that comes a little early still draws.
	if _owed < 0.75 / maxf(hz, 1.0):
		return 0.0
	var seconds := minf(_owed, LONGEST_S) * (_style.speed if _style != null else 1.0)
	_owed = 0.0
	_time = fmod(_time + seconds, ROUND_S)
	return minf(seconds, LONGEST_S)


## The newest step: its red is the heat, from 0 to 1. Null until it is drawn.
func texture() -> Texture2D:
	return null if _views.is_empty() else _views[1 - _next].get_texture()


func is_built() -> bool:
	return not _views.is_empty()


## Makes its textures as children of `parent`, of `pixels`, and shows it in the material `look`.
func build(parent: Node, pixels: Vector2i, look: ShaderMaterial) -> void:
	for i in 2:
		var step := ShaderMaterial.new()
		step.shader = STEP
		var view := SubViewport.new()
		view.name = "Fire%d" % i
		view.disable_3d = true
		view.use_hdr_2d = true
		view.size = pixels
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var paper := ColorRect.new()
		paper.material = step
		paper.set_anchors_preset(Control.PRESET_FULL_RECT)
		view.add_child(paper)
		parent.add_child(view, false, Node.INTERNAL_MODE_BACK)
		_views.append(view)
		_steps.append(step)
	_looks = [look]
	_drawn = 0
	_eight_bits = -1
	write(&"noise", NOISE)


func unbuild() -> void:
	for view in _views:
		view.queue_free()
	_views.clear()
	_steps.clear()
	_looks.clear()


## The size of its textures: what burned is lost when it changes.
func resize(pixels: Vector2i) -> void:
	for view in _views:
		if view.size != pixels:
			view.size = pixels
			_drawn = 0


## Gives a value to the steps and to the look.
func write(key: StringName, value: Variant) -> void:
	for material in _steps + _looks:
		material.set_shader_parameter(key, value)


func write_style(style: FlameStyle) -> void:
	_style = style
	if style == null:
		return
	for key: StringName in [&"fuel", &"steady", &"sway", &"tip"]:
		for step in _steps:
			step.set_shader_parameter(key, style.get(key))
	for key: StringName in [&"energy", &"frays", &"halo", &"halo_color", &"ember", &"ember_width"]:
		for look in _looks:
			look.set_shader_parameter(key, style.get(key))
	for look in _looks:
		look.set_shader_parameter(&"bands", float(style.bands))
		look.set_shader_parameter(&"colors", style.ramp())
	write(&"uneven", style.uneven)


## Draws a step of `seconds`. `shift` is how far its window went since the last one, in its own size, and `wind` is in
## flame heights a second. Both with y down.
func step(seconds: float, shift := Vector2.ZERO, wind := Vector2.ZERO) -> void:
	if _views.is_empty():
		return
	if _eight_bits < 0 and _drawn == 3:
		# Once, after the first ones drew: 8 bits a channel need the rounding spread, and half floats do not.
		var image := _views[1 - _next].get_texture().get_image()
		_eight_bits = 1 if image != null and image.get_format() in [Image.FORMAT_RGBA8, Image.FORMAT_RGB8] else 0
	var material := _steps[_next]
	material.set_shader_parameter(&"before", _views[1 - _next].get_texture())
	material.set_shader_parameter(&"is_first", _drawn == 0)
	material.set_shader_parameter(&"dither", 1.0 if _eight_bits == 1 else 0.0)
	material.set_shader_parameter(&"frame", float(_drawn % 251))
	material.set_shader_parameter(&"dt", seconds)
	material.set_shader_parameter(&"shift", shift)
	material.set_shader_parameter(&"wind", wind)
	write(&"time", _time)
	write(&"strength", heat())
	_views[_next].render_target_update_mode = SubViewport.UPDATE_ONCE
	for look in _looks:
		look.set_shader_parameter(&"fire", _views[_next].get_texture())
	_next = 1 - _next
	_drawn += 1


## The shape that burns, in flame heights: `window` is what the textures show and `where` the box of the shape.
func write_shape(shape: Shape, window: Rect2, where: Rect2, thickness: float, catches: Catches) -> void:
	write(&"shape", shape)
	write(&"window", Vector4(window.position.x, window.position.y, window.size.x, window.size.y))
	write(&"shape_at", where.get_center())
	write(&"shape_size", where.size)
	write(&"thickness", thickness)
	write(&"catches", way_of(shape, catches))


## A drawing: it burns where it is opaque, or, if nothing in it is transparent, where it is light.
func write_image(image: Texture2D) -> void:
	write(&"image", image)
	write(&"image_order", image)
	write(&"image_is_alpha", is_cut_out(image))


static func way_of(shape: Shape, catches: Catches) -> Catches:
	if catches != Catches.BY_SHAPE:
		return catches
	match shape:
		Shape.LINE:
			return Catches.LEFT_TO_RIGHT
		Shape.RING:
			return Catches.AROUND
	return Catches.BOTTOM_UP


## Whether a drawing has something transparent. One that is drawn as the game runs is taken as if it had.
static func is_cut_out(image: Texture2D) -> bool:
	if image == null or image is ViewportTexture:
		return true
	var pixels := image.get_image()
	if pixels == null:
		return true
	if pixels.is_compressed():
		pixels.decompress()
	return pixels.detect_alpha() != Image.ALPHA_NONE


## How many pixels its textures have: `longest` along the longer side of `window`.
static func pixels_of(window: Vector2, longest: int) -> Vector2i:
	var most := maxf(maxf(window.x, window.y), 0.0001)
	var pixels := Vector2i((window / most * longest).round())
	# In eights: a window that grows a little keeps its textures, and its fire.
	return Vector2i(maxi(pixels.x + 7 - (pixels.x + 7) % 8, 16), maxi(pixels.y + 7 - (pixels.y + 7) % 8, 16))
