@tool
@icon("res://addons/post_kit/icons/post_preset.svg")
class_name PostPreset
extends Resource
## Which effects of a PostStack run: one `.tres` per quality level. An effect that is off costs
## nothing; a pass with nothing to draw hides. `presets/` has low, medium and high (see the README's
## costs). How each effect looks is in the stack's look, not here. A switch changed here (in the
## inspector too) emits `changed`: the stacks using it follow at once.

## Soft blur of the far background (8 colour and 8 depth taps a pixel, where it blurs).
@export var dof: bool = true:
	set(value):
		dof = value
		emit_changed()
## Radial blur toward where the view is heading, while PostStack.speed_amount is over 0 (8 colour taps).
@export var speed_blur: bool = true:
	set(value):
		speed_blur = value
		emit_changed()
## Streaks on the brightest pixels: the sun, lamps, emissive things (26 colour taps at the look's
## glare_taps of 8).
@export var glare: bool = true:
	set(value):
		glare = value
		emit_changed()
## The rings, lens pulse and colour fringes of PostStack.fire(), while one plays (3 taps).
@export var shockwaves: bool = true:
	set(value):
		shockwaves = value
		emit_changed()
## Light shafts from PostStack.sun (16 depth taps).
@export var god_rays: bool = true:
	set(value):
		god_rays = value
		emit_changed()
## Ambient occlusion: darkening where things meet, from depth only (6 depth taps, and 4 for a sharper
## normal with a sun, in the shade pass), off the sun's light. In Forward+, Godot's own SSAO (the
## Environment's) looks better for the same job, but its normal pass draws every opaque thing again.
@export var ao: bool = true:
	set(value):
		ao = value
		emit_changed()
## Vignette and steady colour fringes at the edges (no extra taps).
@export var lens: bool = true:
	set(value):
		lens = value
		emit_changed()
## Thin shadows toward PostStack.sun where things touch (feet, posts, grass at its root), which the
## sun's shadow map misses (4 depth taps plus the look's contact_steps, in the shade pass). They take
## only the sun's share of the light: in Forward+ and Mobile the shade pass reads the sun's own
## shadow, so what it shades never darkens twice; Compatibility guesses from how bright a pixel is and
## the sun's light.
@export var contact_shadows: bool = true:
	set(value):
		contact_shadows = value
		emit_changed()


## The switches in PostStack.Effect order.
func switches() -> Array[bool]:
	return [dof, speed_blur, glare, shockwaves, god_rays, ao, lens, contact_shadows]
