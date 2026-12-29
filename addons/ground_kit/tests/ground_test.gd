extends RefCounted

## Base of every GroundKit test file: `check(cond, what)` records one result. The runner calls each `test_*` method.

const BOOT := preload("res://addons/ground_kit/marks/boot.tres")

var fails: int = 0
var passes: int = 0
var tree: SceneTree


func check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL %s" % what)


## Draws, `frames` times. By hand: macOS stops drawing a window that another one covers.
func drawn(frames := 1) -> void:
	for i in frames:
		await tree.process_frame
		RenderingServer.force_draw(false, 0.02)


## A layer without textures.
func layer(softness: float, rim := 1.0, holds_shape := 1.0) -> GroundLayer:
	var made := GroundLayer.new()
	made.softness = softness
	made.rim = rim
	made.holds_shape = holds_shape
	return made


## A ground in the scene: 16 m wide, rising half a meter per meter to the right, rock on its left half and `right` on
## the other.
func slope_ground(right: GroundLayer) -> SoftGround3D:
	var heights := Image.create_empty(32, 32, false, Image.FORMAT_RF)
	var cover := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			heights.set_pixel(x, y, Color((x + 0.5) * 0.25, 0.0, 0.0))
			cover.set_pixel(x, y, Color(1.0, 0.0, 0.0, 0.0) if x < 16 else Color(0.0, 1.0, 0.0, 0.0))
	var ground := SoftGround3D.new()
	ground.layers = [layer(0.0), right]
	tree.root.add_child(ground)
	ground.set_shape(heights, cover, Rect2(-8.0, -8.0, 16.0, 16.0))
	return ground
