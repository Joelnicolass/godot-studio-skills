extends Node3D
## The eight styles on one line. A click (or a finger) slashes from there to where you let go; Space plays the line as
## it was drawn. Left and Right change the style, W puts it in the world (the posts hide it) or over the picture, and T
## slows the game down: the stroke keeps its own time.

## The styles that Left and Right go through.
@export var styles: Array[StrokeStyle] = []
## How far from the camera the slash of a click goes, in metres.
@export_range(0.5, 20.0, 0.1, "suffix:m") var reach := 3.4
## How far the camera sways to each side, and the seconds a sway takes.
@export_range(0.0, 60.0, 1.0, "degrees") var sway := 10.0
@export_range(1.0, 60.0, 0.5, "suffix:s") var sway_time := 12.0
## How slow the game goes with T.
@export_range(0.01, 1.0, 0.01) var slow := 0.1

var _time := 0.0
var _from := Vector2.ZERO
var _slashes := 0

@onready var stroke: Stroke3D = %Stroke3D
@onready var circle: Stroke3D = %MagicCircle
@onready var pivot: Node3D = %Pivot
@onready var help: Label = %Help


func _ready() -> void:
	show_style(0)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	_time += delta
	pivot.rotation.y = deg_to_rad(sway) * sin(_time * TAU / sway_time)


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			_from = click.position
		elif _from.distance_to(click.position) > 20.0:
			slash(_from, click.position)
		else:
			strike()
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_SPACE:
			strike()
		KEY_LEFT:
			step(-1)
		KEY_RIGHT:
			step(1)
		KEY_W:
			toggle_world()
		KEY_T:
			Engine.time_scale = slow if Engine.time_scale == 1.0 else 1.0
		KEY_C:
			toggle_circle()


## Plays the line as it was drawn in the editor.
func strike() -> void:
	vary()
	stroke.play()
	if stroke.style.stays_open:
		get_tree().create_timer(1.2, true, false, true).timeout.connect(stroke.close)


## Slashes from one point of the screen to another.
func slash(from: Vector2, to: Vector2) -> void:
	var camera := get_viewport().get_camera_3d()
	vary()
	stroke.play_between(camera.project_position(from, reach), camera.project_position(to, reach))
	if stroke.style.stays_open:
		stroke.close()


## No two slashes have the same bites.
func vary() -> void:
	_slashes += 1
	stroke.pattern = _slashes


func step(by: int) -> void:
	show_style(wrapi(styles.find(stroke.style) + by, 0, styles.size()))
	strike()


func show_style(index: int) -> void:
	stroke.style = styles[index]
	_write_help()


func toggle_world() -> void:
	var in_world := stroke.draws_on == Stroke3D.DrawsOn.WORLD
	stroke.draws_on = Stroke3D.DrawsOn.PICTURE if in_world else Stroke3D.DrawsOn.WORLD
	_write_help()
	strike()


## The circle on the floor stays open until it is closed.
func toggle_circle() -> void:
	if circle.run.is_on() and not circle.run.is_closing():
		circle.close()
	else:
		circle.play()


func _write_help() -> void:
	var place := "in the world" if stroke.draws_on == Stroke3D.DrawsOn.WORLD else "over the picture"
	help.text = (
		"%s, %s\nDrag: slash   Space: play   Left / Right: style   W: world   T: slow motion   C: circle"
		% [stroke.style.title, place]
	)
