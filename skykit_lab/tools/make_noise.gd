extends SceneTree

## Writes SkyKit's noise textures (addons/sky_kit/textures/), the source of the shipped ones:
## - cloud_cover.png: the noise every cloud deck reads for where its clouds are
##   (shaders/sky_deck.gdshaderinc), one texture fetch instead of a fractal noise worked out per pixel.
##   512 x 512, grey, tiles both ways; 8 texels per cloud, so one tile is 64 clouds across.
## - cloud_noise.png: the volumetric clouds' 3D noise (SkyVolumetric.noise), 64 x 64 x 64 in 8 x 8
##   slices, tiling every way, imported as a Texture3D with mipmaps: r the billows (a Perlin noise
##   carved by a cellular one), g the cauliflower detail (cells), b the wisps (a curly Perlin noise).
## - blue_noise.png: 64 x 64 grey blue noise (void and cluster), to start each pixel's steps at a
##   different place without the clumps of white noise.
##
## The cover map: Round cells with ragged edges: a cellular noise (Worley, the round
## cumulus) mixed with a warped Perlin noise (the ragged edges and the long banks). Its values are
## spread evenly (each grey covers as much of the map as any other), so a cover of 0.4 is 40 % of
## the sky: the deck keeps what is over 1 - cover.
##   godot --headless --path skykit_lab --script res://tools/make_noise.gd [-- <preview.png>]
## Prints SKYKIT NOISE written. With a path, also writes a preview: the map thresholded at three covers.

const OUT := "res://addons/sky_kit/textures/cloud_cover.png"
const NOISE_OUT := "res://addons/sky_kit/textures/cloud_noise.png"
const BLUE_OUT := "res://addons/sky_kit/textures/blue_noise.png"
## The 3D noise's side, in texels, and its slices per row of the atlas.
const VOLUME := 64
const SLICES := 8
## The blue noise's side.
const BLUE := 64
const SIZE := 512
## Texels per cloud.
const CLOUD := 8.0


func _initialize() -> void:
	var image := cover_map()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var error := image.save_png(OUT)
	if error != OK:
		print("FAIL %s: %s" % [OUT, error_string(error)])
		quit(1)
		return
	for each: Array in [[NOISE_OUT, volume_atlas()], [BLUE_OUT, blue_noise()]]:
		error = (each[1] as Image).save_png(each[0])
		if error != OK:
			print("FAIL %s: %s" % [each[0], error_string(error)])
			quit(1)
			return
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		preview(image).save_png(args[0])
	print("SKYKIT NOISE written")
	quit()


## The map: 0.45 of a warped Perlin fractal and 0.55 of an inverted, warped cellular one, spread evenly over
## 0..1 (by rank).
func cover_map() -> Image:
	var banks := FastNoiseLite.new()
	banks.seed = 7
	banks.noise_type = FastNoiseLite.TYPE_PERLIN
	banks.frequency = 1.0 / (CLOUD * 2.0)
	banks.fractal_type = FastNoiseLite.FRACTAL_FBM
	banks.fractal_octaves = 4
	banks.fractal_gain = 0.45
	banks.domain_warp_enabled = true
	banks.domain_warp_type = FastNoiseLite.DOMAIN_WARP_SIMPLEX
	banks.domain_warp_amplitude = CLOUD * 1.5
	banks.domain_warp_frequency = 1.0 / (CLOUD * 4.0)
	var cells := FastNoiseLite.new()
	cells.seed = 11
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.frequency = 1.0 / CLOUD
	cells.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	cells.cellular_jitter = 0.85
	cells.fractal_type = FastNoiseLite.FRACTAL_NONE
	cells.domain_warp_enabled = true
	cells.domain_warp_type = FastNoiseLite.DOMAIN_WARP_SIMPLEX
	cells.domain_warp_amplitude = CLOUD * 0.6
	cells.domain_warp_frequency = 1.0 / (CLOUD * 1.5)
	var a := banks.get_seamless_image(SIZE, SIZE, false, false, 0.15, true).get_data()
	var b := cells.get_seamless_image(SIZE, SIZE, true, false, 0.15, true).get_data()
	var mixed := PackedFloat32Array()
	mixed.resize(SIZE * SIZE)
	for i in SIZE * SIZE:
		mixed[i] = 0.45 * a[i] + 0.55 * b[i]
	var ranked := mixed.duplicate()
	ranked.sort()
	var bytes := PackedByteArray()
	bytes.resize(SIZE * SIZE)
	var last := float(SIZE * SIZE - 1)
	for i in SIZE * SIZE:
		bytes[i] = clampi(roundi(ranked.bsearch(mixed[i]) / last * 255.0), 0, 255)
	return Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_L8, bytes)


## The map thresholded as sky_deck.gdshaderinc does (soft edges), at covers 0.25, 0.45 and 0.7, side by
## side.
func preview(image: Image) -> Image:
	var out := Image.create_empty(SIZE * 3, SIZE, false, Image.FORMAT_L8)
	for k in 3:
		var cover: float = [0.25, 0.45, 0.7][k]
		var edge := 1.0 - cover
		for y in SIZE:
			for x in SIZE:
				var n := image.get_pixel(x, y).r
				out.set_pixel(k * SIZE + x, y, Color.WHITE * smoothstep(edge - 0.06, edge + 0.06, n))
	return out


## The 3D noise as an atlas of its slices (SLICES per row): r billows, g cells, b wisps, each spread
## over 0..1.
func volume_atlas() -> Image:
	var perlin := FastNoiseLite.new()
	perlin.seed = 3
	perlin.noise_type = FastNoiseLite.TYPE_PERLIN
	perlin.frequency = 4.0 / VOLUME
	perlin.fractal_type = FastNoiseLite.FRACTAL_FBM
	perlin.fractal_octaves = 3
	var big_cells := FastNoiseLite.new()
	big_cells.seed = 5
	big_cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	big_cells.frequency = 4.0 / VOLUME
	big_cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	big_cells.fractal_type = FastNoiseLite.FRACTAL_FBM
	big_cells.fractal_octaves = 2
	big_cells.fractal_gain = 0.4
	var cells := FastNoiseLite.new()
	cells.seed = 9
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.frequency = 8.0 / VOLUME
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	cells.fractal_type = FastNoiseLite.FRACTAL_FBM
	cells.fractal_octaves = 3
	cells.fractal_gain = 0.5
	var wisps := FastNoiseLite.new()
	wisps.seed = 13
	wisps.noise_type = FastNoiseLite.TYPE_PERLIN
	wisps.frequency = 6.0 / VOLUME
	wisps.fractal_type = FastNoiseLite.FRACTAL_FBM
	wisps.fractal_octaves = 4
	wisps.domain_warp_enabled = true
	wisps.domain_warp_type = FastNoiseLite.DOMAIN_WARP_SIMPLEX
	wisps.domain_warp_amplitude = 6.0
	wisps.domain_warp_frequency = 3.0 / VOLUME
	var p := _slices(perlin, false)
	var w := _slices(big_cells, false)
	var c := _slices(cells, true)
	var k := _slices(wisps, false)
	var count := VOLUME * VOLUME * VOLUME
	var billows := PackedFloat32Array()
	billows.resize(count)
	for i in count:
		# Perlin-Worley (Schneider 2015): the cells, round and bright in their centres, with the Perlin
		# noise in the creases between them: billows.
		var cell := 1.0 - w[i] / 255.0
		billows[i] = cell + p[i] / 255.0 * (1.0 - cell)
	var r := _spread(billows)
	var g := _spread(_floats(c))
	var b := _spread(_floats(k))
	var side := VOLUME * SLICES
	var rows := VOLUME / SLICES
	var bytes := PackedByteArray()
	bytes.resize(side * VOLUME * rows * 3)
	for z in VOLUME:
		var ox := (z % SLICES) * VOLUME
		var oy := (z / SLICES) * VOLUME
		for y in VOLUME:
			for x in VOLUME:
				var i := (z * VOLUME + y) * VOLUME + x
				var o := ((oy + y) * side + ox + x) * 3
				bytes[o] = r[i]
				bytes[o + 1] = g[i]
				bytes[o + 2] = b[i]
	return Image.create_from_data(side, VOLUME * rows, false, Image.FORMAT_RGB8, bytes)


## Blue noise by void and cluster (Ulichney 1993): every rank in turn goes to the emptiest spot
## (the lowest energy, a Gaussian around each spot already taken, wrapping around), so the spots of
## any range of values are spread evenly, without clumps.
func blue_noise() -> Image:
	var count := BLUE * BLUE
	var radius := 4
	var kernel := PackedFloat32Array()
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			kernel.append(exp(-float(dx * dx + dy * dy) / (2.0 * 1.9 * 1.9)))
	var energy := PackedFloat32Array()
	energy.resize(count)
	var rank := PackedInt32Array()
	rank.resize(count)
	rank.fill(-1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for n in count:
		var best := -1
		if n == 0:
			best = rng.randi_range(0, count - 1)
		else:
			var lowest := INF
			for i in count:
				if rank[i] < 0 and energy[i] < lowest:
					lowest = energy[i]
					best = i
		rank[best] = n
		var bx := best % BLUE
		var by := best / BLUE
		var j := 0
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				energy[posmod(by + dy, BLUE) * BLUE + posmod(bx + dx, BLUE)] += kernel[j]
				j += 1
	var bytes := PackedByteArray()
	bytes.resize(count)
	for i in count:
		bytes[i] = int(float(rank[i]) / count * 256.0)
	return Image.create_from_data(BLUE, BLUE, false, Image.FORMAT_L8, bytes)


# The noise's slices, one byte per texel, x fastest, then y, then z.
func _slices(noise: FastNoiseLite, invert: bool) -> PackedByteArray:
	var out := PackedByteArray()
	for image: Image in noise.get_seamless_image_3d(VOLUME, VOLUME, VOLUME, invert, 0.15, true):
		image.convert(Image.FORMAT_L8)
		out.append_array(image.get_data())
	return out


func _floats(bytes: PackedByteArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(bytes.size())
	for i in bytes.size():
		out[i] = bytes[i] / 255.0
	return out


# The values spread evenly over 0..255 by rank.
func _spread(values: PackedFloat32Array) -> PackedByteArray:
	var ranked := values.duplicate()
	ranked.sort()
	var last := float(values.size() - 1)
	var out := PackedByteArray()
	out.resize(values.size())
	for i in values.size():
		out[i] = clampi(roundi(ranked.bsearch(values[i]) / last * 255.0), 0, 255)
	return out
