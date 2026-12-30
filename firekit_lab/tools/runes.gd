extends SceneTree

## The ring of runes of the example, in fire_kit/examples/minimal/runes.png: red is how much stroke there is (a half is
## its edge), green when the fire gets there, clockwise from the top, each rune stroke by stroke.
##   godot --headless --path firekit_lab --script res://tools/runes.gd

const OUT := "res://addons/fire_kit/examples/minimal/runes.png"
const SIDE := 512
const RUNES := 14
const RADIUS := 200.0
const TALL := 74.0
const THICK := 8.0
# From the edge of a stroke to where the red ends, in pixels.
const REACH := 6.0
# Lines of a rune, in its own box: x from -0.5 to 0.5 and y from 0 (its foot) to 1.
const SHAPES: Array[Array] = [
	[[0, 0, 0, 1], [0, 1, 0.4, 0.7], [0, 0.7, 0.4, 0.4]],
	[[-0.3, 0, -0.3, 1], [-0.3, 1, 0.3, 0.6], [0.3, 0.6, 0.3, 0]],
	[[0, 0, 0, 1], [0, 0.55, -0.4, 1], [0, 0.55, 0.4, 1]],
	[[-0.35, 0, 0.35, 1], [0.35, 0, -0.35, 1]],
	[[-0.3, 0, -0.3, 1], [-0.3, 0.7, 0.3, 0.3], [0.3, 0, 0.3, 1]],
	[[0.3, 1, -0.25, 0.65], [-0.25, 0.65, 0.25, 0.35], [0.25, 0.35, -0.3, 0]],
	[[0, 0, 0, 1], [-0.35, 0.65, 0, 1], [0, 1, 0.35, 0.65]],
	[[-0.3, 0, 0, 0.5], [0, 0.5, 0.3, 0], [-0.3, 1, 0, 0.5], [0, 0.5, 0.3, 1], [-0.3, 0, -0.3, 1]],
	[[0, 0, 0, 1], [0, 0.8, 0.35, 0.55], [0.35, 0.55, 0, 0.3]],
]


func _initialize() -> void:
	var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGB8)
	var middle := Vector2.ONE * SIDE * 0.5
	for i in RUNES:
		var shape: Array = SHAPES[(i * 4 + i / 9) % SHAPES.size()]
		var drawn := 0.0
		var whole := 0.0
		for line: Array in shape:
			whole += Vector2(line[2] - line[0], line[3] - line[1]).length()
		for line: Array in shape:
			var long := Vector2(line[2] - line[0], line[3] - line[1]).length()
			# Each rune is painted in its share of the turn, one stroke after another.
			var from_turn := (i + drawn / whole) / RUNES
			drawn += long
			var to_turn := (i + drawn / whole) / RUNES
			_line(image, _place(middle, i, line[0], line[1]), _place(middle, i, line[2], line[3]), from_turn, to_turn)
	print("runes ", error_string(image.save_png(ProjectSettings.globalize_path(OUT))))
	quit()


func _place(middle: Vector2, index: int, x: float, y: float) -> Vector2:
	var out := Vector2.UP.rotated((index + 0.5) * TAU / RUNES)
	return middle + out * (RADIUS + (y - 0.5) * TALL) + out.orthogonal() * -x * TALL * 0.8


func _line(image: Image, from: Vector2, to: Vector2, from_turn: float, to_turn: float) -> void:
	var box := Rect2(from, Vector2.ZERO).expand(to).grow(THICK + REACH)
	for y in range(int(box.position.y), int(box.end.y) + 1):
		for x in range(int(box.position.x), int(box.end.x) + 1):
			var at := Vector2(x + 0.5, y + 0.5)
			var along := clampf((at - from).dot(to - from) / from.distance_squared_to(to), 0.0, 1.0)
			var inside := THICK * 0.5 - at.distance_to(from.lerp(to, along))
			var red := clampf(0.5 + inside / REACH * 0.5, 0.0, 1.0)
			if red > image.get_pixel(x, y).r:
				image.set_pixel(x, y, Color(red, lerpf(from_turn, to_turn, along), 0.0))
