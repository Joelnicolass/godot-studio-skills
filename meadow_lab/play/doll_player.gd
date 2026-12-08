class_name DollPlayer
extends Node

## The doll as a character to play among the meadow's firs, seen from behind by the meadow's
## OrbitCamera (drag to look around, the wheel to come closer). The move actions (WASD, the arrows,
## the left stick) crawl it the way the camera looks; `hurry` (Shift, the right trigger) crawls it
## faster. It moves only by its Crawl's root motion (DollCrawl.step_root_motion) and turns on the
## Rotoscope's steps, so all of it goes in the doll's jumps; let go, it holds its pose. It keeps out
## of the trees' trunks and within `roam_radius_m` of where it starts. Give the camera a
## `target_follow`, so the view glides after the jumps.

@export var doll: DollCrawl
## The doll's: it turns and keeps out of the trunks on its steps.
@export var rotoscope: Rotoscope
## The view the moves are read in: forward goes away from it.
@export var camera: Camera3D
## The trees it goes round (MeadowTrees.trunks()).
@export var woods: Array[MeadowTrees] = []
## How fast it turns toward where it is sent (°/s).
@export_range(10.0, 720.0, 5.0, "suffix:°/s") var turn_deg_s := 160.0
## How fast it crawls: 1 as Crawl was made; holding `hurry`, this many times more.
@export_range(0.1, 4.0, 0.05) var crawl_speed := 1.0
@export_range(1.0, 4.0, 0.05) var hurry_speed := 2.5
## Its own width, kept from the trunks (m).
@export_range(0.0, 1.0, 0.01, "suffix:m") var body_radius_m := 0.2
## How far from where it starts it may go (m): farther out the meadow's ground rises into a rim.
@export_range(5.0, 500.0, 1.0, "suffix:m") var roam_radius_m := 100.0
@export_group("Actions")
@export var forward := &"crawl_forward"
@export var back := &"crawl_back"
@export var left := &"crawl_left"
@export var right := &"crawl_right"
@export var hurry := &"crawl_hurry"

## Crawling now (sent somewhere), and hurrying as it does: for what reacts to it (CrawlJolts).
var crawling: bool:
	get:
		return _crawling
var hurrying := false

var _wish := Vector3.ZERO
var _crawling := false
var _home := Vector2.ZERO
# Each trunk: its foot (x, z) and its radius.
var _trunks: Array[Vector3] = []


func _ready() -> void:
	_home = Vector2(doll.global_position.x, doll.global_position.z)
	for trees in woods:
		_trunks.append_array(trees.trunks())
	rotoscope.stepped.connect(_on_stepped)
	# It starts on Crawl's first pose, held.
	doll.animations.play(doll.crawl_animation)
	doll.animations.seek(0.0, true)
	doll.stop()


func _process(_delta: float) -> void:
	var move := Input.get_vector(left, right, forward, back)
	var ahead := -camera.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var side := Vector3(-ahead.z, 0.0, ahead.x)
	_wish = side * move.x - ahead * move.y
	var sent := _wish.length() > 0.2
	if sent != _crawling:
		_crawling = sent
		if sent:
			doll.crawl()
		else:
			doll.stop()
	hurrying = sent and Input.is_action_pressed(hurry)
	doll.animations.speed_scale = crawl_speed * (hurry_speed if hurrying else 1.0)


# After the doll's own step (its root motion): it turns toward where it is sent, and keeps out.
func _on_stepped(moved_s: float) -> void:
	if _crawling:
		# The doll crawls along its +z.
		var facing := doll.global_basis.z
		var off := wrapf(atan2(_wish.x, _wish.z) - atan2(facing.x, facing.z), -PI, PI)
		var most := deg_to_rad(turn_deg_s) * moved_s
		doll.rotate_y(clampf(off, -most, most))
	var at := Vector2(doll.global_position.x, doll.global_position.z)
	var was := at
	for trunk in _trunks:
		var foot := Vector2(trunk.x, trunk.y)
		var reach := trunk.z + body_radius_m
		var away := at - foot
		if away.length_squared() < reach * reach and not away.is_zero_approx():
			at = foot + away.normalized() * reach
	at = _home + (at - _home).limit_length(roam_radius_m)
	if at != was:
		doll.global_position = Vector3(at.x, doll.global_position.y, at.y)
