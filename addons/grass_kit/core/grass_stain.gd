@tool
@icon("res://addons/grass_kit/icons/grass_stain.svg")
class_name GrassStain
extends Resource

## A substance that stains the grass and the ground (oil, paint, snow, mud, blood): its colour, how far up the
## blades it goes, how wet it looks and how it dries, and the shape of its edge. A .tres per substance;
## `GrassStainMap3D.stain()` puts it somewhere, with a size. A changed value shows at once in every
## stain made of it. `stains/` has five to start from.

@export_group("Colour")
## Its colour, over the blade's own: a stained blade stops being green, it is not tinted.
@export var color := Color(0.1, 0.3, 0.75):
	set(value):
		color = value
		emit_changed()
## How much darker it gets where it lies thick: the middle of a stain, and where several overlap.
@export_range(0.0, 1.0, 0.01) var thick_shade := 0.4:
	set(value):
		thick_shade = value
		emit_changed()
## How far up a blade it goes, as a part of its height: 1 = to the tip, 0.3 = the foot only. From a
## low camera only the upper half of the blades shows, so a stain that stays low is hidden.
@export_range(0.0, 1.0, 0.01) var climb := 1.0:
	set(value):
		climb = value
		emit_changed()

@export_group("Wetness")
## How wet it looks while fresh: smoother and shinier. 0 = matt.
@export_range(0.0, 1.0, 0.01) var wet := 0.0:
	set(value):
		wet = value
		emit_changed()
## How long it takes to dry (s): it ends matt and darker by `dry_shade`. 0 = it never dries.
@export_range(0.0, 600.0, 0.5, "or_greater", "suffix:s") var dry_s := 0.0:
	set(value):
		dry_s = value
		emit_changed()
## How much darker it is once dry.
@export_range(0.0, 1.0, 0.01) var dry_shade := 0.35:
	set(value):
		dry_shade = value
		emit_changed()

@export_group("Shape")
## How irregular its edge is: 0 = a circle. Every stain gets its own edge.
@export_range(0.0, 1.0, 0.01) var ragged := 0.7:
	set(value):
		ragged = value
		emit_changed()
## Loose drops around it. 0 = none.
@export_range(0.0, 1.0, 0.01) var drops := 0.5:
	set(value):
		drops = value
		emit_changed()
## A silhouette of your own instead of the kit's: white where it stains (its red times its alpha). Each
## stain turns it its own way, or with its right side pointing `along` when it has one. `ragged` and
## `drops` do nothing with it.
@export var shape_texture: Texture2D:
	set(value):
		shape_texture = value
		emit_changed()

@export_group("Life")
## Seconds before it starts to fade away. 0 = it stays for good.
@export_range(0.0, 600.0, 0.5, "or_greater", "suffix:s") var stay_s := 0.0:
	set(value):
		stay_s = value
		emit_changed()
## Seconds it takes to fade away after `stay_s`.
@export_range(0.0, 600.0, 0.5, "or_greater", "suffix:s") var fade_s := 5.0:
	set(value):
		fade_s = value
		emit_changed()


## How dry it is at `age_s` (0 fresh, 1 dry).
func dryness_at(age_s: float) -> float:
	return clampf(age_s / dry_s, 0.0, 1.0) if dry_s > 0.0 else 0.0


## How much of it is left at `age_s` (1 all, 0 gone).
func left_at(age_s: float) -> float:
	if stay_s <= 0.0 or age_s <= stay_s:
		return 1.0
	return clampf(1.0 - (age_s - stay_s) / maxf(fade_s, 0.001), 0.0, 1.0)


## The age from which it no longer changes (s): 0 for one that neither dries nor fades.
func settles_at() -> float:
	return maxf(dry_s, stay_s + fade_s if stay_s > 0.0 else 0.0)
