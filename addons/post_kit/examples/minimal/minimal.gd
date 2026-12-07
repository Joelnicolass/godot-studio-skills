extends Node3D
## PostKit's minimal example: a camera runs down a road of pillars toward a low sun, past lamps that
## glow. The PostStack (preset high) draws every effect: the far pillars blur, the lamps and the sun
## streak, shafts of light fall between the pillars, the pillars darken where they meet the ground,
## the pebbles along the road (which cast no shadow of their own, as small things often do not) get
## contact shadows, the corners are a little darker. This script only moves the camera and feeds the stack:
## [member PostStack.speed_amount] from the speed, [method PostStack.fire] on a click.
##
## Keys: Shift runs faster (the speed blur), a click fires a blast where it lands on the ground,
## Space a boom in the middle of the screen, 1-8 turn each effect on or off, Q / W / E use the
## presets low, medium and high.

const PRESETS: Array[PostPreset] = [
	preload("res://addons/post_kit/presets/low.tres"),
	preload("res://addons/post_kit/presets/medium.tres"),
	preload("res://addons/post_kit/presets/high.tres"),
]
const PRESET_NAMES: Array[String] = ["low", "medium", "high"]
const BOOM := preload("res://addons/post_kit/kicks/boom.tres")
const EFFECT_NAMES: Array[String] = [
	"depth of field", "speed blur", "glare", "shockwaves", "god rays", "ambient occlusion", "lens", "contact shadows"
]
## Where the camera starts and where it goes back to the start (z, meters).
const ROAD_START_Z := 60.0
const ROAD_END_Z := -60.0

## Speed of the camera, walking.
@export var walk_m_s: float = 6.0
## Speed of the camera with Shift held.
@export var run_m_s: float = 30.0
## Speed at which the speed blur starts, and where it is full.
@export var blur_from_m_s: float = 8.0
@export var blur_full_m_s: float = 30.0

var _speed_m_s := 0.0
var _preset := 2

@onready var _camera: Camera3D = %Camera
@onready var _post: PostStack = %PostStack
@onready var _help: Label = %Help


func _process(delta: float) -> void:
	var target := run_m_s if Input.is_key_pressed(KEY_SHIFT) else walk_m_s
	_speed_m_s = move_toward(_speed_m_s, target, 40.0 * delta)
	_camera.position.z -= _speed_m_s * delta
	if _camera.position.z < ROAD_END_Z:
		_camera.position.z = ROAD_START_Z
	_post.speed_amount = inverse_lerp(blur_from_m_s, blur_full_m_s, _speed_m_s)
	_help.text = _status()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if key.keycode >= KEY_1 and key.keycode <= KEY_8:
			toggle((key.keycode - KEY_1) as PostStack.Effect)
		elif key.keycode == KEY_Q:
			use_preset(0)
		elif key.keycode == KEY_W:
			use_preset(1)
		elif key.keycode == KEY_E:
			use_preset(2)
		elif key.keycode == KEY_SPACE:
			boom()
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		blast_at(click.position)


## Turns one effect on or off.
func toggle(effect: PostStack.Effect) -> void:
	_post.set_effect(effect, not _post.is_on(effect))


## Uses the preset low (0), medium (1) or high (2).
func use_preset(index: int) -> void:
	_preset = index
	_post.preset = PRESETS[index]


## A boom in the middle of the screen.
func boom() -> void:
	_post.fire_on_screen(get_viewport().get_visible_rect().size * 0.5, 1.0, BOOM)


## A blast where the ray from the screen point lands on the ground (y = 0).
func blast_at(screen_px: Vector2) -> void:
	var from := _camera.project_ray_origin(screen_px)
	var along := _camera.project_ray_normal(screen_px)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(from, along)
	if hit is Vector3:
		_post.fire(hit as Vector3)


func _status() -> String:
	var lines: Array[String] = ["Preset %s (Q / W / E)" % PRESET_NAMES[_preset]]
	for i in EFFECT_NAMES.size():
		var on := _post.is_on(i as PostStack.Effect)
		lines.append("%d  %s  %s" % [i + 1, "on " if on else "off", EFFECT_NAMES[i]])
	lines.append("Shift: run   Click: blast   Space: boom")
	return "\n".join(lines)
