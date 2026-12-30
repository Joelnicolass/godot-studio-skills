extends SceneTree
## StrokeKit's noise, in stroke_kit/textures/stroke_noise.png: red with detail, green without. Both seamless, and
## spread so that every value from 0 to 1 is as common as any other.
##   godot --headless --path strokekit_lab --script res://tools/noise.gd

const OUT := "res://addons/stroke_kit/textures/stroke_noise.png"
const SIZE := 256


func _initialize() -> void:
	var detailed := _channel(7, 0.03, 5)
	var smooth := _channel(23, 0.02, 1)
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			image.set_pixel(x, y, Color(detailed[y * SIZE + x], smooth[y * SIZE + x], 0.0))
	print("noise ", error_string(image.save_png(ProjectSettings.globalize_path(OUT))))
	quit()


func _channel(from_seed: int, frequency: float, octaves: int) -> PackedFloat32Array:
	var noise := FastNoiseLite.new()
	noise.seed = from_seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	var image := noise.get_seamless_image(SIZE, SIZE, false, false, 0.25)
	var order: Array[Vector2] = []
	for y in SIZE:
		for x in SIZE:
			order.append(Vector2(image.get_pixel(x, y).r, y * SIZE + x))
	order.sort()
	var spread := PackedFloat32Array()
	spread.resize(order.size())
	for i in order.size():
		spread[int(order[i].y)] = i / float(order.size() - 1)
	return spread
