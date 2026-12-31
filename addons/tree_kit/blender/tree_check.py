"""Looks at a finished tree, in its .glb, and says in numbers what gives a tree away: a crown that is thin or flat, a
trunk that one walks through. It works on any .glb with a `Crown` and a `Wood`, wherever it comes from."""

import json
import struct

import bmesh
import numpy as np

import tree_leafage
import tree_scan

KINDS = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
# Past these it shows.
MOST_UP = 0.35
MOST_SKY = 0.18
MOST_SHORT = 0.05  # How far from what was asked a crown may be.
MOST_CELL = 0.28  # A branch that fills more than this of its cell reads as one giant leaf.
MOST_HOLLOW = 0.03
NEAR_BARK_M = 0.04
FOOT_M = 0.1  # What starts lower than this is a trunk.
LAST_RAY_M = 0.02


def read_glb(path):
    """The meshes of a .glb by name, each with its points and what they carry. Up is z, as in Blender."""
    with open(path, "rb") as file:
        data = file.read()
    length = struct.unpack("<I", data[12:16])[0]
    gltf, blob = json.loads(data[20 : 20 + length]), data[28 + length :]

    def values(index):
        accessor = gltf["accessors"][index]
        view = gltf["bufferViews"][accessor["bufferView"]]
        width, kind = WIDTHS[accessor["type"]], KINDS[accessor["componentType"]]
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        return np.frombuffer(blob, kind, accessor["count"] * width, start).reshape(-1, width)

    def z_up(points):
        return np.stack([points[:, 0], -points[:, 2], points[:, 1]], 1).astype(float)

    meshes = {}
    for node in gltf["nodes"]:
        if "mesh" not in node:
            continue
        for part in gltf["meshes"][node["mesh"]]["primitives"]:
            has = part["attributes"]
            meshes[node["name"]] = {
                "points": z_up(values(has["POSITION"])),
                "normals": z_up(values(has["NORMAL"])),
                "uv": values(has["TEXCOORD_0"]) if "TEXCOORD_0" in has else None,
                "triangles": values(part["indices"]).reshape(-1, 3).astype(np.int64),
            }
    return meshes


def hull_planes(points):
    """The planes around some points, as normals and offsets, and how high the lowest corner of its lid is."""
    mesh = bmesh.new()
    for point in points.tolist():
        mesh.verts.new(point)
    bmesh.ops.convex_hull(mesh, input=mesh.verts)
    mesh.normal_update()
    planes = [(*face.normal, face.normal.dot(face.verts[0].co)) for face in mesh.faces]
    most_up = max(face.normal.z for face in mesh.faces)
    lid = min(corner.co.z for face in mesh.faces if face.normal.z > most_up - 0.01 for corner in face.verts)
    middle = points.mean(0)
    mesh.free()
    planes = np.array(planes)
    planes[(planes[:, :3] @ middle) > planes[:, 3]] *= -1
    return planes, lid


def is_inside(points, hulls):
    found = np.zeros(len(points), bool)
    for planes in hulls:
        found |= (points @ planes[:, :3].T <= planes[:, 3] + 1e-4).all(1)
    return found


def solid_numbers(wood, pieces):
    """How high the collider gets, and which share of the wood under that is not solid or is out of it."""
    top = max(piece["points"][:, 2].max() for piece in pieces)
    hulls, lids = zip(*(hull_planes(piece["points"]) for piece in pieces))
    # The end of a trunk that leans is not level: what counts is up to its low side.
    end = min(lid for lid in lids if lid > max(lids) - 0.5)
    here = (wood["points"][:, 2] > 0.06) & (wood["points"][:, 2] < end - 0.05)
    # The trunk and not the limbs: one does walk through a low limb.
    _, label = tree_scan.loose_pieces(wood["points"], wood["triangles"])
    piece = np.zeros(len(wood["points"]), int)
    piece[wood["triangles"].ravel()] = np.repeat(label, 3)
    foot = np.full(label.max() + 1, np.inf)
    np.minimum.at(foot, piece, wood["points"][:, 2])
    if (foot[piece] < FOOT_M).any():
        here &= foot[piece] < FOOT_M
    points, normals = wood["points"][here], wood["normals"][here]
    if not len(points):
        return {"solid_m": round(float(top), 2), "hollow": 0.0, "fat": 0.0}
    # A little higher than the point: on the very seam of two pieces it would be in neither.
    lift = np.array([0, 0, LAST_RAY_M])
    hollow = 1 - is_inside(points - normals * NEAR_BARK_M + lift, hulls).mean()
    fat = is_inside(points + normals * NEAR_BARK_M + lift, hulls).mean()
    return {"solid_m": round(float(top), 2), "hollow": round(float(hollow), 3), "fat": round(float(fat), 3)}


def thick_branches(crown, alpha, rows):
    """Which cells of the sheet a crown uses that are too full, as (branch, how full)."""
    cell = alpha.shape[0] // rows
    middles = crown["uv"][crown["triangles"]].mean(1)
    used = np.unique(np.stack([middles[:, 1] * rows, middles[:, 0] * alpha.shape[1] / cell], 1).astype(int), axis=0)
    fills = [
        (column, float((alpha[row * cell : (row + 1) * cell, column * cell : (column + 1) * cell] > 0.5).mean()))
        for row, column in used.tolist()
    ]
    return [each for each in fills if each[1] > MOST_CELL]


def check(path, alpha, rows=1, asked=None):
    """The numbers of a tree, and `notes`: what is off, in words. `alpha`: its sheet of leaves', by rows from above, and
    how many `rows` it has. `asked`: the numbers it was grown from, if they are known."""
    meshes = read_glb(path)
    if "Crown" not in meshes or "Wood" not in meshes:
        raise ValueError(f"{path}: it has no Crown or no Wood, but {', '.join(meshes)}")
    crown, wood = meshes["Crown"], meshes["Wood"]
    every = np.concatenate([crown["points"], wood["points"]])
    spots, _ = tree_leafage.leaf_spots(crown["points"][crown["triangles"]], crown["uv"][crown["triangles"]], alpha)
    numbers = {
        "tall_m": round(float(every[:, 2].max()), 2),
        "wide_m": round(float(np.ptp(every[:, :2], axis=0).max()), 2),
        "leaves_from_m": round(float(np.percentile(spots[:, 2], 1)), 2),
        "triangles": int(len(crown["triangles"]) + len(wood["triangles"])),
        "crown_triangles": int(len(crown["triangles"])),
        "sky": round(tree_leafage.Outline(spots).sky(), 3),
        "looks_up": round(float(crown["normals"][:, 2].mean()), 3),
    }
    pieces = [mesh for name, mesh in meshes.items() if name.startswith("Solid")]
    if pieces:
        numbers.update(solid_numbers(wood, pieces))
    notes = []
    if numbers["sky"] > MOST_SKY:
        notes.append(f"thin crown: {numbers['sky']:.0%} of it is sky. Raise `full`")
    if asked and numbers["sky"] > 1 - asked["full"] + MOST_SHORT:
        notes.append(
            f"it asks to be {asked['full']:.0%} full and gets to {1 - numbers['sky']:.0%}: its leaves do not reach. "
            "Raise `lights`, or choose branches with more leaves"
        )
    for branch, fill in thick_branches(crown, alpha, rows):
        notes.append(f"giant leaf: branch {branch + 1} of its row fills {fill:.0%} of its cell. Choose another one")
    if numbers["looks_up"] > MOST_UP:
        notes.append(f"flat crown: its normals look up ({numbers['looks_up']:.2f}). Grow it again")
    if numbers.get("hollow", 0) > MOST_HOLLOW:
        notes.append(f"one walks through {numbers['hollow']:.0%} of the trunk under {numbers['solid_m']} m")
    if numbers.get("fat", 0) > MOST_HOLLOW:
        notes.append(f"one bumps into nothing next to {numbers['fat']:.0%} of the wood")
    return {**numbers, "notes": notes}
