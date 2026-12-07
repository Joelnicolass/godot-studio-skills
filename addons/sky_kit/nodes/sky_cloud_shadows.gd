@tool
@icon("res://addons/sky_kit/icons/sky_cloud_shadows.svg")
class_name SkyCloudShadows
extends Node
## The clouds' shadows on the ground: where the cloud deck hides the sun, the world is darker, and the
## shadows drift with the clouds. The deck is the one a SkyComposer's cloud layer casts
## (skykit_deck); with none, there is nothing to draw and this node costs nothing.
##
## Two ways, the same shadows: [member on_everything] draws them over everything the camera sees with
## no change to any material (one pass over the screen that reads its depth, in every renderer, the
## web's included); off, only a game's own shaders that include shaders/sky_shadows.gdshaderinc show
## them (in light(), on the sun only: the exact way). It writes skykit_shadows for both.
##
## The pass is drawn through the RenderingServer, so nothing is added to the scene, and it shows in
## the editor's 3D view too. Presentation only: with no display (a dedicated server) it draws nothing.

## How far around the camera the pass's box reaches (it moves with the camera, so it is never culled).
const FAR_M := 10000.0
const SHADER := preload("res://addons/sky_kit/shaders/sky_cloud_shadows.gdshader")

## How dark a shadow is: 0 none, 1 black where only the sun lit.
@export_range(0.0, 1.0, 0.01) var darkness := 0.5
## How far from the camera the shadows reach: they fade out before it (far away the clouds' shape is
## finer than a pixel). 0: no limit.
@export_range(0.0, 100000.0, 10.0, "or_greater", "suffix:m") var reach := 6000.0
## Draws the shadows over everything the camera sees, with no change to any material. Off: only
## shaders that include sky_shadows.gdshaderinc show them (with it on they leave them to the pass,
## so nothing is darkened twice).
@export var on_everything := true:
	set(value):
		on_everything = value
		update_configuration_warnings()
## The camera the pass follows. Empty: the viewport's current camera.
@export var camera: Camera3D
## The visual layers the pass is drawn on: a camera whose cull mask leaves them out gets no shadows.
@export_flags_3d_render var layers := 1:
	set(value):
		layers = value
		if _instance.is_valid():
			RenderingServer.instance_set_layer_mask(_instance, layers)
## Shows the pass in the editor's 3D view.
@export var preview_in_editor := true

var _material: ShaderMaterial
var _instance := RID()
var _quad: QuadMesh
var _scenario := RID()
var _at := Vector3.INF
var _shown := false
var _warm := true
var _written := {}


func _enter_tree() -> void:
	SkyGlobals.declare()
	_written.clear()
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		# First among the transparent things: glass and particles drawn after it are not darkened.
		_material.render_priority = Material.RENDER_PRIORITY_MIN
	_make_instance()
	_warm = true


func _exit_tree() -> void:
	_free_instance()
	# No pass: a game's shader that includes sky_shadows.gdshaderinc darkens by itself again.
	_written.clear()
	SkyGlobals.write(&"skykit_shadows", Vector4(darkness, reach, 0.0, 0.0), _written)


func _process(_delta: float) -> void:
	var view := _view_camera()
	_follow(view)
	var draws := _draws()
	var pass_on := on_everything and _instance.is_valid()
	SkyGlobals.write(&"skykit_shadows", Vector4(darkness, reach, 1.0 if pass_on else 0.0, 0.0), _written)
	_show(draws)


## Whether the pass draws now: on everything, with a deck, something to darken (and its first frame,
## so the shader is ready).
func is_drawing() -> bool:
	return _shown


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	var deck: Vector4 = SkyGlobals.value(&"skykit_deck")
	if deck.x <= 0.0:
		out.append("No cloud deck casts shadows: give a SkyComposer's recipe a cloud layer (one that casts).")
	if is_inside_tree():
		var root := get_tree().edited_scene_root if Engine.is_editor_hint() else get_tree().current_scene
		if root != null:
			for node in root.find_children("*", "SkyCloudShadows", true, false):
				if node != self:
					out.append("Another SkyCloudShadows (%s) writes the same shadows: keep one." % node.name)
					break
	return out


func _draws() -> bool:
	if not on_everything or not _instance.is_valid():
		return false
	if Engine.is_editor_hint() and not preview_in_editor:
		return false
	if _warm:
		_warm = false
		return true
	var deck: Vector4 = SkyGlobals.value(&"skykit_deck")
	var sun: Vector4 = SkyGlobals.value(&"skykit_sun")
	return darkness > 0.0 and deck.x > 0.0 and sun.w > 0.0 and sun.y > 0.0


func _show(draws: bool) -> void:
	if draws == _shown or not _instance.is_valid():
		return
	_shown = draws
	RenderingServer.instance_set_visible(_instance, draws)


func _make_instance() -> void:
	if _instance.is_valid() or _headless():
		return
	var world := _world_of(_view_camera())
	if world == null:
		return
	_quad = QuadMesh.new()
	_quad.size = Vector2(2.0, 2.0)
	_scenario = world.scenario
	_at = Vector3.INF
	_instance = RenderingServer.instance_create2(_quad.get_rid(), _scenario)
	RenderingServer.instance_geometry_set_material_override(_instance, _material.get_rid())
	# A box around the camera (_follow moves it there): never culled, and the camera's layers still
	# count.
	RenderingServer.instance_set_custom_aabb(_instance, AABB(Vector3.ONE * -FAR_M, Vector3.ONE * 2.0 * FAR_M))
	RenderingServer.instance_geometry_set_cast_shadows_setting(_instance, RenderingServer.SHADOW_CASTING_SETTING_OFF)
	RenderingServer.instance_set_layer_mask(_instance, layers)
	RenderingServer.instance_set_visible(_instance, false)
	_shown = false


func _free_instance() -> void:
	if _instance.is_valid():
		RenderingServer.free_rid(_instance)
	_instance = RID()
	_scenario = RID()
	_shown = false


# The pass goes where the view is: into its world and its box around the camera.
func _follow(view: Camera3D) -> void:
	if not _instance.is_valid():
		_make_instance()
		if not _instance.is_valid():
			return
	var world := _world_of(view)
	if world != null and world.scenario != _scenario:
		_scenario = world.scenario
		RenderingServer.instance_set_scenario(_instance, _scenario)
	var at := view.global_position if view != null else Vector3.ZERO
	if at != _at:
		_at = at
		RenderingServer.instance_set_transform(_instance, Transform3D(Basis.IDENTITY, at))


func _world_of(view: Camera3D) -> World3D:
	var world := view.get_world_3d() if view != null else null
	if world == null and is_inside_tree():
		world = get_viewport().find_world_3d()
	return world


func _view_camera() -> Camera3D:
	if Engine.is_editor_hint():
		# Looked up by name: EditorInterface is not in an exported game.
		var editor := Engine.get_singleton(&"EditorInterface")
		if editor == null:
			return null
		var viewport: SubViewport = editor.call(&"get_editor_viewport_3d", 0)
		return viewport.get_camera_3d() if viewport != null else null
	if is_instance_valid(camera) and camera.is_inside_tree():
		return camera
	return get_viewport().get_camera_3d() if is_inside_tree() else null


static func _headless() -> bool:
	return DisplayServer.get_name() == "headless"
