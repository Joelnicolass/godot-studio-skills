# Turns the meadow's source models into the files the lab uses: .glb for the clock and the firs,
# .obj for the grass kinds (Godot imports an .obj straight as a Mesh, which is
# what a GrassMesh takes), and WebP textures (albedo with its alpha, normal, ORM).
#
# Blender 5.2, headless, from the repo root:
#   blender -b <file.blend> -P meadow_lab/tools/export_assets.py -- <job> meadow_lab
#   blender -b -P meadow_lab/tools/export_assets.py -- <job> meadow_lab <source file>   (FBX jobs)
#
# | Job           | Opens                                               | Writes                                        |
# |---------------|-----------------------------------------------------|-----------------------------------------------|
# | clock         | vintage_grandfather_clock_01_4k.blend (Poly Haven)  | clock/grandfather_clock.glb, textures         |
# | fir_tree      | fir_tree_01_1k.blend (Poly Haven)                   | trees/fir_tree_b/c.glb and _far.glb, textures |
# | fir_sapling   | fir_sapling_medium_1k.blend (Poly Haven)            | trees/fir_sapling_a/b/c.glb and _far.glb      |
# | grass_bermuda | grass_bermuda_01_1k.blend (Poly Haven)              | grass/meshes/bermuda_*.obj, textures          |
# | grass_medium  | grass_medium_01_1k.blend (Poly Haven)               | grass/meshes/medium_*.obj, textures           |
# | grass_blades  | "grass variations.fbx" (unzipped, with its texture) | grass/meshes/blades_3/4.obj                   |
# | candles       | brass_candleholders_1k.blend (Poly Haven)           | candles/candleholder_01/02/03.glb, textures   |
#
# Every model is moved so its foot is at the origin (GrassSway bends from there, and a GrassMesh
# grows from y 0). Textures are 1024 px WebP at quality 90, the clock's at its source's size (its
# face fills the screen in the horror beat); Godot compresses them for the GPU.
# The photo blades the kit's own blade wears come from tools/cut_blades.py.
import bpy
import os
import sys

import numpy as np

argv = sys.argv[sys.argv.index("--") + 1 :]
JOB = argv[0]
LAB = os.path.abspath(argv[1])
SOURCE = os.path.abspath(argv[2]) if len(argv) > 2 else bpy.data.filepath
SRC = os.path.dirname(SOURCE)


# --- textures -------------------------------------------------------------------------------------
def _pixels(img: bpy.types.Image) -> np.ndarray:
	img.colorspace_settings.name = "Non-Color"  # raw values in, raw values out
	w, h = img.size
	px = np.empty(w * h * 4, dtype=np.float32)
	img.pixels.foreach_get(px)
	return px.reshape(h, w, 4)


def _load(name: str) -> np.ndarray:
	path = name if os.path.isabs(name) else os.path.join(SRC, "textures", name)
	return _pixels(bpy.data.images.load(path, check_existing=True))


def _save(px: np.ndarray, path: str, size: int = 1024) -> None:
	os.makedirs(os.path.dirname(path), exist_ok=True)
	h, w = px.shape[:2]
	img = bpy.data.images.new(os.path.basename(path), w, h, alpha=True, float_buffer=False)
	img.colorspace_settings.name = "Non-Color"
	img.pixels.foreach_set(np.clip(px, 0.0, 1.0).astype(np.float32).ravel())
	if max(w, h) > size:
		img.scale(max(1, w * size // max(w, h)), max(1, h * size // max(w, h)))
	img.file_format = "WEBP"
	img.save(filepath=path, quality=90)
	print("TEX", os.path.relpath(path, LAB), os.path.getsize(path))


def albedo(diff: str, out: str, alpha: str = "", size: int = 1024) -> None:
	px = _load(diff)
	if alpha:
		px[..., 3] = _load(alpha)[..., 0]
	_save(px, out, size)


def normal(nor: str, out: str, size: int = 1024) -> None:
	px = _load(nor)
	px[..., 3] = 1.0
	_save(px, out, size)


def orm(rough: str, out: str, metal: str = "", size: int = 1024) -> None:
	r = _load(rough)
	px = np.ones_like(r)
	px[..., 1] = r[..., 0]
	px[..., 2] = _load(metal)[..., 0] if metal else 0.0
	_save(px, out, size)


def glow(diff: str, metal: str, out: str) -> None:
	"""What of an atlas is grey and not metal (the candles painted into a brass atlas), its albedo;
	the rest, brown tarnish too, black: an emission texture that lights the wax and leaves the brass."""
	px = _load(diff)
	keep = np.clip((0.3 - _load(metal)[..., 0]) / 0.2, 0.0, 1.0)
	high = px[..., :3].max(axis=-1)
	grey = (high - px[..., :3].min(axis=-1)) / np.maximum(high, 1e-3)
	keep *= np.clip((0.4 - grey) / 0.1, 0.0, 1.0)
	px[..., :3] *= keep[..., None]
	px[..., 3] = 1.0
	_save(px, out)


# --- meshes ---------------------------------------------------------------------------------------
def get(name: str) -> bpy.types.Object:
	return bpy.data.objects[name]


def fix_uv(ob: bpy.types.Object) -> None:
	# Some Poly Haven LODs keep their UV as a 3D corner attribute, which the exporters skip: make it
	# a real UV map.
	me = ob.data
	if me.uv_layers:
		return
	attr = me.attributes.get("UVMap")
	if attr is None or attr.domain != "CORNER":
		return
	data = np.empty(len(me.loops) * 3, dtype=np.float32)
	attr.data.foreach_get("vector", data)
	me.attributes.remove(attr)
	uv = me.uv_layers.new(name="UVMap")
	uv.data.foreach_set("uv", data.reshape(-1, 3)[:, :2].ravel())


def standing(ob: bpy.types.Object, keep_origin: bool = False) -> None:
	# Unparented, with its transform applied, and its foot at the origin: the middle of its base, or
	# under its own origin with keep_origin (a tree's trunk, whatever way its crown leans).
	mw = ob.matrix_world.copy()
	origin = mw.translation.copy()
	ob.parent = None
	ob.matrix_world = mw
	ob.data = ob.data.copy()
	ob.data.transform(ob.matrix_world)
	ob.matrix_world.identity()
	co = np.empty(len(ob.data.vertices) * 3, dtype=np.float32)
	ob.data.vertices.foreach_get("co", co)
	co = co.reshape(-1, 3)
	if keep_origin:
		foot = np.array([origin.x, origin.y, co[:, 2].min()])
	else:
		foot = np.array([(co[:, 0].min() + co[:, 0].max()) * 0.5, (co[:, 1].min() + co[:, 1].max()) * 0.5, co[:, 2].min()])
	co -= foot
	ob.data.vertices.foreach_set("co", co.ravel())
	ob.data.update()


def lighten(ob: bpy.types.Object, keep: dict, twig: str = "", twig_keep: float = 1.0, twig_grow: float = 1.0) -> bpy.types.Object:
	# Fewer triangles. Each material's part is decimated to `keep[material]` of its triangles (0
	# drops it, missing keeps it whole). With `twig_keep` below 1, only that share of the `twig`
	# material's cards stays (whole cards, the same ones every run), each grown by `twig_grow` about
	# its middle so the crown keeps its cover. Returns the joined object.
	select([ob])
	bpy.ops.object.mode_set(mode="EDIT")
	bpy.ops.mesh.select_all(action="SELECT")
	bpy.ops.mesh.separate(type="MATERIAL")
	bpy.ops.object.mode_set(mode="OBJECT")
	kept = []
	for part in list(bpy.context.selected_objects):
		slot = part.material_slots[part.data.polygons[0].material_index] if part.data.polygons else None
		name = slot.material.name if slot and slot.material else ""
		ratio = keep.get(name, 1.0)
		if ratio <= 0.0:
			bpy.data.objects.remove(part)
			continue
		if ratio < 1.0:
			mod = part.modifiers.new("lighter", "DECIMATE")
			mod.decimate_type = "COLLAPSE"
			mod.ratio = ratio
			mod.use_collapse_triangulate = True
			select([part])
			bpy.ops.object.modifier_apply(modifier=mod.name)
		if name == twig and twig_keep < 1.0:
			_thin_cards(part, twig_keep, twig_grow)
		kept.append(part)
	select(kept)
	bpy.ops.object.join()
	joined = bpy.context.view_layer.objects.active
	for p in joined.data.polygons:
		p.use_smooth = True
	return joined


def _thin_cards(ob: bpy.types.Object, share: float, grow: float) -> None:
	import random

	import bmesh
	from mathutils import Vector

	bm = bmesh.new()
	bm.from_mesh(ob.data)
	bm.faces.ensure_lookup_table()
	seen = set()
	drop = []
	pick = random.Random(7)
	for face in bm.faces:
		if face.index in seen:
			continue
		seen.add(face.index)
		card = [face]
		stack = [face]
		while stack:
			for edge in stack.pop().edges:
				for other in edge.link_faces:
					if other.index not in seen:
						seen.add(other.index)
						card.append(other)
						stack.append(other)
		if pick.random() > share:
			drop.extend(card)
			continue
		verts = {v for f in card for v in f.verts}
		middle = sum((v.co for v in verts), Vector()) / len(verts)
		for v in verts:
			v.co = middle + (v.co - middle) * grow
	bmesh.ops.delete(bm, geom=drop, context="FACES")
	bm.to_mesh(ob.data)
	bm.free()


def copy_of(ob: bpy.types.Object) -> bpy.types.Object:
	twin = ob.copy()
	twin.data = ob.data.copy()
	bpy.context.collection.objects.link(twin)
	return twin


def select(objs: list) -> None:
	for ob in bpy.context.view_layer.objects:
		ob.select_set(False)
	for ob in objs:
		ob.hide_set(False)
		ob.hide_viewport = False
		ob.hide_render = False
		ob.select_set(True)
	bpy.context.view_layer.objects.active = objs[0]


def glb(objs: list, out: str) -> None:
	select(objs)
	path = os.path.join(LAB, out)
	os.makedirs(os.path.dirname(path), exist_ok=True)
	bpy.ops.export_scene.gltf(
		filepath=path,
		export_format="GLB",
		use_selection=True,
		export_apply=True,
		export_yup=True,
		export_image_format="NONE",
		export_materials="EXPORT",
		export_tangents=False,  # Godot makes them on import
		export_animations=False,
		export_skins=False,
		export_morph=False,
		export_attributes=False,
		export_vertex_color="NONE",
	)
	meshes = [o for o in objs if o.type == "MESH"]
	tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes)
	dims = [tuple(round(v, 2) for v in o.dimensions) for o in meshes]
	print("GLB", out, os.path.getsize(path), "tris", tris, "dims", dims)


def obj(ob: bpy.types.Object, out: str) -> None:
	select([ob])
	path = os.path.join(LAB, out)
	os.makedirs(os.path.dirname(path), exist_ok=True)
	bpy.ops.wm.obj_export(
		filepath=path,
		export_selected_objects=True,
		apply_modifiers=True,
		export_materials=False,
		export_uv=True,
		export_normals=True,
		forward_axis="NEGATIVE_Z",
		up_axis="Y",
	)
	tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
	print("OBJ", out, os.path.getsize(path), "tris", tris, "dims", tuple(round(v, 3) for v in ob.dimensions))


def import_fbx() -> list:
	bpy.ops.wm.read_factory_settings(use_empty=True)
	bpy.ops.import_scene.fbx(filepath=SOURCE)
	return [ob for ob in bpy.data.objects if ob.type == "MESH"]


# --- jobs -----------------------------------------------------------------------------------------
if JOB == "clock":
	rig = get("rig_vintage_grandfather_clock_01")
	for pb in rig.pose.bones:
		pb.matrix_basis.identity()  # the hands at their rest pose
	bpy.context.view_layer.update()
	parts = []
	for part in ("Body", "HourHand", "MinuteHand"):
		ob = get("vintage_grandfather_clock_01_" + part)
		mw = ob.matrix_world.copy()
		ob.parent = None
		ob.matrix_world = mw
		ob.modifiers.remove(ob.modifiers["Armature"])
		parts.append(ob)
	glb(parts, "clock/grandfather_clock.glb")
	tex = os.path.join(LAB, "clock/textures")
	# Poly Haven names a source by its resolution (_1k, _4k): its textures are kept at that size.
	res = os.path.splitext(os.path.basename(SOURCE))[0].rsplit("_", 1)[1]
	size = int(res[:-1]) * 1024
	name = "vintage_grandfather_clock_01_%s_" + res
	albedo(name % "diff" + ".jpg", tex + "/clock_albedo.webp", size=size)
	normal(name % "nor_gl" + ".exr", tex + "/clock_normal.webp", size=size)
	orm(name % "rough" + ".exr", tex + "/clock_orm.webp", metal=name % "metal" + ".exr", size=size)
	albedo(name % "diff" + ".jpg", tex + "/clock_glass.webp", alpha=name % "alpha" + ".png", size=size)

elif JOB == "fir_tree":
	# Near: Poly Haven's LOD2 with a lighter trunk and branches. Far (seen beyond some 60 m): a
	# trunk of a few hundred triangles, no dead branches, and half the twig cards, grown.
	for v in "bc":
		ob = get("fir_tree_01_%s_LOD2" % v)
		fix_uv(ob)
		standing(ob, keep_origin=True)
		far = copy_of(ob)
		trunk = "fir_tree_01_trunk_%s" % v
		near = lighten(ob, {trunk: 0.3, "fir_tree_01_bark": 0.5, "fir_tree_01_dead_branches": 0.5})
		glb([near], "trees/fir_tree_%s.glb" % v)
		far = lighten(far, {trunk: 0.04, "fir_tree_01_bark": 0.15, "fir_tree_01_dead_branches": 0.0}, "fir_tree_01_twig", 0.55, 1.25)
		glb([far], "trees/fir_tree_%s_far.glb" % v)
	tex = os.path.join(LAB, "trees/textures")
	albedo("fir_tree_01_twig_diff_1k.png", tex + "/fir_twig_albedo.webp", alpha="fir_tree_01_twig_alpha_1k.png")
	normal("fir_tree_01_twig_nor_gl_1k.png", tex + "/fir_twig_normal.webp")
	orm("fir_tree_01_twig_rough_1k.png", tex + "/fir_twig_orm.webp")
	albedo("fir_tree_01_bark_diff_1k.png", tex + "/fir_bark_albedo.webp")
	normal("fir_tree_01_bark_nor_gl_1k.png", tex + "/fir_bark_normal.webp")
	orm("fir_tree_01_bark_rough_1k.png", tex + "/fir_bark_orm.webp")
	for v in "bc":
		albedo("fir_tree_01_trunk_%s_diff_1k.png" % v, tex + "/fir_trunk_%s_albedo.webp" % v)
		normal("fir_tree_01_trunk_%s_nor_gl_1k.png" % v, tex + "/fir_trunk_%s_normal.webp" % v)
		orm("fir_tree_01_trunk_%s_rough_1k.png" % v, tex + "/fir_trunk_%s_orm.webp" % v)

elif JOB == "candles":
	# Three brass candleholders. Their flames (crossed cards with a still picture) are taken off:
	# the lab draws its own (candles/candle_flame.gdshader). Each wick gets an empty, Flame_<n>, at
	# the flame's foot, scaled by the flame's height. The big candelabra keeps about a third of its
	# triangles.
	import bmesh

	for n, keep in (("01", 1.0), ("02", 1.0), ("03", 0.3)):
		ob = get("brass_candleholder_" + n)
		standing(ob)
		slots = [s.material.name if s.material else "" for s in ob.material_slots]
		flame_slot = slots.index("brass_candleholders_flame")
		bm = bmesh.new()
		bm.from_mesh(ob.data)
		bm.faces.ensure_lookup_table()
		cards = [f for f in bm.faces if f.material_index == flame_slot]
		# The cards of one flame cross at its wick: group them by where they stand.
		flames = []
		for f in cards:
			co = np.array([v.co[:] for v in f.verts])
			foot = np.array([(co[:, 0].min() + co[:, 0].max()) * 0.5, (co[:, 1].min() + co[:, 1].max()) * 0.5, co[:, 2].min()])
			top = co[:, 2].max()
			for flame in flames:
				if np.linalg.norm(flame[0][:2] - foot[:2]) < 0.01:
					flame[1] = max(flame[1], top)
					break
			else:
				flames.append([foot, top])
		bmesh.ops.delete(bm, geom=cards, context="FACES")
		bm.to_mesh(ob.data)
		bm.free()
		ob.data.materials.pop(index=flame_slot)
		if keep < 1.0:
			mod = ob.modifiers.new("lighter", "DECIMATE")
			mod.ratio = keep
		ob.name = "candleholder_" + n
		marks = []
		for i, (foot, top) in enumerate(sorted(flames, key=lambda f: (f[0][0], f[0][1]))):
			mark = bpy.data.objects.new("Flame_%d" % i, None)
			bpy.context.collection.objects.link(mark)
			mark.location = foot.tolist()
			height = float(top - foot[2])
			mark.scale = (height, height, height)
			mark.parent = ob
			marks.append(mark)
			print("FLAME", ob.name, i, [round(float(v), 4) for v in foot], "height", round(height, 4))
		glb([ob] + marks, "candles/candleholder_%s.glb" % n)
	tex = os.path.join(LAB, "candles/textures")
	for n in ("01", "02", "03"):
		albedo("brass_candleholders_%s_diff_1k.png" % n, tex + "/brass_%s_albedo.webp" % n)
		normal("brass_candleholders_%s_nor_gl_1k.png" % n, tex + "/brass_%s_normal.webp" % n)
		orm("brass_candleholders_%s_rough_1k.png" % n, tex + "/brass_%s_orm.webp" % n, metal="brass_candleholders_%s_metal_1k.png" % n)
		if n != "02":
			# 01's and 03's candles are painted into the brass atlas (02's have the wax material).
			glow("brass_candleholders_%s_diff_1k.png" % n, "brass_candleholders_%s_metal_1k.png" % n, tex + "/brass_%s_glow.webp" % n)
	albedo("brass_candleholders_candles_diff_1k.png", tex + "/wax_albedo.webp")
	normal("brass_candleholders_candles_nor_gl_1k.png", tex + "/wax_normal.webp")
	orm("brass_candleholders_candles_rough_1k.png", tex + "/wax_orm.webp")

elif JOB == "fir_sapling":
	# Near: Poly Haven's LOD1 with lighter branches. Far: its LOD2, lighter still, half the cards.
	for v in "abc":
		ob = get("fir_sapling_medium_%s_LOD1" % v)
		fix_uv(ob)
		standing(ob, keep_origin=True)
		near = lighten(ob, {"fir_sapling_medium_branches": 0.45, "fir_sapling_medium_branches_dead": 0.5})
		glb([near], "trees/fir_sapling_%s.glb" % v)
		far = get("fir_sapling_medium_%s_LOD2" % v)
		fix_uv(far)
		standing(far, keep_origin=True)
		far = lighten(far, {"fir_sapling_medium_branches": 0.15, "fir_sapling_medium_branches_dead": 0.0}, "fir_sapling_medium_twigs", 0.55, 1.25)
		glb([far], "trees/fir_sapling_%s_far.glb" % v)
	# Its branches use the fir's bark textures (the same files); only the twigs differ.
	tex = os.path.join(LAB, "trees/textures")
	albedo("fir_sapling_medium_twigs_diff_1k.png", tex + "/fir_sapling_twig_albedo.webp", alpha="fir_sapling_medium_twigs_alpha_1k.png")

elif JOB == "grass_bermuda":
	for n in ("single_a", "single_b", "seedling_a"):
		ob = get("grass_bermuda_01_" + n)
		standing(ob)
		obj(ob, "grass/meshes/bermuda_%s.obj" % n)
	tex = os.path.join(LAB, "grass/textures")
	albedo("grass_bermuda_01_diff_1k.jpg", tex + "/bermuda_albedo.webp", alpha="grass_bermuda_01_alpha_1k.png")
	normal("grass_bermuda_01_nor_gl_1k.exr", tex + "/bermuda_normal.webp")
	orm("grass_bermuda_01_rough_1k.exr", tex + "/bermuda_orm.webp")

elif JOB == "grass_medium":
	for n in ("tall_a", "tall_b", "tall_c"):
		ob = get("grass_medium_01_%s_LOD1" % n)
		standing(ob)
		obj(ob, "grass/meshes/medium_%s.obj" % n)
	tex = os.path.join(LAB, "grass/textures")
	albedo("grass_medium_01_diff_1k.jpg", tex + "/medium_albedo.webp", alpha="grass_medium_01_alpha_1k.png")
	albedo("grass_medium_01_dry_diff_1k.png", tex + "/medium_dry_albedo.webp", alpha="grass_medium_01_alpha_1k.png")
	normal("grass_medium_01_nor_gl_1k.exr", tex + "/medium_normal.webp")
	orm("grass_medium_01_rough_1k.exr", tex + "/medium_orm.webp")

elif JOB == "grass_blades":
	# The two thickest clumps (3 and 4); the thinner ones cost as much and show less.
	for ob in import_fbx():
		if ob.name[-1] in "34":
			standing(ob)
			obj(ob, "grass/meshes/blades_%s.obj" % ob.name[-1])
	# The zip holds the texture next to the .fbx.
	albedo(os.path.join(SRC, "Blades of Grass.png"), os.path.join(LAB, "grass/textures/blades_albedo.webp"))

else:
	raise SystemExit("unknown job " + JOB)
