@tool
@icon("res://addons/jiggle_kit/icons/jiggle_profile.svg")
class_name JiggleProfile
extends Resource

## How a soft thing moves: how firmly its held side stays put (a hat's band on the head, an ear's
## root), how soft the rest is and its tip softest of all, how much its parts pull on each other,
## and how gravity and the air pull it. Frequencies are springs: 1 Hz wobbles slowly, 12 Hz barely
## moves. Damping: 1 settles with no overshoot, lower wobbles more before it settles. Gravity and
## the cap are in the world (m/s², m), whatever the node's scale: scale them for a far smaller or
## bigger thing. Changing a number shows at once, also while it moves. The defaults are a hat
## (presets/hat.tres).

@export_group("Held side")
## Spring of the held layer to its place (high = it stays put, like a hat's band on the head).
@export_range(0.1, 30.0, 0.1, "or_greater", "suffix:Hz") var held_hz := 12.0:
	set(value):
		held_hz = value
		emit_changed()
## Damping of the held layer.
@export_range(0.0, 2.0, 0.01) var held_damping := 1.0:
	set(value):
		held_damping = value
		emit_changed()

@export_group("Soft part")
## Spring of the soft part's edges to their place: lower = softer, slower wobble.
@export_range(0.1, 15.0, 0.05, "or_greater", "suffix:Hz") var soft_hz := 1.8:
	set(value):
		soft_hz = value
		emit_changed()
## Spring of the tip (the middle of the side opposite the held one: a hat's crown, an ear's end).
@export_range(0.1, 15.0, 0.05, "or_greater", "suffix:Hz") var tip_hz := 1.5:
	set(value):
		tip_hz = value
		emit_changed()
## Damping of the soft part.
@export_range(0.0, 2.0, 0.01) var soft_damping := 0.3:
	set(value):
		soft_damping = value
		emit_changed()

@export_group("As one piece")
## Pull between neighbouring parts: higher = it bends as a whole instead of each part on its own.
@export_range(0.0, 15.0, 0.05, "or_greater", "suffix:Hz") var shape_hz := 2.5:
	set(value):
		shape_hz = value
		emit_changed()
## Damping between neighbouring parts.
@export_range(0.0, 2.0, 0.01) var shape_damping := 0.15:
	set(value):
		shape_damping = value
		emit_changed()

@export_group("World")
## Pull down, more the farther from the held side (a little: it droops; a lot: it hangs).
@export_range(0.0, 30.0, 0.1, "or_greater", "suffix:m/s²") var gravity_m_s2 := 2.0:
	set(value):
		gravity_m_s2 = value
		emit_changed()
## Air drag a second, more the farther from the held side: at speed the soft part sags back.
@export_range(0.0, 20.0, 0.01, "or_greater", "suffix:1/s") var air_drag_per_s := 0.8:
	set(value):
		air_drag_per_s = value
		emit_changed()
## Farthest a part strays from its place.
@export_range(0.01, 2.0, 0.01, "or_greater", "suffix:m") var max_offset_m := 0.3:
	set(value):
		max_offset_m = value
		emit_changed()
