class_name Rotoscope
extends Node

## Makes any animation look rotoscoped: it moves in steps, `fps` poses a second, some held for two,
## as if drawn over film, while the rest of the picture runs smooth. Animate as usual (Blender,
## the editor), smoothly: this takes over advancing an AnimationPlayer or an AnimationTree
## (AnimationMixer) and advances it only on its steps, by all the time gone by since the last, so the
## animation keeps its speed. With root motion (the mixer's root_motion_track) it moves `body` by
## it on the same steps.

## The animation to play in steps. Its process callback becomes Manual: this advances it.
@export var mixer: AnimationMixer:
	set(value):
		if mixer != null and is_inside_tree():
			mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		mixer = value
		_take()
## Moved by the mixer's root motion, on the steps. Empty: the root motion is left to the game.
@export var body: Node3D
## Off: the animation plays smooth, every frame.
@export var enabled := true
## Poses a second.
@export_range(1.0, 60.0, 1.0) var fps := 10.0
## The share of poses held for two steps instead of one: the uneven beat of drawn frames.
@export_range(0.0, 1.0, 0.05) var double_hold := 0.35
## 0: a seed of its own each time.
@export var rng_seed := 0

## The randomness of the holds. Give it the game's to share one seed.
var rng: RandomNumberGenerator

var _gone := 0.0
var _wait := 0.0


func _ready() -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
		if rng_seed != 0:
			rng.seed = rng_seed
	_take()


func _process(delta: float) -> void:
	if mixer == null:
		return
	_gone += delta
	_wait -= delta
	if enabled and _wait > 0.0:
		return
	_wait = maxf(_wait + (2.0 if rng.randf() < double_hold else 1.0) / fps, 0.0)
	mixer.advance(_gone)
	_gone = 0.0
	if body != null and not mixer.root_motion_track.is_empty():
		body.global_position += body.global_basis * mixer.get_root_motion_position()
		body.quaternion *= mixer.get_root_motion_rotation()


func _take() -> void:
	if mixer != null and is_inside_tree():
		mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
