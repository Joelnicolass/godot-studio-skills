@tool
@icon("res://addons/prop_kit/icons/prop_tree_levels.svg")
class_name PropTreeLevels
extends Resource

## How far each level of a tree, or of any other prop, is drawn. The name of a mesh in its scene is its level:
##     Near      up to `near_m`: all the detail
##     Middle    from `near_m` to `far_m`: a lighter one
##     Far       from `far_m` on: whatever takes its place, like a picture
##     Shadow    up to `shadow_m`: not seen, it only casts the shadow of the whole prop
##     any other from right here to `far_m`
## Props that share a material share its levels: the last ones to be drawn decide. Every distance is from the camera to
## the foot of the prop.

## Up to here a prop has all of its detail; farther, a lighter mesh.
@export_range(2.0, 100.0, 0.5, "or_greater", "suffix:m") var near_m := 11.0:
	set(value):
		near_m = value
		emit_changed()
## Up to here there is a prop at all. 0: always. Set it where something else takes over, like pictures of the tree.
@export_range(0.0, 1000.0, 1.0, "or_greater", "suffix:m") var far_m := 0.0:
	set(value):
		far_m = value
		emit_changed()
## How many meters one level takes to melt into the next one.
@export_range(0.5, 10.0, 0.5, "suffix:m") var melt_m := 6.0:
	set(value):
		melt_m = value
		emit_changed()
## Up to here props cast a shadow. 0: none of them does.
@export_range(0.0, 200.0, 1.0, "or_greater", "suffix:m") var shadow_m := 40.0:
	set(value):
		shadow_m = value
		emit_changed()


## Where the last level ends, for the shaders and the engine: a huge number when it never does.
func end_m() -> float:
	return far_m if far_m > 0.0 else 1.0e6
