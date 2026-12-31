"""Takes whole branches out of a scanned tree: a twig with everything that grows from it, the best ones first.

A scan keeps every leaf and every twig as a loose piece. Each piece hangs from the biggest piece of wood it touches: that
gives the tree back its order, and any twig can be cut off with its leaves. Leaves are the materials with "leaves" in
their name. It needs nothing but what Blender brings.
"""

import json
import os

import numpy as np
from mathutils import kdtree

TOUCH_M = 0.03  # Two pieces this close touch.
NEAREST = 12  # How many points of wood to look at, around each point.
KEEP = 16  # How many branches to take out of a scan.
FEWEST_LEAVES = 6
KINDS = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def read_gltf(path):
    """Material, points, normals, UV and triangles of each part of a .gltf."""
    with open(path) as file:
        gltf = json.load(file)
    folder = os.path.dirname(path)
    blobs = [np.fromfile(os.path.join(folder, each["uri"]), np.uint8) for each in gltf["buffers"]]

    def values(index):
        accessor = gltf["accessors"][index]
        view = gltf["bufferViews"][accessor["bufferView"]]
        width, kind = WIDTHS[accessor["type"]], KINDS[accessor["componentType"]]
        size = width * kind().nbytes
        if view.get("byteStride", size) != size:
            raise ValueError(f"{path}: interleaved buffers are not read")
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        raw = blobs[view["buffer"]][start : start + accessor["count"] * size]
        return raw.view(kind).reshape(accessor["count"], width)

    for node in gltf["nodes"]:
        if "mesh" not in node:
            continue
        for part in gltf["meshes"][node["mesh"]]["primitives"]:
            has = part["attributes"]
            yield (
                gltf["materials"][part["material"]]["name"],
                values(has["POSITION"]).astype(float),
                values(has["NORMAL"]),
                values(has["TEXCOORD_0"]),
                values(part["indices"]).reshape(-1, 3).astype(np.int64),
            )


def join(count, one, other):
    """Which group each of `count` things is in, when `one[i]` and `other[i]` go together."""
    group = np.arange(count)
    while True:
        low = np.minimum(group[one], group[other])
        new = group.copy()
        np.minimum.at(new, group[one], low)
        np.minimum.at(new, group[other], low)
        while not np.array_equal(new, new[new]):
            new = new[new]
        if np.array_equal(new, group):
            return np.unique(group, return_inverse=True)[1].reshape(-1)
        group = new


def loose_pieces(points, triangles):
    """How many pieces do not touch each other, and the piece of each triangle."""
    _, same = np.unique(np.round(points, 5), axis=0, return_inverse=True)
    joined = same.reshape(-1)[triangles]
    used, compact = np.unique(joined, return_inverse=True)
    compact = compact.reshape(-1, 3)
    one, other = np.r_[compact[:, 0], compact[:, 1]], np.r_[compact[:, 1], compact[:, 2]]
    label = join(len(used), one, other)
    return label.max() + 1, label[compact[:, 0]]


class Scan:
    """The scan as pieces: `piece` of each triangle, and `material`, `size` and `is_leaf` of each piece."""

    def __init__(self, path):
        self.materials = []
        points, normals, uvs, triangles, piece, material, size, is_leaf = [], [], [], [], [], [], [], []
        point_count = piece_count = 0
        for name, at, normal, uv, triangle in read_gltf(path):
            pieces, label = loose_pieces(at, triangle)
            corners, owner = at[triangle].reshape(-1, 3), np.repeat(label, 3)
            low, high = np.full((pieces, 3), 1e9), np.full((pieces, 3), -1e9)
            np.minimum.at(low, owner, corners)
            np.maximum.at(high, owner, corners)
            if name not in self.materials:
                self.materials.append(name)
            points.append(at)
            normals.append(normal)
            uvs.append(uv)
            triangles.append(triangle + point_count)
            piece.append(label + piece_count)
            material.append(np.full(pieces, self.materials.index(name)))
            size.append(np.linalg.norm(high - low, axis=1))
            is_leaf.append(np.full(pieces, "leaves" in name))
            point_count += len(at)
            piece_count += pieces
        self.count = piece_count
        self.points, self.normals, self.uvs = map(np.concatenate, (points, normals, uvs))
        self.triangles, self.piece = map(np.concatenate, (triangles, piece))
        self.material, self.size, self.is_leaf = map(np.concatenate, (material, size, is_leaf))
        if not self.is_leaf.any():
            raise ValueError(f'{path}: no material has "leaves" in its name: {", ".join(self.materials)}')
        self._order = np.argsort(self.piece, kind="stable")
        self._starts = np.searchsorted(self.piece[self._order], np.arange(piece_count + 1))

    def triangles_of(self, piece):
        return self._order[self._starts[piece] : self._starts[piece + 1]]

    def corners_of(self, triangles):
        return self.points[self.triangles[triangles]].reshape(-1, 3)

    def mothers(self):
        """What each piece hangs from, the closest bigger piece of wood that it touches, or -1; and from which point."""
        owner = np.full(len(self.points), -1)
        owner[self.triangles.ravel()] = np.repeat(self.piece, 3)
        used = np.flatnonzero(owner >= 0)
        wood = np.flatnonzero((owner >= 0) & ~self.is_leaf[owner])
        tree = kdtree.KDTree(len(wood))
        for i, point in enumerate(self.points[wood].tolist()):
            tree.insert(point, i)
        tree.balance()
        mother, root = np.full(self.count, -1), np.full(self.count, -1)
        closest = np.full(self.count, TOUCH_M)
        wood_owner, size, is_leaf = owner[wood].tolist(), self.size.tolist(), self.is_leaf.tolist()
        for point, at, own in zip(used.tolist(), self.points[used].tolist(), owner[used].tolist()):
            for _, i, far in tree.find_n(at, NEAREST):
                if far >= closest[own]:
                    break
                other = wood_owner[i]
                if other != own and (is_leaf[own] or size[other] > size[own] * 1.02):
                    mother[own], root[own], closest[own] = other, point, far
                    break
        return mother, root


def find_branches(scan, shortest, longest):
    """(score, root, axes, triangles) of each branch between those lengths, the best one first."""
    mother, root_point = scan.mothers()
    children = [[] for _ in range(scan.count)]
    for piece, above in enumerate(mother):
        if above >= 0:
            children[above].append(piece)
    found = []
    for twig in np.flatnonzero(~scan.is_leaf & (scan.size > shortest * 0.35) & (scan.size < longest)):
        own, to_do = [], [twig]
        while to_do:
            piece = to_do.pop()
            own.append(piece)
            to_do += children[piece]
        if sum(scan.is_leaf[own]) < FEWEST_LEAVES:
            continue
        triangles = np.concatenate([scan.triangles_of(piece) for piece in own])
        points = scan.corners_of(triangles)
        if mother[twig] >= 0:
            root = scan.points[root_point[twig]]
        else:
            body = scan.corners_of(scan.triangles_of(twig))
            root = body[body[:, 1].argmin()]
        way = points.mean(0) - root
        way /= max(np.linalg.norm(way), 1e-9)
        along = (points - root) @ way
        length = np.percentile(along, 99.5)
        if not shortest < length < longest or np.percentile(along, 1) < -0.25 * length:
            continue
        around = (points - root) - along[:, None] * way
        _, _, axes = np.linalg.svd(around[:: max(1, len(around) // 4000)], full_matrices=False)
        side, depth = around @ axes[0], around @ axes[1]
        wide, deep = np.percentile(np.abs(side), 99), np.percentile(np.abs(depth), 98)
        full = (np.histogram2d(along / length, side / wide, 12, [[0, 1], [-1, 1]])[0] > 0).mean()
        # Full, not too thin, and flat: it is going to be a card.
        score = full * min(1, length / wide / 2.2 + 0.3) - 0.35 * deep / length
        # Across, along, and towards the camera.
        found.append((score, root, np.stack([axes[0], way, np.cross(axes[0], way)]), triangles))
    return sorted(found, key=lambda each: -each[0])


def cut(source, shortest, longest, out):
    """Writes the best branches of a scan to `out` (.npz). Returns how many there are."""
    scan = Scan(source)
    kept = find_branches(scan, shortest, longest)[:KEEP]
    if not kept:
        raise ValueError(f"{source}: it has no branch between {shortest} and {longest} m")
    data = {"count": len(kept), "mats": np.array(scan.materials), "src": os.path.abspath(source)}
    for i, (_, root, axes, triangles) in enumerate(kept):
        used, own = np.unique(scan.triangles[triangles], return_inverse=True)
        data[f"p{i}"] = (scan.points[used] - root) @ axes.T
        data[f"n{i}"] = scan.normals[used] @ axes.T
        data[f"u{i}"] = scan.uvs[used]
        data[f"t{i}"] = own.reshape(-1, 3)
        data[f"m{i}"] = scan.material[scan.piece[triangles]]
    np.savez(out, **data)
    return len(kept)
