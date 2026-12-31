"""Takes whole branches out of a scanned tree: a twig with everything that grows from it, the best ones first.

python3 pick_branches.py <model.gltf> <shortest, m> <longest, m> <out.npz>      (needs numpy and scipy)

A scan keeps every leaf and every twig as a loose piece. Each piece hangs from the biggest piece of wood it touches: that
gives the tree back its order, and any twig can be cut off with its leaves. Leaves are the materials with "leaves" in
their name.
"""

import json
import os
import sys

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

TOUCH_M = 0.03  # Two pieces this close touch.
KEEP = 16  # How many branches to write.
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
            sys.exit("interleaved buffers are not read")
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


def loose_pieces(points, triangles):
    """How many pieces do not touch each other, and the piece of each triangle."""
    _, same = np.unique(np.round(points, 5), axis=0, return_inverse=True)
    joined = same.reshape(-1)[triangles]
    count = joined.max() + 1
    ends = np.r_[joined[:, 0], joined[:, 1]], np.r_[joined[:, 1], joined[:, 2]]
    pieces, label = connected_components(coo_matrix((np.ones(len(ends[0])), ends), (count, count)), False)
    return pieces, label[joined[:, 0]]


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
        self._order = np.argsort(self.piece, kind="stable")
        self._starts = np.searchsorted(self.piece[self._order], np.arange(piece_count + 1))

    def triangles_of(self, piece):
        return self._order[self._starts[piece] : self._starts[piece + 1]]

    def corners_of(self, triangles):
        return self.points[self.triangles[triangles]].reshape(-1, 3)

    def mothers(self):
        """What each piece hangs from: the closest bigger piece of wood that it touches, or -1."""
        owner = np.full(len(self.points), -1)
        owner[self.triangles.ravel()] = np.repeat(self.piece, 3)
        used = np.flatnonzero(owner >= 0)
        wood = np.flatnonzero((owner >= 0) & ~self.is_leaf[owner])
        far, near = cKDTree(self.points[wood]).query(self.points[used], k=12, distance_upper_bound=TOUCH_M, workers=-1)
        other = np.where(np.isfinite(far), owner[wood[np.minimum(near, len(wood) - 1)]], -1)
        own = owner[used][:, None]
        is_bigger = self.is_leaf[own] | (self.size[other] > self.size[own] * 1.02)
        far = np.where((other >= 0) & (other != own) & is_bigger, far, 9.0)
        rows, best = np.arange(len(used)), far.argmin(1)
        far, other = far[rows, best], other[rows, best]
        found = np.full(self.count, -1)
        last_wins = np.argsort(-far)
        found[owner[used][last_wins]] = np.where(far[last_wins] < 9, other[last_wins], -1)
        return found


def find_branches(scan, shortest, longest):
    """(score, root, axes, triangles) of each branch between those lengths."""
    mother = scan.mothers()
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
        if sum(scan.is_leaf[own]) < 6:
            continue
        triangles = np.concatenate([scan.triangles_of(piece) for piece in own])
        points, body = scan.corners_of(triangles), scan.corners_of(scan.triangles_of(twig))
        if mother[twig] >= 0:
            holder = cKDTree(scan.corners_of(scan.triangles_of(mother[twig])))
            root = body[holder.query(body)[0].argmin()]
        else:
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


def main(source, shortest, longest, out):
    scan = Scan(source)
    found = find_branches(scan, shortest, longest)
    kept = found[:KEEP]
    data = {"count": len(kept), "mats": np.array(scan.materials), "src": os.path.abspath(source)}
    for i, (_, root, axes, triangles) in enumerate(kept):
        used, own = np.unique(scan.triangles[triangles], return_inverse=True)
        data[f"p{i}"] = (scan.points[used] - root) @ axes.T
        data[f"n{i}"] = scan.normals[used] @ axes.T
        data[f"u{i}"] = scan.uvs[used]
        data[f"t{i}"] = own.reshape(-1, 3)
        data[f"m{i}"] = scan.material[scan.piece[triangles]]
    np.savez(out, **data)
    print(os.path.basename(source), scan.count, "pieces,", len(found), "branches,", len(kept), "kept")


if __name__ == "__main__":
    if len(sys.argv) != 5:
        sys.exit(__doc__)
    main(sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), sys.argv[4])
