class_name DollCrawl
extends Node3D

## The doll of the horror beat, crawling: it pulls itself along on its arms, one and then the other,
## the hands planted while the body slides over them, the legs dragging, the head up and turned to
## `watch`, cocking now and then. It moves in steps, `fps` poses a second, some held for two, as if
## drawn over film (rotoscope): only the doll jumps, the rest of the picture runs smooth.
## Its parts are doll.blend's, each turning about its own joint: edit the doll there.

## The torso, with the rest of the doll under it as in doll.blend.
@export var body: Node3D
## Who it looks at.
@export var watch: Node3D
## Its laugh: plays when it laughs, once it has a stream.
@export var laugh_sound: AudioStreamPlayer3D
## The ground, so it follows the slope. Empty: it keeps its height.
@export var ground: MeadowGround
## Poses a second.
@export_range(2.0, 30.0, 1.0) var fps := 10.0
## The share of poses held for two steps instead of one.
@export_range(0.0, 1.0, 0.05) var double_hold := 0.35
## One pull with each arm (s).
@export_range(0.3, 4.0, 0.05, "suffix:s") var cycle_s := 1.1
## How far a hand reaches ahead of where it rests, and behind (m). The body moves as the hands push.
@export_range(0.0, 0.2, 0.005, "suffix:m") var reach_m := 0.07
## How high a hand lifts as it reaches (m).
@export_range(0.0, 0.2, 0.005, "suffix:m") var lift_m := 0.06
## The most the head cocks to a side when it twitches (°).
@export_range(0.0, 60.0, 1.0, "suffix:°") var twitch_deg := 28.0
## 0: a seed of its own each time.
@export var rng_seed := 0

## The randomness of its holds and twitches. Give it the game's to share one seed.
var rng: RandomNumberGenerator

var _parts: Dictionary[StringName, Node3D] = {}
var _rest: Dictionary[StringName, Transform3D] = {}
var _crawling := false
var _laughing := false
var _time := 0.0
var _wait := 0.0
var _travel := 0.0
var _from := Vector3.ZERO
var _twitch := Vector3.ZERO
var _next_twitch := 0.0


func _ready() -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
		if rng_seed != 0:
			rng.seed = rng_seed
	if body != null:
		_collect(body)


## Starts crawling ahead (its +z), from where it is.
func crawl() -> void:
	_crawling = true
	_from = global_position
	_travel = 0.0


## Stops crawling where it is.
func stop() -> void:
	_crawling = false


## Laughs: its head bobs and shakes, and the laugh plays.
func laugh() -> void:
	_laughing = true
	if laugh_sound != null and laugh_sound.stream != null:
		laugh_sound.play()


## The middle of its face, in the world.
func face_position() -> Vector3:
	var head: Node3D = _parts.get(&"Head")
	return global_position if head == null else head.global_transform * Vector3(0.0, 0.1, 0.09)


func _process(delta: float) -> void:
	if not _crawling and not _laughing:
		return
	_time += delta
	if _crawling:
		# As fast as a planted hand slides back under the body: the hands do not skid.
		_travel += 2.0 * reach_m / (0.6 * cycle_s) * delta
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = maxf(_wait + (2.0 if rng.randf() < double_hold else 1.0) / fps, 0.0)
	_step()


func _step() -> void:
	var at := _from + global_basis.z.normalized() * _travel
	if ground != null:
		var local := ground.to_local(at)
		at.y = ground.to_global(Vector3(local.x, ground.height_at(local.x, local.z), local.z)).y
	if _crawling:
		global_position = at
	var phase := fposmod(_time / cycle_s, 1.0)
	var sway := sin(TAU * phase)
	var laughing := 1.0 if _laughing else 0.0
	var shudder := sin(_time * TAU * 5.0) * laughing
	_pose(&"Torso", Vector3(0.0, 0.05 * sway, 0.07 * sway + 0.04 * shudder), Vector3(0.0, 0.006 * absf(sway) + 0.004 * shudder, 0.0))
	for side in [&"L", &"R"]:
		_arm(side, fposmod(phase + (0.0 if side == &"L" else 0.5), 1.0))
		var out := -1.0 if side == &"L" else 1.0
		var drag := sin(TAU * (phase + (0.25 if side == &"L" else 0.75)))
		_pose(&"Thigh" + side, Vector3(0.06 * drag, 0.12 * drag * out, 0.0))
		_pose(&"Shin" + side, Vector3(-0.15 - 0.12 * maxf(drag, 0.0), 0.0, 0.0))
	_head()


# One arm, its hand reaching through the air while `p` < 0.4, then planted and pushed back:
# the shoulder and the elbow turn to put the wrist where the hand goes (two bones, in the side view).
func _arm(side: StringName, p: float) -> void:
	var upper: StringName = &"UpperArm" + side
	var fore: StringName = &"Forearm" + side
	var hand: StringName = &"Hand" + side
	if not _rest.has(upper) or not _rest.has(fore) or not _rest.has(hand):
		return
	var lift := 0.0
	var swing := 0.0
	if p < 0.4:
		var u := p / 0.4
		lift = sin(u * PI)
		swing = lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, u))
	else:
		swing = lerpf(1.0, -1.0, (p - 0.4) / 0.6)
	# In the shoulder's side view (y up, z ahead): the elbow and the wrist at rest.
	var elbow := _rest[fore].origin
	var wrist := _rest[hand].origin
	var bone1 := Vector2(elbow.z, elbow.y)
	var bone2 := Vector2(wrist.z, wrist.y)
	var goal := bone1 + bone2 + Vector2(reach_m * swing, lift_m * lift)
	var a := bone1.length()
	var b := bone2.length()
	var d := clampf(goal.length(), absf(a - b) + 0.001, a + b - 0.001)
	# The elbow bends up, above the line from shoulder to hand, as a crawling arm's does.
	var bend := acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var upper_angle := goal.angle() + bend
	var elbow_at := Vector2.from_angle(upper_angle) * a
	var fore_angle := (goal.normalized() * d - elbow_at).angle()
	var turn1 := bone1.angle() - upper_angle
	var turn2 := bone2.angle() - fore_angle - turn1
	_pose(upper, Vector3(turn1, 0.0, 0.0))
	_pose(fore, Vector3(turn2, 0.0, 0.0))
	# Flat on the ground while planted; hanging, fingers down, while it reaches.
	_pose(hand, Vector3(-(turn1 + turn2) + 0.7 * lift, 0.0, 0.0))


func _head() -> void:
	var head: Node3D = _parts.get(&"Head")
	if head == null:
		return
	if _time >= _next_twitch:
		_next_twitch = _time + rng.randf_range(0.5, 2.2)
		_twitch = Vector3(rng.randf_range(-0.15, 0.1), rng.randf_range(-0.15, 0.15), deg_to_rad(twitch_deg) * rng.randf_range(-1.0, 1.0))
	var look := Vector3.ZERO
	if watch != null:
		var to := head.get_parent_node_3d().global_transform.affine_inverse() * watch.global_position - _rest[&"Head"].origin
		look = Vector3(-clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.4, 0.5), clampf(atan2(to.x, to.z), -0.7, 0.7), 0.0)
	if _laughing:
		look += Vector3(0.2 * sin(_time * TAU * 5.0), 0.0, 0.12 * sin(_time * TAU * 3.0))
	_pose(&"Head", look + _twitch)


# A part turned by `euler` (radians, YXZ) about its joint and moved by `shift`, from its rest.
func _pose(part: StringName, euler: Vector3, shift := Vector3.ZERO) -> void:
	var node: Node3D = _parts.get(part)
	if node == null:
		return
	var rest := _rest[part]
	node.transform = Transform3D(rest.basis * Basis.from_euler(euler), rest.origin + shift)


func _collect(node: Node) -> void:
	var part := node as Node3D
	if part != null:
		_parts[StringName(part.name)] = part
		_rest[StringName(part.name)] = part.transform
	for child in node.get_children():
		_collect(child)
