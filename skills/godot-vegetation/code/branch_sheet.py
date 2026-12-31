"""Photographs the branches of pick_branches.py from the front, into one sheet: a row per species, a column per branch.

blender -b -P branch_sheet.py -- <out> <pixels per branch> <picked.npz>:<i>,<i>,... [<picked.npz>:<i>,...]

Writes <out>_color.png (cut out in alpha), <out>_normal.png and <out>.json, with how many metres each cell measures. The
stem starts at the bottom middle of its cell. First run it small, with every branch, and choose by eye.
"""

import json
import os
import sys

import bpy
import numpy as np

FILL = 0.97  # How much of its cell a branch takes.
LIFT = 0.012  # How far from the bottom of the cell the stem starts.
BLACK = 0.012  # Darker than this is air.


class Nodes:
    """The nodes of a new material, built with less writing."""

    def __init__(self, name):
        self.material = bpy.data.materials.new(name)
        self.material.use_nodes = True
        self.tree = self.material.node_tree
        self.tree.nodes.clear()
        self.link = self.tree.links.new

    def add(self, kind, **settings):
        node = self.tree.nodes.new("ShaderNode" + kind)
        for name, value in settings.items():
            setattr(node, name, value)
        return node

    def math(self, operation, *values):
        node = self.add("Math", operation=operation)
        for socket, value in zip(node.inputs, values):
            if isinstance(value, bpy.types.NodeSocket):
                self.link(value, socket)
            else:
                socket.default_value = value
        return node.outputs[0]


def photo_material(source, name, is_normal):
    """The scan's material with no light on it: its colour, or its normals as a colour."""
    folder = os.path.dirname(source)
    with open(source) as file:
        gltf = json.load(file)
    given = next(each for each in gltf["materials"] if each["name"] == name)

    def image(slot):
        uri = gltf["images"][gltf["textures"][slot["index"]]["source"]]["uri"]
        return bpy.data.images.load(os.path.join(folder, uri), check_existing=True)

    nodes = Nodes(name)
    link = nodes.link
    color = nodes.add("TexImage", image=image(given["pbrMetallicRoughness"]["baseColorTexture"]))
    glow = nodes.add("Emission")
    if is_normal:
        relief = nodes.add("TexImage", image=image(given["normalTexture"]))
        relief.image.colorspace_settings.name = "Non-Color"
        normal, half = nodes.add("NormalMap"), nodes.add("VectorMath", operation="SCALE")
        lifted = nodes.add("VectorMath", operation="ADD")
        link(relief.outputs[0], normal.inputs["Color"])
        link(normal.outputs[0], half.inputs[0])
        half.inputs["Scale"].default_value = 0.5
        link(half.outputs[0], lifted.inputs[0])
        lifted.inputs[1].default_value = (0.5, 0.5, 0.5)
        link(lifted.outputs[0], glow.inputs[0])
    else:
        # A little shade between the leaves, never the sun's: the light is the game's.
        shade = nodes.add("AmbientOcclusion", samples=8)
        shade.inputs["Distance"].default_value = 0.08
        link(color.outputs["Color"], glow.inputs[0])
        link(nodes.math("ADD", nodes.math("MULTIPLY", shade.outputs["AO"], 0.6), 0.4), glow.inputs[1])
    end = glow.outputs[0]
    if "leaves" in name or "twigs" in name:
        # They come cut out over black, with no alpha of their own.
        parts, mix, hole = nodes.add("SeparateColor"), nodes.add("MixShader"), nodes.add("BsdfTransparent")
        link(color.outputs["Color"], parts.inputs[0])
        brightest = nodes.math("MAXIMUM", nodes.math("MAXIMUM", *parts.outputs[:2]), parts.outputs[2])
        link(nodes.math("GREATER_THAN", brightest, BLACK), mix.inputs[0])
        link(hole.outputs[0], mix.inputs[1])
        link(end, mix.inputs[2])
        end = mix.outputs[0]
    link(end, nodes.add("OutputMaterial").inputs[0])
    return nodes.material


def put_branch(picked, index, column, row_from_below):
    """One branch in its cell, of side 1. Returns the object and how many metres the cell measures."""
    points, uv, triangles = (picked[f"{key}{index}"] for key in "put")
    low, high = np.percentile(points[:, 1], 0.1), points[:, 1].max()
    side = max((high - low) / FILL, np.abs(points[:, 0]).max() * 2 / FILL)
    placed = np.stack([points[:, 0], points[:, 1] - low, points[:, 2]], 1) / side
    placed += [column, row_from_below + LIFT - 0.5, 0]
    mesh = bpy.data.meshes.new("branch")
    mesh.from_pydata(placed.tolist(), [], triangles.tolist())
    flipped = uv[triangles.ravel()] * [1, -1] + [0, 1]  # glTF counts v from above, Blender from below.
    mesh.uv_layers.new(name="uv").data.foreach_set("uv", flipped.astype(np.float32).ravel())
    mesh.shade_smooth()
    mesh.normals_split_custom_set_from_vertices(picked[f"n{index}"].tolist())
    branch = bpy.data.objects.new("branch", mesh)
    bpy.context.scene.collection.objects.link(branch)
    return branch, float(side)


def set_up_camera(columns, rows, cell):
    scene = bpy.context.scene
    camera = bpy.data.cameras.new("camera")
    camera.type, camera.ortho_scale = "ORTHO", max(columns, rows)
    eye = bpy.data.objects.new("camera", camera)
    eye.location = (columns / 2 - 0.5, rows / 2 - 0.5, 5)
    scene.collection.objects.link(eye)
    scene.camera = eye
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 12
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 1
    scene.cycles.transparent_max_bounces = 48
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.resolution_x, scene.render.resolution_y = cell * columns, cell * rows


def take_photo(branches, is_normal, path):
    scene, made = bpy.context.scene, {}
    for branch, picked, index in branches:
        source, slots = str(picked["src"]), branch.data.materials
        slots.clear()
        for name in map(str, picked["mats"]):
            if (source, name) not in made:
                made[source, name] = photo_material(source, name, is_normal)
            slots.append(made[source, name])
        # After: clearing the materials sets them all to 0.
        branch.data.polygons.foreach_set("material_index", picked[f"m{index}"].astype(np.int32))
    scene.view_settings.view_transform = "Raw" if is_normal else "Standard"
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main(out, cell, *rows):
    out, cell = os.path.abspath(out), int(cell)
    chosen = []
    for row in rows:
        path, picks = row.rsplit(":", 1)
        chosen.append((np.load(path), [int(each) for each in picks.split(",")]))
    for old in list(bpy.data.objects):
        bpy.data.objects.remove(old)
    branches, metres = [], []
    for row, (picked, picks) in enumerate(chosen):
        metres.append([])
        for column, index in enumerate(picks):
            branch, side = put_branch(picked, index, column, len(chosen) - 1 - row)
            branches.append((branch, picked, index))
            metres[-1].append(round(side, 3))
    set_up_camera(max(map(len, metres)), len(metres), cell)
    take_photo(branches, False, out + "_color.png")
    take_photo(branches, True, out + "_normal.png")
    with open(out + ".json", "w") as file:
        json.dump({"metres": metres}, file)
    print("SHEET", metres)


if __name__ == "__main__":
    given = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    if len(given) < 3:
        sys.exit(__doc__)
    main(*given)
