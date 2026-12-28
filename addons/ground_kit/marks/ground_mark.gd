@tool
@icon("res://addons/ground_kit/icons/ground_mark.svg")
class_name GroundMark
extends Resource

## What something leaves on a `SoftGround3D` when it presses it: a sole, a paw, a wheel, a body.

## The mark from above, its front upwards. Middle grey is level ground, black the deepest point and white what is
## pushed up around it. Import it with mipmaps: soft ground that does not hold its shape reads the smaller ones.
@export var shape: Texture2D
## The size of the whole image on the ground: x across and y along.
@export var size_m := Vector2(0.5, 0.5)
## How deep the black goes where the ground has a softness of 1.
@export_range(0.0, 0.5, 0.001, "suffix:m") var depth_m := 0.045
## How high the white rises where the ground has a softness and a rim of 1.
@export_range(0.0, 0.2, 0.001, "suffix:m") var rim_m := 0.016
