class_name DollCrawl
extends Node3D

## The doll of the horror beat: plays doll.blend's own animations, Crawl and Laugh, made in Blender
## (a Rotoscope beside it plays them in steps, and moves it by Crawl's root motion: its
## root_motion_body). This keeps it on the ground in the same steps (connect the Rotoscope's
## `stepped` to `on_step`) and says where its face is. A model whose crawl has no root motion (the
## krasue, which floats) moves itself at `float_speed`, and one with no laugh of its own shakes its
## head (`laugh_shake`). Its hair swings on its own (HairKit's
## HairLocks3D), in the Rotoscope's steps like the rest of it.

## The doll's animations, from doll.blend.
@export var animations: AnimationPlayer
## The doll's bones.
@export var skeleton: Skeleton3D
## Its laugh: plays when it laughs, once it has a stream.
@export var laugh_sound: AudioStreamPlayer3D
## The ground, so it follows the slope. Empty: it keeps its height.
@export var ground: MeadowGround
@export var crawl_animation := &"Crawl"
@export var laugh_animation := &"Laugh"
## The time from one animation to the next (s).
@export_range(0.0, 1.0, 0.01, "suffix:s") var blend_s := 0.15
## The bone that carries the face, and the middle of the face at rest, in the doll's space (m).
@export var head_bone := &"Head"
@export var face_at := Vector3(0.0, 0.27, 0.29)
## For a model whose crawl has no root motion: how fast it moves itself ahead (+z) as it crawls, on
## the Rotoscope's steps, times the animations' speed_scale (m/s). 0: Crawl's root motion moves it.
@export_range(0.0, 5.0, 0.01, "suffix:m/s") var float_speed := 0.0
## Shakes its head as it laughs, for a model with no laugh of its own. Empty: the laugh animation does.
@export var laugh_shake: HeadShake
## Its MistStirrer3D: it glides after the doll instead of going in the Rotoscope's jumps, so the mist
## takes the doll's own speed. A jump is a jolt of metres a second in one frame, which heaps the mist
## up into a wall in front of it. A jump of more than a metre (the doll put somewhere) it takes at once.
@export var glide: Node3D
## How quickly it catches up with the doll (higher: quicker).
@export_range(1.0, 60.0, 0.5) var glide_follow := 4.0
var _on_ground := Vector2.INF
var _moving := false
var _glide_offset := Transform3D()


func _ready() -> void:
	if glide != null:
		_glide_offset = glide.transform
		glide.top_level = true
		glide.global_transform = global_transform * _glide_offset


## Starts crawling ahead (its +z).
func crawl() -> void:
	_moving = true
	_shake(false)
	animations.play(crawl_animation, blend_s)


## Freezes where it is.
func stop() -> void:
	_moving = false
	_shake(false)
	animations.pause()


## On each of the Rotoscope's steps: it floats ahead by the time the step took (with `float_speed`),
## and is put on the ground at once, after the step moved it: what follows it moves once a step.
func on_step(moved_s := 0.0) -> void:
	if _moving and float_speed > 0.0:
		global_position += global_basis.z.normalized() * float_speed * animations.speed_scale * moved_s
	_keep_on_ground()


## Laughs, and the laugh plays.
func laugh() -> void:
	_moving = false
	animations.play(laugh_animation, blend_s)
	_shake(true)
	if laugh_sound != null and laugh_sound.stream != null:
		laugh_sound.play()


## The middle of its face, in the world.
func face_position() -> Vector3:
	var bone := skeleton.find_bone(head_bone)
	if bone < 0:
		return global_position
	# The face at rest, from the doll's space into the skeleton's (a model's skeleton can lie turned
	# under it), then turned as the head is now.
	var at_rest := skeleton.global_transform.affine_inverse() * (global_transform * face_at)
	var turned := skeleton.get_bone_global_pose(bone) * skeleton.get_bone_global_rest(bone).affine_inverse()
	return skeleton.global_transform * (turned * at_rest)


func _process(delta: float) -> void:
	if glide != null:
		var goal := global_transform * _glide_offset
		if glide.global_position.distance_to(goal.origin) > 1.0:
			glide.global_transform = goal
		else:
			glide.global_transform = glide.global_transform.interpolate_with(goal, 1.0 - exp(-glide_follow * delta))
	_keep_on_ground()


func _keep_on_ground() -> void:
	var at := Vector2(global_position.x, global_position.z)
	if ground == null or at == _on_ground:
		return
	_on_ground = at
	var local := ground.to_local(global_position)
	global_position.y = ground.to_global(Vector3(local.x, ground.height_at(local.x, local.z), local.z)).y


func _shake(on: bool) -> void:
	if laugh_shake != null:
		laugh_shake.shaking = on
