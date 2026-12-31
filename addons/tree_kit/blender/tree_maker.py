"""Makes trees out of scans, from a recipe. It needs Blender 4.2 or newer and nothing else, and no game engine.
With --factory-startup, the add-ons that one has in Blender stay out of it.

blender -b --factory-startup -P tree_maker.py -- <step> <recipe.json> [<tree> ...]

  leaves   takes branches out of the scans, to choose by eye
  grow     the sheet of leaves and the trees, as .glb
  check    what gives a tree away, in numbers

The recipe, with its files from where it is itself:

{
  "scans": [{"file": "scans/tree_small_02/tree_small_02_2k.gltf", "branches": [2, 5, 6, 4]}],
  "folder": "trees",
  "trees": {"tall_a": {"leaves": 0, "seed": 1, "tall": 24, "trunk": 16}}
}

Also "branch_m": [0.6, 1.5], how long the branches are, and "cell_px": 1024, the pixels of each one. README.md says what
each number of a tree does. The last line says RESULT and what was made, as JSON.
"""

import hashlib
import json
import os
import shutil
import sys
import tempfile

import numpy as np

# Nothing is left behind next to the program: it lives in a game.
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import tree_check  # noqa: E402
import tree_grow  # noqa: E402
import tree_scan  # noqa: E402
import tree_sheet  # noqa: E402

DEAR = 0.7  # A crown a bit thinner that takes less than this is told.
ALPHA_PX = 128  # Enough pixels per branch to measure a crown.
KNOWN = {"scans", "folder", "trees", "branch_m", "cell_px"}


class Recipe:
    def __init__(self, path):
        self.path = os.path.abspath(path)
        with open(path, encoding="utf-8") as file:
            data = json.load(file)
        unknown = sorted(set(data) - KNOWN)
        if unknown:
            raise ValueError(f"{path}: there is no {', '.join(unknown)}. There is {', '.join(sorted(KNOWN))}")
        self.shortest, self.longest = data.get("branch_m", (0.6, 1.5))
        self.cell_px = int(data.get("cell_px", 1024))
        self.folder = self.file(data.get("folder", "trees"))
        self.scans = [self.file(each["file"]) for each in data.get("scans", [])]
        self.branches = [list(each.get("branches", [])) for each in data.get("scans", [])]
        self.trees = {name: tree_grow.settings_of(name, given) for name, given in data.get("trees", {}).items()}

    def file(self, path):
        return os.path.normpath(os.path.join(os.path.dirname(self.path), path))

    def chosen(self, names):
        missing = [name for name in names if name not in self.trees]
        if missing:
            raise ValueError(f"the recipe has no {', '.join(missing)}. It has {', '.join(self.trees)}")
        return {name: self.trees[name] for name in names or self.trees}

    def out(self, name):
        return os.path.join(self.folder, name)


def work_folder():
    """What can be made again: the branches taken out of each scan."""
    folder = os.path.join(tempfile.gettempdir(), "tree_maker")
    os.makedirs(folder, exist_ok=True)
    return folder


def branches_of(recipe, index):
    """The branches of a scan, taken out of it the first time only. Returns where they are."""
    scan = recipe.scans[index]
    if not os.path.exists(scan):
        raise ValueError(f"there is no scan {scan}")
    about = os.stat(scan)
    mark = f"{scan} {about.st_mtime_ns} {about.st_size} {recipe.shortest} {recipe.longest}"
    path = os.path.join(work_folder(), hashlib.sha1(mark.encode()).hexdigest()[:16] + ".npz")
    if not os.path.exists(path):
        print("TREES taking the branches out of", os.path.basename(scan), flush=True)
        tree_scan.cut(scan, recipe.shortest, recipe.longest, path[:-4] + ".part.npz")
        os.replace(path[:-4] + ".part.npz", path)
    return path


def leaves(recipe, names):
    """The small sheets to choose from, one per scan."""
    made = []
    for index, scan in enumerate(recipe.scans):
        path = branches_of(recipe, index)
        sheet = path[:-4] + ".png"
        with np.load(path) as picked:
            fills = tree_sheet.choose(picked, sheet)
        made.append({"scan": scan, "sheet": sheet, "count": len(fills), "fills": fills})
        print("TREES choose by eye in", sheet, flush=True)
    return {"leaves": made}


def make_sheet(recipe):
    """The sheet of leaves, unless it is there already. Returns how many metres each cell measures."""
    paths = [branches_of(recipe, index) for index in range(len(recipe.scans))]
    mark = json.dumps([[os.path.basename(path) for path in paths], recipe.branches, recipe.cell_px])
    notes, color, normal = (recipe.out(name) for name in ("leaves.json", "leaves_color.png", "leaves_normal.png"))
    if os.path.exists(notes) and os.path.exists(color) and (os.path.exists(normal) or not recipe.scans):
        with open(notes, encoding="utf-8") as file:
            known = json.load(file)
        # With no scans the sheet is what there is: a game keeps it and not the scans.
        if known.get("made_from") == mark or not recipe.scans:
            return known["metres"]
    if not recipe.scans:
        raise ValueError(f"there are no scans in the recipe, nor a sheet in {recipe.folder}")
    picks = []
    for path, chosen in zip(paths, recipe.branches):
        picked = np.load(path)
        if not chosen:
            raise ValueError("a scan has no `branches`: run `leaves`, look at its sheet and write the numbers")
        if max(chosen) >= int(picked["count"]) or min(chosen) < 0:
            raise ValueError(f"there is no branch {max(chosen)}: they go from 0 to {int(picked['count']) - 1}")
        picks.append((picked, chosen))
    print("TREES photographing", sum(map(len, recipe.branches)), "branches", flush=True)
    metres = tree_sheet.photograph(picks, recipe.cell_px, color, normal)
    with open(notes, "w", encoding="utf-8") as file:
        json.dump({"metres": metres, "made_from": mark}, file)
    copy_bark(recipe)
    return metres


def copy_bark(recipe):
    """The bark of the first scan that has one that repeats, unless the folder has its own."""
    if os.path.exists(recipe.out("bark_color.jpg")):
        return
    for scan in recipe.scans:
        found = tree_sheet.wood_textures(scan)
        if found:
            for path, name in zip(found, ("bark_color", "bark_normal")):
                shutil.copy(path, recipe.out(name + os.path.splitext(path)[1]))
            return


def alpha_of(recipe, metres):
    """Where the sheet has a leaf, small: enough to measure."""
    alpha = tree_sheet.pixels_of(recipe.out("leaves_color.png"))[..., 3]
    step = max(1, alpha.shape[0] // len(metres) // ALPHA_PX)
    high, wide = alpha.shape[0] // step * step, alpha.shape[1] // step * step
    return alpha[:high, :wide].reshape(high // step, step, wide // step, step).mean((1, 3))


def grow(recipe, names):
    os.makedirs(recipe.folder, exist_ok=True)
    trees = recipe.chosen(names)
    metres = make_sheet(recipe)
    alpha = alpha_of(recipe, metres)
    made, costs = [], {}
    for name, given in trees.items():
        if not 0 <= int(given["leaves"]) < len(metres):
            raise ValueError(f"{name}: there are no leaves {given['leaves']}: the sheet has {len(metres)} rows, from 0")
        costs[name] = tree_grow.grow(given, metres, alpha, recipe.out(name + ".glb"))
        made.append(recipe.out(name + ".glb"))
        print("TREES grown", name, flush=True)
    checked = check(recipe, names)["checked"]
    for name, cost in costs.items():
        if cost["less_triangles"] < cost["triangles"] * DEAR:
            print(
                f"TREES {name}: with `full` {cost['less']} its leaves take {cost['less_triangles']} triangles "
                f"instead of {cost['triangles']}. Worth it if there are many of it",
                flush=True,
            )
    return {"trees": made, "checked": checked, "costs": costs}


def check(recipe, names):
    metres = make_sheet(recipe)
    alpha, checked = alpha_of(recipe, metres), {}
    for name, given in recipe.chosen(names).items():
        path = recipe.out(name + ".glb")
        if not os.path.exists(path):
            raise ValueError(f"{name} is not grown yet")
        numbers = checked[name] = tree_check.check(path, alpha, len(metres), given)
        told = ", ".join(f"{key} {value}" for key, value in numbers.items() if key != "notes")
        print("TREES", name, "OK" if not numbers["notes"] else "LOOK", told, flush=True)
        for note in numbers["notes"]:
            print("TREES   ", note, flush=True)
    return {"checked": checked}


STEPS = {"leaves": leaves, "grow": grow, "check": check}


def main():
    given = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    if len(given) < 2 or given[0] not in STEPS:
        print(__doc__)
        return 1
    try:
        result = STEPS[given[0]](Recipe(given[1]), given[2:])
    except (ValueError, OSError, json.JSONDecodeError) as error:
        print("ERROR:", error)
        return 1
    print("RESULT", json.dumps(result))
    return 0


if __name__ == "__main__":
    sys.exit(main())
