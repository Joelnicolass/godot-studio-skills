"""Grows a tree and writes it as a .glb: a tall trunk, limbs that reach for the light, photographed branches at the tips.

blender -b -P grow_tree.py -- <out.glb> <sheet> <row> [key=value ...]     <sheet>: what branch_sheet.py wrote, no ending

  seed=1 tall=22 trunk=14 radius=.2 lean=.05 wave=.5     metres; `trunk` is where the trunk ends and only limbs go on
  crown=.6                                               where the crown starts, as a share of the trunk
  wide=4.5 lobes=8 lobe=1.8 lights=1400 step=.28         the crown: how far out, how many clumps, their size, how fine
  leaves=.85 double=.6 card=1                            how many tips carry a branch, how many carry two, and their size
  solid=2.4                                              up to where one bumps into the trunk; 0 for a bush

Meshes: `Wood` (material `bark`) and `Crown` (material `leaves`). In the crown the normals are those of its clump, the red
of the vertex colour is how much sky gets there, the blue is a random number per card, and UV2 is painted for the wind:
x goes from 0 where the branch grows to 1 at its tip, and y is how far to the sides it is. The wood has no use for UV2.

Godot reads the names that end in -convcolonly as colliders: the trunk comes with its StaticBody3D, one piece per bend.

The limbs grow by space colonization: Runions, Lane and Prusinkiewicz, "Modeling Trees with a Space Colonization
Algorithm" (2007).
"""

import json
import math
import sys

import bpy
import numpy as np

SETTINGS = {
    "seed": 1,
    "tall": 22,
    "trunk": 14,
    "radius": 0.2,
    "lean": 0.05,
    "wave": 0.5,
    "crown": 0.6,
    "wide": 4.5,
    "lobes": 8,
    "lobe": 1.8,
    "lights": 1400,
    "step": 0.28,
    "leaves": 0.85,
    "double": 0.6,
    "card": 1,
    "solid": 2.4,
}
TAU = 2 * math.pi
TWIG_M = 0.0088  # The radius of the last bit of a limb.
FORK = 2.12  # A limb is as thick as all that it carries: the sum of its children's radii to this power.
LEAFY_M = 0.026  # Only wood thinner than this carries leaves.
BARK_M = 1.2  # The bark repeats every so many metres.
SOLID_AT = (0, 0.35, 1.05)  # Where the pieces of the collider start: the foot is wider than the rest (m).


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


class Mesh:
    """Pieces of a mesh, joined when it is written."""

    def __init__(self):
        self.parts = []
        self.size = 0

    def add(self, points, faces, uv, wind, color, normals):
        self.parts.append((points, faces + self.size, uv, wind, color, normals))
        self.size += len(points)

    def tube(self, path, radius, sides):
        way = unit(np.gradient(path, axis=0))
        side, frame = unit(np.cross(way[0], [0.31, 0.2, 0.93])), []
        for each in way:
            side = unit(side - each * (side @ each))
            frame.append(side)
        frame = np.array(frame)
        turn = np.linspace(0, TAU, sides + 1)
        across = np.cross(way, frame)
        normals = frame[:, None] * np.cos(turn)[None, :, None] + across[:, None] * np.sin(turn)[None, :, None]
        points = path[:, None] + normals * radius[:, None, None]
        round_m = TAU * radius.mean()
        along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
        laps = max(1, round(round_m / BARK_M))
        u = np.broadcast_to(turn[None] / TAU * laps, points.shape[:2])
        v = np.broadcast_to(along[:, None] * laps / max(round_m, 0.05), points.shape[:2])
        ring = sides + 1
        i = (np.arange(len(path) - 1)[:, None] * ring + np.arange(sides)).ravel()
        faces = np.concatenate([np.stack([i, i + 1, i + ring + 1], 1), np.stack([i, i + ring + 1, i + ring], 1)])
        count = len(path) * ring
        uv = np.stack([u, v], -1).reshape(-1, 2)
        self.add(points.reshape(-1, 3), faces, uv, np.zeros((count, 2)), np.ones((count, 4)), normals.reshape(-1, 3))

    def to_scene(self, name, material_name):
        points, faces, uv, wind, color, normals = map(np.concatenate, zip(*self.parts))
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(points.tolist(), [], faces.tolist())
        corners = faces.ravel()
        for title, values in (("UVMap", uv), ("Wind", wind)):
            flipped = values[corners] * [1, -1] + [0, 1]  # Blender counts v from below, glTF from above.
            mesh.uv_layers.new(name=title).data.foreach_set("uv", flipped.astype(np.float32).ravel())
        paint = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        paint.data.foreach_set("color", color.astype(np.float32).ravel())
        mesh.color_attributes.active_color = paint
        mesh.shade_smooth()
        mesh.normals_split_custom_set_from_vertices(normals.tolist())
        material = bpy.data.materials.new(material_name)
        material.use_backface_culling = material_name == "bark"
        mesh.materials.append(material)
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, mesh))
        print("TREE", name, len(faces), "triangles")


class Tree:
    def __init__(self, given):
        self.given = given
        self.rng = np.random.default_rng(int(given["seed"]))
        self._grow_trunk()
        self._reach_for_light()

    def _grow_trunk(self):
        """One long uneven curve: a regular wave reads as a snake."""
        given, rng = self.given, self.rng
        phase, side = rng.uniform(0, TAU, 4), rng.uniform(0, TAU)
        z = np.arange(0, given["trunk"] + 0.01, 0.35)
        free = 1 - np.exp(-z / 2.2)  # The foot stays put.

        def bend(a, b):
            long_wave = np.sin(z * rng.uniform(0.17, 0.25) + a) - math.sin(a)
            return given["wave"] * free * (long_wave + 0.18 * np.sin(z * 0.8 + b))

        x = given["lean"] * z * math.cos(side) + bend(phase[0], phase[1])
        y = given["lean"] * z * math.sin(side) + bend(phase[2], phase[3])
        self.heights, self.trunk = z, np.stack([x, y, z], 1)
        taper = np.maximum(1 - z / (given["trunk"] * 1.12), 0.02) ** 0.75
        self.trunk_radius = given["radius"] * (taper + 0.30 * np.exp(-z / 0.6) + 0.25 * np.exp(-z / 0.15))

    def _lights(self, low, axis):
        """The points of light, in clumps: the outer ones hang lower."""
        given, rng, found = self.given, self.rng, []
        for i in range(int(given["lobes"])):
            out = 0 if i == 0 else rng.uniform(0.45, 1)
            turn = i * 2.4 + rng.uniform(-0.5, 0.5)
            size = given["lobe"] * rng.uniform(0.7, 1.25)
            drop = (given["tall"] - low) * 0.62 * out**1.6 * rng.uniform(0.6, 1.15)
            far = given["wide"] * out
            middle = axis + [math.cos(turn) * far, math.sin(turn) * far, given["tall"] - size * 0.5 - drop]
            ways = unit(rng.normal(size=(int(given["lights"] / given["lobes"]), 3)))
            found.append(middle + ways * [size, size, size * 0.55] * rng.uniform(0.15, 1, (len(ways), 1)) ** 0.5)
        return np.concatenate(found)

    def _reach_for_light(self):
        """Limbs grow towards the points of light closest to them: uneven forks, elbows and holes come on their own."""
        given, rng, step = self.given, self.rng, self.given["step"]
        low, axis = given["crown"] * given["trunk"], self.trunk[-1] * [1, 1, 0]
        light = self._lights(low, axis)
        on_trunk = np.flatnonzero(self.heights >= low)
        knots, mother = [self.trunk[i] for i in on_trunk], [-1, *range(len(on_trunk) - 1)]
        roots, fresh = len(knots), 0
        near, far = np.zeros(len(light), int), np.full(len(light), 1e9)
        for _ in range(260):
            to_new = np.linalg.norm(light[:, None] - np.array(knots[fresh:])[None], axis=2)
            best = to_new.argmin(1)
            to_new = to_new[np.arange(len(light)), best]
            near, far = np.where(to_new < far, best + fresh, near), np.minimum(to_new, far)
            left = far > step * 1.7
            light, near, far = light[left], near[left], far[left]
            if not len(light):
                break
            fresh = len(knots)
            for knot in np.unique(near):
                back = unit(knots[knot] - knots[mother[knot]]) if mother[knot] >= 0 else np.array([0, 0, 1.0])
                pull = unit(unit(light[near == knot] - knots[knot]).mean(0) + 1e-6)
                way = unit(pull + back * 0.55 + [0, 0, 0.10] + rng.normal(0, 0.16, 3))
                new = knots[knot] + way * step
                sisters = (knots[i] for i in range(roots, len(knots)) if mother[i] == knot)
                if not any(np.linalg.norm(each - new) < step * 0.45 for each in sisters):
                    knots.append(new)
                    mother.append(knot)
            if len(knots) == fresh:
                # Nothing moves on: some points pull the same knot both ways.
                some = rng.random(len(light)) < 0.6
                light, near, far = light[some], near[some], far[some]
                fresh -= 1
                if len(light) < 4:
                    break
        self._cut_into_limbs(np.array(knots), mother, on_trunk)
        self.middle = axis + [0, 0, low * 0.45 + given["tall"] * 0.55]

    def _cut_into_limbs(self, knots, mother, on_trunk):
        """`limbs`: path and radius of each one. `tips`: place, direction and whether it ends there."""
        roots, children = len(on_trunk), [[] for _ in knots]
        for i, above in enumerate(mother):
            if above >= 0:
                children[above].append(i)
        radius = np.zeros(len(knots))
        for i in range(len(knots) - 1, roots - 1, -1):
            carried = sum(radius[child] ** FORK for child in children[i])
            radius[i] = (carried or TWIG_M**FORK) ** (1 / FORK)
        self.limbs, self.tips = [], []
        to_do = [(i, child) for i in range(roots) for child in children[i] if child >= roots]
        while to_do:
            run = list(to_do.pop())
            while children[run[-1]]:
                thickest, *others = sorted(children[run[-1]], key=lambda child: -radius[child])
                to_do += [(run[-1], child) for child in others]
                run.append(thickest)
            path, thick = knots[run].copy(), radius[run].copy()
            if run[0] < roots:
                thick[0] = min(thick[1] * 1.25, self.trunk_radius[on_trunk[run[0]]] * 0.8)
            else:
                thick[0] = min(thick[1] * 1.15, radius[run[0]])
            thick = np.minimum(thick, thick[0])
            for _ in range(2):
                path[1:-1] = path[1:-1] * 0.5 + (path[:-2] + path[2:]) * 0.25
            self.limbs.append((path, thick))
            for i in range(1, len(path)):
                if thick[i] < LEAFY_M:
                    self.tips.append((path[i], unit(path[i] - path[i - 1]), i == len(path) - 1))

    def wood(self):
        mesh = Mesh()
        mesh.tube(self.trunk, self.trunk_radius, 14)
        for path, radius in self.limbs:
            mesh.tube(path, radius, 7 if radius[0] > 0.035 else 4)
        return mesh

    def solid(self):
        """The trunk up to where one bumps into it, in pieces with no hollows."""
        up_to, pieces = min(self.given["solid"], self.heights[-1]), []
        starts = [each for each in SOLID_AT if each < up_to]
        for ends in zip(starts, [*starts[1:], up_to]):
            first, last = np.searchsorted(self.heights, np.array(ends) - 0.01)
            piece = Mesh()
            piece.tube(self.trunk[first : last + 1], self.trunk_radius[first : last + 1], 8)
            pieces.append(piece)
        return pieces

    def crown(self, sheet, row):
        """A photographed branch on each tip, as a card bent in two."""
        given, rng, middle = self.given, self.rng, self.middle
        rows, columns = len(sheet), max(map(len, sheet))
        at, way, is_end = (np.array(each) for each in zip(*self.tips))
        some = np.flatnonzero((rng.random(len(at)) < given["leaves"]) | is_end)
        some = np.concatenate([some, some[rng.random(len(some)) < given["double"]]])
        at, way, count = at[some], way[some], len(some)
        way = unit(way * 0.8 + rng.normal(0, 0.55, (count, 3)) + [0, 0, 0.12])
        out = unit((at - middle) * [1, 1, 0.8]) * 0.6 + rng.normal(0, 0.7, (count, 3)) + [0, 0, 0.5]
        out = unit(out - way * (out * way).sum(1, keepdims=True))
        luck, column = rng.random(count), rng.integers(len(sheet[row]), size=count)
        size = np.array(sheet[row])[column] * rng.uniform(0.75, 1.15, count) * given["card"]

        # Six points per card: from its foot to its tip, on both sides.
        along, side = np.array([0, 0, 0.5, 0.5, 1, 1])[None], np.array([-1, 1] * 3)[None]
        metres = size[:, None, None]
        points = at[:, None] + way[:, None] * metres * along[..., None] * 0.97
        points = points + np.cross(way, out)[:, None] * metres * 0.5 * side[..., None]
        points = points - out[:, None] * metres * (0.26 * (2 * along - 1) ** 2 - 0.06)[..., None]

        cells = {}
        for each in at:
            cells.setdefault(tuple(np.floor(each / 1.5).astype(int)), []).append(each)
        clumps = np.array([np.mean(each, 0) for each in cells.values()])
        flat = points.reshape(-1, 3)
        light = self._sky_on(flat, clumps)
        color = np.stack([light, np.ones(len(flat)), np.repeat(luck, 6), np.ones(len(flat))], 1)
        mirrored = np.where(luck < 0.5, -1, 1)[:, None]
        u = (column[:, None] + 0.5 + 0.485 * side * mirrored) / columns
        v = np.repeat((row + 0.985 - 0.97 * along) / rows, count, 0)
        wind = np.stack([np.repeat(along, count, 0), np.repeat(np.abs(side) * along, count, 0)], -1)
        faces = np.arange(count)[:, None, None] * 6 + np.array([(0, 1, 3), (0, 3, 2), (2, 3, 5), (2, 5, 4)])
        uv = np.stack([u, v], -1).reshape(-1, 2)
        mesh = Mesh()
        normals = self._clump_normals(points, at, out, clumps)
        mesh.add(flat, faces.reshape(-1, 3), uv, wind.reshape(-1, 2), color, normals)
        return mesh

    def _clump_normals(self, points, at, out, clumps):
        """Mostly those of the clump, then those of the crown, and a little of the card's own."""
        share = np.exp(-((np.linalg.norm(at[:, None] - clumps[None], axis=2) / 1.1) ** 2))[..., None]
        heart = (share * clumps).sum(1) / np.maximum(share.sum(1), 1e-6)
        of_clump = unit(points - heart[:, None]) * 0.60
        of_crown = unit((points - self.middle) * [1, 1, 1.2]) * 0.30
        # With no push upwards: the cards lean up on their own, and a crown that looks at the sky is flat.
        return unit(of_clump + of_crown + out[:, None] * 0.35).reshape(-1, 3)

    def _sky_on(self, points, clumps):
        """How much sky gets to each point, from 0.3 to 1: the clumps above it and further out cover it."""
        covered = 0
        way = unit(unit((points - self.middle) * [1, 1, 0.6]) * 0.55 + [0, 0, 0.85])
        for far, weight in ((0.55, 0.55), (1.2, 0.55), (2.2, 0.40), (3.6, 0.25)):
            apart = ((points + way * far)[:, None] - clumps[None]) ** 2 / [0.8, 0.8, 0.4]
            covered = covered + weight * np.minimum(np.exp(-1.1 * apart.sum(-1)).sum(1), 1.3)
        return 0.30 + 0.70 * np.clip((np.clip(np.exp(-covered), 0, 1) - 0.10) / 0.65, 0, 1)


def main(out, sheet_path, row, *more):
    given = dict(SETTINGS)
    for each in more:
        key, _, value = each.partition("=")
        if key not in given:
            sys.exit(f"there is no {key}: {', '.join(given)}")
        given[key] = float(value)
    with open(sheet_path + ".json") as file:
        sheet = json.load(file)["metres"]
    tree = Tree(given)
    wood, crown, solid = tree.wood(), tree.crown(sheet, int(row)), tree.solid()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    wood.to_scene("Wood", "bark")
    crown.to_scene("Crown", "leaves")
    for i, piece in enumerate(solid):
        piece.to_scene(f"Solid{i + 1}-convcolonly", "bark")
    bpy.ops.export_scene.gltf(filepath=out, export_vertex_color="ACTIVE", export_yup=True)


if __name__ == "__main__":
    arguments = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    if len(arguments) < 3:
        sys.exit(__doc__)
    main(*arguments)
