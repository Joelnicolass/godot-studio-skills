class_name FlameOutline
extends RefCounted
## The shape of some bodies as a camera sees them, for a fire that burns around them (`Flames3D` uses it). An eye of its
## own draws only those meshes, white or not at all, in a small texture. The scene's nodes are not touched.

# Layers that no camera of a game draws (Godot's have 20): each fire sees only the bodies it burns.
const FIRST_LAYER := 20
const LAYERS := 12
# Closer than this the sheet would be cut by the camera.
const NEAREST_M := 0.1

static var _made := 0

var _meshes: Array[GeometryInstance3D] = []
var _layer := 0
var _view: SubViewport
var _eye: Camera3D


func _init() -> void:
	_layer = 1 << (FIRST_LAYER + _made % LAYERS)
	_made += 1


## The bodies are every mesh in `roots`.
func take(roots: Array[Node]) -> void:
	_mark(false)
	_meshes.clear()
	for root in roots:
		if root != null:
			_gather(root)
	_mark(_view != null)


func is_empty() -> bool:
	return _meshes.is_empty()


## The box around them, in the world.
func box() -> AABB:
	var out := AABB()
	for mesh in _meshes:
		if is_instance_valid(mesh) and mesh.is_inside_tree():
			var own := mesh.global_transform * mesh.get_aabb()
			out = own if out.size == Vector3.ZERO else out.merge(own)
	return out


## Makes its eye and its texture, of `pixels`, as a child of `parent`.
func build(parent: Node, pixels: Vector2i) -> void:
	_view = SubViewport.new()
	_view.name = "Bodies"
	_view.size = pixels
	_view.transparent_bg = true
	_view.positional_shadow_atlas_size = 0
	_view.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_eye = Camera3D.new()
	_eye.cull_mask = _layer
	# Nothing of the scene's sky, fog or effects: only the shape matters.
	_eye.environment = Environment.new()
	_eye.compositor = Compositor.new()
	_eye.attributes = CameraAttributesPractical.new()
	_eye.near = 0.03
	_view.add_child(_eye)
	parent.add_child(_view, false, Node.INTERNAL_MODE_BACK)
	_mark(true)


func unbuild() -> void:
	if _view == null:
		return
	_mark(false)
	_view.queue_free()
	_view = null
	_eye = null


func resize(pixels: Vector2i) -> void:
	if _view != null:
		_view.size = pixels


func texture() -> Texture2D:
	return _view.get_texture() if _view != null else null


## Draws them once more, with this frame.
func draw() -> void:
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


## The way the window faces: x to its right, y up.
func plane() -> Basis:
	return _eye.global_basis


## Looks at `middle` from `camera` through a window of `tall` metres there. Returns where to hang that window, `half`
## metres in front of the bodies, so that what is in it is seen in its place.
func look(camera: Camera3D, middle: Vector3, tall: float, half: float) -> Transform3D:
	var is_flat := camera.projection == Camera3D.PROJECTION_ORTHOGONAL
	var from := middle + camera.global_basis.z * (half + 1.0) if is_flat else camera.global_position
	var ahead := from.direction_to(middle)
	if ahead == Vector3.ZERO:
		ahead = -camera.global_basis.z
	# Closer than this the window would open more than an eye can.
	var away := maxf(from.distance_to(middle), tall * 0.3)
	var up := Vector3.UP if absf(ahead.y) < 0.999 else camera.global_basis.y
	_eye.look_at_from_position(from, from + ahead, up)
	_eye.far = away + half + 1.0
	if is_flat:
		_eye.projection = Camera3D.PROJECTION_ORTHOGONAL
		_eye.size = tall
	else:
		_eye.projection = Camera3D.PROJECTION_PERSPECTIVE
		_eye.fov = rad_to_deg(2.0 * atan(tall * 0.5 / away))
	var hangs := maxf(away - half, minf(away, NEAREST_M))
	return Transform3D(_eye.global_basis * (1.0 if is_flat else hangs / away), from + ahead * hangs)


func _gather(from: Node) -> void:
	# Another fire is not a body, and neither are sparks.
	if from.has_method(&"flare") and &"fluid" in from:
		return
	var mesh := from as GeometryInstance3D
	if mesh != null and not from is GPUParticles3D and not from is CPUParticles3D:
		_meshes.append(mesh)
	for child in from.get_children():
		_gather(child)


# Only in the renderer: the layers of the scene's nodes stay as they were, and nothing is saved.
func _mark(burns: bool) -> void:
	for mesh in _meshes:
		if is_instance_valid(mesh):
			RenderingServer.instance_set_layer_mask(mesh.get_instance(), mesh.layers | (_layer if burns else 0))
