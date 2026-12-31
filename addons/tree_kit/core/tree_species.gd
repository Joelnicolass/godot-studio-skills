@tool
@icon("res://addons/tree_kit/icons/tree_species.svg")
class_name TreeSpecies
extends Resource

## One tree of a TreeRecipe: the numbers it grows from. The same numbers give the same tree, and another `seed` another
## one of its kind. In metres.

## The name of its file, with no ending.
@export var title := "tree"
## Its leaves: the row of the sheet, which is the number of the scan they come from.
@export_range(0, 15) var leaves := 0
@export var seed := 1
## The trees that go together share their two materials, which are named after this: with how far they sway and where
## they turn into something else. Bushes go apart from trees.
@export var group := "tree"

@export_group("Trunk")
## Up to the top of the crown.
@export_range(0.5, 60.0, 0.1, "or_greater", "suffix:m") var tall := 22.0
## Where the trunk ends and only limbs go on.
@export_range(0.2, 50.0, 0.1, "or_greater", "suffix:m") var trunk := 14.0
## Several, for a bush or a clump: they open up from one foot, by `lean`.
@export_range(1, 12) var stems := 1
@export_range(0.01, 2.0, 0.005, "or_greater", "suffix:m") var radius := 0.2
## Meters aside for each one up: 0.05 stands straight, 0.35 is a leaning tree.
@export_range(0.0, 2.0, 0.01) var lean := 0.05
## How far its bends go.
@export_range(0.0, 3.0, 0.05, "suffix:m") var wave := 0.5
## Up to here one bumps into the trunk. 0: one walks through, as with a bush.
@export_range(0.0, 10.0, 0.1, "suffix:m") var solid := 2.4

@export_group("Crown")
## Where the limbs start, as a share of the trunk.
@export_range(0.0, 1.0, 0.01) var crown := 0.6
## How far out it goes.
@export_range(0.2, 20.0, 0.1, "or_greater", "suffix:m") var wide := 4.5
## How many clumps it has, and their size. With three or four it is a lollipop.
@export_range(1, 40) var lobes := 8
@export_range(0.1, 6.0, 0.05, "suffix:m") var lobe := 1.8
## How low the outer clumps hang: near 1, down to the ground.
@export_range(0.0, 1.2, 0.01) var hang := 0.62
## The points of light that the limbs look for, and how long each step towards them is: finer limbs, more tips.
@export_range(50, 6000, 10) var lights := 1400
@export_range(0.05, 1.0, 0.01, "suffix:m") var step := 0.28

@export_group("Leaves")
## How much of the crown is covered, seen from the side: 0.8 is thin, 0.9 thick. What is left is sky. The last points
## are the dear ones: from 0.84 to 0.9 the leaves are twice as many.
@export_range(0.1, 0.98, 0.01) var full := 0.84
## The size of each branch of leaves: 1, as it is in the scan.
@export_range(0.2, 2.0, 0.05) var card := 1.0


## What the program reads, without the names that are only for the game.
func numbers() -> Dictionary[String, float]:
	var found: Dictionary[String, float] = {}
	for each in get_property_list():
		if (
			each.usage & PROPERTY_USAGE_SCRIPT_VARIABLE
			and each.usage & PROPERTY_USAGE_EDITOR
			and each.type != TYPE_STRING
		):
			found[each.name] = snappedf(float(get(each.name) as float), 0.0001)
	return found
