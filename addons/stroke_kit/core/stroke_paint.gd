extends RefCounted
## What a stroke is drawn with: the grid every stroke shares and a material of its own. The nodes write the style, the
## line, the beat and the camera in it. Not for the game: use Stroke3D and Stroke2D.

const NOISE := preload("res://addons/stroke_kit/textures/stroke_noise.png")
const CANVAS := preload("res://addons/stroke_kit/shaders/stroke_canvas.gdshader")
const CANVAS_AIR := preload("res://addons/stroke_kit/shaders/stroke_canvas_air.gdshader")
const WORLD := preload("res://addons/stroke_kit/shaders/stroke_world.gdshader")
const WORLD_AIR := preload("res://addons/stroke_kit/shaders/stroke_world_air.gdshader")
## Tiles to a side (STROKE_TILES in stroke.gdshaderinc).
const TILES := 16
## Nearer than this to the eye (metres), the line is cut (STROKE_NEAR there).
const NEAR := 0.05

static var _grid: ArrayMesh

var material := ShaderMaterial.new()

var _in_world: bool


func _init(in_world := false) -> void:
	_in_world = in_world
	material.set_shader_parameter(&"noise", NOISE)


## The grid: a square from 0 to 1 cut in tiles that share no corner. Each vertex knows the middle of its tile (UV).
static func grid() -> ArrayMesh:
	if _grid != null:
		return _grid
	var places := PackedVector3Array()
	var middles := PackedVector2Array()
	var order := PackedInt32Array()
	for y in TILES:
		for x in TILES:
			var first := places.size()
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				places.append(Vector3(x + corner.x, y + corner.y, 0.0) / TILES)
				middles.append(Vector2(x + 0.5, y + 0.5) / TILES)
			for i: int in [0, 1, 2, 0, 2, 3]:
				order.append(first + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_TEX_UV] = middles
	arrays[Mesh.ARRAY_INDEX] = order
	_grid = ArrayMesh.new()
	_grid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _grid


## Every value of `style`, and the shader it needs: the one that reads the picture only if it bends it.
func write_style(style: StrokeStyle, pattern: int) -> void:
	# In Compatibility the world's stroke bends nothing (stroke_world_body.gdshaderinc).
	var air := style.bends() and not (_in_world and is_compatibility())
	var shader := (WORLD_AIR if air else WORLD) if _in_world else (CANVAS_AIR if air else CANVAS)
	if material.shader != shader:
		material.shader = shader
	var values := style.uniforms()
	for key in values:
		write(key, values[key])
	write(&"pattern", float(pattern))


## The line, in the world's places: every view puts it on its own screen.
func write_line(line: StrokeLine, width: float) -> void:
	var points := PackedVector4Array()
	for i in line.places.size():
		var place := line.places[i]
		points.append(Vector4(place.x, place.y, place.z, line.far[i] / width))
	write(&"width", width)
	_write_points(points)
	_write_length(line, width)


## The line in a 2D scene, in the canvas' own places. Returns what it covers with `around` more to each side.
func write_flat(line: StrokeLine, width: float, wave: Vector4, around: float) -> Rect2:
	var points := PackedVector4Array()
	for i in line.places.size():
		points.append(Vector4(line.places[i].x, line.places[i].y, width, line.far[i] / width))
	var box := _box_of(points, around, wave)
	_write_points(points)
	_write_length(line, width)
	write(&"wave", wave)
	write(&"box", Vector4(box.position.x, box.position.y, box.end.x, box.end.y))
	return box


## The line as `camera` sees it in `viewport`, in heights of the screen from its middle, y down.
func write_seen(line: StrokeLine, width: float, wave: Vector4, around: float, camera: Camera3D) -> void:
	var viewport := camera.get_viewport()
	var size := viewport.get_visible_rect().size
	var aspect := size.x / size.y
	# As it is drawn: between two physics ticks, with physics interpolation.
	var eye := camera.get_global_transform_interpolated().orthonormalized()
	eye.origin += eye.basis.x * camera.h_offset + eye.basis.y * camera.v_offset
	var lens := camera.get_camera_projection()
	var points := seen(eye.affine_inverse() * line.places, line.far, width, lens, aspect)
	var from := eye.affine_inverse() * Vector3(wave.x, wave.y, wave.z)
	var middle := on_paper(from, width, lens, aspect) if from.z < -NEAR else Vector3.ZERO
	var seen_wave := Vector4(middle.x, middle.y, middle.z, wave.w)
	var screen := Rect2(-aspect * 0.5, -0.5, aspect, 1.0)
	var box := _box_of(points, around, seen_wave).intersection(screen)
	_write_points(points)
	_write_length(line, width)
	write(&"wave", seen_wave)
	write(&"box", Vector4(box.position.x, box.position.y, box.end.x, box.end.y))
	write(&"linear_screen", is_linear(viewport))


## `wave_now` 0: there is none.
func write_run(run: StrokeRun, strength: float) -> void:
	write(&"head", run.head)
	write(&"closed", run.closed)
	write(&"air", run.air)
	write(&"time", fmod(run.clock, 1000.0))
	write(&"strength", strength)
	write(&"wave_now", run.wave_now())


## Only what changed: writing the same again would keep the editor drawing.
func write(key: StringName, value: Variant) -> void:
	if material.get_shader_parameter(key) != value:
		material.set_shader_parameter(key, value)


## The places of a line in front of the eye (-Z is ahead), on the paper: x, y, how big a width is there, and how far
## along. It is cut at the eye, and a place with size 0 parts what is left on each side.
static func seen(
	places: PackedVector3Array, far: PackedFloat32Array, width: float, lens: Projection, aspect: float
) -> PackedVector4Array:
	var out := PackedVector4Array()
	for i in places.size():
		var place := places[i]
		var is_ahead := place.z < -NEAR
		if i > 0 and is_ahead != (places[i - 1].z < -NEAR):
			var share := inverse_lerp(places[i - 1].z, place.z, -NEAR)
			var at := on_paper(places[i - 1].lerp(place, share), width, lens, aspect)
			if is_ahead and not out.is_empty():
				out.append(Vector4.ZERO)
			out.append(Vector4(at.x, at.y, at.z, lerpf(far[i - 1], far[i], share) / width))
		if is_ahead:
			var at := on_paper(place, width, lens, aspect)
			out.append(Vector4(at.x, at.y, at.z, far[i] / width))
	return out.slice(0, StrokeLine.MOST)


## Where a place in front of the eye is on the paper, and how big a width is there.
static func on_paper(place: Vector3, width: float, lens: Projection, aspect: float) -> Vector3:
	var clip := lens * Vector4(place.x, place.y, place.z, 1.0)
	return Vector3(clip.x * aspect, -clip.y, width * lens.y.y) * 0.5 / clip.w


static func is_compatibility() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


## Whether `viewport` keeps its 2D in linear light: HDR 2D on, in Forward+ or Mobile.
static func is_linear(viewport: Viewport) -> bool:
	return viewport != null and viewport.use_hdr_2d and not is_compatibility()


func _write_points(points: PackedVector4Array) -> void:
	write(&"line_count", points.size())
	points.resize(StrokeLine.MOST)
	write(&"line", points)


func _write_length(line: StrokeLine, width: float) -> void:
	write(&"begins", line.far[0] / width)
	write(&"total", maxf(line.length() / width, 0.0001))
	write(&"loops", line.loops)


# What a line covers on the paper with `around` widths to each side, and its wave (x, y, size, radius) if it has one.
static func _box_of(points: PackedVector4Array, around: float, wave: Vector4) -> Rect2:
	var low := Vector2.INF
	var high := -Vector2.INF
	for point in points:
		if point.z > 0.0:
			var side := Vector2.ONE * around * point.z
			low = low.min(Vector2(point.x, point.y) - side)
			high = high.max(Vector2(point.x, point.y) + side)
	if wave.z > 0.0 and wave.w > 0.0:
		# The radius and the crest (stroke_crest in stroke.gdshaderinc).
		var side := Vector2.ONE * (wave.w * 1.27 + 0.7) * wave.z
		low = low.min(Vector2(wave.x, wave.y) - side)
		high = high.max(Vector2(wave.x, wave.y) + side)
	return Rect2(low, high - low) if low.is_finite() else Rect2()
