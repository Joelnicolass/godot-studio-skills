extends RefCounted

## Base of every PostKit test file: `check(cond, what)` records one result. The runner calls each `test_*` method.
## The builders make what a game has: a camera looking down -Z, a sun, and a PostStack, in the tree.

const BLAST := preload("res://addons/post_kit/kicks/blast.tres")
const HIT := preload("res://addons/post_kit/kicks/hit.tres")
const BOOM := preload("res://addons/post_kit/kicks/boom.tres")
const LOW := preload("res://addons/post_kit/presets/low.tres")
const MEDIUM := preload("res://addons/post_kit/presets/medium.tres")
const HIGH := preload("res://addons/post_kit/presets/high.tres")
const LOOK := preload("res://addons/post_kit/looks/default.tres")

var fails: int = 0
var passes: int = 0
var tree: SceneTree


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL %s" % what)


## A world with a current camera at the origin looking down -Z, a sun whose light comes from up ahead (its +Z points
## up and forward), and a PostStack using both; in the tree under a fresh Node3D, `_ready` run. `setup(stack)` runs
## before it enters the tree.
func stack_in_tree(setup := Callable()) -> PostStack:
	var holder := Node3D.new()
	holder.name = "Holder"
	var camera := Camera3D.new()
	camera.name = "Camera"
	holder.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# +Z (toward the light) up 20 degrees and ahead (-Z): the sun is in front of the camera, a little up.
	sun.basis = Basis.looking_at(Vector3(0.0, -sin(deg_to_rad(20.0)), cos(deg_to_rad(20.0))))
	holder.add_child(sun)
	var stack := PostStack.new()
	stack.name = "PostStack"
	stack.camera = camera
	stack.sun = sun
	holder.add_child(stack)
	if setup.is_valid():
		setup.call(stack)
	tree.root.add_child(holder)
	camera.make_current()
	return stack


func camera_of(stack: PostStack) -> Camera3D:
	return stack.camera


## Frees the stack's holder (what stack_in_tree() added).
func drop(stack: PostStack) -> void:
	var holder := stack.get_parent()
	holder.get_parent().remove_child(holder)
	holder.free()


## The value a switch has now in the pass that draws its effect.
func switch_of(stack: PostStack, effect: PostStack.Effect) -> bool:
	var shade := effect == PostStack.Effect.AO or effect == PostStack.Effect.CONTACT_SHADOWS
	var drawn := stack.shade_material() if shade else stack.material()
	return drawn.get_shader_parameter(PostStack.SWITCHES[effect])


func frames(count: int) -> void:
	for i in count:
		await tree.process_frame
