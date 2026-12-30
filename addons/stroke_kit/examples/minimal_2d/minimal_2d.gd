extends Node2D
## A 2D scene: drag to slash from there to where you let go, over the ball that bounces or anywhere else. Left and Right
## change the style. The ball leaves a trail of its own: a Stroke2D that follows it, on from the start.

## The styles that Left and Right go through.
@export var styles: Array[StrokeStyle] = []
## The ball's speed, in pixels per second.
@export var ball_speed := Vector2(420, 300)

var _from := Vector2.ZERO

@onready var slash: Stroke2D = %Slash
@onready var ball: Node2D = %Ball
@onready var help: Label = %Help


func _ready() -> void:
	show_style(0)


func _process(delta: float) -> void:
	var size := get_viewport_rect().size
	ball.position += ball_speed * delta
	for axis in 2:
		if ball.position[axis] < 40.0 or ball.position[axis] > size[axis] - 40.0:
			ball.position[axis] = clampf(ball.position[axis], 40.0, size[axis] - 40.0)
			ball_speed[axis] = -ball_speed[axis]


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			_from = get_global_mouse_position()
		elif _from.distance_to(get_global_mouse_position()) > 20.0:
			strike(_from, get_global_mouse_position())
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode in [KEY_LEFT, KEY_RIGHT]:
		show_style(wrapi(styles.find(slash.style) + (1 if key.keycode == KEY_RIGHT else -1), 0, styles.size()))


func strike(from: Vector2, to: Vector2) -> void:
	slash.pattern += 1
	slash.play_between(from, to)


func show_style(index: int) -> void:
	slash.style = styles[index]
	help.text = "%s\nDrag: slash   Left / Right: style" % slash.style.title
