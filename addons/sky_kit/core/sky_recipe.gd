@tool
@icon("res://addons/sky_kit/icons/sky_recipe.svg")
class_name SkyRecipe
extends Resource
## A sky as a stack of layers, back to front: the core of a SkyComposer. It writes one sky shader
## from them ([method shader_code]) and the values its material takes ([method values]), for the
## renderer the game runs with: a layer that does not run there is left out, or replaced by its
## fallback. Only what is used is compiled.
##
## The code changes only when a layer is added, removed, switched on or off or changes what it
## draws; a value change (a colour, a size) only changes [method values]. A change in any layer
## emits [signal Resource.changed].

const COMMON := "res://addons/sky_kit/shaders/sky_common.gdshaderinc"

## The layers, back to front: a background first (a gradient, an atmosphere, a panorama), then
## bodies, clouds and the horizon. From code assign a new array, or call [method add_layer] and
## [method remove_layer]: an append to this one is not heard in the game. (The editor's Make Unique
## (Recursive) puts its copies in this array in place: a SkyComposer hears them in the editor.)
@export var layers: Array[SkyLayer] = []:
	set(value):
		layers = value
		_hear()
		emit_changed()

# The ids of the layers whose changes this recipe passes on, in order: the array as it was last
# heard. Ids, so a layer taken out of the array in place is not kept alive.
var _heard: Array[int] = []


## Adds a layer at `at` in the stack (negative: in front of the others, last) and draws it.
func add_layer(layer: SkyLayer, at := -1) -> void:
	var list := layers.duplicate()
	if at < 0 or at > list.size():
		list.append(layer)
	else:
		list.insert(at, layer)
	layers = list


## Takes a layer out of the stack.
func remove_layer(layer: SkyLayer) -> void:
	var list := layers.duplicate()
	list.erase(layer)
	layers = list


## The layers that draw with `renderer` (empty: the one running), in order: the enabled ones that
## run there, or their fallbacks.
func drawn(renderer := "") -> Array[SkyLayer]:
	if renderer.is_empty():
		renderer = RenderingServer.get_current_rendering_method()
	var out: Array[SkyLayer] = []
	for layer in layers:
		if layer == null or not layer.enabled:
			continue
		if layer._sky_runs_on(renderer):
			out.append(layer)
			continue
		var fallback := layer._sky_fallback()
		if fallback != null and fallback.enabled and fallback._sky_runs_on(renderer):
			out.append(fallback)
	return out


## For SkyComposer: passes on the changes of the layers put into [member layers] in place, and no
## longer those of the ones taken out. If the array changed since it was last heard, the sky changed
## unheard: emits [signal Resource.changed] (every composer that draws it hears it) and is true.
func _sky_hear_layers() -> bool:
	if not _hear():
		return false
	emit_changed()
	return true


# Connects the layers in the array and lets go of the ones no longer in it; true if it changed.
func _hear() -> bool:
	if _heard.size() == layers.size():
		var same := true
		for i in layers.size():
			if _id(layers[i]) != _heard[i]:
				same = false
				break
		if same:
			return false
	for id in _heard:
		var gone := instance_from_id(id) as SkyLayer
		if gone != null and not layers.has(gone) and gone.changed.is_connected(emit_changed):
			gone.changed.disconnect(emit_changed)
	_heard.clear()
	for layer in layers:
		if layer != null and not layer.changed.is_connected(emit_changed):
			layer.changed.connect(emit_changed)
		_heard.append(_id(layer))
	return true


static func _id(layer: SkyLayer) -> int:
	return 0 if layer == null else layer.get_instance_id()


## The first layer of a class (`SkySun`), or null: to change a look from the game.
func layer(type: Script) -> SkyLayer:
	for each in layers:
		if each != null and is_instance_of(each, type):
			return each
	return null


## The prefix of each drawn layer's uniforms, in the same order: its name, and a number from the
## second of a kind on ("clouds_", "clouds_2_").
func prefixes(renderer := "") -> PackedStringArray:
	var out := PackedStringArray()
	var seen := {}
	for each in drawn(renderer):
		var name := each.sky_name()
		var count: int = seen.get(name, 0) + 1
		seen[name] = count
		out.append(name + "_" if count == 1 else "%s_%d_" % [name, count])
	return out


## The sky shader of these layers for `renderer` (empty: the one running).
func shader_code(renderer := "") -> String:
	if renderer.is_empty():
		renderer = RenderingServer.get_current_rendering_method()
	var each := drawn(renderer)
	var names := prefixes(renderer)
	var titles := PackedStringArray()
	var passes := PackedInt32Array()
	for item in each:
		titles.append(_title(item))
		passes.append(subpass_of(item, renderer))
	var lines := PackedStringArray()
	lines.append("shader_type sky;")
	var modes := PackedStringArray()
	if 2 in passes:
		modes.append("use_half_res_pass")
	if 4 in passes:
		modes.append("use_quarter_res_pass")
	if not modes.is_empty():
		lines.append("render_mode %s;" % ", ".join(modes))
	lines.append("")
	lines.append(
		"// Written by SkyKit from a SkyRecipe: %s." % (", ".join(titles) if not titles.is_empty() else "no layers")
	)
	lines.append("// A SkyComposer writes it again when its layers change; bake it to keep it as a file.")
	lines.append("")
	lines.append('#include "%s"' % COMMON)
	var included := {}
	for item in each:
		var path := item._sky_include()
		if path.is_empty() or included.has(path):
			continue
		included[path] = true
		lines.append('#include "%s"' % path)
	for i in each.size():
		var uniforms := each[i]._sky_uniforms()
		if uniforms.is_empty():
			continue
		lines.append("")
		lines.append("// %s" % titles[i])
		for property in uniforms:
			lines.append(each[i].uniform_line(property, names[i]))
	lines.append("")
	lines.append("void sky() {")
	lines.append("\tSkyKit sk = skykit_begin(EYEDIR, SKY_COORDS, FRAGCOORD.xy, AT_CUBEMAP_PASS);")
	# The lower-resolution passes draw only their layers, into `sub`; the full pass lays them over
	# the sky where their first layer stands.
	var branch := "if"
	for size in [2, 4]:
		if not size in passes:
			continue
		lines.append("\t%s (%s) {" % [branch, "AT_HALF_RES_PASS" if size == 2 else "AT_QUARTER_RES_PASS"])
		branch = "} else if"
		lines.append("\t\tvec4 sub = vec4(0.0);")
		lines.append("\t\tif (!sk.cubemap) {")
		var in_pass: Array[int] = []
		for i in each.size():
			if passes[i] == size:
				in_pass.append(i)
		for run in _runs(each, in_pass):
			var codes := PackedStringArray()
			for i in run:
				codes.append(each[i]._sky_subpass_code(names[i]))
			_append_ordered(lines, "\t\t\t", each, titles, run, codes)
		lines.append("\t\t}")
		lines.append("\t\tCOLOR = sub.rgb;")
		lines.append("\t\tALPHA = sub.a;")
	var base := "\t"
	if branch != "if":
		lines.append("\t} else {")
		base = "\t\t"
	var laid := {}
	var detail_open := false
	var all: Array[int] = []
	for i in each.size():
		all.append(i)
	# Consecutive decks of the same resolution are one run, drawn in the order the ray meets them.
	var runs: Array[Array] = []
	for run in _runs(each, all):
		var split: Array[int] = [run[0]]
		for k in range(1, run.size()):
			if passes[run[k]] != passes[split[0]]:
				runs.append(split)
				split = []
			split.append(run[k])
		runs.append(split)
	for run in runs:
		var first: int = run[0]
		var detail := not each[first]._sky_in_radiance() or passes[first] != 0
		# A detailed layer with a cheaper version for the reflections: one or the other.
		var radiance := PackedStringArray()
		for i in run:
			radiance.append(each[i]._sky_radiance_code(names[i]) if detail else "")
		var reflected := not radiance[0].is_empty()
		if detail_open and (not detail or reflected):
			lines.append(base + "}")
			detail_open = false
		var indent := base + ("\t" if detail else "")
		if reflected:
			lines.append(base + "if (sk.cubemap) {")
			var named := PackedStringArray()
			for i in run:
				named.append(titles[i] + ", in the reflections")
			_append_ordered(lines, base + "\t", each, named, run, radiance, true)
			lines.append(base + "} else {")
			indent = base + "\t"
		elif detail and not detail_open:
			lines.append(base + "if (!sk.cubemap) {")
			detail_open = true
		if passes[first] == 0:
			var codes := PackedStringArray()
			for i in run:
				codes.append(each[i]._sky_code(names[i]))
			_append_ordered(lines, indent, each, titles, run, codes)
		else:
			for i in run:
				_lay(lines, indent, titles[i], passes[i], laid)
				var lay := each[i]._sky_lay_code(names[i])
				if not lay.is_empty():
					_append_code(lines, indent, titles[i] + ", over its pass", lay)
		if reflected:
			lines.append(base + "}")
	if detail_open:
		lines.append(base + "}")
	lines.append(base + "COLOR = skykit_end(sk);")
	if branch != "if":
		lines.append("\t}")
	lines.append("}")
	return "\n".join(lines) + "\n"


## The lower-resolution pass a drawn layer uses with `renderer`: 0 (none), 2 (half) or 4 (quarter).
## Only Forward+ has them: Compatibility renders none, and Mobile keeps them in a buffer with a 2-bit
## alpha (measured in Godot 4.7.2: a pass that covers part of the sky comes out in bands of colour).
## Elsewhere every layer draws at full resolution.
static func subpass_of(item: SkyLayer, renderer: String) -> int:
	if renderer != "forward_plus":
		return 0
	var size := item._sky_subpass()
	return size if size == 2 or size == 4 else 0


## The indices of [param decks] (layers with a [method SkyLayer._sky_slab]) from the highest to the
## lowest by their middle heights, the stack's order between equals: the order to draw them in
## looking up (back to front); reversed, looking down.
static func top_down(decks: Array) -> Array[int]:
	var order: Array[int] = []
	var middles := PackedFloat32Array()
	for deck: SkyLayer in decks:
		var slab := deck._sky_slab()
		middles.append((slab.x + slab.y) * 0.5)
	for i in middles.size():
		var at := order.size()
		while at > 0 and middles[order[at - 1]] < middles[i]:
			at -= 1
		order.insert(at, i)
	return order


## The values of the uniforms of [method shader_code], by name.
func values(renderer := "") -> Dictionary:
	var out := {}
	var each := drawn(renderer)
	var names := prefixes(renderer)
	for i in each.size():
		for property in each[i]._sky_uniforms():
			out[StringName(names[i] + property)] = each[i].uniform_value(property)
	return out


# The full pass's line for a layer of a lower-resolution pass: that pass's colour, laid where its
# first layer stands (`laid` the passes laid so far).
static func _lay(lines: PackedStringArray, indent: String, title: String, size: int, laid: Dictionary) -> void:
	if not laid.has(size):
		laid[size] = true
		var color := "HALF_RES_COLOR" if size == 2 else "QUARTER_RES_COLOR"
		_append_code(
			lines, indent, title + ", from its pass", "sk.color = sk.color * (1.0 - %s.a) + %s.rgb;" % [color, color]
		)
	else:
		lines.append(indent + "// %s: laid with the first layer of its pass" % title)


# `indices` (of `each`, in the stack's order) cut into runs: decks next to each other in the list are
# one run, any other layer a run of its own. `each` holds SkyLayer (untyped: in Godot 4.7.2 a static
# function whose parameter is a typed array of a script class can keep objects alive at exit).
static func _runs(each: Array, indices: Array[int]) -> Array[Array]:
	var out: Array[Array] = []
	for i in indices:
		var deck := (each[i] as SkyLayer)._sky_slab() != Vector2.ZERO
		if deck and not out.is_empty() and (each[out.back()[0]] as SkyLayer)._sky_slab() != Vector2.ZERO:
			out.back().append(i)
		else:
			out.append([i])
	return out


# A run's lines (`codes` in the run's order, `titles` by index of `each`; `own_titles`: `titles` are
# the run's own, in its order). Decks one over another are drawn in the order a ray meets them, back
# to front: looking up the lowest is in front, so it comes last; looking down, the highest.
static func _append_ordered(
	lines: PackedStringArray,
	indent: String,
	each: Array,
	titles: PackedStringArray,
	run: Array,
	codes: PackedStringArray,
	own_titles := false
) -> void:
	var named := PackedStringArray()
	var decks: Array = []
	for k in run.size():
		named.append(titles[k] if own_titles else titles[run[k]])
		decks.append(each[run[k]])
	if run.size() == 1:
		_append_code(lines, indent, named[0], codes[0])
		return
	var order := top_down(decks)
	lines.append(indent + "if (sk.dir.y >= 0.0) {")
	for k in order:
		_append_code(lines, indent + "\t", named[k], codes[k])
	lines.append(indent + "} else {")
	order.reverse()
	for k in order:
		_append_code(lines, indent + "\t", named[k], codes[k])
	lines.append(indent + "}")


# A layer's lines, under its title; several lines get a block of their own, so their local names
# do not meet another layer's.
static func _append_code(lines: PackedStringArray, indent: String, title: String, code: String) -> void:
	lines.append(indent + "// " + title)
	var body := code.strip_edges().split("\n")
	if body.size() > 1:
		lines.append(indent + "{")
	for line in body:
		lines.append(indent + ("\t" if body.size() > 1 else "") + line.strip_edges(false, true))
	if body.size() > 1:
		lines.append(indent + "}")


func _title(item: SkyLayer) -> String:
	var script := item.get_script() as Script
	var named := String(script.get_global_name()) if script != null else ""
	var title := named if not named.is_empty() else "SkyLayer"
	if not item.resource_name.is_empty():
		title += " (%s)" % item.resource_name.replace("\n", " ")
	return title
