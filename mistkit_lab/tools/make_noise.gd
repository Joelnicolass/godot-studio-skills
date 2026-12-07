extends SceneTree

## Makes MistKit's wisp noise, addons/mist_kit/textures/mist_noise.png: 128 × 128, tiling, r a broad
## noise and g a finer one (the draw shader reads g at another scale). Fixed seeds: running it again
## gives the same file. Usage (from the repo root):
##   godot --headless --path mistkit_lab --script res://tools/make_noise.gd

const OUT := "res://addons/mist_kit/textures/mist_noise.png"
const SIZE := 128


func _initialize() -> void:
	var broad := _noise(11, 3.0 / SIZE, 4)
	var fine := _noise(29, 6.0 / SIZE, 3)
	var a := broad.get_seamless_image(SIZE, SIZE, false, false, 0.25, true)
	var b := fine.get_seamless_image(SIZE, SIZE, false, false, 0.25, true)
	var out := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			out.set_pixel(x, y, Color(a.get_pixel(x, y).r, b.get_pixel(x, y).r, 0.0))
	var error := out.save_png(OUT)
	print("MIST NOISE %s (%s)" % [OUT, error_string(error)])
	quit(0 if error == OK else 1)


func _noise(seed_value: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = seed_value
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	return noise
