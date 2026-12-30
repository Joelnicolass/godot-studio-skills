extends RefCounted
## The pictures that filter_check.gd puts in front of its camera.


static func patches(size: Vector2i) -> Image:
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var band := y * 6 / size.y
			var t := float(x) / size.x
			var color := Color.from_hsv(band / 6.0, 0.7, 0.2 + 0.8 * t) if band < 5 else Color(t, t, t)
			image.set_pixel(x, y, color)
	return image


static func stripes() -> Image:
	var image := Image.create_empty(64, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 64:
			image.set_pixel(x, y, Color.from_hsv(x / 64.0, 0.6, 0.3 + 0.04 * y))
	return image


## Squares of two greys, as wide as a few pixels of the screen.
static func squares() -> StandardMaterial3D:
	var image := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			image.set_pixel(x, y, Color(0.7, 0.7, 0.7) if (x + y) % 2 == 0 else Color(0.3, 0.3, 0.3))
	var squares := StandardMaterial3D.new()
	squares.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	squares.albedo_texture = ImageTexture.create_from_image(image)
	squares.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return squares
