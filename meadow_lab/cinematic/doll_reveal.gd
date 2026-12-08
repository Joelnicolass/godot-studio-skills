class_name DollReveal
extends Node

## The horror beat's end: a while after the last strike the picture cuts to black; in the dark the
## clock is gone, its clearing has spread into a bare round and the doll lies where the clock stood.
## The picture comes back in black and white film, from low on the ground with a lamp on. The doll
## crawls toward the camera; near it, it stops and laughs, and the picture cuts to black again.
## It aims the camera at the doll each frame, before the shake turns it: give it a lower
## process_priority than the CameraShake.

## The picture went black: whatever moved the camera before must stop.
signal blacked_out
## The picture is back, the doll crawling.
signal revealed
## The last black.
signal finished

@export var camera: OrbitCamera
@export var shake: CameraShake
@export var doll: DollCrawl
## Where the doll appears, facing the camera: the clock.
@export var clock: Node3D
## Hidden in the dark: the clock's model and its shadow.
@export var hide: Array[Node3D] = []
## The clock's clearing, spread in the dark so the grass does not hide the doll.
@export var clearing: GrassClear3D
@export var grass: GrassField3D
## The spread clearing: radius and soft edge (m).
@export var clearing_m := Vector2(3.4, 1.2)
## The film over the picture (film.gdshader on a full-screen rect).
@export var film: CanvasItem
## The camera's own light, on from the reveal.
@export var lamp: Light3D
## From `play` to the black (s).
@export_range(0.0, 20.0, 0.1, "suffix:s") var black_after_s := 3.0
## How long the black lasts (s).
@export_range(0.0, 10.0, 0.1, "suffix:s") var black_s := 1.5
## Where the camera waits, from the clock, in the clock's axes (m): low on the ground.
@export var camera_at := Vector3(0.0, 0.45, 2.4)
@export_range(10.0, 90.0, 0.5, "suffix:°") var view_fov := 40.0
## How near the doll's face comes to the camera before it laughs (m).
@export_range(0.1, 3.0, 0.05, "suffix:m") var near_m := 0.6
## How long it laughs before the last black (s).
@export_range(0.0, 20.0, 0.1, "suffix:s") var laugh_s := 3.0
## The jolt when it laughs (trauma, 0 to 1).
@export_range(0.0, 1.0, 0.01) var laugh_kick := 0.55

enum Stage { IDLE, WAITING, BLACK, CRAWLING, LAUGHING, DONE }

var _stage := Stage.IDLE
var _clock_s := 0.0
var _aim := Vector3.ZERO


func _ready() -> void:
	if doll != null:
		doll.visible = false
	if lamp != null:
		lamp.visible = false
	# The picture as it is: no film, no black (also after the scene reloads).
	_set_film(0.0, 0.0)


## Plays it: the black comes `black_after_s` later.
func play() -> void:
	_stage = Stage.WAITING
	_clock_s = 0.0


func _process(delta: float) -> void:
	_clock_s += delta
	match _stage:
		Stage.WAITING:
			if _clock_s >= black_after_s:
				_black()
		Stage.BLACK:
			if _clock_s >= black_s:
				_reveal()
		Stage.CRAWLING:
			_follow(delta)
			var face: Vector3 = doll.face_position()
			if Vector2(face.x, face.z).distance_to(Vector2(camera.global_position.x, camera.global_position.z)) <= near_m:
				_laugh()
		Stage.LAUGHING:
			_follow(delta)
			if _clock_s >= laugh_s:
				_set_film(1.0, 1.0)
				_stage = Stage.DONE
				finished.emit()


func _black() -> void:
	_stage = Stage.BLACK
	_clock_s = 0.0
	_set_film(0.0, 1.0)
	blacked_out.emit()
	if shake != null:
		shake.hold = 0.0
		shake.trauma = 0.0
	for node in hide:
		node.visible = false
	if clearing != null:
		clearing.radius = clearing_m.x
		clearing.soft = clearing_m.y
		if grass != null:
			grass.refresh_clearings()
	var at := clock.global_position + clock.global_basis.orthonormalized() * camera_at
	camera.set_process(false)
	camera.set_process_unhandled_input(false)
	camera.global_position = at
	camera.fov = view_fov
	doll.global_position = clock.global_position
	doll.look_at(Vector3(at.x, clock.global_position.y, at.z), Vector3.UP, true)
	doll.visible = true
	if lamp != null:
		lamp.visible = true
	_aim = doll.face_position()
	_follow(0.0)


func _reveal() -> void:
	_stage = Stage.CRAWLING
	_clock_s = 0.0
	_set_film(1.0, 0.0)
	doll.crawl()
	revealed.emit()


func _laugh() -> void:
	_stage = Stage.LAUGHING
	_clock_s = 0.0
	doll.stop()
	doll.laugh()
	if shake != null:
		shake.kick(laugh_kick)


# The camera turns smoothly after the doll's face: the doll jumps, the camera does not.
func _follow(delta: float) -> void:
	_aim = _aim.lerp(doll.face_position(), 1.0 - exp(-5.0 * delta)) if delta > 0.0 else _aim
	camera.look_at(_aim)
	camera.focus(camera.global_position.distance_to(_aim))


func _set_film(amount: float, black: float) -> void:
	if film == null:
		return
	var material := film.material as ShaderMaterial
	material.set_shader_parameter(&"amount", amount)
	material.set_shader_parameter(&"black", black)
