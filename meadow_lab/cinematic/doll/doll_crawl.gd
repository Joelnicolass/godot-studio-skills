class_name DollCrawl
extends Node3D

## The doll of the horror beat: plays doll.blend's own animations, Crawl and Laugh, made in Blender
## (a Rotoscope beside it plays them in steps). Crawl's root motion carries it forward, on the
## Rotoscope's steps (connect its `stepped` to `step_root_motion`); this keeps it on the ground and
## says where its face is. Its hair swings on its own (HairSprings), in the
## Rotoscope's steps like the rest of it.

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
var _on_ground := Vector2.INF


## Starts crawling ahead (its +z).
func crawl() -> void:
	animations.play(crawl_animation, blend_s)


## Freezes where it is.
func stop() -> void:
	animations.pause()


## Moves it by the root motion the animations made since the last call, along its own facing. Its
## root bone comes from Blender turned over (-90°, 180°), so the motion is taken in the doll's own
## axes, not turned back by the root's rotation as Godot's recipe (and RotoKit's
## root_motion_body) does.
func step_root_motion(_moved_s := 0.0) -> void:
	# Paused, the player keeps its last root motion: it would carry the doll on.
	if not animations.is_playing():
		return
	global_position += global_basis * animations.get_root_motion_position()
	quaternion = (quaternion * animations.get_root_motion_rotation()).normalized()


## Laughs, and the laugh plays.
func laugh() -> void:
	animations.play(laugh_animation, blend_s)
	if laugh_sound != null and laugh_sound.stream != null:
		laugh_sound.play()


## The middle of its face, in the world.
func face_position() -> Vector3:
	var bone := skeleton.find_bone(head_bone)
	if bone < 0:
		return global_position
	var turned := skeleton.get_bone_global_pose(bone) * skeleton.get_bone_global_rest(bone).affine_inverse()
	return skeleton.global_transform * (turned * face_at)


func _process(_delta: float) -> void:
	var at := Vector2(global_position.x, global_position.z)
	if ground == null or at == _on_ground:
		return
	_on_ground = at
	var local := ground.to_local(global_position)
	global_position.y = ground.to_global(Vector3(local.x, ground.height_at(local.x, local.z), local.z)).y
