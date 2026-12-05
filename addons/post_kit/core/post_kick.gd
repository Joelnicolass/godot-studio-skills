@tool
@icon("res://addons/post_kit/icons/post_kick.svg")
class_name PostKick
extends Resource
## One kind of screen kick for PostStack.fire(): a refraction ring that grows from a point and
## fades, and optionally a lens pulse (the whole picture bulges) and colour fringes toward the edges
## that fade with it. The strength passed to fire() scales the bend, the pulse and the fringes. One
## `.tres` per kind of event (a blast, a hit, a landing); `kicks/` has three to start from.

@export_group("Ring")
## Radius the ring reaches when it ends, in screen heights (1 = the whole height).
@export_range(0.0, 2.0, 0.01, "suffix:screens") var ring_radius: float = 0.6
## How far the ring bends the picture at its start, in screen heights (it fades to 0). 0 = no ring.
@export_range(0.0, 0.1, 0.001, "suffix:screens") var ring_bend: float = 0.02
## How long the ring lives.
@export_range(0.05, 3.0, 0.01, "suffix:s") var ring_s: float = 0.45
## Shape of the ring's growth over its life.
@export var ring_transition: Tween.TransitionType = Tween.TRANS_QUAD
## Which end of the growth the shape eases.
@export var ring_ease: Tween.EaseType = Tween.EASE_OUT

@export_group("Lens")
## How much the whole picture bulges at the start (negative: it pinches; 0 = none). It fades to 0
## over lens_s.
@export_range(-1.0, 1.0, 0.01) var lens_pulse: float = 0.0
## How long the lens pulse lasts.
@export_range(0.05, 3.0, 0.01, "suffix:s") var lens_s: float = 0.3
## Colour fringes toward the edges at the start, in pixels at 1080 lines (0 = none).
@export_range(0.0, 40.0, 0.1, "suffix:px") var fringe_px: float = 4.0
## How long the colour fringes last.
@export_range(0.05, 3.0, 0.01, "suffix:s") var fringe_s: float = 0.3
