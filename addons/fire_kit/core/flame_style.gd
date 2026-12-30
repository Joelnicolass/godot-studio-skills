@tool
@icon("res://addons/fire_kit/icons/flame_style.svg")
class_name FlameStyle
extends Resource
## How a fire looks and moves. Copy the closest one of `addons/fire_kit/styles/` into the game's folders and move its
## values. Its size is not here: it is the node's `flame_height`, so the same style serves for a candle and for a house.

@export_group("Flames")
## How much it has to burn: little, and it splits into tongues that come and go; a lot, and it is a wall of fire.
@export_range(0.2, 8.0, 0.05) var fuel := 3.0:
	set(value):
		fuel = value
		emit_changed()
## How much it burns all the time, all along what burns: at 0 it breaks off here and there.
@export_range(0.0, 1.2, 0.01) var steady := 0.6:
	set(value):
		steady = value
		emit_changed()
## How much the air twists the flames: 0 and they rise straight.
@export_range(0.0, 3.0, 0.01) var sway := 1.0:
	set(value):
		sway = value
		emit_changed()
## How fast everything happens. A big fire looks big when it is slow.
@export_range(0.1, 3.0, 0.01) var speed := 1.0:
	set(value):
		speed = value
		emit_changed()
## How much the air frays the edges of the flames.
@export_range(0.0, 2.0, 0.01) var frays := 1.0:
	set(value):
		frays = value
		emit_changed()
## In how many flat colours it is drawn, as in a cartoon. 0: smooth.
@export_range(0, 8) var bands := 0:
	set(value):
		bands = value
		emit_changed()

@export_group("Colour")
## Its colours, from the coolest flame to the hottest. The alpha is how much each one hides what is behind: at 0 it only
## adds light.
@export var colors: Gradient:
	set(value):
		if colors != null and colors.changed.is_connected(_recolored):
			colors.changed.disconnect(_recolored)
		colors = value
		if colors != null:
			colors.changed.connect(_recolored)
		_recolored()
## How brightly it shines. Over 1 it glows, where the Environment (or HDR 2D) has glow.
@export_range(0.0, 10.0, 0.01, "or_greater") var energy := 1.4:
	set(value):
		energy = value
		emit_changed()
## The light it leaves in the air around it, and its colour.
@export_range(0.0, 2.0, 0.01) var halo := 0.1:
	set(value):
		halo = value
		emit_changed()
@export_color_no_alpha var halo_color := Color(1.0, 0.45, 0.12):
	set(value):
		halo_color = value
		emit_changed()

@export_group("Ember")
## How brightly what burns glows under the flames: the line, the ring, or the drawing. 0: it is not drawn. Bodies have
## none.
@export_range(0.0, 10.0, 0.01, "or_greater") var ember := 0.0:
	set(value):
		ember = value
		emit_changed()
## How wide the ember of a line or a ring is, in its thickness.
@export_range(0.02, 1.0, 0.01) var ember_width := 0.25:
	set(value):
		ember_width = value
		emit_changed()
## How far the edge of a line or a ring strays, in its thickness. 0: drawn with a compass.
@export_range(0.0, 1.0, 0.01) var uneven := 0.15:
	set(value):
		uneven = value
		emit_changed()

@export_group("Charge")
## How much more it burns where the fire is getting now, while `lit` goes from 0 to 1.
@export_range(0.0, 1.0, 0.01) var tip := 0.35:
	set(value):
		tip = value
		emit_changed()

@export_group("Light")
## How much the light of the node trembles.
@export_range(0.0, 1.0, 0.01) var flicker := 0.28:
	set(value):
		flicker = value
		emit_changed()

var _ramp: GradientTexture1D


## Its colours as a texture, for a shader.
func ramp() -> Texture2D:
	if _ramp == null:
		_ramp = GradientTexture1D.new()
		_ramp.width = 256
		_ramp.gradient = colors if colors != null else Gradient.new()
	return _ramp


func _recolored() -> void:
	_ramp = null
	emit_changed()
