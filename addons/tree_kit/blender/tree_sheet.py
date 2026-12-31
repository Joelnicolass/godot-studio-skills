"""Photographs the branches of a scan from the front, into one sheet: a row per species, a column per branch.

`choose` makes the small sheet to pick from, with the branches numbered; `photograph`, the one that the trees use: colour
(cut out in alpha) and normals. The stem starts at the bottom middle of its cell. There is no light in it but a little
shade between the leaves: the light is the game's.
"""

import json
import os

import bpy
import numpy as np

FILL = 0.97  # How much of its cell a branch takes.
LIFT = 0.012  # How far from the bottom of the cell the stem starts.
BLACK = 0.012  # Darker than this is air.
CHOOSE_PX = 220
CHOOSE_COLUMNS = 8
GREY = 0.45
# The digits from 0 to 9, each of 3 x 5 dots by rows.
SHAPES = (
    "111101101101111 010110010010111 111001111100111 111001111001111 101101111001001 "
    "111100111001111 111100111101111 111001001001001 111101111101111 111101111001111"
).split()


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


def set_up(picks):
    """The scene with each branch in its cell. `picks`: for each row, the picked branches and which of them."""
    for old in list(bpy.data.objects):
        bpy.data.objects.remove(old)
    branches, metres = [], []
    for row, (picked, chosen) in enumerate(picks):
        metres.append([])
        for column, index in enumerate(chosen):
            branch, side = put_branch(picked, index, column, len(picks) - 1 - row)
            branches.append((branch, picked, index))
            metres[-1].append(round(side, 3))
    return branches, metres


def photograph(picks, cell, color_path, normal_path):
    """The final sheet. Returns how many metres each cell measures, by rows."""
    branches, metres = set_up(picks)
    set_up_camera(max(map(len, metres)), len(metres), cell)
    take_photo(branches, False, color_path)
    take_photo(branches, True, normal_path)
    return metres


def pixels_of(path):
    """An image as rows from above, of RGBA from 0 to 1."""
    image = bpy.data.images.load(path, check_existing=False)
    image.colorspace_settings.name = "Non-Color"
    pixels = np.empty(image.size[0] * image.size[1] * 4, np.float32)
    image.pixels.foreach_get(pixels)
    pixels = pixels.reshape(image.size[1], image.size[0], 4)[::-1]
    bpy.data.images.remove(image)
    return pixels


def save_pixels(pixels, path):
    image = bpy.data.images.new("sheet", pixels.shape[1], pixels.shape[0], alpha=True)
    image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(pixels[::-1].astype(np.float32).ravel())
    image.filepath_raw, image.file_format = path, "PNG"
    image.save()
    bpy.data.images.remove(image)


def write_number(pixels, number, x, y, dot=4):
    for digit in str(number):
        for i, is_on in enumerate(SHAPES[int(digit)]):
            if is_on == "1":
                top, left = y + i // 3 * dot, x + i % 3 * dot
                pixels[top : top + dot, left : left + dot] = 1.0
        x += dot * 4


def choose(picked, path):
    """The small sheet to pick from. Returns how much of its cell each branch fills, from 0 to 1."""
    count = int(picked["count"])
    columns = min(count, CHOOSE_COLUMNS)
    numbers = [list(range(i, min(i + columns, count))) for i in range(0, count, columns)]
    branches, _ = set_up([(picked, row) for row in numbers])
    set_up_camera(columns, len(numbers), CHOOSE_PX)
    take_photo(branches, False, path)
    pixels = pixels_of(path)
    fills = []
    for i in range(count):
        top, left = i // columns * CHOOSE_PX, i % columns * CHOOSE_PX
        fills.append(round(float((pixels[top : top + CHOOSE_PX, left : left + CHOOSE_PX, 3] > 0.5).mean()), 3))
    solid = pixels[..., 3:]
    pixels[..., :3] = pixels[..., :3] * solid + GREY * (1 - solid)
    pixels[..., 3] = 1.0
    for i in range(count):
        write_number(pixels, i, i % columns * CHOOSE_PX + 6, i // columns * CHOOSE_PX + 6)
    save_pixels(pixels, path)
    return fills


def wood_textures(source):
    """The files of the bark that repeats in a scan, the one of its branches: colour and normal, or None."""
    with open(source) as file:
        gltf = json.load(file)
    for material in gltf["materials"]:
        if "branch" in material["name"] and "normalTexture" in material:
            slots = material["pbrMetallicRoughness"]["baseColorTexture"], material["normalTexture"]
            uris = [gltf["images"][gltf["textures"][slot["index"]]["source"]]["uri"] for slot in slots]
            return [os.path.join(os.path.dirname(source), uri) for uri in uris]
    return None
