"""Tries the program of the kit from one end to the other, with a toy scan that it makes itself: no need of a real one.

blender -b --factory-startup -P treekit_lab/checks/program_check.py

It prints one line per check and PROGRAM CHECK PASS or FAIL.
"""

import contextlib
import io
import json
import os
import sys
import tempfile

import bpy
import numpy as np

PROGRAM = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "addons", "tree_kit", "blender")
sys.path.insert(0, PROGRAM)
sys.dont_write_bytecode = True

import tree_check  # noqa: E402
import tree_grow  # noqa: E402
import tree_leafage  # noqa: E402
import tree_maker  # noqa: E402

fails = 0


def check(is_well, what):
    global fails
    fails += not is_well
    print("PASS" if is_well else "FAIL", what)


def paint(path, color):
    image = bpy.data.images.new("toy", 8, 8)
    image.pixels.foreach_set(np.tile(np.array([*color, 1.0], np.float32), 64))
    image.filepath_raw, image.file_format = path, "PNG"
    image.save()
    bpy.data.images.remove(image)


def toy_scan(folder):
    """A trunk with ten twigs, each with sixteen leaves: every one a loose piece, as in a scan."""
    parts = {"toy_branches": [], "toy_leaves": []}

    def box(material, start, end, half):
        way = np.array(end, float) - start
        side = np.cross(way, [0.3, 0.2, 0.9])
        side *= half / np.linalg.norm(side)
        up = np.cross(way, side)
        up *= half / np.linalg.norm(up)
        rings = np.linspace(start, end, 12)
        around = np.array([side + up, side - up, -side - up, -side + up])
        points = (rings[:, None] + around[None]).reshape(-1, 3)
        faces = []
        for ring in range(11):
            for corner in range(4):
                a, b = ring * 4 + corner, ring * 4 + (corner + 1) % 4
                faces += [(a, b, b + 4), (a, b + 4, a + 4)]
        parts[material].append((points, np.array(faces)))

    box("toy_branches", [0, 0, 0], [0, 4, 0], 0.08)
    for twig in range(10):
        turn, high = twig * 2.4, 1.5 + twig * 0.22
        way = np.array([np.cos(turn), 0.35, np.sin(turn)])
        foot = np.array([0, high, 0]) + way * [0.08, 0, 0.08]
        box("toy_branches", foot, foot + way, 0.01)
        aside = np.cross(way, [0, 1, 0])
        for leaf in range(16):
            at = foot + way * (0.2 + leaf * 0.05) + aside * 0.012 * (-1) ** leaf
            tip = at + aside * 0.16 * (-1) ** leaf + way * 0.05
            points = np.array([at, (at + tip) / 2 + way * 0.04, tip, (at + tip) / 2 - way * 0.04])
            parts["toy_leaves"].append((points, np.array([(0, 1, 2), (0, 2, 3)])))
    blob, views, accessors, primitives = b"", [], [], []

    def store(values, kind, width):
        nonlocal blob
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": values.nbytes})
        accessors.append({"bufferView": len(views) - 1, "componentType": kind, "count": len(values), "type": width})
        blob += values.tobytes()
        return len(accessors) - 1

    for material, pieces in enumerate(parts.values()):
        starts = np.cumsum([0, *(len(points) for points, _ in pieces)])
        points = np.concatenate([points for points, _ in pieces]).astype(np.float32)
        faces = np.concatenate([faces + start for (_, faces), start in zip(pieces, starts)])
        has = {
            "POSITION": store(points, 5126, "VEC3"),
            "NORMAL": store(np.tile(np.array([0, 0, 1], np.float32), (len(points), 1)), 5126, "VEC3"),
            "TEXCOORD_0": store(np.full((len(points), 2), 0.5, np.float32), 5126, "VEC2"),
        }
        primitives.append(
            {"attributes": has, "indices": store(faces.astype(np.uint32).ravel(), 5125, "SCALAR"), "material": material}
        )
    images = {"branches": (0.4, 0.3, 0.2), "leaves": (0.2, 0.6, 0.1), "normal": (0.5, 0.5, 1.0)}
    for name, color in images.items():
        paint(os.path.join(folder, name + ".png"), color)
    gltf = {
        "asset": {"version": "2.0"},
        "buffers": [{"uri": "toy.bin", "byteLength": len(blob)}],
        "bufferViews": views,
        "accessors": accessors,
        "images": [{"uri": name + ".png"} for name in images],
        "textures": [{"source": i} for i in range(3)],
        "materials": [
            {"name": name, "pbrMetallicRoughness": {"baseColorTexture": {"index": i}}, "normalTexture": {"index": 2}}
            for i, name in enumerate(parts)
        ],
        "meshes": [{"primitives": primitives}],
        "nodes": [{"mesh": 0}],
    }
    with open(os.path.join(folder, "toy.bin"), "wb") as file:
        file.write(blob)
    with open(os.path.join(folder, "toy.gltf"), "w") as file:
        json.dump(gltf, file)


def run(step, recipe, *trees):
    """What the program answers: its exit code, its RESULT and all that it said."""
    said, before = io.StringIO(), sys.argv
    sys.argv = ["blender", "--", step, recipe, *trees]
    with contextlib.redirect_stdout(said):
        code = tree_maker.main()
    sys.argv = before
    lines = said.getvalue().splitlines()
    result = [line[7:] for line in lines if line.startswith("RESULT ")]
    return code, json.loads(result[0]) if result else {}, "\n".join(lines)


def main():
    with tempfile.TemporaryDirectory(prefix="tree_program_") as folder:
        toy_scan(folder)
        oak = {"seed": 2, "tall": 6, "trunk": 3.5, "radius": 0.1, "crown": 0.7, "wide": 1.6, "lobes": 6, "lobe": 0.8}
        oak.update({"lights": 400, "step": 0.2, "full": 0.6})
        bush = {**oak, "tall": 1.5, "trunk": 0.6, "stems": 4, "lean": 0.6, "radius": 0.02, "crown": 0.1, "hang": 0.95}
        bush.update({"wide": 0.8, "lobe": 0.4, "step": 0.1, "card": 0.5, "wave": 0.05, "solid": 0})
        data = {"scans": [{"file": "toy.gltf"}], "folder": "out", "cell_px": 64, "trees": {"oak": oak, "bush": bush}}
        recipe = os.path.join(folder, "recipe.json")

        def write(**changes):
            with open(recipe, "w") as file:
                json.dump({**data, **changes}, file)

        write()
        code, result, said = run("leaves", recipe)
        found = result.get("leaves", [{}])[0]
        check(code == 0 and found.get("count") == 10, f"it takes the ten twigs out of the scan: {found.get('count')}")
        check(os.path.exists(found.get("sheet", "")), "and photographs them small")
        check(all(0.02 < fill < 0.9 for fill in found.get("fills", [0])), f"their leaves show: {found.get('fills')}")

        code, _, said = run("grow", recipe)
        check(code == 1 and "run `leaves`" in said, "with no branches chosen it says what to do")
        data["scans"][0]["branches"] = [0, 99]
        write()
        code, _, said = run("grow", recipe)
        check(code == 1 and "no branch 99" in said, "nor does it take one that is not there")
        data["scans"][0]["branches"] = [0, 1, 2]
        write(trees={"oak": {"tal": 3}})
        code, _, said = run("grow", recipe)
        check(code == 1 and "no tal" in said, "a number with the wrong name is told")

        write()
        code, result, said = run("grow", recipe)
        made = result.get("checked", {})
        check(code == 0 and set(made) == {"oak", "bush"}, "both trees grow")
        told = made["oak"]["notes"]
        check(len(told) == 1 and "thin crown" in told[0], f"it tells of a thin crown, and of nothing else: {told}")
        check(made["oak"]["sky"] <= 0.45, f"as full as asked: {made['oak']['sky']} of sky")
        check(made["oak"]["solid_m"] > 2.3 and made["oak"]["hollow"] < 0.03, "a trunk that stops one")
        check("solid_m" not in made["bush"] and made["bush"]["leaves_from_m"] < 0.5, f"a bush: {made['bush']}")
        out = os.path.join(folder, "out")
        check(os.path.exists(os.path.join(out, "bark_color.png")), "with the bark of the scan")

        def bytes_of(name):
            with open(os.path.join(out, name), "rb") as file:
                return file.read()

        cost = result["costs"]["oak"]
        check(0 < cost["less_triangles"] <= cost["triangles"], f"it says what its leaves cost: {cost}")

        first, sheet = bytes_of("oak.glb"), os.stat(os.path.join(out, "leaves_color.png")).st_mtime_ns
        run("grow", recipe, "oak")
        check(bytes_of("oak.glb") == first, "the same numbers give the same tree")
        check(os.stat(os.path.join(out, "leaves_color.png")).st_mtime_ns == sheet, "the sheet is not made twice")
        write(scans=[])
        code, _, _ = run("grow", recipe, "oak")
        check(code == 0 and bytes_of("oak.glb") == first, "with no scan, from the sheet that is there")
        os.remove(os.path.join(out, "leaves_normal.png"))
        write(scans=[])
        code, result, _ = run("check", recipe, "oak")
        check(code == 0 and "oak" in result["checked"], "to check, the colour of the sheet is enough")
        low = {"lean": 0.55, "crown": 0.2, "hang": 1.0}
        write(trees={"leaning": {**oak, **low}})
        code, result, _ = run("grow", recipe)
        told = [note for note in result["checked"]["leaning"]["notes"] if "walks" in note or "bumps" in note]
        check(code == 0 and not told, f"a leaning trunk with low limbs is as solid as any: {told}")
        write(trees={"oak": {**oak, "seed": 3}})
        run("grow", recipe)
        check(bytes_of("oak.glb") != first, "and another seed, another tree")

        write(trees={"oak": {**oak, "full": 0.98, "lights": 60}})
        _, result, _ = run("grow", recipe)
        told = " ".join(result["checked"]["oak"]["notes"])
        check("do not reach" in told, f"it tells of a crown that does not get to what was asked: {told}")
        meshes = tree_check.read_glb(os.path.join(out, "oak.glb"))
        check(meshes["Wood"]["points"][:, 2].min() > -0.1, "up is up")
        alpha = np.ones((4, 4))
        square = np.array([[[-1, 0, 0], [1, 0, 0], [1, 0, 2]], [[-1, 0, 0], [1, 0, 2], [-1, 0, 2]]], float)
        spots, _ = tree_leafage.leaf_spots(np.concatenate([square, square[..., [1, 0, 2]]]), np.zeros((4, 3, 2)), alpha)
        check(tree_leafage.Outline(spots).sky() < 0.45, "a wall of leaves has little sky")
        sparse = spots[(spots[:, 2] % 0.4) < 0.1]
        check(tree_leafage.Outline(sparse).sky() > 0.6, "and one in stripes, a lot")
        crown = {"uv": np.array([[0.1, 0.1], [0.2, 0.1], [0.1, 0.2]]), "triangles": np.array([[0, 1, 2]])}
        half = np.zeros((64, 128))
        half[:, 64:] = half[:32, :64] = 1
        told = tree_check.thick_branches(crown, half, 1)
        check(told == [(0, 0.5)], f"a branch that fills its cell is told, and only if it is used: {told}")
        numbers = {**tree_grow.SETTINGS}
        check(tree_grow.settings_of("a", {})["tall"] == numbers["tall"], "what is not given is as usual")
    print("PROGRAM CHECK", "PASS" if not fails else f"FAIL: {fails}")
    return min(fails, 1)


if __name__ == "__main__":
    sys.exit(main())
