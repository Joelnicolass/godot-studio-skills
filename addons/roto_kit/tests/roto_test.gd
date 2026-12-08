extends RefCounted

## Base of every RotoKit test file: `check(cond, what)` records one result. The runner calls each `test_*` method.
## The builders make what a game has: a figure an AnimationPlayer slides, with a Rotoscope next to it, in the tree.
## `drive()` plays frames of an exact length, so the steps fall on known frames.

## The frame length the tests drive with.
const DT := 1.0 / 60.0

var fails: int = 0
var passes: int = 0
var tree: SceneTree


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL %s" % what)


func near(a: float, b: float, tolerance := 1e-4) -> bool:
	return absf(a - b) <= tolerance


## An animation that slides `path` (a position) along x by 1 m a second for `length_s` seconds, linear.
func slide_animation(path: String, length_s := 10.0, track_type := Animation.TYPE_VALUE) -> Animation:
	var animation := Animation.new()
	animation.length = length_s
	var track := animation.add_track(track_type)
	animation.track_set_path(track, NodePath(path))
	animation.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
	if track_type == Animation.TYPE_POSITION_3D:
		animation.position_track_insert_key(track, 0.0, Vector3.ZERO)
		animation.position_track_insert_key(track, length_s, Vector3(length_s, 0.0, 0.0))
	else:
		# "...:position" slides a Node3D 1 m a second, "...:position2d" a Node2D 100 px a second.
		var flat := path.ends_with("2d")
		animation.track_insert_key(track, 0.0, Vector2.ZERO if flat else Vector3.ZERO)
		animation.track_insert_key(
			track, length_s, Vector2(length_s * 100.0, 0.0) if flat else Vector3(length_s, 0.0, 0.0)
		)
	return animation


## An AnimationPlayer named `player_name` with `animation` as "slide" in its library.
func player_with(animation: Animation, player_name := "AnimationPlayer") -> AnimationPlayer:
	var player := AnimationPlayer.new()
	player.name = player_name
	var library := AnimationLibrary.new()
	library.add_animation(&"slide", animation)
	player.add_animation_library(&"", library)
	return player


## Holder (Node3D) > Figure (Node3D), AnimationPlayer sliding Figure:position by 1 m/s, Rotoscope; in the tree, the
## animation playing. `setup(rotoscope)` runs before it enters the tree.
func puppet_in_tree(setup := Callable()) -> Rotoscope:
	var holder := Node3D.new()
	holder.name = "Holder"
	var figure := Node3D.new()
	figure.name = "Figure"
	holder.add_child(figure)
	var player := player_with(slide_animation("Figure:position"))
	holder.add_child(player)
	var rotoscope := Rotoscope.new()
	rotoscope.name = "Rotoscope"
	holder.add_child(rotoscope)
	if setup.is_valid():
		setup.call(rotoscope)
	tree.root.add_child(holder)
	player.play(&"slide")
	return rotoscope


func figure_of(rotoscope: Rotoscope) -> Node3D:
	return rotoscope.get_parent().get_node("Figure") as Node3D


func player_of(rotoscope: Rotoscope) -> AnimationPlayer:
	return rotoscope.get_parent().get_node("AnimationPlayer") as AnimationPlayer


## Plays `count` frames of `dt` seconds: each frame `before.call(frame)`, the Rotoscope's own _process with exactly
## `dt` (its process off, so the real frame time never reaches it), `after.call(frame, stepped)`, and a real frame for
## deferred work (a skeleton's update). Returns the frames (0-based) on which it stepped.
func drive(rotoscope: Rotoscope, count: int, before := Callable(), after := Callable(), dt := DT) -> Array[int]:
	var steps: Array[int] = []
	for frame in count:
		if before.is_valid():
			before.call(frame)
		rotoscope.set_process(false)
		var taken := rotoscope.clock.steps_taken
		rotoscope._process(dt)
		var stepped := rotoscope.clock.steps_taken != taken
		if stepped:
			steps.append(frame)
		if after.is_valid():
			after.call(frame, stepped)
		await tree.process_frame
	return steps


## Frees the node's top holder (what puppet_in_tree() added).
func drop(rotoscope: Rotoscope) -> void:
	var holder := rotoscope.get_parent()
	holder.get_parent().remove_child(holder)
	holder.free()


func frames(count: int) -> void:
	for i in count:
		await tree.process_frame


## The gaps between steps, in frames.
static func gaps(steps: Array[int]) -> Array[int]:
	var found: Array[int] = []
	for i in range(1, steps.size()):
		found.append(steps[i] - steps[i - 1])
	return found
