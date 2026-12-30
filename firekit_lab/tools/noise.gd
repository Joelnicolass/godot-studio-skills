extends SceneTree

## FireKit's noise, in fire_kit/textures/fire_noise.png: seamless, with four sizes of detail.
##   godot --headless --path firekit_lab --script res://tools/noise.gd

const OUT := "res://addons/fire_kit/textures/fire_noise.png"
const SIZE := 256


func _initialize() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.024
	noise.fractal_octaves = 4
	var image := noise.get_seamless_image(SIZE, SIZE, false, false, 0.2)
	print("noise ", error_string(image.save_png(ProjectSettings.globalize_path(OUT))))
	quit()
