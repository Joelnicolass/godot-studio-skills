@tool
@icon("res://addons/hair_kit/icons/hair_strand_kind.svg")
class_name HairStrandKind
extends Resource

## One column of a strands atlas (HairStrands): how many strands a card shows, how thick and long they
## are, and how they lie: straight, waving, curling, clumped at the tips, braided, slanted, bent. The
## kit's presets/kinds/ has 13: straight, straight_sparse, wavy, wavy_sparse, curly, coily, clumped,
## flyaway, braid, brow, lash, stubble and fuzz. Sizes are in pixels of a column 128 pixels wide and
## 1024 tall, scaled to the atlas's own.

@export_group("Strands")
## How many strands the column paints.
@export_range(1, 400) var count := 60:
	set(value):
		count = value
		emit_changed()
## A strand's width at its root (pixels).
@export_range(0.5, 12.0, 0.1, "suffix:px") var width_px := 2.0:
	set(value):
		width_px = value
		emit_changed()
## A strand's width at its tip, as a share of its root's.
@export_range(0.0, 1.0, 0.01) var taper := 0.4:
	set(value):
		taper = value
		emit_changed()
## The shortest strand, as a share of the card's length.
@export_range(0.02, 1.0, 0.01) var shortest := 0.75:
	set(value):
		shortest = value
		emit_changed()
## The longest strand, as a share of the card's length.
@export_range(0.02, 1.0, 0.01) var longest := 1.0:
	set(value):
		longest = value
		emit_changed()
## Where strands start: 0 all at the root (hair from a scalp), 1 anywhere down the card (stubble, fur,
## a brow's card, whose strands grow all along it).
@export_range(0.0, 1.0, 0.01) var start_spread := 0.0:
	set(value):
		start_spread = value
		emit_changed()
## How far the strands spread across the column: 1 edge to edge, less keeps them to the middle.
@export_range(0.1, 1.0, 0.01) var spread := 0.8:
	set(value):
		spread = value
		emit_changed()

@export_group("Lie")
## How far the strands lean off the card's length (degrees), on the column's 128 by 1024 pixels: a
## card that is short for its width stretches the lean across (a brow's card, 2 or 3 times as long as
## wide, shows 10° as about 30°). Positive leans toward the column's right: a brow's hairs lie slanted.
@export_range(-80.0, 80.0, 1.0, "suffix:°") var lean_deg := 0.0:
	set(value):
		lean_deg = value
		emit_changed()
## How far each strand bends to one side by its tip (a share of the column's width): a lash curls.
@export_range(-1.0, 1.0, 0.01) var bend := 0.0:
	set(value):
		bend = value
		emit_changed()
## Clumps the strands gather into toward their tips (0: none), and how far they gather by the tip.
@export_range(0, 8) var clumps := 0:
	set(value):
		clumps = value
		emit_changed()
@export_range(0.0, 1.0, 0.01) var clump_pull := 0.0:
	set(value):
		clump_pull = value
		emit_changed()
## Waves: how far a strand swings to each side (a share of the column's width), and how many waves
## down the card.
@export_range(0.0, 0.3, 0.001) var wave := 0.004:
	set(value):
		wave = value
		emit_changed()
@export_range(0.0, 40.0, 0.1) var waves := 1.6:
	set(value):
		waves = value
		emit_changed()
## Curls: tight turns, each strand going behind and in front of itself, how wide (a share of the
## column's width) and how many down the card. Curly hair is about 8 to 15; coily, 25 or more.
@export_range(0.0, 0.3, 0.001) var curl := 0.0:
	set(value):
		curl = value
		emit_changed()
@export_range(0.0, 80.0, 0.5) var curls := 0.0:
	set(value):
		curls = value
		emit_changed()
## Frizz: each strand wanders off its line (a share of the column's width).
@export_range(0.0, 0.2, 0.001) var frizz := 0.0:
	set(value):
		frizz = value
		emit_changed()
## A braid: the strands in three bundles that cross over and under each other, this many crossings
## down the card (0: no braid).
@export_range(0.0, 30.0, 0.5) var braid_crossings := 0.0:
	set(value):
		braid_crossings = value
		emit_changed()


## True when the strands of this kind start anywhere down the card rather than at its root.
func spread_along() -> bool:
	return start_spread > 0.0


## True when the strands turn round (curls or a braid): their sheen needs the flow texture to follow them.
func turns() -> bool:
	return curl > 0.0 and curls > 0.0 or braid_crossings > 0.0
