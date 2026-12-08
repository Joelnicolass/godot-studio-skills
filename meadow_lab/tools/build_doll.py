# Builds the first version of the doll of the horror beat, cinematic/doll/doll.blend, which Godot
# imports as it is: from then on the .blend is the doll, edited by hand in Blender, and running this
# again overwrites it. A baby doll crawling toward the viewer: a bald white porcelain head with
# hollow black eyes and a small open mouth with teeth, long lank hair, ragged clothes. It is made of
# stiff parts joined at the shoulders, elbows, wrists, hips, knees and neck: a bone for each joint
# (the armature Rig), each part wholly on its bone. The hair is cards, as games draw it, with their
# texture (cinematic/doll/hair_cards.png, written here too), on the Head bone over the skull and on
# 24 locks below it (chains of bones the game swings, each on its own). Two animations, smooth, as
# NLA tracks: Crawl (two pulls of each arm, the Root bone carrying the doll forward) and Laugh. The
# game plays them in steps (Rotoscope). Blender 5.2, headless, from the repo root:
#   blender -b --factory-startup -P meadow_lab/tools/build_doll.py -- meadow_lab [preview.png]
# With a picture's path it also renders a preview (Cycles), after saving: the preview's camera, lights
# and floor stay out of the .blend, and so does the hair's texture (Godot's own material draws it).
# "Col" (a colour attribute on each part) is how bright the porcelain is: black down the eyes and
# the mouth, dark under the hair. The game's porcelain multiplies its white by it.
# Blender: z up, the doll faces -y (glTF and Godot: +z). Metres.
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1 :]
LAB = os.path.abspath(argv[0])
PREVIEW = argv[1] if len(argv) > 1 else ""
OUT = os.path.join(LAB, "cinematic/doll/doll.blend")
random.seed(20261208)

for ob in list(bpy.data.objects):
	bpy.data.objects.remove(ob)


def material(name: str, rgb: tuple, rough: float) -> bpy.types.Material:
	mat = bpy.data.materials.new(name)
	mat.use_nodes = True
	bsdf = mat.node_tree.nodes["Principled BSDF"]
	bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
	bsdf.inputs["Roughness"].default_value = rough
	return mat


PORCELAIN = material("doll_porcelain", (0.86, 0.84, 0.8), 0.25)
# The preview darkens the porcelain by "Col", as the game's shader does.
_nodes = PORCELAIN.node_tree.nodes
_col = _nodes.new("ShaderNodeVertexColor")
_col.layer_name = "Col"
_mul = _nodes.new("ShaderNodeVectorMath")
_mul.operation = "MULTIPLY"
_mul.inputs[1].default_value = (0.86, 0.84, 0.8)
PORCELAIN.node_tree.links.new(_col.outputs["Color"], _mul.inputs[0])
PORCELAIN.node_tree.links.new(_mul.outputs["Vector"], _nodes["Principled BSDF"].inputs["Base Color"])
TEETH = material("doll_teeth", (0.8, 0.77, 0.68), 0.35)
CLOTH = material("doll_cloth", (0.35, 0.1, 0.08), 0.9)
HAIR = material("doll_hair", (0.03, 0.025, 0.02), 0.5)


def gauss(p: Vector, c: Vector, r: float) -> float:
	return math.exp(-((p - c).length_squared) / (r * r))


def new_object(name: str, bm: bmesh.types.BMesh, mats: list) -> bpy.types.Object:
	# Every part carries "Col", how bright its porcelain is (white where nothing darkens it).
	if not bm.verts.layers.float_color:
		layer = bm.verts.layers.float_color.new("Col")
		for v in bm.verts:
			v[layer] = (1.0, 1.0, 1.0, 1.0)
	mesh = bpy.data.meshes.new(name)
	bm.to_mesh(mesh)
	bm.free()
	mesh.color_attributes.active_color = mesh.color_attributes["Col"]
	mesh.color_attributes.render_color_index = mesh.color_attributes.active_color_index
	for m in mats:
		mesh.materials.append(m)
	for poly in mesh.polygons:
		poly.use_smooth = True
	ob = bpy.data.objects.new(name, mesh)
	bpy.context.scene.collection.objects.link(ob)
	return ob


def ellipsoid(bm: bmesh.types.BMesh, center: Vector, radii: Vector, mat: int = 0, segs: int = 24, turn: Matrix = None) -> None:
	made = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=segs // 2, radius=1.0)
	shape = Matrix.Translation(center) @ (turn or Matrix.Identity(4)) @ Matrix.Diagonal((*radii, 1.0))
	bmesh.ops.transform(bm, matrix=shape, verts=made["verts"])
	for f in {f for v in made["verts"] for f in v.link_faces}:
		f.material_index = mat


def tube(bm: bmesh.types.BMesh, a: Vector, b: Vector, r0: float, r1: float, mat: int = 0, segs: int = 14) -> None:
	axis = b - a
	made = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r0, radius2=r1, depth=axis.length)
	turn = Vector((0, 0, 1)).rotation_difference(axis.normalized()).to_matrix().to_4x4()
	bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2) @ turn, verts=made["verts"])
	for f in {f for v in made["verts"] for f in v.link_faces}:
		f.material_index = mat


def rumple(bm: bmesh.types.BMesh, amount: float, seed: float) -> None:
	# Cloth: folds and lumps, never the same twice.
	for v in bm.verts:
		p = v.co
		w = math.sin(p.y * 61.0 + seed) * math.sin(p.x * 47.0 + p.z * 33.0 + seed * 2.0)
		w += 0.5 * math.sin(p.y * 143.0 + p.z * 97.0 + seed * 3.0)
		v.co += v.normal * w * amount


# --- the head: a baby's, the face looking down -y --------------------------------------------------
HEAD_R = 0.1
NECK = Vector((0.0, -0.12, 0.17))
HEAD_AT = Vector((0.0, -0.2, 0.27))
# Looking up at the viewer from the ground.
HEAD_TURN = Matrix.Rotation(math.radians(-18.0), 4, "X")

bm = bmesh.new()
shade = bm.verts.layers.float_color.new("Col")
made = bmesh.ops.create_uvsphere(bm, u_segments=96, v_segments=64, radius=1.0)
EYES = [Vector((s * 0.36, -0.84, 0.02)) for s in (-1, 1)]
MOUTH = Vector((0.0, -0.9, -0.44))


def smooth(e0: float, e1: float, x: float) -> float:
	t = min(max((x - e0) / (e1 - e0), 0.0), 1.0)
	return t * t * (3.0 - 2.0 * t)


for v in made["verts"]:
	p = v.co.copy()
	n = p.normalized()
	# A baby's head: a big round skull over a small face, the chin narrow.
	low = max(0.0, -p.z - 0.25) / 0.75
	p.x *= 0.92 * (1.0 - 0.15 * low * low)
	p.y *= 0.98 * (1.0 - 0.08 * low * low)
	p.z *= 1.02
	# Chubby cheeks, a brow, a small nose, a little chin.
	p += n * 0.05 * (gauss(n, Vector((-0.45, -0.76, -0.24)), 0.28) + gauss(n, Vector((0.45, -0.76, -0.24)), 0.28))
	p += n * 0.025 * (gauss(n, Vector((-0.3, -0.9, 0.28)), 0.2) + gauss(n, Vector((0.3, -0.9, 0.28)), 0.2))
	p += n * 0.08 * gauss(n, Vector((0.0, -0.98, -0.17)), 0.13)
	p += n * 0.035 * gauss(n, Vector((0.0, -0.99, -0.05)), 0.08)
	p += n * 0.03 * gauss(n, Vector((0.0, -0.85, -0.62)), 0.15)
	# Hollow eyes, deep.
	hollow = 0.0
	for eye in EYES:
		g = gauss(n, eye, 0.24)
		p -= n * 0.45 * g
		hollow = max(hollow, smooth(0.2, 0.6, g))
	# A small mouth, open.
	d = n - MOUTH
	g = math.exp(-(d.x * d.x) / 0.024 - (d.z * d.z) / 0.006 - (d.y * d.y) / 0.02)
	p -= n * 0.22 * g
	hollow = max(hollow, smooth(0.25, 0.65, g))
	v.co = p
	# How bright the porcelain is (the vertex colour): black down the hollows, and dark under the
	# hair, so the gaps between its strands are not white; the parting stays pale.
	face = smooth(-0.25, -0.45, n.y) * smooth(0.48, 0.36, n.z)
	scalp = smooth(-0.25, 0.0, n.z) * (1.0 - face)
	part = smooth(0.06, 0.025, abs(n.x)) * smooth(0.2, 0.5, n.z)
	bright = (1.0 - 0.9 * scalp * (1.0 - part)) * (1.0 - hollow)
	v[shade] = (bright, bright, bright, 1.0)
skull = set(made["verts"])
# Teeth: small and pointed, along the top and bottom of the mouth.
for i, x in enumerate((-0.11, -0.055, 0.0, 0.055, 0.11)):
	tooth = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True, segments=6, radius1=0.022, radius2=0.002, depth=0.055)
	bmesh.ops.transform(bm, matrix=Matrix.Translation((x, -0.86, -0.39)) @ Matrix.Rotation(math.pi, 4, "X"), verts=tooth["verts"])
	for f in {f for v in tooth["verts"] for f in v.link_faces}:
		f.material_index = 1
for x in (-0.06, 0.06):
	tooth = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True, segments=6, radius1=0.018, radius2=0.002, depth=0.04)
	bmesh.ops.transform(bm, matrix=Matrix.Translation((x, -0.83, -0.47)), verts=tooth["verts"])
	for f in {f for v in tooth["verts"] for f in v.link_faces}:
		f.material_index = 1
bmesh.ops.transform(bm, matrix=Matrix.Translation(HEAD_AT) @ HEAD_TURN @ Matrix.Scale(HEAD_R, 4), verts=bm.verts)
# The neck, under the head.
tube(bm, NECK + Vector((0, 0.02, -0.02)), HEAD_AT + Vector((0, 0.02, -0.06)), 0.035, 0.04)
for v in bm.verts:
	if v not in skull:
		v[shade] = (1.0, 1.0, 1.0, 1.0)
head = new_object("HeadMesh", bm, [PORCELAIN, TEETH])
mod = head.modifiers.new("Smooth", "SUBSURF")
mod.levels = 1
mod.render_levels = 1


# --- the hair: cards, as games draw it (Resident Evil 7 and on) -----------------------------------
# Not one tube per strand: a few hundred ribbons ("cards") laid in layers from the scalp out, each
# painted with many strands by a texture whose alpha the game dithers (TAA or FSR 2 smooths it). The
# texture, cinematic/doll/hair_cards.png, is an atlas of four columns: dense, medium, clumped at the
# tips (lank, wet), and a few flyaways. R: how much strand covers the pixel; G: which strand (a
# random value, for its shade and its sheen); B: how far in front that strand is. Down a card its
# v runs from the root (0) to the tip (1) and its u across one column. "Col" on the cards: R a
# random value per card, G how far out its layer is (0.35 next to the scalp, 1 on top).
HAIR_TEX = os.path.join(LAB, "cinematic/doll/hair_cards.png")
COLUMNS = 4


def hair_atlas(path: str, width: int = 128, height: int = 1024) -> None:
	import numpy as np

	rng = np.random.default_rng(20261208)
	img = np.zeros((height, width * COLUMNS, 4), np.float32)
	img[..., 3] = 1.0
	# Blender's rows run from the bottom: the root (v 0) is the picture's top row.
	along = 1.0 - (np.arange(height, dtype=np.float32) + 0.5) / height
	px = np.arange(width, dtype=np.float32) + 0.5
	# count, clumps, how far they clump at the tip, shortest share of the card, width (px), wave
	kinds = [(70, 3, 0.35, 0.85, 2.0, 0.004), (45, 3, 0.5, 0.75, 1.8, 0.006), (40, 2, 0.85, 0.8, 1.9, 0.004), (14, 0, 0.0, 0.4, 1.3, 0.03)]
	for column, (count, clumps, clump, shortest, thick, wave) in enumerate(kinds):
		centres = rng.uniform(0.3, 0.7, max(clumps, 1))
		alpha = np.zeros((height, width), np.float32)
		ident = np.zeros((height, width), np.float32)
		depth = np.zeros((height, width), np.float32)
		strands = [(rng.uniform(0.4, 1.0), k) for k in range(count)]
		for front, _ in sorted(strands):
			x0 = rng.uniform(0.1, 0.9)
			to = centres[rng.integers(len(centres))] + rng.normal(0.0, 0.03)
			length = rng.uniform(shortest, 1.0)
			w = thick * rng.uniform(0.75, 1.25)
			phase = rng.uniform(0.0, math.tau)
			pull = clump * np.clip((along - 0.2) / 0.8, 0.0, 1.0) ** 1.5 if clumps else 0.0
			x = (x0 + (to - x0) * pull + wave * np.sin(along * rng.uniform(6.0, 14.0) + phase)) * width
			t = np.clip(along / length, 0.0, 1.0)
			half = (w * (1.0 - 0.6 * t * t)) * 0.5
			ends = np.clip((length - along) / (0.12 * length), 0.0, 1.0)
			cover = np.clip(half[:, None] + 0.5 - np.abs(px[None, :] - x[:, None]), 0.0, 1.0) * ends[:, None]
			# Over what is behind it.
			alpha = alpha + cover * (1.0 - alpha)
			ident = ident * (1.0 - cover) + rng.uniform(0.0, 1.0) * cover
			depth = depth * (1.0 - cover) + front * cover
		img[:, column * width : (column + 1) * width, 0] = alpha
		img[:, column * width : (column + 1) * width, 1] = ident
		img[:, column * width : (column + 1) * width, 2] = depth
	image = bpy.data.images.new("hair_cards", width * COLUMNS, height, alpha=True)
	image.colorspace_settings.name = "Non-Color"
	image.pixels.foreach_set(img.ravel())
	image.filepath_raw = path
	image.file_format = "PNG"
	image.save()
	bpy.data.images.remove(image)


hair_atlas(HAIR_TEX)


def scalp_points(count: int) -> list:
	points = []
	while len(points) < count:
		n = Vector((random.gauss(0, 1), random.gauss(0, 1), random.gauss(0, 1))).normalized()
		# Above the ears and behind the brow, not on the face.
		if n.z < -0.15 or (n.y < -0.35 and n.z < 0.42) or abs(n.x) < 0.04:
			continue
		points.append(n)
	return points


HEAD_BACK = HEAD_TURN.inverted()
HEAD_RADII = Vector((0.92, 0.98, 1.02)) * HEAD_R
# What the hair rests on below the head: the chest, the shoulders and the neck, as the body below.
BODY_BALLS = [(Vector((0.0, -0.02, 0.12)), 0.08), (Vector((0.085, -0.07, 0.15)), 0.045), (Vector((-0.085, -0.07, 0.15)), 0.045), (Vector((0.0, -0.12, 0.17)), 0.045)]


def on_head(n: Vector, lift: float) -> Vector:
	# The point of the head (an egg a little bigger than the skull) in direction n, in the head's axes.
	return HEAD_AT + HEAD_TURN @ Vector((n.x * HEAD_RADII.x, n.y * HEAD_RADII.y, n.z * HEAD_RADII.z)) * lift


def head_depth(p: Vector, lift: float) -> float:
	# Under 1: inside the head egg.
	local = HEAD_BACK @ (p - HEAD_AT)
	return Vector((local.x / HEAD_RADII.x, local.y / HEAD_RADII.y, local.z / HEAD_RADII.z)).length / lift


def hair_guide(root: Vector, lift: float, length: float, drift: Vector) -> tuple:
	# A strand laid as hair lies, then let fall: it grows from its root along the scalp, away from
	# the parting; gravity pulls it, it keeps its length and some stiffness (no kinks), and it rests
	# on the head, the body and the ground. Also the point where it leaves the head.
	start = on_head(root, lift)
	n = (HEAD_TURN @ root).normalized()
	away = (HEAD_TURN @ Vector((1.0 if root.x > 0 else -1.0, 0.0, 0.0))).normalized()
	pull = Vector((0.0, 0.0, -1.0)) + away * 0.8
	grow = (pull - n * pull.dot(n)).normalized()
	count = max(4, round(length / 0.02))
	seg = length / count
	points = [start + grow * seg * k for k in range(count + 1)]
	floor = 0.008 + 0.006 * (lift - 1.0) / 0.075
	for _ in range(140):
		for k in range(1, count + 1):
			points[k] += Vector((drift.x * 0.0008, drift.y * 0.0008, -0.004))
		# The root lies along the scalp.
		points[1] = points[0] + (points[1] - points[0]).normalized().lerp(grow, 0.8).normalized() * seg
		for k in range(1, count):
			points[k] = points[k].lerp((points[k - 1] + points[k + 1]) * 0.5, 0.3)
		for k in range(1, count + 1):
			points[k] = points[k - 1] + (points[k] - points[k - 1]).normalized() * seg
			depth = head_depth(points[k], lift)
			if depth < 1.0:
				points[k] = HEAD_AT + (points[k] - HEAD_AT) / depth
			for centre, radius in BODY_BALLS:
				out = points[k] - centre
				if out.length < radius * lift:
					points[k] = centre + out.normalized() * radius * lift
			points[k].z = max(points[k].z, floor)
	leaves = next((k for k in range(1, count + 1) if head_depth(points[k], lift) > 1.06), count)
	return points, max(leaves - 1, 0)


# The locks that swing: chains of bones hanging from the Head bone (HairNN.0 to HairNN.3, made with
# the rig), a ring of them round the back and the sides. The game swings each on its own (Godot's
# SpringBoneSimulator3D); each card follows the two locks nearest to where it leaves the skull,
# rigid on the skull and freer down to its tip.
LOCK_BONES = 4
LOCKS = []
for k in range(24):
	side = -1.0 if k % 2 else 1.0
	turn = math.radians(6.0 + 10.0 * (k // 2))
	n = Vector((side * math.sin(turn) * math.cos(0.45), math.cos(turn) * math.cos(0.45), math.sin(0.45)))
	guide, leaves = hair_guide(n, 1.05, 0.34, Vector())
	hanging = guide[leaves:]
	if len(hanging) < 3:
		continue
	marks = [0.0]
	for a, b in zip(hanging, hanging[1:]):
		marks.append(marks[-1] + (b - a).length)
	points = []
	for j in range(LOCK_BONES + 1):
		at = marks[-1] * j / LOCK_BONES
		i = min(max(next((i for i, m in enumerate(marks) if m >= at), len(marks) - 1), 1), len(marks) - 1)
		f = (at - marks[i - 1]) / max(marks[i] - marks[i - 1], 1e-6)
		points.append(hanging[i - 1].lerp(hanging[i], min(max(f, 0.0), 1.0)))
	LOCKS.append({"exit": hanging[0], "points": points, "bone_m": marks[-1] / LOCK_BONES, "name": "Hair%02d" % len(LOCKS)})


def lock_weights(exit_at: Vector, hung: float) -> dict:
	# Rigid on the skull (the Head bone), then the two nearest locks, bone by bone down the card.
	if hung <= 0.0:
		return {"Head": 1.0}
	near = sorted(LOCKS, key=lambda lock: (lock["exit"] - exit_at).length)[:2]
	pulls = [1.0 / ((lock["exit"] - exit_at).length + 0.01) ** 2 for lock in near]
	free = smooth(0.0, 0.04, hung)
	weights = {"Head": 1.0 - free}
	for lock, pull in zip(near, pulls):
		share = free * pull / sum(pulls)
		u = max(hung / lock["bone_m"] - 0.5, 0.0)
		b0 = min(int(u), LOCK_BONES - 1)
		b1 = min(b0 + 1, LOCK_BONES - 1)
		f = min(u - int(u), 1.0) if b0 < LOCK_BONES - 1 else 0.0
		for b, w in ((b0, 1.0 - f), (b1, f)):
			name = "%s.%d" % (lock["name"], b)
			weights[name] = weights.get(name, 0.0) + share * w
	top = sorted(weights.items(), key=lambda item: -item[1])[:4]
	total = sum(w for _, w in top)
	return {name: w / total for name, w in top if w > 0.0}


bm = bmesh.new()
card_col = bm.verts.layers.float_color.new("Col")
card_uv = bm.loops.layers.uv.new("UVMap")
# Each vertex's bones and weights, in the order the vertices are made.
card_weights = []
# Layers from the scalp out: cards, how far out (× the head's radius), width (m), atlas columns,
# length (m), how far the hanging part strays, the layer's "Col" G.
LAYERS = [(40, 1.025, 0.05, (0,), (0.22, 0.3), 0.2, 0.35), (60, 1.05, 0.04, (0, 1, 2), (0.26, 0.36), 0.3, 0.7), (32, 1.075, 0.028, (2, 3), (0.24, 0.36), 0.45, 1.0)]
for count, lift, width, columns, lengths, stray, out in LAYERS:
	for root in scalp_points(count):
		drift = Vector((random.uniform(-stray, stray), random.uniform(-stray * 0.6, stray * 1.2), 0.0))
		guide, leaves = hair_guide(root, lift, random.uniform(*lengths), drift)
		if len(guide) < 3:
			continue
		column = random.choice(columns)
		shade_of_card = random.random()
		twist = math.radians(random.uniform(-20.0, 20.0))
		total = sum((guide[i + 1] - guide[i]).length for i in range(len(guide) - 1))
		walked = 0.0
		pairs = []
		last_side = Vector((1.0, 0.0, 0.0))
		for i, g in enumerate(guide):
			if i > 0:
				walked += (g - guide[i - 1]).length
			ahead = guide[min(i + 1, len(guide) - 1)] - guide[max(i - 1, 0)]
			ahead.normalize()
			# Flat on the head: across the card is round the head (round its upright axis below it), so
			# the card faces out of it; never turning over from one point to the next.
			outward = g - HEAD_AT
			if outward.z < 0.0:
				outward.z *= 0.2
			side = ahead.cross(outward)
			if side.length < 1e-5:
				side = last_side
			side = Matrix.Rotation(twist, 3, ahead) @ side.normalized()
			if pairs and side.dot(last_side) < 0.0:
				side = -side
			last_side = side
			t = walked / total
			half = 0.5 * width * (0.8 + 0.4 * math.sin(math.pi * t)) * (1.0 - 0.3 * t)
			a = bm.verts.new(g - side * half)
			b = bm.verts.new(g + side * half)
			hung = sum((guide[j + 1] - guide[j]).length for j in range(leaves, i)) if i > leaves else 0.0
			card_weights += [lock_weights(guide[leaves], hung)] * 2
			for v in (a, b):
				v[card_col] = (shade_of_card, out, 1.0, 1.0)
			pairs.append((a, b, t))
		for (a0, b0, t0), (a1, b1, t1) in zip(pairs, pairs[1:]):
			face = bm.faces.new((a0, b0, b1, a1))
			# u across its column (a hair's width in from the edges), v from the root down.
			u0 = (column + 0.01) / COLUMNS
			u1 = (column + 0.99) / COLUMNS
			for loop, uv in zip(face.loops, ((u0, 1.0 - t0), (u1, 1.0 - t0), (u1, 1.0 - t1), (u0, 1.0 - t1))):
				loop[card_uv].uv = uv
hair = new_object("Hair", bm, [HAIR])
hair.data.name = "HairMesh"

# --- the body: on its belly, the chest propped up --------------------------------------------------
CHEST = Vector((0.0, -0.02, 0.12))
bm = bmesh.new()
ellipsoid(bm, Vector((0.0, 0.06, 0.11)), Vector((0.095, 0.17, 0.07)), 0, 32, Matrix.Rotation(math.radians(8.0), 4, "X"))
rumple(bm, 0.004, 1.0)
torso = new_object("TorsoMesh", bm, [CLOTH])

SHOULDERS = [Vector((s * 0.085, -0.07, 0.15)) for s in (-1, 1)]
ELBOWS = [Vector((s * 0.15, -0.2, 0.075)) for s in (-1, 1)]
WRISTS = [Vector((s * 0.16, -0.33, 0.025)) for s in (-1, 1)]
HIPS = [Vector((s * 0.055, 0.2, 0.09)) for s in (-1, 1)]
KNEES = [Vector((s * 0.085, 0.37, 0.045)) for s in (-1, 1)]
ANKLES = [Vector((s * 0.075, 0.54, 0.035)) for s in (-1, 1)]

parts = [torso, head]
for i, side in enumerate(("L", "R")):
	s = -1.0 if side == "L" else 1.0
	bm = bmesh.new()
	tube(bm, SHOULDERS[i], ELBOWS[i], 0.034, 0.03)
	ellipsoid(bm, SHOULDERS[i], Vector((0.036, 0.036, 0.036)))
	rumple(bm, 0.003, 2.0 + i)
	upper = new_object("UpperArm" + side, bm, [CLOTH])
	bm = bmesh.new()
	tube(bm, ELBOWS[i], WRISTS[i] + (WRISTS[i] - ELBOWS[i]) * -0.1, 0.03, 0.03)
	ellipsoid(bm, ELBOWS[i], Vector((0.031, 0.031, 0.031)))
	rumple(bm, 0.003, 4.0 + i)
	fore = new_object("Forearm" + side, bm, [CLOTH])
	# A doll's hand flat on the ground, the fingers spread and curled into it like claws.
	bm = bmesh.new()
	palm = WRISTS[i] + Vector((s * 0.004, -0.035, -0.01))
	ellipsoid(bm, palm, Vector((0.03, 0.036, 0.013)), 0, 16)
	tube(bm, WRISTS[i] + Vector((0, 0.02, 0.005)), palm, 0.02, 0.024, 0, 10)
	for f, spread in enumerate((-0.9, -0.35, 0.0, 0.35, 0.9)):
		# The thumb on the inner side, toward the other hand (the hands lie palm down).
		thumb = f == 4
		angle = spread * 0.6 + (0.5 if thumb else 0.0)
		ahead = Vector((math.sin(angle) * s * -1.0, -math.cos(angle), 0.0))
		base = palm + ahead * 0.028 + Vector((0, 0, 0.002))
		knuckle = base + ahead * (0.022 if not thumb else 0.018) + Vector((0, 0, 0.008))
		tip = knuckle + ahead * 0.014 + Vector((0, 0, -0.02))
		tube(bm, base, knuckle, 0.0075, 0.0068, 0, 8)
		tube(bm, knuckle, tip, 0.0068, 0.004, 0, 8)
		ellipsoid(bm, knuckle, Vector((0.0072, 0.0072, 0.0072)), 0, 8)
	hand = new_object("Hand" + side, bm, [PORCELAIN])
	bm = bmesh.new()
	tube(bm, HIPS[i], KNEES[i], 0.042, 0.037)
	rumple(bm, 0.003, 6.0 + i)
	thigh = new_object("Thigh" + side, bm, [CLOTH])
	bm = bmesh.new()
	tube(bm, KNEES[i], ANKLES[i], 0.036, 0.03)
	ellipsoid(bm, KNEES[i], Vector((0.038, 0.038, 0.038)))
	rumple(bm, 0.003, 8.0 + i)
	ellipsoid(bm, ANKLES[i] + Vector((0, 0.03, -0.005)), Vector((0.026, 0.045, 0.022)), 1, 14)
	shin = new_object("Shin" + side, bm, [CLOTH, PORCELAIN])
	parts += [upper, fore, hand, thigh, shin]

# --- the rig: a bone for each joint, each part wholly on its bone -----------------------------------
FPS = 24
bpy.context.scene.render.fps = FPS
rig = bpy.data.objects.new("Rig", bpy.data.armatures.new("Rig"))
bpy.context.scene.collection.objects.link(rig)
for ob in bpy.context.selected_objects:
	ob.select_set(False)
bpy.context.view_layer.objects.active = rig
rig.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")


def bone(name: str, head: Vector, tail: Vector, parent: str = "", connect: bool = False) -> None:
	b = rig.data.edit_bones.new(name)
	b.head = head
	b.tail = tail
	b.roll = 0.0
	if parent:
		b.parent = rig.data.edit_bones[parent]
		b.use_connect = connect


# Root: on the ground under the doll; its motion is the doll's travel (Godot: root motion).
bone("Root", Vector((0.0, 0.0, 0.0)), Vector((0.0, -0.1, 0.0)))
bone("Torso", CHEST, NECK, "Root")
bone("Head", NECK, HEAD_AT + Vector((0.0, -0.02, 0.09)), "Torso")
for i, side in enumerate(("L", "R")):
	bone("UpperArm." + side, SHOULDERS[i], ELBOWS[i], "Torso")
	bone("Forearm." + side, ELBOWS[i], WRISTS[i], "UpperArm." + side, True)
	bone("Hand." + side, WRISTS[i], WRISTS[i] + Vector((0.0, -0.07, -0.015)), "Forearm." + side, True)
	bone("Thigh." + side, HIPS[i], KNEES[i], "Torso")
	bone("Shin." + side, KNEES[i], ANKLES[i], "Thigh." + side, True)
for lock in LOCKS:
	parent = "Head"
	for b in range(LOCK_BONES):
		name = "%s.%d" % (lock["name"], b)
		bone(name, lock["points"][b], lock["points"][b + 1], parent, b > 0)
		parent = name
bpy.ops.object.mode_set(mode="OBJECT")

BONE_OF = {"TorsoMesh": "Torso", "HeadMesh": "Head"}
for side in ("L", "R"):
	for name in ("UpperArm", "Forearm", "Hand", "Thigh", "Shin"):
		BONE_OF[name + side] = name + "." + side
# The hair: on the Head bone over the skull, on the locks below it.
for i, weights in enumerate(card_weights):
	for name, w in weights.items():
		group = hair.vertex_groups.get(name) or hair.vertex_groups.new(name=name)
		group.add([i], w, "REPLACE")
mod = hair.modifiers.new("Rig", "ARMATURE")
mod.object = rig
hair.parent = rig
for ob in parts:
	group = ob.vertex_groups.new(name=BONE_OF[ob.name])
	group.add(range(len(ob.data.vertices)), 1.0, "REPLACE")
	mod = ob.modifiers.new("Rig", "ARMATURE")
	mod.object = rig
	ob.parent = rig

# --- the animations: Crawl and Laugh, smooth (the game plays them in steps) ------------------------
# The poses are worked out in Godot's axes (y up, z ahead), each turn about the doll's own axes at
# the joint, then keyed as each bone's own rotation.
REST = {b.name: b.matrix_local.to_3x3() for b in rig.data.bones}
CYCLE = 26  # frames: one pull with each arm
REACH = 0.07  # m, a hand ahead of its rest and behind it
LIFT = 0.06  # m, a hand lifted as it reaches
SPEED = 2.0 * REACH / (0.6 * CYCLE / FPS)  # m/s: as fast as a planted hand slides back
_last_turn: dict = {}


def to_g(v: Vector) -> Vector:
	return Vector((v.x, v.z, -v.y))


def euler_g(x: float, y: float, z: float) -> Matrix:
	# Godot's Basis.from_euler (YXZ) in Blender's axes.
	return Matrix.Rotation(y, 3, "Z") @ Matrix.Rotation(x, 3, "X") @ Matrix.Rotation(-z, 3, "Y")


def key(name: str, frame: int, turn: tuple = (0.0, 0.0, 0.0), shift: Vector = None) -> None:
	pb = rig.pose.bones[name]
	rest = REST[name]
	pb.rotation_mode = "QUATERNION"
	q = (rest.inverted() @ euler_g(*turn) @ rest).to_quaternion()
	last = _last_turn.get(name)
	if last is not None and q.dot(last) < 0.0:
		q.negate()
	_last_turn[name] = q
	pb.rotation_quaternion = q
	pb.keyframe_insert("rotation_quaternion", frame=frame, group=name)
	if shift is not None:
		pb.location = rest.inverted() @ Vector((shift.x, -shift.z, shift.y))
		pb.keyframe_insert("location", frame=frame, group=name)


def arm(side: str, i: int, p: float, frame: int) -> None:
	# The hand reaches through the air while p < 0.4, then is planted and pushed back; the shoulder
	# and the elbow turn to put the wrist there (two bones, in the side view: z ahead, y up).
	lift = 0.0
	if p < 0.4:
		u = p / 0.4
		lift = math.sin(u * math.pi)
		swing = -1.0 + 2.0 * (u * u * (3.0 - 2.0 * u))
	else:
		swing = 1.0 - 2.0 * (p - 0.4) / 0.6
	elbow = to_g(ELBOWS[i] - SHOULDERS[i])
	wrist = to_g(WRISTS[i] - ELBOWS[i])
	bone1 = Vector((elbow.z, elbow.y))
	bone2 = Vector((wrist.z, wrist.y))
	goal = bone1 + bone2 + Vector((REACH * swing, LIFT * lift))
	a = bone1.length
	b = bone2.length
	d = min(max(goal.length, abs(a - b) + 0.001), a + b - 0.001)
	bend = math.acos(min(max((a * a + d * d - b * b) / (2.0 * a * d), -1.0), 1.0))
	upper_angle = math.atan2(goal.y, goal.x) + bend
	elbow_at = Vector((math.cos(upper_angle), math.sin(upper_angle))) * a
	fore = goal.normalized() * d - elbow_at
	turn1 = math.atan2(bone1.y, bone1.x) - upper_angle
	turn2 = math.atan2(bone2.y, bone2.x) - math.atan2(fore.y, fore.x) - turn1
	key("UpperArm." + side, frame, (turn1, 0.0, 0.0))
	key("Forearm." + side, frame, (turn2, 0.0, 0.0))
	# Flat on the ground while planted; hanging, fingers down, while it reaches.
	key("Hand." + side, frame, (-(turn1 + turn2) + 0.7 * lift, 0.0, 0.0))


def legs(phase: float, frame: int) -> None:
	for side, out, at in (("L", -1.0, 0.25), ("R", 1.0, 0.75)):
		drag = math.sin(math.tau * (phase + at))
		key("Thigh." + side, frame, (0.06 * drag, 0.12 * drag * out, 0.0))
		key("Shin." + side, frame, (-0.15 - 0.12 * max(drag, 0.0), 0.0, 0.0))


# The head cocks in jerks: (frame, turn) held until the next.
TWITCHES = [(0, (0.0, 0.0, 0.0)), (12, (-0.1, 0.12, 0.45)), (24, (0.05, -0.08, -0.2)), (34, (-0.12, 0.0, 0.5)), (46, (0.0, 0.0, 0.0))]


def twitch(frame: int) -> tuple:
	held = TWITCHES[0][1]
	for at, turn in TWITCHES:
		if frame >= at:
			held = turn
	return held


def crawl(frame: int) -> None:
	t = frame / FPS
	phase = (frame / CYCLE) % 1.0
	sway = math.sin(math.tau * phase)
	key("Torso", frame, (0.0, 0.05 * sway, 0.07 * sway), Vector((0.0, 0.006 * abs(sway), 0.0)))
	arm("L", 0, phase, frame)
	arm("R", 1, (phase + 0.5) % 1.0, frame)
	legs(phase, frame)
	key("Head", frame, twitch(frame))


def laugh(frame: int) -> None:
	t = frame / FPS
	shudder = math.sin(t * math.tau * 5.0)
	key("Torso", frame, (0.0, 0.0, 0.04 * shudder), Vector((0.0, 0.004 * shudder, 0.0)))
	arm("L", 0, 0.7, frame)
	arm("R", 1, 0.7, frame)
	legs(0.0, frame)
	key("Head", frame, (-0.1 + 0.2 * shudder, 0.0, 0.12 * math.sin(t * math.tau * 3.0)))


def action(name: str, frames: int, step: int, pose) -> bpy.types.Action:
	act = bpy.data.actions.new(name)
	rig.animation_data.action = act
	_last_turn.clear()
	for frame in range(0, frames + 1, step):
		pose(frame)
	if name == "Crawl":
		travel = SPEED * frames / FPS
		key("Root", 0, shift=Vector((0.0, 0.0, 0.0)))
		key("Root", frames, shift=Vector((0.0, 0.0, travel)))
	act.use_frame_range = True
	act.frame_start = 0
	act.frame_end = frames
	act.use_cyclic = True
	act.use_fake_user = True
	rig.animation_data.action = None
	track = rig.animation_data.nla_tracks.new()
	track.name = name
	strip = track.strips.new(name, 0, act)
	if hasattr(strip, "action_slot") and len(act.slots) > 0:
		strip.action_slot = act.slots[0]
	return act


rig.animation_data_create()
crawl_action = action("Crawl", 2 * CYCLE, 2, crawl)
laugh_action = action("Laugh", FPS, 1, laugh)
# The doll's travel is steady: Root moves in a straight line.
for layer in getattr(crawl_action, "layers", []):
	for strip in layer.strips:
		for bag in strip.channelbags:
			for curve in bag.fcurves:
				if curve.data_path.startswith('pose.bones["Root"]'):
					for point in curve.keyframe_points:
						point.interpolation = "LINEAR"
for curve in getattr(crawl_action, "fcurves", []):
	if curve.data_path.startswith('pose.bones["Root"]'):
		for point in curve.keyframe_points:
			point.interpolation = "LINEAR"
bpy.context.scene.frame_start = 0
bpy.context.scene.frame_end = 2 * CYCLE
parts = parts + [rig]

os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=OUT, compress=True)
tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in parts + [hair] if o.type == "MESH")
print("DOLL", OUT, os.path.getsize(OUT), "tris", tris)

if PREVIEW:
	rig.animation_data.nla_tracks["Laugh"].mute = True
	_nodes = HAIR.node_tree.nodes
	_tex = _nodes.new("ShaderNodeTexImage")
	_tex.image = bpy.data.images.load(HAIR_TEX)
	_tex.image.colorspace_settings.name = "Non-Color"
	_split = _nodes.new("ShaderNodeSeparateColor")
	HAIR.node_tree.links.new(_tex.outputs["Color"], _split.inputs["Color"])
	HAIR.node_tree.links.new(_split.outputs["Red"], _nodes["Principled BSDF"].inputs["Alpha"])
	bpy.context.scene.frame_set(14)
	cam_data = bpy.data.cameras.new("Cam")
	cam_data.lens = 50
	cam = bpy.data.objects.new("Cam", cam_data)
	bpy.context.scene.collection.objects.link(cam)
	cam.location = (0.25, -1.25, 0.32)
	direction = Vector((0.0, -0.15, 0.17)) - cam.location
	cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
	bpy.context.scene.camera = cam
	for loc, energy in (((1.2, -1.5, 1.6), 120.0), ((-1.5, -0.5, 0.6), 30.0)):
		light = bpy.data.objects.new("L", bpy.data.lights.new("L", "POINT"))
		light.data.energy = energy
		light.location = loc
		bpy.context.scene.collection.objects.link(light)
	floor = bpy.data.meshes.new("Floor")
	bm = bmesh.new()
	bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=3.0)
	bm.to_mesh(floor)
	bm.free()
	floor_ob = bpy.data.objects.new("Floor", floor)
	floor.materials.append(material("floor", (0.2, 0.2, 0.2), 0.8))
	bpy.context.scene.collection.objects.link(floor_ob)
	scene = bpy.context.scene
	scene.render.engine = "CYCLES"
	scene.cycles.samples = 48
	scene.cycles.device = "CPU"
	scene.render.resolution_x = 900
	scene.render.resolution_y = 600
	scene.render.filepath = PREVIEW
	bpy.ops.render.render(write_still=True)
	print("PREVIEW", PREVIEW)
