# HairKit: hair cards for any head, the way games draw hair.
#
# Not one tube per strand: a few hundred ribbons ("cards") laid in layers from the scalp out, each one
# painted with many strands by a texture whose alpha the game dithers. This script lays the cards on
# a head in Blender, weights them to bones that the game swings, and exports a .glb that Godot
# imports as it is. It writes no textures: HairKit bakes those in Godot.
#
# THE CONTRACT WITH THE GODOT SIDE
# - Space: metres, Blender's Z up, the face looking toward -Y (so glTF and Godot get +Z ahead).
# - UVs, in the map "UVMap": across a card u runs inside one column of a 4-column atlas, from
#   (c + 0.01) / 4 to (c + 0.99) / 4 for column c. Down a card Blender's v = 1 - t, where t is 0 at
#   the root and 1 at the tip, so Godot's UV.y = t. Round a tube (the braid) u runs round it inside
#   its column, and t runs from its top (0) to its end (1) over its whole length.
# - "Col", a colour attribute (FLOAT_COLOR on the points, exported as COLOR_0): R is a random value
#   per card in [0, 1]; G is how far out the card's layer is (about 0.35 next to the scalp, 1 on
#   top); B and A are 1.
# - Atlas columns. Scalp hair (the straight, wavy and curly atlases share one layout): 0 dense,
#   1 medium, 2 clumped, 3 flyaway; the inner layer takes dense, the middle dense, medium and
#   clumped, the outer clumped and flyaway. Face atlas: 0 brow, 1 lash, 2 stubble, 3 fuzz. Braid
#   atlas: 0 braid, 1 tight braid, 2 tail, 3 wisps.
# - Objects, each with one material slot, parented to the armature with an Armature modifier:
#   "Hair" (every scalp style together, material "hair_cards"), "Brows" ("hair_brows"), "Lashes"
#   ("hair_lashes") and "Braid" ("hair_braid"). Godot replaces the materials.
# - Locks, the bones Godot swings: chains "Hair%02d.%d" (lock, bone) parented to the head bone,
#   connected down the chain, each bone pointing down its lock (its head at the top), so in Godot
#   each bone's +Y points toward the tip. By default 24 locks round the back and the sides where the
#   hair leaves the skull; a ponytail's locks start at its tie; a braid is one chain along it; an
#   afro has none (stiff hair). Each vertex is rigid to the head bone on the scalp and blends to the
#   two nearest locks below it: at most 4 influences, normalized.
#
# RUNNING IT
# Headless, on your .blend (from a shell; options after "--"):
#   blender -b their.blend -P hair_cards.py -- --head Head --armature Rig --style lank --out hair.glb
# The demo bust, from the repo root:
#   blender -b --factory-startup -P addons/hair_kit/blender/hair_cards.py -- --demo --out bust.glb
# From Blender's Text Editor: open this file and press Run Script. With no "--" arguments the CONFIG
# dict below is used; it has the same keys as the options (dashes become underscores).
#
# OPTIONS
#   --head OBJ          The head (default Head): a mesh with a vertex group "Scalp". Hair grows where
#                       its weight is over 0.5, from roots spread evenly by area over those faces. The
#                       head always collides with the hair. Brows and lashes come from its groups
#                       "Brows" and "Lashes" (a band of vertices along each brow and each upper eyelid).
#   --armature OBJ      The rig. Default: the one the head's Armature modifier uses, or its parent.
#   --head-bone NAME    The bone the hair hangs from (default Head).
#   --style LIST        Comma list of lank, bob, bangs, ponytail, afro, braid, brows, lashes
#                       (default lank; with --demo, lank,brows,lashes). "bangs" combines with the
#                       other scalp styles ("bob,bangs") and takes the front of the scalp for itself.
#   --length M          The style's length. lank and afro: the longest card; bob: how far below the
#                       crown the cut falls; ponytail: the tail below the tie; braid with --demo: the
#                       demo's braid. Default: each style's own, for the size of the head.
#   --cards N           Card density, a scale on every style's count (default 1).
#   --locks N           Locks to swing (default: 24 for lank and bob, 6 for a ponytail, 0 for an afro).
#   --lock-bones N      Bones in each lock (default 4).
#   --colliders A,B     More closed meshes the hair rests on (shoulders, a collar). The hair is pushed
#                       out along the nearest surface's normal, plus its layer's margin.
#   --floor Z           A floor height the hair rests on (default: none).
#   --curve OBJ         The braid's path (a curve or a chain of mesh edges); its end nearer the head
#                       is the top. With --demo a curve hanging down the back is made.
#   --brows-curve OBJ   Brows from a curve (one spline per brow) instead of the group "Brows".
#   --lashes-curve OBJ  Lashes from a curve (one spline per upper eyelid) instead of "Lashes".
#   --folded            Cards with a crease down the middle (3 vertices a row), for volume.
#   --seed N            The random seed (default 1): the same seed gives the same file.
#   --out FILE.glb      Export the rig, its meshes and the hair as glTF binary (skins, no animation).
#   --save              Save the .blend (with --demo and an unsaved file: next to --out).
#   --demo              Build the demo bust first: a smooth mannequin with the groups the script
#                       reads and the armature "Rig" (Root, Neck, Head).
#
# Each run prints, per object and in total: cards, triangles, locks, bones and the file's size.
# Blender 4.2 or later. Only bpy, bmesh and mathutils.
import argparse
import bisect
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import interpolate_bezier
from mathutils.kdtree import KDTree

# What a run from the Text Editor uses, when there are no "--" arguments.
CONFIG = {
    "head": "Head",
    "armature": "",
    "head_bone": "Head",
    "style": "lank",
    "length": 0.0,
    "cards": 1.0,
    "locks": -1,
    "lock_bones": 4,
    "colliders": "",
    "floor": None,
    "curve": "",
    "brows_curve": "",
    "lashes_curve": "",
    "folded": False,
    "seed": 1,
    "out": "",
    "save": False,
    "demo": False,
}

COLUMNS = 4
# Every size below is for a skull of this radius; a head of another size scales them.
REF_RADIUS = 0.1
STYLES = ("lank", "bob", "bangs", "ponytail", "afro", "braid", "brows", "lashes")
# The order styles are built in, whatever order they were asked in, so a seed always gives the same
# file.
BUILD_ORDER = ("lank", "bob", "ponytail", "afro", "braid", "bangs", "brows", "lashes")
SCALP_STYLES = ("lank", "bob", "ponytail", "afro")
LOCKS_OF = {"lank": 24, "bob": 24, "ponytail": 6, "afro": 0}
MATERIALS = {"Hair": "hair_cards", "Brows": "hair_brows", "Lashes": "hair_lashes", "Braid": "hair_braid"}
# Objects and bones this script made carry this custom property, so a second run replaces them and
# never touches anything else.
TAG = "hair_kit"
UP = Vector((0.0, 0.0, 1.0))
DOWN = Vector((0.0, 0.0, -1.0))

# Layers from the scalp out, for a 0.1 m skull: cards, how far out (x the skull's radius), width (m),
# atlas columns, lengths (m), how far the hanging part strays, the layer's "Col" G.
LANK = (
    (40, 1.025, 0.05, (0,), (0.22, 0.30), 0.20, 0.35),
    (60, 1.050, 0.04, (0, 1, 2), (0.26, 0.36), 0.30, 0.70),
    (32, 1.075, 0.028, (2, 3), (0.24, 0.36), 0.45, 1.00),
)
# A bob: cards, how far out, width, columns, stray, G. Its length is where it is cut.
BOB = (
    (48, 1.03, 0.05, (0,), 0.12, 0.35),
    (64, 1.06, 0.042, (0, 1, 2), 0.18, 0.70),
    (34, 1.09, 0.03, (2, 3), 0.25, 1.00),
)
# Bangs, on the front of the scalp: cards, how far out, width, columns, G.
BANGS = (
    (22, 1.025, 0.034, (0,), 0.35),
    (20, 1.05, 0.03, (0, 1, 2), 0.70),
    (12, 1.075, 0.024, (2, 3), 1.00),
)
# Hair gathered to a tie (a ponytail's, a braid's top): cards, how far out, width, columns, G.
GATHERED = (
    (60, 1.02, 0.05, (0,), 0.35),
    (60, 1.04, 0.04, (0, 1, 2), 0.70),
    (18, 1.06, 0.026, (2, 3), 1.00),
)
# A ponytail's tail: cards, how far from its middle (x its radius), width, columns, G.
TAIL = (
    (14, 0.45, 0.032, (0,), 0.50),
    (16, 0.80, 0.03, (0, 1, 2), 0.75),
    (10, 1.05, 0.026, (2, 3), 1.00),
)
# An afro: cards, how far out, width, columns, how far toward its round outline (a share of the
# way), tilt off the scalp's normal (degrees), G, whether the tip bends along the outline. The first
# layer grows only on the hairline, tilted in over the scalp, so the afro's edge has no bare rim.
AFRO = (
    (40, 1.015, 0.032, (0,), (0.25, 0.4), (55.0, 75.0), 0.35, False),
    (120, 1.015, 0.036, (0,), (0.2, 0.35), (45.0, 70.0), 0.35, False),
    (150, 1.03, 0.042, (0,), (0.5, 0.75), (5.0, 30.0), 0.57, False),
    (170, 1.05, 0.042, (0, 1, 2), (0.7, 0.9), (5.0, 30.0), 0.78, False),
    (170, 1.07, 0.046, (2, 3), (0.85, 0.93), (0.0, 20.0), 1.00, True),
)


# The braid's radius at its top, for a 0.1 m skull.
BRAID_RADIUS = 0.021


class HairError(Exception):
    pass


def fail(message: str):
    raise HairError(message)


# --- small helpers ---------------------------------------------------------------------------------


def smooth(e0: float, e1: float, x: float) -> float:
    # Smoothstep; e0 > e1 gives the falling edge.
    t = min(max((x - e0) / (e1 - e0), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def along(v: Vector, n: Vector) -> Vector:
    # The part of v that lies along a surface whose normal is n.
    return v - n * v.dot(n)


def unit(v: Vector, fallback: Vector) -> Vector:
    return v.normalized() if v.length > 1e-9 else fallback.copy()


def arc_marks(points: list) -> list:
    marks = [0.0]
    for a, b in zip(points, points[1:]):
        marks.append(marks[-1] + (b - a).length)
    return marks


def point_at(points: list, marks: list, at: float) -> Vector:
    j = min(max(bisect.bisect_left(marks, at), 1), len(points) - 1)
    seg = marks[j] - marks[j - 1]
    f = (at - marks[j - 1]) / seg if seg > 1e-12 else 0.0
    return points[j - 1].lerp(points[j], min(max(f, 0.0), 1.0))


def resample(points: list, count: int, start: float = 0.0, end: float = -1.0) -> list:
    # count + 1 points evenly along the polyline, between two arc lengths (the whole of it by default).
    marks = arc_marks(points)
    end = marks[-1] if end < 0.0 else end
    return [point_at(points, marks, start + (end - start) * i / count) for i in range(count + 1)]


def cut_below(points: list, z: float) -> list:
    # The polyline down to where it first goes under the height z, ending on the cut.
    for k in range(1, len(points)):
        if points[k].z < z:
            a, b = points[k - 1], points[k]
            if a.z < z:
                return points[:k]
            return points[:k] + [a.lerp(b, (a.z - z) / (a.z - b.z))]
    return points


def mesh_tris(ob: bpy.types.Object) -> int:
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def world_mesh(ob: bpy.types.Object, depsgraph) -> tuple:
    # The object as it looks (its modifiers applied), in world space.
    evaluated = ob.evaluated_get(depsgraph)
    mesh = evaluated.to_mesh()
    mw = ob.matrix_world
    verts = [mw @ v.co for v in mesh.vertices]
    polys = [tuple(p.vertices) for p in mesh.polygons]
    evaluated.to_mesh_clear()
    return verts, polys


def surface_tree(verts: list, polys: list) -> tuple:
    # A BVH of a closed mesh and which way its normals point: a mesh made inside out still pushes
    # the hair out of it.
    volume = 0.0
    for poly in polys:
        a = verts[poly[0]]
        for i in range(1, len(poly) - 1):
            volume += a.dot(verts[poly[i]].cross(verts[poly[i + 1]]))
    return BVHTree.FromPolygons(verts, polys), (1.0 if volume >= 0.0 else -1.0)


def group_weights(ob: bpy.types.Object, name: str):
    group = ob.vertex_groups.get(name)
    if group is None:
        return None
    index = group.index
    weights = [0.0] * len(ob.data.vertices)
    for v in ob.data.vertices:
        for g in v.groups:
            if g.group == index:
                weights[v.index] = g.weight
                break
    return weights


def curve_paths(ob: bpy.types.Object) -> list:
    # Polylines in world space: one per spline of a curve, or per chain of edges of a mesh.
    mw = ob.matrix_world
    paths = []
    if ob.type == "CURVE":
        for spline in ob.data.splines:
            if spline.type == "BEZIER":
                knots = list(spline.bezier_points)
                pairs = list(zip(knots, knots[1:]))
                if spline.use_cyclic_u and len(knots) > 2:
                    pairs.append((knots[-1], knots[0]))
                path = []
                for a, b in pairs:
                    path += interpolate_bezier(a.co, a.handle_right, b.handle_left, b.co, 12)[:-1]
                if knots:
                    path.append((knots[0] if spline.use_cyclic_u else knots[-1]).co.copy())
            else:
                path = [Vector(p.co[:3]) for p in spline.points]
            if len(path) >= 2:
                paths.append([mw @ Vector(p) for p in path])
    elif ob.type == "MESH":
        links = {}
        for e in ob.data.edges:
            a, b = e.vertices
            links.setdefault(a, []).append(b)
            links.setdefault(b, []).append(a)
        seen = set()
        # Walk each chain from one of its ends (the lowest index first, so the order never changes).
        starts = sorted(v for v, n in links.items() if len(n) == 1) + sorted(links)
        for start in starts:
            if start in seen:
                continue
            chain = [start]
            seen.add(start)
            while True:
                nxt = [v for v in links[chain[-1]] if v not in seen]
                if not nxt:
                    break
                chain.append(min(nxt))
                seen.add(chain[-1])
            if len(chain) >= 2:
                paths.append([mw @ ob.data.vertices[i].co for i in chain])
    else:
        fail("%s is a %s: give a curve or a mesh of edges" % (ob.name, ob.type.lower()))
    return paths


# --- the head --------------------------------------------------------------------------------------


class Head:
    # What the hair is laid on: the head's surface (and the other colliders) to rest on, the scalp to
    # grow from, the skull to tell where hair leaves it, and the head's middle and size.

    POOL = 5000

    def __init__(self, ob, colliders, floor, head_bone, rng):
        depsgraph = bpy.context.evaluated_depsgraph_get()
        verts, polys = world_mesh(ob, depsgraph)
        if not polys:
            fail("%s has no faces" % ob.name)
        self.trees = [surface_tree(verts, polys)]
        for other in colliders:
            if other.type != "MESH":
                fail("collider %s is not a mesh" % other.name)
            self.trees.append(surface_tree(*world_mesh(other, depsgraph)))
        self.floor = floor
        self._scalp(ob, rng)
        self._fit()
        self._skull(ob, head_bone)
        self.scale = self.radius / REF_RADIUS
        self.crown = max(p.z for p, _ in self.pool)
        # How much scalp there is, against the 6 squared radii of the head the tables were made on.
        self.area_factor = min(max(self.scalp_area / (self.radius * self.radius) / 6.0, 0.5), 2.0)

    def _scalp(self, ob, rng):
        weights = group_weights(ob, "Scalp")
        if weights is None:
            fail("%s has no vertex group \"Scalp\": paint where the hair grows (weight over 0.5)" % ob.name)
        mesh = ob.data
        mesh.calc_loop_triangles()
        mw = ob.matrix_world
        co = [mw @ v.co for v in mesh.vertices]
        tris = []
        cum = []
        total = 0.0
        for tri in mesh.loop_triangles:
            a, b, c = tri.vertices
            if max(weights[a], weights[b], weights[c]) <= 0.5:
                continue
            total += (co[b] - co[a]).cross(co[c] - co[a]).length * 0.5
            tris.append((a, b, c))
            cum.append(total)
        if not tris:
            fail("the \"Scalp\" group of %s has no vertex weighted over 0.5" % ob.name)
        # A pool of points spread by area over the scalp, on the surface the hair rests on (the head
        # with its modifiers). Every style picks its roots from it.
        tree, sign = self.trees[0]
        pool = []
        tries = 0
        while len(pool) < self.POOL and tries < self.POOL * 40:
            tries += 1
            i = min(bisect.bisect_left(cum, rng.random() * total), len(tris) - 1)
            a, b, c = tris[i]
            r1, r2 = rng.random(), rng.random()
            if r1 + r2 > 1.0:
                r1, r2 = 1.0 - r1, 1.0 - r2
            r0 = 1.0 - r1 - r2
            if weights[a] * r0 + weights[b] * r1 + weights[c] * r2 <= 0.5:
                continue
            loc, normal, _, _ = tree.find_nearest(co[a] * r0 + co[b] * r1 + co[c] * r2)
            pool.append((loc, normal * sign))
        if len(pool) < 50:
            fail("the \"Scalp\" group of %s is too small to grow hair on" % ob.name)
        self.pool = pool
        self.scalp_area = total * len(pool) / tries
        # How far apart the pool's points are: a point further than that from all of them is off
        # the scalp.
        self.kd = KDTree(len(pool))
        for i, (p, _) in enumerate(pool):
            self.kd.insert(p, i)
        self.kd.balance()
        self.pool_gap = 2.0 * math.sqrt(self.scalp_area / len(pool))
        # The scalp's edge, the hairline: pool points with far fewer neighbours than the scalp's
        # middle has (about half of a disc round them is off the scalp).
        reach = 2.5 * self.pool_gap
        expected = len(pool) / self.scalp_area * math.pi * reach * reach
        self.edge = [e for e in pool if len(self.kd.find_range(e[0], reach)) < 0.68 * expected]

    def _fit(self):
        # The head's middle and radius: the sphere that fits the scalp best (least squares).
        mean = sum((p for p, _ in self.pool), Vector()) / len(self.pool)
        m = Matrix(((0.0,) * 4,) * 4)
        r = Vector((0.0,) * 4)
        for p, _ in self.pool:
            q = p - mean
            row = Vector((2.0 * q.x, 2.0 * q.y, 2.0 * q.z, 1.0))
            f = q.length_squared
            for i in range(4):
                r[i] += row[i] * f
                for j in range(4):
                    m[i][j] += row[i] * row[j]
        try:
            x = m.inverted() @ r
            centre = Vector((x[0], x[1], x[2]))
            radius = math.sqrt(max(x[3] + centre.length_squared, 0.0))
        except ValueError:
            radius = 0.0
            centre = Vector()
        spread = max((p - mean).length for p, _ in self.pool)
        if not (0.3 * spread < radius < 3.0 * spread):
            # A scalp too flat to fit: its middle set back from the scalp, against its normals.
            normal = sum((n for _, n in self.pool), Vector()).normalized()
            radius = spread
            centre = -normal * radius * 0.6
        self.centre = mean + centre
        self.radius = radius

    def _skull(self, ob, head_bone):
        # The skull: the head's faces on the head bone (all of them near the head's middle when the
        # mesh has no such group). Hair "leaves" the skull where it gets clear of it.
        weights = group_weights(ob, head_bone)
        mw = ob.matrix_world
        co = [mw @ v.co for v in ob.data.vertices]
        reach = 1.4 * self.radius
        polys = []
        for poly in ob.data.polygons:
            vs = poly.vertices
            if any((co[i] - self.centre).length > 1.6 * self.radius for i in vs):
                continue
            if weights is not None:
                if min(weights[i] for i in vs) <= 0.5:
                    continue
            elif any((co[i] - self.centre).length > reach for i in vs):
                continue
            polys.append(tuple(vs))
        if not polys:
            fail("%s has no faces round its scalp to tell the skull by" % ob.name)
        self.skull = BVHTree.FromPolygons(co, polys)

    def push_out(self, p: Vector, margin: float) -> Vector:
        # Out of the head and every collider: back onto the nearest surface, plus the margin, along
        # that surface's normal.
        for tree, sign in self.trees:
            loc, normal, _, _ = tree.find_nearest(p)
            if loc is None:
                continue
            normal = normal * sign
            if (p - loc).dot(normal) < margin:
                p = loc + normal * margin
        if self.floor is not None and p.z < self.floor + margin:
            p = Vector((p.x, p.y, self.floor + margin))
        return p

    def on_scalp(self, p: Vector) -> bool:
        return self.kd.find(p)[2] < self.pool_gap + 0.01 * self.radius

    def inward(self, p: Vector, normal: Vector) -> Vector:
        # Along the scalp, away from its edge: toward the middle of the scalp round p.
        near = self.kd.find_range(p, 2.5 * self.pool_gap)
        middle = sum((q for q, _, _ in near), Vector()) / max(len(near), 1)
        return unit(along(middle - p, normal), unit(along(UP, normal), normal.orthogonal()))

    def surface(self, p: Vector) -> tuple:
        tree, sign = self.trees[0]
        loc, normal, _, _ = tree.find_nearest(p)
        return loc, normal * sign

    def toward(self, direction: Vector) -> tuple:
        # The scalp point (and its normal) that lies the most toward a direction from the middle.
        target = self.centre + direction.normalized() * self.radius
        return min(self.pool, key=lambda e: (e[0] - target).length_squared)

    def leaves(self, points: list, margin: float) -> int:
        # The last point still on the skull.
        limit = margin + 0.06 * self.radius
        for k in range(1, len(points)):
            loc = self.skull.find_nearest(points[k])[0]
            if loc is None or (points[k] - loc).length > limit:
                return k - 1
        return len(points) - 1

    def local(self, p: Vector) -> Vector:
        # Where a point is round the head, in radii from its middle.
        return (p - self.centre) / self.radius

    def pick(self, count: int, rng, keep=None, edge=False) -> list:
        # count roots from the pool (or only its edge, the hairline), spread evenly (none nearer
        # another than a spacing that shrinks until there are enough), in a random order.
        source = self.edge if edge else self.pool
        cands = [e for e in source if keep is None or keep(e[0])]
        if count <= 0 or not cands:
            return []
        # Along the edge the roots spread over a strip, not an area.
        area = self.scalp_area * len(cands) / len(self.pool) * (0.4 if edge else 1.0)
        order = list(range(len(cands)))
        rng.shuffle(order)
        chosen = []
        used = [False] * len(cands)
        spacing = math.sqrt(0.7 * area / count)
        while len(chosen) < count and spacing > 1e-4:
            grid = {}
            cell = spacing

            def key(p):
                return (int(math.floor(p.x / cell)), int(math.floor(p.y / cell)), int(math.floor(p.z / cell)))

            for i in chosen:
                grid.setdefault(key(cands[i][0]), []).append(cands[i][0])
            for i in order:
                if used[i]:
                    continue
                p = cands[i][0]
                kx, ky, kz = key(p)
                near = False
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        for dz in (-1, 0, 1):
                            for q in grid.get((kx + dx, ky + dy, kz + dz), ()):
                                if (q - p).length < spacing:
                                    near = True
                                    break
                            if near:
                                break
                        if near:
                            break
                    if near:
                        break
                if near:
                    continue
                used[i] = True
                chosen.append(i)
                grid.setdefault((kx, ky, kz), []).append(p)
                if len(chosen) >= count:
                    break
            spacing *= 0.85
        return [cands[i] for i in chosen]


# --- cards -----------------------------------------------------------------------------------------


class CardSet:
    # One object's worth of cards: per vertex its place, UV, "Col" and bone weights; and the faces.

    def __init__(self):
        self.co = []
        self.uv = []
        self.col = []
        self.weights = []
        self.faces = []
        self.cards = 0

    def vertex(self, co: Vector, uv: tuple, col: tuple, weights: dict) -> int:
        self.co.append(co)
        self.uv.append(uv)
        self.col.append(col)
        self.weights.append(weights)
        return len(self.co) - 1

    def add_card(self, rows: list, column: int, shade: float, out: float, folded: bool = False, fit=None,
                 mirror: bool = False) -> None:
        # rows: (middle, across, half width, the card's outward normal, t, bone weights) from the root
        # to the tip. Two vertices a row, or three with a crease down the middle lifted outward. fit
        # moves a vertex out of whatever it should not cut into: a wide card's edges would dip into
        # the skull where it curves away under them. mirror: the column runs the other way across the
        # card (its strands lean the other way).
        if len(rows) < 2:
            return
        fit = fit or (lambda p: p)
        u0 = (column + 0.01) / COLUMNS
        u1 = (column + 0.99) / COLUMNS
        if mirror:
            u0, u1 = u1, u0
        col = (shade, out, 1.0, 1.0)
        last = None
        for middle, across, half, normal, t, weights in rows:
            v = 1.0 - t
            if folded:
                row = (
                    self.vertex(fit(middle - across * half), (u0, v), col, weights),
                    self.vertex(fit(middle + normal * half * 0.35), ((u0 + u1) * 0.5, v), col, weights),
                    self.vertex(fit(middle + across * half), (u1, v), col, weights),
                )
            else:
                row = (
                    self.vertex(fit(middle - across * half), (u0, v), col, weights),
                    self.vertex(fit(middle + across * half), (u1, v), col, weights),
                )
            if last is not None:
                for i in range(len(row) - 1):
                    # Wound so the face's normal is the card's outward one.
                    self.faces.append((last[i], last[i + 1], row[i + 1], row[i]))
            last = row
        self.cards += 1


def hang_profile(t: float) -> float:
    # The lab's card: fullest a little down, narrower at the tip.
    return (0.8 + 0.4 * math.sin(math.pi * t)) * (1.0 - 0.3 * t)


def lay_card(cards, guide, width, column, shade, out, outward_of, weights, twist=0.0, profile=hang_profile,
             folded=False, flat=0.0, fit=None, lean_toward=None):
    # A card down a guide. Across it is round what outward_of(i, point) says is out, so the card
    # faces out of the head (or the tail, or the braid); it never turns over from one point to the
    # next, and a random twist keeps the cards from lying all alike. The twist grows from nothing
    # over the first flat of the card (its share of t), so a card lies flat where it is on the scalp.
    # lean_toward: a way the column's slanted strands should lean (a brow's hairs lean up on both
    # brows): the column is mirrored across a card whose far side faces away from it.
    if len(guide) < 2:
        return
    marks = arc_marks(guide)
    total = marks[-1]
    if total < 1e-6:
        return
    rows = []
    last = None
    for i, g in enumerate(guide):
        ahead = unit(guide[min(i + 1, len(guide) - 1)] - guide[max(i - 1, 0)], DOWN)
        side = ahead.cross(outward_of(i, g))
        if side.length < 1e-6:
            side = last if last is not None else ahead.orthogonal()
        t = marks[i] / total
        side = Matrix.Rotation(twist * (smooth(0.0, flat, t) if flat > 0.0 else 1.0), 3, ahead) @ side.normalized()
        if last is not None and side.dot(last) < 0.0:
            side = -side
        last = side
        normal = unit(side.cross(ahead), UP)
        rows.append((g, side, 0.5 * width * profile(t), normal, t, weights[i]))
    mirror = lean_toward is not None and rows[len(rows) // 2][1].dot(lean_toward) < 0.0
    cards.add_card(rows, column, shade, out, folded, fit, mirror)


# --- guides ----------------------------------------------------------------------------------------


def fall(head, points, seg, margin, grow=None, drift=None, gravity=1.0, iterations=140, hold=0.8, force=None):
    # The lab's strand, let fall: gravity (and a drift) pulls it, it keeps its length and some
    # stiffness (no kinks), and it rests on the head, the colliders and the floor. The root's first
    # segment keeps to grow, so the hair lies along the scalp where it starts.
    s = head.scale
    drift = drift or Vector()
    step = Vector((drift.x * 0.0008 * s, drift.y * 0.0008 * s, -0.004 * s * gravity))
    n = len(points) - 1
    for _ in range(iterations):
        for k in range(1, n + 1):
            points[k] = points[k] + step
            if force is not None:
                points[k] = points[k] + force(k, n, points[k])
        if grow is not None and n >= 1:
            d = unit(points[1] - points[0], grow)
            points[1] = points[0] + unit(d.lerp(grow, hold), grow) * seg
        for k in range(1, n):
            points[k] = points[k].lerp((points[k - 1] + points[k + 1]) * 0.5, 0.3)
        for k in range(1, n + 1):
            d = unit(points[k] - points[k - 1], DOWN)
            points[k] = head.push_out(points[k - 1] + d * seg, margin)
    return points


def straight(head, root, normal, margin, grow, length, seg=0.02) -> tuple:
    # A guide laid straight from its root (lifted by the margin) along grow: (points, segment), the
    # segments about seg long (for a 0.1 m skull).
    count = max(3, round(length / (seg * head.scale)))
    seg = length / count
    start = root + normal * margin
    return [start + grow * seg * k for k in range(count + 1)], seg


def parted_grow(head, root, normal) -> Vector:
    # Hair from a middle parting: down and away from the parting on top, more sideways at the front
    # (so it falls beside the face), straight down at the back.
    d = head.local(root)
    away = Vector((1.0 if d.x >= 0.0 else -1.0, 0.0, 0.0))
    front = smooth(-0.1, -0.6, d.y)
    pull = DOWN * (1.0 - 0.5 * front) + away * (0.8 + 0.9 * front) * smooth(0.6, 0.0, d.y)
    return unit(along(pull, normal), unit(along(DOWN, normal), normal.orthogonal()))


def face_guard(head):
    # A push that keeps hanging hair from falling over the face: out to the side, while it is in
    # front of the face between the brows and the chin.
    c, r, s = head.centre, head.radius, head.scale

    def push(k, n, p):
        d = (p - c) / r
        if d.y > -0.25 or d.z > 0.5 or d.z < -1.6 or abs(d.x) > 0.85:
            return Vector()
        w = smooth(-0.25, -0.6, d.y) * smooth(0.85, 0.3, abs(d.x))
        return Vector((math.copysign(0.004 * s * w, d.x if abs(d.x) > 1e-4 else 1.0), 0.0, 0.0))

    return push


def upstream(head, guide, margin, reach) -> list:
    # The card starts a little behind its root, back up the scalp, so the scalp under the root is
    # covered too; never past the scalp's edge (onto the forehead, say).
    if len(guide) < 2:
        return guide
    back = unit(guide[0] - guide[1], DOWN)
    start = None
    for step in range(1, 5):
        p = guide[0] + back * reach * step / 4
        loc, normal = head.surface(p)
        if not head.on_scalp(loc):
            break
        start = loc + normal * margin
    return guide if start is None else [start] + guide


def lank_guide(head, root, normal, margin, length, drift) -> tuple:
    grow = parted_grow(head, root, normal)
    points, seg = straight(head, root, normal, margin, grow, length)
    fall(head, points, seg, margin, grow, drift, force=face_guard(head))
    return points, head.leaves(points, margin)


def bob_guide(head, root, normal, margin, cut, drift) -> tuple:
    # Long hair let fall, cut level near the jaw, then let fall again with its ends turned in toward
    # the neck.
    grow = parted_grow(head, root, normal)
    points, seg = straight(head, root, normal, margin, grow, 0.36 * head.scale)
    fall(head, points, seg, margin, grow, drift, force=face_guard(head))
    points = cut_below(points, cut)
    length = arc_marks(points)[-1]
    if len(points) < 3 or length < 0.03 * head.scale:
        return points, head.leaves(points, margin)
    count = max(3, round(length / (0.018 * head.scale)))
    points = resample(points, count)
    centre = head.centre
    s = head.scale

    guard = face_guard(head)

    def curl(k, n, p):
        w = smooth(0.55, 1.0, k / n)
        inward = unit(Vector((centre.x - p.x, centre.y - p.y, 0.0)), Vector())
        return (inward * 0.0022 + UP * 0.0012) * s * w + guard(k, n, p)

    fall(head, points, length / count, margin, unit(points[1] - points[0], grow), None, 0.4, 50, 0.9, curl)
    # A bob hangs close round the head and seldom gets clear of the skull: it swings from where it
    # drops below the ears' tops.
    below = next((k for k, p in enumerate(points) if p.z < head.centre.z - 0.2 * head.radius), len(points) - 1)
    return points, min(head.leaves(points, margin), max(below - 1, 0))


def bangs_guide(head, root, normal, margin, cut) -> tuple:
    # Forward from the front of the scalp, over the forehead, cut above the brows.
    d = head.local(root)
    pull = Vector((d.x * 0.25, -1.0, -0.35))
    grow = unit(along(pull, normal), unit(along(DOWN, normal), normal.orthogonal()))
    points, seg = straight(head, root, normal, margin, grow, 0.24 * head.scale)
    fall(head, points, seg, margin, grow, None, 1.0, 120, 0.85)
    return cut_below(points, cut)


def gathered_guide(head, root, normal, margin, tie) -> list:
    # Hair pulled to a tie: an arc round the head from the root to the tie, laid onto the scalp and
    # drawn taut over it (both ends held).
    start = root + normal * margin
    c = head.centre
    d0, d1 = start - c, tie - c
    angle = d0.angle(d1, 0.0)
    count = max(3, round(angle * (d0.length + d1.length) * 0.5 / (0.02 * head.scale)))
    q0 = d0.normalized().to_track_quat("Z", "Y")
    q1 = d1.normalized().to_track_quat("Z", "Y")
    points = []
    for k in range(count + 1):
        f = k / count
        direction = (q0.slerp(q1, f) @ Vector((0.0, 0.0, 1.0)))
        points.append(c + direction * (d0.length + (d1.length - d0.length) * f))
    for k in range(1, count):
        points[k] = head.push_out(points[k], margin)
    for it in range(40):
        for k in range(1, count):
            points[k] = head.push_out(points[k].lerp((points[k - 1] + points[k + 1]) * 0.5, 0.5), margin)
        if it % 8 == 7:
            points = resample(points, count)
    return resample(points, count)


# --- locks -----------------------------------------------------------------------------------------


def add_lock(ctx, path: list, key: Vector):
    # A chain of bones down a path, evenly by its length; key is where it leaves the head, which
    # each card's vertices go by to find the two nearest locks.
    length = arc_marks(path)[-1]
    nb = ctx.o.lock_bones
    if len(path) < 2 or length < max(0.02 * ctx.s, nb * 0.004):
        return None
    lock = {
        "name": "Hair%02d" % len(ctx.locks),
        "points": resample(path, nb),
        "bone_len": length / nb,
        "key": key.copy(),
    }
    ctx.locks.append(lock)
    return lock


def lock_weights(ctx, locks: list, key: Vector, hung: float, free_len: float) -> dict:
    # Rigid on the skull (the head bone), then the two nearest locks, bone by bone down the card.
    if hung <= 0.0 or not locks:
        return {ctx.bone: 1.0}
    near = sorted(locks, key=lambda lock: (lock["key"] - key).length)[:2]
    pulls = [1.0 / ((lock["key"] - key).length + 0.01 * ctx.s) ** 2 for lock in near]
    free = smooth(0.0, free_len, hung)
    weights = {ctx.bone: 1.0 - free}
    nb = ctx.o.lock_bones
    for lock, pull in zip(near, pulls):
        share = free * pull / sum(pulls)
        u = max(hung / lock["bone_len"] - 0.5, 0.0)
        b0 = min(int(u), nb - 1)
        b1 = min(b0 + 1, nb - 1)
        f = min(u - int(u), 1.0) if b0 < nb - 1 else 0.0
        for b, w in ((b0, 1.0 - f), (b1, f)):
            name = "%s.%d" % (lock["name"], b)
            weights[name] = weights.get(name, 0.0) + share * w
    top = sorted(weights.items(), key=lambda item: -item[1])[:4]
    total = sum(w for _, w in top)
    return {name: w / total for name, w in top if w > 1e-6}


def hanging_weights(ctx, locks, guide, leaves) -> list:
    # Each point's weights from how far it hangs below where its guide leaves the skull.
    weights = []
    hung = 0.0
    for i, g in enumerate(guide):
        if i > leaves:
            hung += (g - guide[i - 1]).length
        weights.append(lock_weights(ctx, locks, guide[leaves], hung, 0.04 * ctx.s))
    return weights


def ring_locks(ctx, count: int, guide_of) -> list:
    # The lab's ring: guides from round the back and the sides of the scalp (from straight back to
    # 116 degrees round, both sides), each one's hanging part a lock.
    locks = []
    pairs = max((count + 1) // 2, 1)
    for k in range(count):
        side = -1.0 if k % 2 else 1.0
        turn = math.radians(6.0 + 110.0 * (k // 2) / max(pairs - 1, 1))
        direction = Vector((side * math.sin(turn) * math.cos(0.45), math.cos(turn) * math.cos(0.45), math.sin(0.45)))
        root, normal = ctx.head.toward(direction)
        guide, leaves = guide_of(root, normal)
        hanging = guide[leaves:]
        if len(hanging) >= 3:
            lock = add_lock(ctx, hanging, hanging[0])
            if lock is not None:
                locks.append(lock)
    return locks


# --- the build -------------------------------------------------------------------------------------


class Build:
    # What every style shares: the options, the head, the random numbers, the cards of each object
    # and the locks.

    def __init__(self, o, head, rng):
        self.o = o
        self.head = head
        self.rng = rng
        self.s = head.scale
        self.bone = o.head_bone
        self.styles = set(o.styles)
        self.sets = {name: CardSet() for name in MATERIALS}
        self.locks = []
        self.density = o.cards * head.area_factor

    def count(self, base: float) -> int:
        # Cards that cover the scalp: more of them on a head with more scalp, and with --cards.
        return max(0, round(base * self.density))

    def few(self, base: float) -> int:
        # Cards whose count has nothing to do with the scalp's area (a tail, a brow): only --cards.
        return max(1, round(base * self.o.cards))

    def lock_count(self, style: str) -> int:
        return self.o.locks if self.o.locks >= 0 else LOCKS_OF.get(style, 0)

    def length_scale(self, default: float) -> float:
        # --length as a scale on a style's own lengths (whose longest is default, for this head).
        return self.o.length / default if self.o.length > 0.0 else 1.0

    def in_bangs(self, p: Vector) -> bool:
        d = self.head.local(p)
        return d.y < -0.25 and d.z > 0.3 and abs(d.x) < 0.62

    def keep(self, p: Vector) -> bool:
        # The scalp left to the other styles: all of it, but the front when there are bangs.
        return "bangs" not in self.styles or not self.in_bangs(p)

    def fit(self, margin: float):
        # Card vertices kept out of the head and the colliders, by half the layer's margin.
        head = self.head
        edge = max(0.5 * margin, 0.001 * self.s)
        return lambda p: head.push_out(p, edge)

    def outward_of_head(self, i, g) -> Vector:
        # Out of the head, round its upright axis below it, so a hanging card faces out.
        out = g - self.head.centre
        if out.z < 0.0:
            out.z *= 0.2
        return out

    def brow_height(self) -> float:
        # Where the bangs stop: above the brows (from their group or curve), or a guess.
        paths = self.face_paths("Brows", self.o.brows_curve, required=False)
        if paths:
            return max(p.z for path in paths for p in path)
        return self.head.centre.z + 0.22 * self.head.radius

    def face_paths(self, group: str, curve: str, required: bool = True) -> list:
        # Brows or lashes: from a curve, else from a group of the head (a band of vertices along each
        # brow or eyelid, averaged into a line), each one running from its inner end out.
        head = self.head
        if curve:
            ob = bpy.data.objects.get(curve)
            if ob is None:
                fail("no object %s for the %s" % (curve, group.lower()))
            paths = curve_paths(ob)
        else:
            paths = group_paths(head, self.head_ob, group)
        if not paths and required:
            fail("the %s need a vertex group \"%s\" on %s or --%s-curve"
                 % (group.lower(), group, self.head_ob.name, group.lower()))
        oriented = []
        for path in paths:
            if abs(path[0].x - head.centre.x) > abs(path[-1].x - head.centre.x):
                path = list(reversed(path))
            oriented.append(path)
        return oriented


def group_paths(head, ob, name) -> list:
    weights = group_weights(ob, name)
    if weights is None:
        return []
    mw = ob.matrix_world
    points = [(mw @ v.co, weights[v.index]) for v in ob.data.vertices if weights[v.index] > 0.5]
    paths = []
    cx = head.centre.x
    for side in (-1.0, 1.0):
        mine = [(p, w) for p, w in points if (p.x - cx) * side > 0.0]
        if len(mine) < 3:
            continue
        xs = [abs(p.x - cx) for p, _ in mine]
        lo, hi = min(xs), max(xs)
        if hi - lo < 0.004 * head.scale:
            continue
        # A kernel average along the band, station by station from its inner end out.
        band = (hi - lo) / 7.0
        path = []
        for i in range(11):
            x = lo + (hi - lo) * (0.04 + 0.92 * i / 10)
            acc = Vector()
            total = 0.0
            for (p, w), px in zip(mine, xs):
                k = w * math.exp(-(((px - x) / band) ** 2))
                acc += p * k
                total += k
            if total > 1e-9:
                path.append(head.surface(acc / total)[0])
        if len(path) >= 2:
            paths.append(path)
    return paths


# --- the styles ------------------------------------------------------------------------------------


def style_lank(ctx):
    # Long, straight, hanging: the lab's hair.
    head, rng, s = ctx.head, ctx.rng, ctx.s
    scale = ctx.length_scale(0.36 * s)
    locks = ring_locks(ctx, ctx.lock_count("lank"),
                       lambda r, n: lank_guide(head, r, n, 0.05 * head.radius, 0.34 * s * scale, Vector()))
    for count, lift, width, columns, lengths, stray, out in LANK:
        margin = (lift - 1.0) * head.radius
        for root, normal in head.pick(ctx.count(count), rng, ctx.keep):
            drift = Vector((rng.uniform(-stray, stray), rng.uniform(-stray * 0.6, stray * 1.2), 0.0))
            guide, leaves = lank_guide(head, root, normal, margin, rng.uniform(*lengths) * s * scale, drift)
            # The inner layer reaches further back up the scalp (over the parting), so no skull shows.
            grown = upstream(head, guide, margin, (0.7 if out < 0.5 else 0.3) * width * s)
            leaves += len(grown) - len(guide)
            guide = grown
            column = rng.choice(columns)
            shade = rng.random()
            twist = math.radians(rng.uniform(-20.0, 20.0))
            weights = hanging_weights(ctx, locks, guide, leaves)
            lay_card(ctx.sets["Hair"], guide, width * s, column, shade, out, ctx.outward_of_head, weights, twist,
                     folded=ctx.o.folded, flat=0.35, fit=ctx.fit(margin))


def style_bob(ctx):
    # About chin length: cut level near the jaw, the ends turning in a little.
    head, rng, s = ctx.head, ctx.rng, ctx.s
    depth = ctx.o.length if ctx.o.length > 0.0 else 2.0 * head.radius
    cut = head.crown - depth
    locks = ring_locks(ctx, ctx.lock_count("bob"),
                       lambda r, n: bob_guide(head, r, n, 0.06 * head.radius, cut, Vector()))
    for count, lift, width, columns, stray, out in BOB:
        margin = (lift - 1.0) * head.radius
        for root, normal in head.pick(ctx.count(count), rng, ctx.keep):
            drift = Vector((rng.uniform(-stray, stray), rng.uniform(-stray, stray), 0.0))
            level = cut + rng.uniform(-0.004, 0.004) * s
            guide, leaves = bob_guide(head, root, normal, margin, level, drift)
            grown = upstream(head, guide, margin, (0.7 if out < 0.5 else 0.3) * width * s)
            leaves += len(grown) - len(guide)
            guide = grown
            column = rng.choice(columns)
            shade = rng.random()
            twist = math.radians(rng.uniform(-15.0, 15.0))
            weights = hanging_weights(ctx, locks, guide, leaves)
            lay_card(ctx.sets["Hair"], guide, width * s, column, shade, out, ctx.outward_of_head, weights, twist,
                     folded=ctx.o.folded, flat=0.5, fit=ctx.fit(margin))


def style_bangs(ctx):
    # A fringe: roots on the front of the scalp falling forward over the forehead, cut above the
    # brows. Rigid on the head bone.
    head, rng, s = ctx.head, ctx.rng, ctx.s
    cut = ctx.brow_height() + 0.08 * head.radius
    for count, lift, width, columns, out in BANGS:
        margin = (lift - 1.0) * head.radius
        for root, normal in head.pick(ctx.count(count), rng, ctx.in_bangs):
            guide = bangs_guide(head, root, normal, margin, cut + rng.uniform(-0.003, 0.003) * s)
            if len(guide) < 3:
                continue
            guide = upstream(head, guide, margin, 0.4 * width * s)
            column = rng.choice(columns)
            shade = rng.random()
            twist = math.radians(rng.uniform(-12.0, 12.0))
            weights = [{ctx.bone: 1.0}] * len(guide)
            lay_card(ctx.sets["Hair"], guide, width * s, column, shade, out, ctx.outward_of_head, weights, twist,
                     profile=lambda t: 1.0 - 0.25 * t, folded=ctx.o.folded, fit=ctx.fit(margin))


def gather(ctx, tie: Vector) -> None:
    # The scalp's hair drawn back to a tie, lying flat (a ponytail's, a braid's top). On the head bone.
    # Slicked back, the hair runs along the hairline above the ears, so a layer rooted on the
    # hairline itself comes first.
    head, rng, s = ctx.head, ctx.rng, ctx.s
    for layer, (count, lift, width, columns, out) in enumerate(((64, 1.02, 0.036, (0,), 0.35),) + GATHERED):
        margin = (lift - 1.0) * head.radius
        for root, normal in head.pick(ctx.count(count), rng, ctx.keep, edge=layer == 0):
            if (root - tie).length < 0.02 * s:
                continue
            guide = gathered_guide(head, root, normal, margin, tie)
            guide = upstream(head, guide, margin, (0.8 if out < 0.5 else 0.4) * width * s)
            column = rng.choice(columns)
            shade = rng.random()
            twist = math.radians(rng.uniform(-10.0, 10.0))
            weights = [{ctx.bone: 1.0}] * len(guide)
            lay_card(ctx.sets["Hair"], guide, width * s, column, shade, out, ctx.outward_of_head, weights, twist,
                     profile=gathered_profile, folded=ctx.o.folded, fit=ctx.fit(margin))


def gathered_profile(t: float) -> float:
    # Narrow at the root, so where a card crosses the hairline it ends in a point, not a square end
    # (square ends along a curved hairline make steps); full a little in; narrower to the tie.
    return (0.2 + 0.8 * smooth(0.0, 0.2, t)) * (1.0 - 0.7 * t ** 1.5)


def tube_frames(axis: list) -> list:
    # Two directions across the axis at each point, carried along it without twisting.
    frames = []
    ref = None
    for i in range(len(axis)):
        tangent = unit(axis[min(i + 1, len(axis) - 1)] - axis[max(i - 1, 0)], DOWN)
        if ref is None:
            ref = unit(along(Vector((1.0, 0.0, 0.0)), tangent), tangent.orthogonal())
        ref = unit(along(ref, tangent), tangent.orthogonal())
        frames.append((tangent, ref, tangent.cross(ref)))
    return frames


def style_ponytail(ctx):
    # The scalp's hair pulled to a tie at the back of the head, then a tail hanging below it. Its
    # locks start at the tie.
    head, rng, s = ctx.head, ctx.rng, ctx.s
    spot, normal = head.toward(Vector((0.0, math.cos(0.35), math.sin(0.35))))
    tie = spot + normal * 0.01 * s
    gather(ctx, tie)
    # The tail's middle: out of the head at the tie, then down with gravity, kept off the body by
    # about the tail's thickness.
    length = ctx.o.length if ctx.o.length > 0.0 else 0.28 * s
    grow = unit(normal + DOWN * 0.35, normal)
    axis, seg = straight(head, tie, Vector(), 0.0, grow, length)
    fall(head, axis, seg, 0.022 * s, grow, None, 1.0, 140, 0.85)
    frames = tube_frames(axis)
    marks = arc_marks(axis)
    total = marks[-1]

    def radius(t):
        return (0.012 + 0.026 * smooth(0.0, 0.3, t)) * (1.0 - 0.55 * smooth(0.55, 1.0, t)) * s

    def path(angle, reach, end=1.0):
        # A strand of the tail: round the middle at an angle, reach x its radius out.
        pts = []
        count = len(axis) - 1
        for k in range(count + 1):
            at = total * end * k / count
            p = point_at(axis, marks, at)
            j = min(bisect.bisect_left(marks, at), len(axis) - 1)
            _, a, b = frames[j]
            pts.append(p + (a * math.cos(angle) + b * math.sin(angle)) * radius(at / total) * reach)
        for k in range(1, len(pts)):
            pts[k] = head.push_out(pts[k], 0.004 * s)
        return pts

    locks = []
    for j in range(ctx.lock_count("ponytail")):
        strand = path(math.tau * j / max(ctx.lock_count("ponytail"), 1), 0.6)
        lock = add_lock(ctx, strand, point_at(strand, arc_marks(strand), 0.35 * total))
        if lock is not None:
            locks.append(lock)
    for count, reach, width, columns, out in TAIL:
        for _ in range(ctx.few(count)):
            angle = rng.uniform(0.0, math.tau)
            strand = path(angle, reach * rng.uniform(0.7, 1.15), rng.uniform(0.72, 1.0))
            key = point_at(strand, arc_marks(strand), 0.35 * total)
            hung = arc_marks(strand)
            weights = [lock_weights(ctx, locks, key, h, 0.03 * s) for h in hung]

            def outward(i, g, angle=angle):
                j = min(i, len(frames) - 1)
                _, a, b = frames[j]
                return a * math.cos(angle) + b * math.sin(angle)

            lay_card(ctx.sets["Hair"], strand, width * s, rng.choice(columns), rng.random(), out, outward, weights,
                     math.radians(rng.uniform(-25.0, 25.0)), profile=lambda t: (1.1 - 0.5 * t), folded=ctx.o.folded,
                     fit=ctx.fit(0.004 * s))
    # Hair wrapped round the tie hides where every card meets.
    wrap(ctx, ctx.sets["Hair"], axis, frames, 0.014 * s, 0.006 * s, 0, 0.7)


def wrap(ctx, cards, axis, frames, ring, along_at, column, out):
    # A band of short cards round an axis, near its start, rigid on the head bone.
    s = ctx.s
    marks = arc_marks(axis)
    centre = point_at(axis, marks, along_at)
    j = min(bisect.bisect_left(marks, along_at), len(axis) - 1)
    _, a, b = frames[j]
    for k in range(5):
        start = math.tau * k / 5 + ctx.rng.uniform(0.0, 0.5)
        arc = [centre + (a * math.cos(start + f) + b * math.sin(start + f)) * ring for f in (0.0, 0.5, 1.0, 1.5)]
        weights = [{ctx.bone: 1.0}] * len(arc)
        lay_card(cards, arc, 0.014 * s, column, ctx.rng.random(), out, lambda i, g: g - centre, weights,
                 profile=lambda t: 1.0)


class Afro:
    # The afro's round outline: an egg round the head, its middle above and behind the head's so
    # the hair stands up off the forehead and thins at the nape.

    def __init__(self, head, length):
        r = head.radius
        self.centre = head.centre + Vector((0.0, 0.25 * r, 0.45 * r))
        self.radius = head.crown + length - self.centre.z

    def reach(self, p: Vector, direction: Vector) -> float:
        # How far from p along direction the outline is.
        q = p - self.centre
        b = direction.dot(q)
        c = q.length_squared - self.radius * self.radius
        return max(-b + math.sqrt(max(b * b - c, 0.0)), 0.0)

    def grow(self, root, normal, tilt, spin, edge_inward=None) -> Vector:
        # Out along the scalp's normal and away from the outline's middle, tilted a little; on the
        # hairline, tilted in over the scalp.
        out = unit(normal + unit(root - self.centre, normal), normal)
        lean = edge_inward if edge_inward is not None else spin
        return unit(out * math.cos(tilt) + lean * math.sin(tilt), out)


def afro_guide(head, afro, root, normal, margin, share, tilt, spin, bend, edge_inward=None) -> list:
    # Out to a share of the way to the outline, little gravity; the outer layer's tip then bends
    # along the outline (as a curl lies), so the afro is round.
    grow = afro.grow(root, normal, tilt, spin, edge_inward)
    start = root + normal * margin
    length = max(afro.reach(start, grow) * share, 0.012 * head.scale)
    points, seg = straight(head, root, normal, margin, grow, length, 0.03)
    if bend:
        tip = points[-1]
        radial = unit(tip - afro.centre, grow)
        across = unit(along(spin, radial), radial.orthogonal())
        for k in range(1, 3):
            step = unit(along(across, unit(points[-1] - afro.centre, radial)), across)
            points.append(points[-1] + step * seg * 0.9)
    fall(head, points, seg, margin, grow, None, 0.1, 24, 0.95)
    return points


def style_afro(ctx):
    # Big and round: many short cards standing out of the scalp, little gravity, out to a round
    # outline. No locks by default (stiff hair).
    head, rng, s = ctx.head, ctx.rng, ctx.s
    afro = Afro(head, ctx.o.length if ctx.o.length > 0.0 else 0.1 * s)
    locks = []
    if ctx.lock_count("afro") > 0:
        def lock_guide(r, n):
            return afro_guide(head, afro, r, n, 0.05 * head.radius, 0.9, 0.0, n.orthogonal(), False), 0

        locks = ring_locks(ctx, ctx.lock_count("afro"), lock_guide)
    for layer, (count, lift, width, columns, shares, tilts, out, bend) in enumerate(AFRO):
        margin = (lift - 1.0) * head.radius
        edge = layer == 0
        for root, normal in head.pick(ctx.count(count), rng, ctx.keep, edge=edge):
            spin = Matrix.Rotation(rng.uniform(0.0, math.tau), 3, normal) @ normal.orthogonal().normalized()
            tilt = math.radians(rng.uniform(*tilts))
            inward = head.inward(root, normal) if edge else None
            guide = afro_guide(head, afro, root, normal, margin, rng.uniform(*shares), tilt, spin, bend, inward)
            face = Matrix.Rotation(rng.uniform(0.0, math.tau), 3, normal) @ normal.orthogonal().normalized()
            weights = hanging_weights(ctx, locks, guide, 0) if locks else [{ctx.bone: 1.0}] * len(guide)
            if bend or edge:
                # Lying along the outline (or the scalp): facing out of the afro.
                outward = (lambda i, g: g - afro.centre)
            else:
                outward = (lambda i, g, face=face: face)
            lay_card(ctx.sets["Hair"], guide, width * s, rng.choice(columns), rng.random(), out, outward,
                     weights, 0.0, folded=ctx.o.folded, fit=ctx.fit(margin))


def style_braid(ctx):
    # A six-sided tube along a path (thicker at the top, a small taper at its end), a tail of loose
    # hair below it and a few wisps. One chain of bones along it. With no other scalp style the
    # scalp's hair is drawn back to the braid's top.
    head, rng, s = ctx.head, ctx.rng, ctx.s
    path = ctx.braid_path()
    if not (ctx.styles & set(SCALP_STYLES)) and (path[0] - head.surface(path[0])[0]).length < 0.04 * s:
        gather(ctx, path[0])
    total = arc_marks(path)[-1]
    count = max(6, round(total / (0.012 * s)))
    axis = resample(path, count)
    frames = tube_frames(axis)
    marks = arc_marks(axis)
    lock = add_lock(ctx, axis, axis[0])
    locks = [lock] if lock is not None else []

    def weights_at(hung):
        return lock_weights(ctx, locks, axis[0], hung, 0.03 * s)

    def radius(t):
        return BRAID_RADIUS * s * (1.0 - 0.3 * t) * (1.0 - 0.45 * smooth(0.88, 1.0, t))

    cards = ctx.sets["Braid"]
    shade = rng.random()
    u0, u1 = 0.01 / COLUMNS, 0.99 / COLUMNS
    rings = []
    for i, p in enumerate(axis):
        t = marks[i] / total
        _, a, b = frames[i]
        ring = []
        for j in range(7):
            angle = math.tau * j / 6
            ring.append(cards.vertex(p + (a * math.cos(angle) + b * math.sin(angle)) * radius(t),
                                     (u0 + (u1 - u0) * j / 6, 1.0 - t), (shade, 0.7, 1.0, 1.0), weights_at(marks[i])))
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for j in range(6):
            cards.faces.append((r0[j], r1[j], r1[j + 1], r0[j + 1]))
    # Caps on both ends, so the tube is closed.
    for ring, i, flip in ((rings[0], 0, True), (rings[-1], len(axis) - 1, False)):
        t = marks[i] / total
        middle = cards.vertex(axis[i], ((u0 + u1) * 0.5, 1.0 - t), (shade, 0.7, 1.0, 1.0), weights_at(marks[i]))
        for j in range(6):
            cards.faces.append((middle, ring[j + 1], ring[j]) if flip else (middle, ring[j], ring[j + 1]))
    cards.cards += 1
    # The tail: loose hair from just inside the braid's end, fanning out a little.
    tangent, a, b = frames[-1]
    tail_at = total - 0.012 * s
    start = point_at(axis, marks, tail_at)
    tails = ctx.few(8)
    for k in range(tails):
        angle = math.tau * k / tails + rng.uniform(-0.3, 0.3)
        fan = a * math.cos(angle) + b * math.sin(angle)
        length = rng.uniform(0.05, 0.075) * s
        strand = [start + tangent * length * f + fan * (0.004 + 0.012 * f * f) * s for f in (0.0, 0.25, 0.5, 0.75, 1.0)]
        strand = [strand[0]] + [head.push_out(p, 0.003 * s) for p in strand[1:]]
        weights = [weights_at(tail_at + h) for h in arc_marks(strand)]
        lay_card(cards, strand, 0.022 * s, 2, rng.random(), 1.0, lambda i, g, fan=fan: fan, weights,
                 math.radians(rng.uniform(-30.0, 30.0)), profile=lambda t: 0.7 + 0.5 * t - 0.4 * t * t,
                 folded=ctx.o.folded, fit=ctx.fit(0.004 * s))
    # Wisps: a few stray strands along it.
    for _ in range(ctx.few(10)):
        at = rng.uniform(0.05, 0.85) * total
        angle = rng.uniform(0.0, math.tau)
        length = rng.uniform(0.04, 0.08) * s
        strand = []
        for f in (0.0, 0.25, 0.5, 0.75, 1.0):
            here = min(at + length * f, total)
            p = point_at(axis, marks, here)
            j = min(bisect.bisect_left(marks, here), len(axis) - 1)
            _, a, b = frames[j]
            out = a * math.cos(angle + f * 0.8) + b * math.sin(angle + f * 0.8)
            strand.append(p + out * (radius(here / total) + (0.002 + 0.006 * f) * s))
        weights = [weights_at(at + h) for h in arc_marks(strand)]
        lay_card(cards, strand, 0.016 * s, 3, rng.random(), 1.0, lambda i, g, at=at: g - point_at(axis, marks, at),
                 weights, math.radians(rng.uniform(-20.0, 20.0)), folded=ctx.o.folded, fit=ctx.fit(0.004 * s))


def style_brows(ctx):
    # Short cards running along each brow, from its inner end out, lying on the skin. Face atlas
    # column 0. Rigid on the head bone.
    head, rng, s = ctx.head, ctx.rng, ctx.s
    for path in ctx.face_paths("Brows", ctx.o.brows_curve):
        marks = arc_marks(path)
        total = marks[-1]
        for width, reach, cards, out in ((0.011, 0.5, 5, 0.6), (0.008, 0.42, 4, 1.0)):
            n = ctx.few(cards)
            for k in range(n):
                a = (total * (1.0 - reach)) * k / max(n - 1, 1)
                b = min(a + total * reach * rng.uniform(0.9, 1.1), total)
                strip = resample(path, 4, a, b)
                lifted = []
                for i, p in enumerate(strip):
                    # The inner hairs stand up a little: the card rises toward its root end.
                    lift = (0.0015 * (1.0 - i / 4) * (1.0 - a / total)) * s
                    loc, normal = head.surface(p + UP * lift)
                    lifted.append(loc + normal * 0.0012 * s)
                weights = [{ctx.bone: 1.0}] * len(lifted)
                start = a / total
                span = (b - a) / total

                def profile(t, start=start, span=span):
                    g = start + span * t
                    return (1.0 - 0.55 * g) * (0.75 + 0.25 * math.sin(math.pi * t))

                lay_card(ctx.sets["Brows"], lifted, width * s, 0, rng.random(), out,
                         lambda i, g: head.surface(g)[1], weights, math.radians(rng.uniform(-6.0, 6.0)), profile,
                         lean_toward=UP)


def style_lashes(ctx):
    # Thin cards along each upper eyelid, curling out and up. A lash card follows the lid: across it
    # (u, inside face atlas column 1) runs along the lid from its inner corner out, with a vertex
    # every few millimetres; down it (t) runs from the lashes' roots to their tips. Two a lid, the
    # second shorter, for depth. Rigid on the head bone.
    head, rng, s = ctx.head, ctx.rng, ctx.s
    cards = ctx.sets["Lashes"]
    u0, u1 = (1 + 0.01) / COLUMNS, (1 + 0.99) / COLUMNS
    weights = {ctx.bone: 1.0}
    for path in ctx.face_paths("Lashes", ctx.o.lashes_curve):
        across_count = 6
        lid = resample(path, across_count)
        for reach, lift, out in ((1.0, 0.0006, 1.0), (0.8, 0.0003, 0.7)):
            shade = rng.random()
            lines = []
            for j, p in enumerate(lid):
                u = j / across_count
                loc, normal = head.surface(p)
                across = unit(lid[min(j + 1, across_count)] - lid[max(j - 1, 0)], Vector((1.0, 0.0, 0.0)))
                ahead = unit(along(normal, across), normal)
                up = unit(along(along(UP, across), ahead), UP)
                # Longer and flaring outward toward the outer corner.
                length = 0.0095 * s * reach * (0.7 + 0.5 * u ** 1.2) * (0.9 + 0.2 * rng.random())
                flare = across * 0.35 * u
                tip = loc + normal * lift * s
                line = [tip]
                for i in range(1, 5):
                    t = i / 4
                    angle = -0.25 + 1.35 * t ** 1.3
                    tip = tip + unit(ahead * math.cos(angle) + up * math.sin(angle) + flare, ahead) * length / 4
                    line.append(tip)
                lines.append((u, line))
            index = []
            for u, line in lines:
                index.append([cards.vertex(p, (u0 + (u1 - u0) * u, 1.0 - i / 4), (shade, out, 1.0, 1.0), weights)
                              for i, p in enumerate(line)])
            for j in range(across_count):
                for i in range(4):
                    cards.faces.append((index[j][i], index[j + 1][i], index[j + 1][i + 1], index[j][i + 1]))
            cards.cards += 1


STYLE_FUNCS = {
    "lank": style_lank,
    "bob": style_bob,
    "bangs": style_bangs,
    "ponytail": style_ponytail,
    "afro": style_afro,
    "braid": style_braid,
    "brows": style_brows,
    "lashes": style_lashes,
}


# --- objects, bones, export ------------------------------------------------------------------------


def material(name: str, rgb: tuple) -> bpy.types.Material:
    # A plain material, only so the slot carries its name: Godot replaces it.
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb, 1.0)
    return mat


def make_object(name: str, cards: CardSet, rig, bone_names) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in cards.co], [], cards.faces)
    uv = mesh.uv_layers.new(name="UVMap")
    loops = [0] * len(mesh.loops)
    mesh.loops.foreach_get("vertex_index", loops)
    flat = []
    for i in loops:
        flat.extend(cards.uv[i])
    uv.data.foreach_set("uv", flat)
    col = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    col.data.foreach_set("color", [c for rgba in cards.col for c in rgba])
    mesh.color_attributes.active_color = col
    mesh.color_attributes.render_color_index = mesh.color_attributes.active_color_index
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()
    mesh.materials.append(material(MATERIALS[name], (0.1, 0.07, 0.05)))
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    ob[TAG] = "hair"
    # Each bone's vertices, weight by weight (one call per weight, not per vertex).
    by_bone = {}
    for i, weights in enumerate(cards.weights):
        for bone, w in weights.items():
            by_bone.setdefault(bone, {}).setdefault(round(w, 6), []).append(i)
    for bone in sorted(by_bone, key=lambda b: (b not in bone_names, b)):
        group = ob.vertex_groups.new(name=bone)
        for w, verts in sorted(by_bone[bone].items()):
            group.add(verts, w, "REPLACE")
    mod = ob.modifiers.new("Rig", "ARMATURE")
    mod.object = rig
    ob.parent = rig
    ob.matrix_parent_inverse = rig.matrix_world.inverted()
    return ob


def edit_rig(rig, change) -> None:
    # Bones are made in Edit Mode, which wants the rig active and visible.
    view_layer = bpy.context.view_layer
    active = view_layer.objects.active
    if active is not None and active.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    hidden = rig.hide_get(), rig.hide_viewport
    rig.hide_set(False)
    rig.hide_viewport = False
    view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    change(rig.data.edit_bones)
    bpy.ops.object.mode_set(mode="OBJECT")
    rig.hide_set(hidden[0])
    rig.hide_viewport = hidden[1]
    view_layer.objects.active = active


def add_lock_bones(rig, locks, head_bone, nb) -> None:
    to_rig = rig.matrix_world.inverted()

    def change(bones):
        for lock in locks:
            parent = bones[head_bone]
            for b in range(nb):
                bone = bones.new("%s.%d" % (lock["name"], b))
                bone.head = to_rig @ lock["points"][b]
                bone.tail = to_rig @ lock["points"][b + 1]
                bone.roll = 0.0
                bone.parent = parent
                bone.use_connect = b > 0
                bone[TAG] = 1
                parent = bone

    edit_rig(rig, change)


def clear_previous(rig) -> None:
    # What an earlier run made (tagged): its hair objects and its lock bones.
    for ob in list(bpy.data.objects):
        if ob.get(TAG) == "hair":
            mesh = ob.data
            bpy.data.objects.remove(ob)
            if mesh is not None and mesh.users == 0:
                bpy.data.meshes.remove(mesh)
    for name in MATERIALS:
        if name in bpy.data.objects:
            fail("an object named %s is in the way (it was not made by this script): rename it" % name)
    if any(b.get(TAG) for b in rig.data.bones):
        def change(bones):
            for bone in [b for b in bones if b.get(TAG)]:
                bones.remove(bone)

        edit_rig(rig, change)


def find_rig(o, head_ob):
    if o.armature:
        rig = bpy.data.objects.get(o.armature)
        if rig is None or rig.type != "ARMATURE":
            fail("no armature named %s" % o.armature)
    else:
        rig = next((m.object for m in head_ob.modifiers if m.type == "ARMATURE" and m.object is not None), None)
        if rig is None and head_ob.parent is not None and head_ob.parent.type == "ARMATURE":
            rig = head_ob.parent
        if rig is None:
            fail("%s has no armature: pass --armature (the rig with the head bone)" % head_ob.name)
    if o.head_bone not in rig.data.bones:
        names = ", ".join(b.name for b in list(rig.data.bones)[:12])
        fail("%s has no bone %s (it has: %s); pass --head-bone" % (rig.name, o.head_bone, names))
    return rig


def export(path: str, objects: list, rig) -> None:
    for ob in bpy.context.view_layer.objects:
        ob.select_set(False)
    for ob in objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = rig
    wanted = {
        "filepath": path,
        "export_format": "GLB",
        "use_selection": True,
        "export_yup": True,
        "export_apply": False,
        "export_skins": True,
        "export_animations": False,
        "export_morph": False,
        "export_normals": True,
        "export_tangents": False,
        "export_texcoords": True,
        "export_materials": "EXPORT",
        "export_vertex_color": "ACTIVE",
        "export_all_vertex_colors": False,
        "export_active_vertex_color_when_no_material": True,
        "export_extras": False,
        "export_cameras": False,
        "export_lights": False,
    }
    known = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    if "export_vertex_color" not in known:
        # Before Blender 4.2 the colour attribute went out with this one.
        wanted["export_colors"] = True
    bpy.ops.export_scene.gltf(**{k: v for k, v in wanted.items() if k in known})


# --- the demo bust ---------------------------------------------------------------------------------

DEMO_HEAD = Vector((0.0, 0.012, 0.335))
DEMO_RADII = Vector((0.08, 0.1, 0.108))
DEMO_EARS = [Vector((s * 0.079, 0.014, 0.318)) for s in (-1.0, 1.0)]
DEMO_EYES = [Vector((s * 0.032, 0.0, 0.326)) for s in (-1.0, 1.0)]
# The hairline: how high (in the head's own height, -1 to 1) the scalp starts, by the angle round
# the head from the middle of the forehead (0) to the nape (180).
DEMO_HAIRLINE = (
    (0.0, 0.55), (30.0, 0.45), (55.0, 0.16), (72.0, -0.16),
    (86.0, 0.12), (110.0, 0.12), (135.0, -0.25), (180.0, -0.5),
)


def ellipsoid(bm, centre, radii, turn=None, segs=32, power=2.0, shape=None) -> None:
    made = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=max(segs // 2, 4), radius=1.0)
    place = Matrix.Translation(Vector(centre)) @ (turn if turn is not None else Matrix.Identity(4))
    for v in made["verts"]:
        n = v.co.normalized()
        if power != 2.0:
            n = Vector([math.copysign(abs(c) ** (2.0 / power), c) for c in n])
        local = Vector((n.x * radii[0], n.y * radii[1], n.z * radii[2]))
        if shape is not None:
            local = shape(local)
        v.co = place @ local


def tube(bm, a, b, radius, squash=1.0, segs=24) -> None:
    a, b = Vector(a), Vector(b)
    axis = b - a
    made = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=radius, radius2=radius,
                                 depth=axis.length)
    turn = Vector((0.0, 0.0, 1.0)).rotation_difference(axis.normalized()).to_matrix().to_4x4()
    shape = Matrix.Diagonal((1.0, squash, 1.0, 1.0))
    bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2) @ turn @ shape, verts=made["verts"])


def loft(bm, rings, segs=48) -> None:
    # A closed body through horizontal rings: (height, half width, depth in front, depth behind,
    # squareness), each ring a superellipse.
    made = []
    for z, width, front, back, power in rings:
        ring = []
        for j in range(segs):
            a = math.tau * j / segs
            c, s = math.cos(a), math.sin(a)
            x = math.copysign(abs(c) ** (2.0 / power), c) * width
            y = math.copysign(abs(s) ** (2.0 / power), s) * (back if s > 0.0 else front)
            ring.append(bm.verts.new((x, y, z)))
        made.append(ring)
    for r0, r1 in zip(made, made[1:]):
        for j in range(segs):
            bm.faces.new((r0[j], r0[(j + 1) % segs], r1[(j + 1) % segs], r1[j]))
    bm.faces.new(list(reversed(made[0])))
    bm.faces.new(made[-1])


# The demo's chest and shoulders, ring by ring from below the base up to the neck: height, half
# width, depth in front, depth behind, squareness.
DEMO_TORSO = (
    (-0.03, 0.165, 0.092, 0.085, 2.6),
    (0.02, 0.172, 0.098, 0.088, 2.7),
    (0.07, 0.185, 0.096, 0.086, 2.9),
    (0.1, 0.19, 0.082, 0.078, 3.0),
    (0.12, 0.178, 0.066, 0.066, 2.8),
    (0.135, 0.15, 0.056, 0.064, 2.4),
    (0.148, 0.11, 0.05, 0.064, 2.2),
    (0.16, 0.07, 0.044, 0.062, 2.0),
    (0.175, 0.044, 0.038, 0.056, 2.0),
)


def evaluated_copy(ob) -> bpy.types.Mesh:
    depsgraph = bpy.context.evaluated_depsgraph_get()
    depsgraph.update()
    return bpy.data.meshes.new_from_object(ob.evaluated_get(depsgraph))


def hairline(angle: float) -> float:
    for (a0, h0), (a1, h1) in zip(DEMO_HAIRLINE, DEMO_HAIRLINE[1:]):
        if angle <= a1:
            return h0 + (h1 - h0) * (angle - a0) / (a1 - a0)
    return DEMO_HAIRLINE[-1][1]


def polyline_distance(p: Vector, line: list) -> float:
    best = float("inf")
    for a, b in zip(line, line[1:]):
        ab = b - a
        f = min(max((p - a).dot(ab) / max(ab.length_squared, 1e-12), 0.0), 1.0)
        best = min(best, (p - (a + ab * f)).length)
    return best


def demo_bust() -> bpy.types.Object:
    # A smooth mannequin bust: primitives for the skull, the face, the jaw, the nose, the ears, the
    # neck and the shoulders, melted into one surface (a voxel remesh), smoothed, the eye sockets
    # pressed in, cut flat at the base and brought down to under 6k triangles.
    bm = bmesh.new()
    ellipsoid(bm, DEMO_HEAD, DEMO_RADII, segs=48)
    # The face and the jaw: one mass, narrower than the skull and reaching down to the chin.
    ellipsoid(bm, (0.0, -0.028, 0.282), (0.062, 0.062, 0.08), segs=40)
    ellipsoid(bm, (0.0, -0.018, 0.248), (0.052, 0.06, 0.042), segs=32)
    ellipsoid(bm, (0.0, -0.056, 0.226), (0.026, 0.03, 0.022), segs=20)
    ellipsoid(bm, (0.0, -0.078, 0.352), (0.054, 0.016, 0.013), segs=24)
    ellipsoid(bm, (0.0, -0.093, 0.305), (0.01, 0.012, 0.024), Matrix.Rotation(-0.3, 4, "X"), segs=20)
    ellipsoid(bm, (0.0, -0.101, 0.29), (0.011, 0.009, 0.008), segs=16)
    for side, ear in zip((-1.0, 1.0), DEMO_EARS):
        turn = Matrix.Rotation(side * 0.3, 4, "Z") @ Matrix.Rotation(-0.15, 4, "X")
        ellipsoid(bm, ear, (0.008, 0.019, 0.029), turn, segs=24)
    tube(bm, (0.0, 0.01, 0.12), (0.0, 0.002, 0.285), 0.048, 1.05)
    loft(bm, DEMO_TORSO)
    mesh = bpy.data.meshes.new("bust_parts")
    bm.to_mesh(mesh)
    bm.free()
    parts = bpy.data.objects.new("bust_parts", mesh)
    bpy.context.scene.collection.objects.link(parts)
    mod = parts.modifiers.new("Melt", "REMESH")
    mod.mode = "VOXEL"
    mod.voxel_size = 0.003
    mod.adaptivity = 0.0
    melted = evaluated_copy(parts)
    bpy.data.objects.remove(parts)
    bpy.data.meshes.remove(mesh)

    bm = bmesh.new()
    bm.from_mesh(melted)
    bpy.data.meshes.remove(melted)
    for _ in range(14):
        bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.normal_update()
    # Shallow eye sockets, a soft eyeball in each.
    for v in bm.verts:
        p = v.co
        if p.y > -0.04:
            continue
        for eye in DEMO_EYES:
            dx, dz = p.x - eye.x, p.z - eye.z
            socket = math.exp(-(dx * dx) / 0.017 ** 2 - (dz * dz) / 0.012 ** 2)
            ball = math.exp(-(dx * dx) / 0.011 ** 2 - ((dz + 0.001) ** 2) / 0.0075 ** 2)
            v.co = v.co - v.normal * (0.008 * socket - 0.0065 * ball)
    mesh = bpy.data.meshes.new("bust_melted")
    bm.to_mesh(mesh)
    bm.free()
    melted = bpy.data.objects.new("bust_melted", mesh)
    bpy.context.scene.collection.objects.link(melted)
    mod = melted.modifiers.new("Fewer", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.use_collapse_triangulate = True
    mod.ratio = 5600.0 / max(sum(len(p.vertices) - 2 for p in mesh.polygons), 1)
    fewer = evaluated_copy(melted)
    bpy.data.objects.remove(melted)
    bpy.data.meshes.remove(mesh)
    # Flat at the base, cut after the decimation so its rim stays straight.
    bm = bmesh.new()
    bm.from_mesh(fewer)
    bpy.data.meshes.remove(fewer)
    cut = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-6,
                                 plane_co=(0.0, 0.0, 0.0), plane_no=(0.0, 0.0, 1.0), clear_inner=True)
    rim = [e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
    filled = bmesh.ops.holes_fill(bm, edges=rim, sides=0)
    bmesh.ops.triangulate(bm, faces=filled["faces"], quad_method="BEAUTY", ngon_method="BEAUTY")
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3], quad_method="BEAUTY",
                          ngon_method="BEAUTY")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    final = bpy.data.meshes.new("Bust")
    bm.to_mesh(final)
    bm.free()
    final.name = "Bust"
    # Smooth all over but the flat base, so the rim stays crisp.
    final.polygons.foreach_set("use_smooth", [p.normal.z > -0.999 for p in final.polygons])
    final.materials.clear()
    final.materials.append(material("bust_skin", (0.8, 0.78, 0.75)))
    bust = bpy.data.objects.new("Bust", final)
    bpy.context.scene.collection.objects.link(bust)
    bust[TAG] = "demo"
    demo_groups(bust)
    return bust


def demo_groups(bust) -> None:
    # The groups the script reads (Scalp, Brows, Lashes) and the skin weights (Root, Neck, Head).
    verts = bust.data.vertices
    tree = BVHTree.FromPolygons([v.co.copy() for v in verts], [tuple(p.vertices) for p in bust.data.polygons])

    def on_face(points):
        # Points in front of the face, pressed onto it from the front.
        line = []
        for x, z in points:
            hit = tree.ray_cast(Vector((x, -0.3, z)), Vector((0.0, 1.0, 0.0)))[0]
            if hit is not None:
                line.append(hit)
        return line

    # Each brow and each upper lid as an arc, from its inner end out (u from 0 to 1): x, height.
    brows, lashes = [], []
    steps = [i / 12 for i in range(13)]
    for side in (-1.0, 1.0):
        brows.append(on_face([(side * (0.012 + 0.047 * u), 0.347 + 0.011 * math.sin(math.pi * (0.15 + 0.85 * u)))
                              for u in steps]))
        lashes.append(on_face([(side * (0.0175 + 0.0285 * u), 0.3225 + 0.0085 * math.sin(math.pi * u) + 0.002 * u)
                               for u in steps]))
    groups = {name: bust.vertex_groups.new(name=name) for name in ("Scalp", "Brows", "Lashes", "Root", "Neck", "Head")}
    for v in verts:
        p = v.co
        # Which way the vertex lies from the skull's middle, on a unit ball (the skull made round).
        n = Vector([(p[i] - DEMO_HEAD[i]) / DEMO_RADII[i] for i in range(3)]).normalized()
        angle = math.degrees(math.atan2(abs(n.x), -n.y))
        ear = min((p - e).length for e in DEMO_EARS)
        scalp = smooth(hairline(angle) - 0.05, hairline(angle) + 0.05, n.z) * smooth(0.027, 0.034, ear)
        if (p - DEMO_HEAD).length > 0.16:
            scalp = 0.0
        brow = max(1.0 - smooth(0.0035, 0.0065, polyline_distance(p, line)) for line in brows if len(line) > 1)
        lash = max(1.0 - smooth(0.0025, 0.005, polyline_distance(p, line)) for line in lashes if len(line) > 1)
        # The skin: the head above a line from under the chin to the nape, the neck, the rest on Root.
        line = 0.235 + 0.35 * p.y
        head = smooth(line - 0.012, line + 0.012, p.z)
        neck = smooth(0.105, 0.15, p.z)
        for name, w in (("Scalp", scalp), ("Brows", brow), ("Lashes", lash), ("Head", head),
                        ("Neck", (1.0 - head) * neck), ("Root", (1.0 - head) * (1.0 - neck))):
            if w > 0.001:
                groups[name].add([v.index], w, "REPLACE")


def demo_rig(bust) -> bpy.types.Object:
    rig = bpy.data.objects.new("Rig", bpy.data.armatures.new("Rig"))
    bpy.context.scene.collection.objects.link(rig)
    rig[TAG] = "demo"

    def change(bones):
        for name, head, tail, parent, connect in (
            ("Root", (0.0, 0.0, 0.0), (0.0, 0.0, 0.09), None, False),
            ("Neck", (0.0, 0.012, 0.11), (0.0, 0.006, 0.245), "Root", False),
            ("Head", (0.0, 0.006, 0.245), (0.0, 0.006, 0.43), "Neck", True),
        ):
            bone = bones.new(name)
            bone.head = head
            bone.tail = tail
            bone.roll = 0.0
            if parent:
                bone.parent = bones[parent]
                bone.use_connect = connect

    edit_rig(rig, change)
    mod = bust.modifiers.new("Rig", "ARMATURE")
    mod.object = rig
    bust.parent = rig
    return rig


def build_demo():
    for ob in list(bpy.data.objects):
        if ob.get(TAG) in ("demo", "hair"):
            data = ob.data
            bpy.data.objects.remove(ob)
            if isinstance(data, bpy.types.Mesh) and data.users == 0:
                bpy.data.meshes.remove(data)
            elif isinstance(data, bpy.types.Armature) and data.users == 0:
                bpy.data.armatures.remove(data)
            elif isinstance(data, bpy.types.Curve) and data.users == 0:
                bpy.data.curves.remove(data)
    if not bpy.data.filepath:
        # A new, unsaved file: the factory cube, camera and light go.
        for name in ("Cube", "Camera", "Light"):
            ob = bpy.data.objects.get(name)
            if ob is not None and TAG not in ob:
                bpy.data.objects.remove(ob)
    for name in ("Bust", "Rig"):
        if name in bpy.data.objects:
            fail("an object named %s is in the way of the demo" % name)
    bust = demo_bust()
    rig = demo_rig(bust)
    return bust, rig


def demo_braid_path(ctx) -> list:
    # The demo's braid: from low on the back of the head, hanging down the back, kept off it by the
    # braid's thickness. Also left in the file as the curve BraidCurve.
    head, s = ctx.head, ctx.s
    spot, normal = head.toward(Vector((0.0, math.cos(-0.3), math.sin(-0.3))))
    length = ctx.o.length if ctx.o.length > 0.0 else 0.3 * s
    grow = unit(DOWN + normal * 0.4, DOWN)
    points, seg = straight(head, spot, normal, BRAID_RADIUS * s, grow, length)
    fall(head, points, seg, (BRAID_RADIUS + 0.003) * s, grow, None, 1.0, 140, 0.7)
    curve = bpy.data.curves.new("BraidCurve", "CURVE")
    curve.dimensions = "3D"
    spline = curve.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for point, p in zip(spline.points, points):
        point.co = (p.x, p.y, p.z, 1.0)
    ob = bpy.data.objects.new("BraidCurve", curve)
    bpy.context.scene.collection.objects.link(ob)
    ob[TAG] = "demo"
    return points


def braid_path(ctx) -> list:
    if ctx.o.curve:
        ob = bpy.data.objects.get(ctx.o.curve)
        if ob is None:
            fail("no object %s for the braid" % ctx.o.curve)
        paths = curve_paths(ob)
        if not paths:
            fail("%s has no path for the braid" % ob.name)
        path = max(paths, key=lambda p: arc_marks(p)[-1])
        c = ctx.head.centre
        if (path[-1] - c).length < (path[0] - c).length:
            path = list(reversed(path))
        return path
    if ctx.o.demo:
        return demo_braid_path(ctx)
    fail("the braid needs --curve (its path)")


# --- the run ---------------------------------------------------------------------------------------


def read_options():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else None
    if argv is None:
        o = argparse.Namespace(**CONFIG)
    else:
        parser = argparse.ArgumentParser(prog="hair_cards.py", description="HairKit: hair cards for a head.")
        parser.add_argument("--head", default="Head")
        parser.add_argument("--armature", default="")
        parser.add_argument("--head-bone", dest="head_bone", default="Head")
        parser.add_argument("--style", default="")
        parser.add_argument("--length", type=float, default=0.0)
        parser.add_argument("--cards", type=float, default=1.0)
        parser.add_argument("--locks", type=int, default=-1)
        parser.add_argument("--lock-bones", dest="lock_bones", type=int, default=4)
        parser.add_argument("--colliders", default="")
        parser.add_argument("--floor", type=float, default=None)
        parser.add_argument("--curve", default="")
        parser.add_argument("--brows-curve", dest="brows_curve", default="")
        parser.add_argument("--lashes-curve", dest="lashes_curve", default="")
        parser.add_argument("--folded", action="store_true")
        parser.add_argument("--seed", type=int, default=1)
        parser.add_argument("--out", default="")
        parser.add_argument("--save", action="store_true")
        parser.add_argument("--demo", action="store_true")
        o = parser.parse_args(argv)
    style = o.style or ("lank,brows,lashes" if o.demo else "lank")
    o.styles = [s.strip().lower() for s in style.split(",") if s.strip()]
    unknown = [s for s in o.styles if s not in STYLES]
    if unknown:
        fail("unknown style %s (the styles: %s)" % (", ".join(unknown), ", ".join(STYLES)))
    o.collider_names = [c.strip() for c in (o.colliders or "").split(",") if c.strip()]
    if o.lock_bones < 1:
        fail("--lock-bones must be 1 or more")
    if o.cards <= 0.0:
        fail("--cards must be over 0")
    return o


def run():
    o = read_options()
    rng = random.Random(o.seed)
    if o.demo:
        bust, rig = build_demo()
        o.head, o.armature, o.head_bone = bust.name, rig.name, "Head"
    head_ob = bpy.data.objects.get(o.head)
    if head_ob is None or head_ob.type != "MESH":
        fail("no mesh named %s: pass --head (the head, with a vertex group \"Scalp\")" % o.head)
    rig = find_rig(o, head_ob)
    clear_previous(rig)
    colliders = []
    for name in o.collider_names:
        ob = bpy.data.objects.get(name)
        if ob is None:
            fail("no collider named %s" % name)
        colliders.append(ob)
    # Hair is laid on the rest pose.
    pose = rig.data.pose_position
    rig.data.pose_position = "REST"
    bpy.context.view_layer.update()
    try:
        head = Head(head_ob, colliders, o.floor, o.head_bone, rng)
        ctx = Build(o, head, rng)
        ctx.head_ob = head_ob
        ctx.braid_path = lambda: braid_path(ctx)
        for style in BUILD_ORDER:
            if style in ctx.styles:
                STYLE_FUNCS[style](ctx)
        if ctx.locks:
            add_lock_bones(rig, ctx.locks, o.head_bone, o.lock_bones)
        bone_names = set(rig.data.bones.keys())
        made = []
        for name, cards in ctx.sets.items():
            if cards.cards:
                made.append(make_object(name, cards, rig, bone_names))
    finally:
        rig.data.pose_position = pose
        bpy.context.view_layer.update()
    size = 0
    if o.out:
        path = os.path.abspath(bpy.path.abspath(o.out))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        children = [c for c in rig.children_recursive if c.type == "MESH"]
        objects = [rig] + [c for c in children if c.visible_get()]
        if head_ob not in objects:
            objects.append(head_ob)
        export(path, objects, rig)
        size = os.path.getsize(path)
    if o.save:
        if bpy.data.filepath:
            bpy.ops.wm.save_mainfile()
        elif o.out:
            bpy.ops.wm.save_as_mainfile(filepath=os.path.splitext(os.path.abspath(o.out))[0] + ".blend")
        else:
            fail("--save: the file has never been saved and there is no --out to save it next to")
    hair_tris = 0
    for ob in made:
        tris = mesh_tris(ob)
        if ob.name in ("Hair", "Braid", "Brows", "Lashes"):
            hair_tris += tris
        print("HAIR %-7s cards %4d  tris %6d  verts %6d"
              % (ob.name, ctx.sets[ob.name].cards, tris, len(ob.data.vertices)))
    print("HAIR total  cards %4d  tris %6d  locks %d  bones %d (rig %d)  file %s  %d bytes (%.1f KB)" % (
        sum(c.cards for c in ctx.sets.values()), hair_tris, len(ctx.locks), len(ctx.locks) * o.lock_bones,
        len(rig.data.bones), o.out or "-", size, size / 1024.0))


def main():
    try:
        run()
    except HairError as error:
        if bpy.app.background:
            print("hair_cards: error: %s" % error, file=sys.stderr)
            sys.exit(1)
        raise


if __name__ == "__main__":
    main()
