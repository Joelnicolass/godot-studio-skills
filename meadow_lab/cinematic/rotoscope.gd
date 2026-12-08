class_name Rotoscope
extends Node

## Makes motion look rotoscoped, drawn frame by frame over film: it moves in steps, `fps` poses a
## second, each pose held for one step or more, while the rest of the picture runs smooth.
## Animate as usual, smoothly (Blender, the editor): this takes over advancing AnimationPlayers and
## AnimationTrees and moves them on only on its steps, by all the time gone by since the last, so
## they keep their speed. It can also hold nodes that code moves (a mesh under a body, a sprite on a
## projectile) in place between steps, and move a body by root motion on the same steps.
## Give it a higher process_priority than whatever moves the held nodes, so they catch up with this
## frame's move.

## A step: the animations moved on, the held nodes caught up. Sync anything else of the look to it.
signal stepped

## How long each pose holds: by chance, or by a pattern in turn.
enum Holds { RANDOM, PATTERN }

## Off: everything moves smoothly, every frame, as without it.
@export var enabled := true

@export_group("Timing")
## Poses a second: 12 is film drawn «on twos», 8 to 10 rougher, 24 every frame of film.
@export_range(1.0, 60.0, 0.5, "suffix:fps") var fps := 10.0
@export var holds := Holds.RANDOM
## RANDOM: the chance that a pose holds longer than one step, and the most steps it holds.
@export_range(0.0, 1.0, 0.05) var hold_chance := 0.35
@export_range(1, 8) var max_hold := 2
## PATTERN: how many steps each pose holds, in turn (2, 2, 1, 3: on twos with a jolt).
@export var pattern := PackedInt32Array([2])
## Moves each step a little earlier or later, as a share of a step: an uneven, hand-drawn beat.
@export_range(0.0, 0.5, 0.01) var jitter := 0.0

@export_group("What moves in steps")
## The animations played in steps (AnimationPlayer, AnimationTree). Each one's process callback
## becomes Manual while it is here: this advances it.
@export var mixers: Array[AnimationMixer] = []:
	set(value):
		_release()
		mixers = value
		_take()
## Nodes that keep their place between steps (Node3D or Node2D): each follows its parent only on the
## steps, as it sat under it when this started. For visuals under something code moves.
@export var held: Array[Node] = []:
	set(value):
		_unhold()
		held = value
		_hold()
## Moved by root motion (the first mixer with a root_motion_track) on the steps. Empty: the root
## motion is left to the game.
@export var root_motion_body: Node3D

@export_group("Randomness")
## The seed of its own randomness (the holds, the jitter). 0: a seed of its own, different for each.
## Changing it does not touch an `rng` the game gave it.
@export var rng_seed := 0:
	set(value):
		rng_seed = value
		if _own_rng:
			_seed_own()

## The randomness of the holds and the jitter. Give it the game's to share one seed.
var rng: RandomNumberGenerator:
	set(value):
		rng = value
		_own_rng = false

var _own_rng := false
var _gone := 0.0
var _wait := 0.0
var _turn := 0
var _local: Dictionary[Node, Variant] = {}


func _ready() -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
		_own_rng = true
		_seed_own()
	_take()
	_hold()


func _exit_tree() -> void:
	_release()
	_unhold()


## Takes a step now: the next one comes a whole hold later.
func step() -> void:
	for mixer in mixers:
		if mixer != null:
			mixer.advance(_gone)
	_gone = 0.0
	_move_root()
	for node in _local:
		_catch_up(node)
	stepped.emit()


func _process(delta: float) -> void:
	_gone += delta
	_wait -= delta
	if enabled and _wait > 0.0:
		return
	_wait = maxf(_wait + _next_hold() / fps * (1.0 + rng.randf_range(-jitter, jitter)), 0.0)
	step()


# How many steps the next pose holds.
func _next_hold() -> float:
	if holds == Holds.PATTERN and not pattern.is_empty():
		var steps := pattern[_turn % pattern.size()]
		_turn += 1
		return maxf(steps, 1)
	var steps := 1
	while steps < max_hold and rng.randf() < hold_chance:
		steps += 1
	return steps


func _move_root() -> void:
	if root_motion_body == null:
		return
	for mixer in mixers:
		if mixer != null and not mixer.root_motion_track.is_empty():
			root_motion_body.global_position += root_motion_body.global_basis * mixer.get_root_motion_position()
			root_motion_body.quaternion *= mixer.get_root_motion_rotation()
			return


func _take() -> void:
	if not is_inside_tree():
		return
	for mixer in mixers:
		if mixer != null:
			mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


func _release() -> void:
	if not is_inside_tree():
		return
	for mixer in mixers:
		if mixer != null:
			mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE


# A held node leaves its parent's motion (top_level) and is put back under it on each step.
func _hold() -> void:
	if not is_inside_tree():
		return
	for node in held:
		if node is Node3D:
			_local[node] = (node as Node3D).transform
			(node as Node3D).top_level = true
		elif node is Node2D:
			_local[node] = (node as Node2D).transform
			(node as Node2D).top_level = true
		_catch_up(node)


func _unhold() -> void:
	for node in _local:
		if not is_instance_valid(node):
			continue
		if node is Node3D:
			(node as Node3D).top_level = false
			(node as Node3D).transform = _local[node]
		elif node is Node2D:
			(node as Node2D).top_level = false
			(node as Node2D).transform = _local[node]
	_local.clear()


func _catch_up(node: Node) -> void:
	if not is_instance_valid(node):
		return
	var parent := node.get_parent()
	if node is Node3D and parent is Node3D:
		(node as Node3D).global_transform = (parent as Node3D).global_transform * (_local[node] as Transform3D)
	elif node is Node2D and parent is Node2D:
		(node as Node2D).global_transform = (parent as Node2D).global_transform * (_local[node] as Transform2D)


func _seed_own() -> void:
	if rng == null:
		return
	if rng_seed != 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
