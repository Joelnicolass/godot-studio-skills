@tool
class_name TreeImpostor
extends Resource

## A tree drawn far away as one card (MeadowTrees beyond `impostor_from_m`): `frames` views of it
## baked round its trunk, side by side, its colour in `albedo` and its normals in `normal` (in the
## view each was baked from: x to the right, y up, z toward the camera). The card turns round the
## trunk to face the camera and shows the nearest view. tools/bake_impostors.gd writes it, with the
## card's size taken from the model's widest reach round the trunk and its height.

## The views' colour (alpha cut like the tree's cards), left to right.
@export var albedo: Texture2D
## The views' normals, encoded 0.5 + 0.5 * normal.
@export var normal: Texture2D
## How many views, evenly round the trunk; the first looks from the model's +Z.
@export_range(1, 32) var frames := 8
## The card's width and height (m), at the model's own scale.
@export var size := Vector2.ONE
## The card's lowest point above the model's origin (m).
@export var bottom := 0.0
