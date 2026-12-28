@tool
@icon("res://addons/grass_kit/icons/grass_sway.svg")
class_name GrassSway
extends Resource

## How one kind of prop moves in GrassKit's wind (a tree, a bush, maize, a fence): how far its top
## bends away, from what height it moves fully, and how it swings back and forth on its own. The
## shaders that include `wind/grass_sway.gdshaderinc` (`sway_leaves.gdshader`, `sway_solid.gdshader`,
## or the game's own) read it:
## - in a MultiMesh, per instance: `GrassSway.prepare(multimesh)` once, then `write_to(multimesh, i)`
##   for each instance. A tree's bark and leaves, two materials, bend as one.
## - models drawn on their own: their materials in `materials`; it writes its numbers to them, in the
##   editor too (or `apply_to(material)` from code).
## Keep it on the game's type of prop (an `@export var sway: GrassSway`), one per kind: its numbers
## live here only.

## How far the top bends away from the wind in a full gust at the wind's strength 1 (0: still, like
## a rock); less in a breeze. The gusts of the grass roll through it.
@export_range(0.0, 4.0, 0.01, "or_greater", "suffix:m") var bend_m := 0.0:
	set(value):
		bend_m = value
		_changed()
## The height above its foot where it moves fully; lower parts move less (by the square). It also
## caps the lean (a share of this height, the material's max_lean).
@export_range(0.05, 40.0, 0.05, "or_greater", "suffix:m") var height_m := 1.0:
	set(value):
		height_m = value
		_changed()
## How far the top swings back and forth on its own at the wind's strength 1, each model at its own
## phase so neighbours never move as one (up to half again as much in a gust).
@export_range(0.0, 2.0, 0.01, "suffix:m") var wobble_m := 0.0:
	set(value):
		wobble_m = value
		_changed()
## Back-and-forth swings a second (tall plants swing slower).
@export_range(0.0, 3.0, 0.01, "suffix:Hz") var wobble_hz := 0.5:
	set(value):
		wobble_hz = value
		_changed()
@export_group("Branches")
## For `materials` only: how far the outer parts of a crown sway around the trunk, as a share of the
## bend. Written to all of them, so the wood of the branches goes with its leaves. Below 0 each
## material keeps its own `branch_*`.
@export_range(-1.0, 0.5, 0.005) var branch_sway := -1.0:
	set(value):
		branch_sway = value
		_changed()
## How many times a second the branches go back and forth.
@export_range(0.0, 4.0, 0.05, "suffix:Hz") var branch_hz := 0.7:
	set(value):
		branch_hz = value
		_changed()
## How far from the trunk they sway fully.
@export_range(0.1, 20.0, 0.1, "suffix:m") var branch_reach_m := 4.0:
	set(value):
		branch_reach_m = value
		_changed()
@export_group("")
## For `materials` only: they stay sharp while the wind moves them with TAA, FSR 2 or MetalFX: Godot works out
## each vertex twice. Off, a frame costs less and a strong wind leaves a soft trail behind them. It can change
## in play (a graphics option). Only for Forward+; the editor always draws them sharp.
@export var sharp_in_wind := true:
	set(value):
		sharp_in_wind = value
		_changed()
## Materials of models of this kind drawn on their own (no MultiMesh): it writes its numbers to their
## sway_* uniforms whenever they change.
@export var materials: Array[ShaderMaterial] = []:
	set(value):
		materials = value
		_changed()


## Turns on what a MultiMesh needs to carry a GrassSway per instance. Call it before setting
## `instance_count`. It also turns on instance colours (each one white, `write_to`): in
## Compatibility, Godot (4.7 and 4.8) hands a MultiMesh's custom data to COLOR when it has no instance colours.
static func prepare(multimesh: MultiMesh) -> void:
	multimesh.use_custom_data = true
	multimesh.use_colors = true


## The instance custom data the sway shaders read: x wobble (m), y wobble (Hz), z bend (m), w height
## (m). A value that is all 0 means "no custom data" (the material's own sway).
func custom_data() -> Color:
	return Color(wobble_m, wobble_hz, bend_m, height_m)


## Writes this sway to instance `index` of `multimesh` (prepared with `prepare`), and a white
## instance colour.
func write_to(multimesh: MultiMesh, index: int) -> void:
	multimesh.set_instance_custom_data(index, custom_data())
	multimesh.set_instance_color(index, Color.WHITE)


## Writes this sway to a material of a model drawn on its own (no MultiMesh). `materials` does it for
## the ones listed there.
func apply_to(material: ShaderMaterial) -> void:
	if material == null:
		return
	material.set_shader_parameter(&"sway_bend_m", bend_m)
	material.set_shader_parameter(&"sway_height_m", height_m)
	material.set_shader_parameter(&"sway_wobble_m", wobble_m)
	material.set_shader_parameter(&"sway_wobble_hz", wobble_hz)
	if branch_sway >= 0.0:
		material.set_shader_parameter(&"branch_sway", branch_sway)
		material.set_shader_parameter(&"branch_hz", branch_hz)
		material.set_shader_parameter(&"branch_reach_m", branch_reach_m)
	GrassMotion.apply(material, sharp_in_wind)


func _changed() -> void:
	for material in materials:
		apply_to(material)
	emit_changed()
