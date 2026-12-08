@tool
@icon("res://addons/roto_kit/icons/rotoscope.svg")
class_name Rotoscope
extends Node

## Makes motion look rotoscoped, drawn pose by pose over film: it moves in steps while the rest of the
## picture runs smooth. In 3 steps:
## 1. Add a Rotoscope next to the AnimationPlayer or AnimationTree that moves a character (or above
##    it): it takes every one under its parent, and the Skeleton3D modifiers there (IK, look-at,
##    spring bones). List them in `mixers` and `skeletons` to choose.
## 2. Pick a `beat`, one of the kit's presets/ (on twos, on threes, hand drawn, stop motion) or your
##    own numbers. The inspector draws the poses of the next two seconds; «Preview in steps» plays
##    the editor's animation in steps.
## 3. Run and play the animations as always: they move on only on the steps, by all the time gone
##    by, so they keep their speed. Visuals under something code moves go in `held`; a body moved by
##    root motion in `root_motion_body`; `stepped` tells each step, to step anything else of the look.
## While it runs, each mixer's process callback is Manual and each skeleton's modifier callback too;
## off (`enabled`), out of the tree or freed, each gets its own back. Give it a higher
## process_priority than the code that moves the held nodes' parents, so they catch up with this
## frame's move. One Rotoscope for several characters makes them step together.

## A step: the animations and the held nodes moved on, by `moved_s` seconds (all the time since the
## step before). Step anything else of the look here (a shader's time, a particle burst).
signal stepped(moved_s: float)

# Hands out the seeds of Rotoscopes left at rng_seed 0. Two fresh RandomNumberGenerators made in the
# same microsecond start with the same seed, so each takes its own number from this one.
static var _seeds := RandomNumberGenerator.new()
# Which Rotoscope steps each mixer and skeleton now (instance ids), so another leaves it alone. Kept
# here, not on the nodes: nothing of it can end up in a saved scene.
static var _stepper_ids: Dictionary[int, int] = {}

## Off: everything moves smoothly, every frame, each as without it.
@export var enabled := true:
	set(value):
		enabled = value
		_refresh()
## The beat: steps a second, how long each pose holds, jitter. The kit's presets/ has a few; several
## Rotoscopes can share one. Null: a step every frame.
@export var beat: RotoBeat = RotoBeat.new():
	set(value):
		_watch(beat, false)
		beat = value
		_watch(beat, true)
		clock.beat = value
		update_configuration_warnings()

@export_group("What moves in steps")
## The animations played in steps (AnimationPlayer, AnimationTree). Empty: every AnimationMixer under
## its parent, but not those under another Rotoscope's parent.
@export var mixers: Array[AnimationMixer] = []:
	set(value):
		_release()
		mixers = value
		_refresh()
## The skeletons whose modifiers (IK, look-at, spring bones) move in steps too. Empty: every
## Skeleton3D with a SkeletonModifier3D under its parent, but not those under another Rotoscope's
## parent. A modifier moves on by a whole step's time at once.
@export var skeletons: Array[Skeleton3D] = []:
	set(value):
		_release()
		skeletons = value
		_refresh()
## Visuals that keep their place between steps (Node3D or Node2D, such as a mesh under a body that
## code or physics moves): each catches up with its parent only on the steps, as it sat under it.
@export var held: Array[Node] = []:
	set(value):
		_release()
		held = value
		_refresh()
## Moved by the root motion of the first mixer with a root_motion_track, on the steps. Empty: the
## root motion is the game's (read the mixer's get_root_motion_position() in `stepped`).
@export var root_motion_body: Node3D:
	set(value):
		root_motion_body = value
		update_configuration_warnings()

@export_group("Randomness")
## The seed of its own `rng` (random holds, jitter): the same seed, the same beat. 0: a seed of its
## own each run. Changing it starts the own `rng` again; an `rng` you assigned is never touched.
@export var rng_seed := 0:
	set(value):
		rng_seed = value
		if _own_rng:
			_rng = null
			clock.rng = rng

## Where the random holds and the jitter get their numbers. Built from `rng_seed` the first time it
## is needed. Assign your match's to share it (`rng_seed` then leaves it alone); null goes back to
## the node's own.
var rng: RandomNumberGenerator:
	get:
		if _rng == null:
			_rng = RandomNumberGenerator.new()
			_rng.seed = rng_seed if rng_seed != 0 else (_seeds.randi() << 32) | _seeds.randi()
		return _rng
	set(value):
		_rng = value
		_own_rng = value == null
		clock.rng = rng

## When the steps fall (the core, plain data): its `moved_s`, `since_step_s` and `steps_taken`, and
## `upcoming_holds_s()` for the poses to come.
var clock := RotoClock.new()

## Editor only: plays in steps what the editor's animation panel plays (the mixers and skeletons, not
## `held` nor the root motion). Nothing of it is saved: each mixer gets its own callback back before
## a save and when this is off.
var preview_in_editor := false:
	set(value):
		preview_in_editor = value and Engine.is_editor_hint()
		_refresh()

var _rng: RandomNumberGenerator
var _own_rng := true
var _taken := false
var _saving := false
# What it took, and what each had before. Untyped: a node freed while it steps it stays a key that
# can still be walked over and checked with is_instance_valid().
var _mixer_modes := {}
var _skeleton_modes := {}
var _local := {}
var _top_level := {}
var _interpolation := {}


func _init() -> void:
	clock.beat = beat
	_watch(beat, true)


func _ready() -> void:
	clock.rng = rng
	_refresh()


func _enter_tree() -> void:
	# Back in a tree (moved under another parent): take again once the rest of it is in.
	if is_node_ready():
		_refresh.call_deferred()


func _exit_tree() -> void:
	_release()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_EDITOR_PRE_SAVE:
			_saving = true
			_release()
		NOTIFICATION_EDITOR_POST_SAVE:
			_saving = false
			_refresh.call_deferred()


func _process(delta: float) -> void:
	if _taken and clock.tick(delta):
		_step(clock.moved_s)


## Takes a step now, wherever the beat is (while it runs): the next one comes a whole hold later.
func step() -> void:
	if _taken:
		_step(clock.step())


## Starts the beat again: the next frame steps, a pattern from its first hold.
func restart() -> void:
	clock.restart()


## The mixers it plays in steps: `mixers`, or when empty the AnimationMixers under its parent (not
## those under another Rotoscope's parent).
func found_mixers() -> Array[AnimationMixer]:
	var found: Array[AnimationMixer] = []
	if not mixers.is_empty():
		for mixer in mixers:
			if mixer != null and not found.has(mixer):
				found.append(mixer)
		return found
	for node in _under_parent("AnimationMixer"):
		found.append(node as AnimationMixer)
	return found


## The skeletons whose modifiers it steps: `skeletons`, or when empty the Skeleton3Ds with a
## SkeletonModifier3D under its parent (not those under another Rotoscope's parent).
func found_skeletons() -> Array[Skeleton3D]:
	var found: Array[Skeleton3D] = []
	if not skeletons.is_empty():
		for skeleton in skeletons:
			if skeleton != null and not found.has(skeleton):
				found.append(skeleton)
		return found
	for node in _under_parent("Skeleton3D"):
		for child in node.get_children():
			if child is SkeletonModifier3D:
				found.append(node as Skeleton3D)
				break
	return found


## Whether it is stepping now: in a tree, `enabled`, and running (or previewing in the editor).
func is_stepping() -> bool:
	return _taken


## The Rotoscope that steps `node` (a mixer or a skeleton) now, or null.
static func stepper_of(node: Node) -> Rotoscope:
	if node == null:
		return null
	var stepper := instance_from_id(_stepper_ids.get(node.get_instance_id(), 0) as int) as Rotoscope
	return stepper if is_instance_valid(stepper) and stepper._taken else null


func _step(moved_s: float) -> void:
	for mixer in _live(_mixer_modes):
		(mixer as AnimationMixer).advance(moved_s)
	if not Engine.is_editor_hint():
		_move_root()
	for skeleton in _live(_skeleton_modes):
		(skeleton as Skeleton3D).advance(moved_s)
	for node in _live(_local):
		_catch_up(node)
	stepped.emit(moved_s)


func _move_root() -> void:
	if root_motion_body == null:
		return
	for node in _live(_mixer_modes):
		var mixer := node as AnimationMixer
		if not mixer.root_motion_track.is_empty():
			var body := root_motion_body
			body.global_position += body.global_basis * mixer.get_root_motion_position()
			body.quaternion *= mixer.get_root_motion_rotation()
			if body.is_physics_interpolated_and_enabled():
				body.reset_physics_interpolation()
			return


# Takes or gives back what it steps, as `enabled`, the tree and the editor say.
func _refresh() -> void:
	var wanted := enabled and is_inside_tree() and not _saving
	if Engine.is_editor_hint():
		wanted = wanted and preview_in_editor
	if wanted and not _taken:
		_take()
	elif not wanted and _taken:
		_release()
	set_process(_taken)
	update_configuration_warnings()


func _take() -> void:
	_taken = true
	clock.restart()
	for mixer in found_mixers():
		if _claim(mixer):
			_mixer_modes[mixer] = mixer.callback_mode_process
			mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for skeleton in found_skeletons():
		if _claim(skeleton):
			_skeleton_modes[skeleton] = skeleton.modifier_callback_mode_process
			skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	if Engine.is_editor_hint():
		return
	for node in held:
		_hold(node)


func _release() -> void:
	if not _taken:
		return
	_taken = false
	set_process(false)
	for node in _live(_mixer_modes):
		if _unclaim(node):
			(node as AnimationMixer).callback_mode_process = _mixer_modes[node]
	_mixer_modes.clear()
	for node in _live(_skeleton_modes):
		if _unclaim(node):
			(node as Skeleton3D).modifier_callback_mode_process = _skeleton_modes[node]
	_skeleton_modes.clear()
	# A mixer or skeleton freed while it stepped it: forget it too.
	for id in _stepper_ids.keys():
		if _stepper_ids[id] == get_instance_id():
			_stepper_ids.erase(id)
	for node in _live(_local):
		_let_go(node)
	_local.clear()
	_top_level.clear()
	_interpolation.clear()


# Notes `node` as stepped by this one; false when another Rotoscope steps it already.
func _claim(node: Node) -> bool:
	var other := stepper_of(node)
	if other != null and other != self:
		push_warning("Rotoscope %s: %s is stepped by %s already." % [name, node.name, other.name])
		return false
	_stepper_ids[node.get_instance_id()] = get_instance_id()
	return true


func _unclaim(node: Node) -> bool:
	var id := node.get_instance_id()
	if _stepper_ids.get(id, 0) != get_instance_id():
		return false
	_stepper_ids.erase(id)
	return true


# A held node leaves its parent's motion (top_level, no physics interpolation) and is put back
# under it on each step.
func _hold(node: Node) -> void:
	if not _holdable(node) or _local.has(node):
		return
	if node is Node3D:
		_local[node] = (node as Node3D).transform
		_top_level[node] = (node as Node3D).top_level
	else:
		_local[node] = (node as Node2D).transform
		_top_level[node] = (node as Node2D).top_level
	_interpolation[node] = node.physics_interpolation_mode
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if node is Node3D:
		(node as Node3D).top_level = true
	else:
		(node as Node2D).top_level = true
	_catch_up(node)


func _let_go(node: Node) -> void:
	if node is Node3D:
		(node as Node3D).top_level = _top_level[node]
		(node as Node3D).transform = _local[node]
	elif node is Node2D:
		(node as Node2D).top_level = _top_level[node]
		(node as Node2D).transform = _local[node]
	node.physics_interpolation_mode = _interpolation[node]


func _catch_up(node: Node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var parent := node.get_parent()
	if node is Node3D and parent is Node3D:
		(node as Node3D).global_transform = (parent as Node3D).global_transform * (_local[node] as Transform3D)
	elif node is Node2D and parent is Node2D:
		(node as Node2D).global_transform = (parent as Node2D).global_transform * (_local[node] as Transform2D)


# The keys of `taken` still alive: a node freed while it stepped it is left out.
static func _live(taken: Dictionary) -> Array[Node]:
	var alive: Array[Node] = []
	for key: Variant in taken:
		if is_instance_valid(key):
			alive.append(key as Node)
	return alive


# A Node3D under a Node3D, or a Node2D under a Node2D.
static func _holdable(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	var parent := node.get_parent()
	return (node is Node3D and parent is Node3D) or (node is Node2D and parent is Node2D)


# The nodes of `type` under the parent that no Rotoscope nearer to them steps.
func _under_parent(type: String) -> Array[Node]:
	var found: Array[Node] = []
	var parent := get_parent()
	if parent == null:
		return found
	for node in parent.find_children("*", type, true, false):
		# Not a node on its way out, nor one the editor adds for a moment (the player that resets
		# the animations before a save has no owner).
		if node.is_queued_for_deletion() or (Engine.is_editor_hint() and node.owner == null):
			continue
		if _nearest_rotoscope_parent(node) == parent:
			found.append(node)
	return found


# The closest ancestor of `node` with a Rotoscope among its children.
static func _nearest_rotoscope_parent(node: Node) -> Node:
	var ancestor := node.get_parent()
	while ancestor != null:
		for child in ancestor.get_children():
			if child is Rotoscope:
				return ancestor
		ancestor = ancestor.get_parent()
	return null


func _watch(watched: RotoBeat, on: bool) -> void:
	if watched == null:
		return
	if on and not watched.changed.is_connected(update_configuration_warnings):
		watched.changed.connect(update_configuration_warnings)
	elif not on and watched.changed.is_connected(update_configuration_warnings):
		watched.changed.disconnect(update_configuration_warnings)


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if beat == null:
		warnings.append("No beat: everything moves every frame. Pick one of the kit's presets/.")
	var found := found_mixers()
	if found.is_empty() and found_skeletons().is_empty() and held.is_empty():
		warnings.append(
			(
				"Nothing moves in steps: put it next to an AnimationPlayer or AnimationTree (or above it),"
				+ " list them in mixers, or list visuals in held."
			)
		)
	for node in held:
		if node == null:
			warnings.append("held has an empty slot.")
		elif not _holdable(node):
			warnings.append(
				"held: %s is not a Node3D under a Node3D, nor a Node2D under a Node2D; it moves as always." % node.name
			)
	if root_motion_body != null:
		var has_track := false
		for mixer in found:
			has_track = has_track or not mixer.root_motion_track.is_empty()
		if not has_track:
			warnings.append("root_motion_body: no mixer it steps has a root_motion_track, so nothing moves it.")
	return warnings
