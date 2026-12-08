# Builds cinematic/krasue/krasue.blend, the krasue of the horror beat with HairKit's hair, which Godot
# imports as it is: from then on the .blend is the krasue, edited by hand in Blender, and running this
# again overwrites it. It starts from the model given for the lab (krasue-girl, its FBX: a floating
# head with its innards hanging below and its own hair, one Idle1 animation) and:
# - puts it in metres (the FBX's root is a hundredth of that) and names its animation Idle1;
# - takes its hair away (the sheets of the bones Bone22 to Bone31);
# - gives it a skull: the model's head is a mask of the face whose back its hair was. An ellipsoid set
#   back inside the mask, on the Bone01 bone, in a dark material of its own (krasue_scalp), with a
#   "Scalp" group where it is not under the face and above a hairline;
# - lays HairKit's hair on that skull with the kit's script (addons/hair_kit/blender/hair_cards.py):
#   long and lank, cards on 24 locks (Hair00.0… under Bone01) the game swings.
# Blender 4.2 or later, headless, from the repo root:
#   blender -b --factory-startup -P meadow_lab/tools/build_krasue.py -- meadow_lab path/to/krasue.fbx
# Blender: z up, the krasue faces -y (glTF and Godot: +z). Metres.
import math
import os
import runpy
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1 :]
LAB = os.path.abspath(argv[0])
FBX = os.path.abspath(argv[1])
OUT = os.path.join(LAB, "cinematic/krasue/krasue.blend")
HAIR_SCRIPT = os.path.join(LAB, "addons/hair_kit/blender/hair_cards.py")
# The bones its own hair hangs on.
HAIR_BONES = {"Bone%02d" % i for i in range(22, 32)}
# The skull behind the face mask: its middle and its radii (m).
SKULL_CENTRE = Vector((0.0, 0.025, 1.49))
SKULL_RADII = Vector((0.07, 0.085, 0.074))
# The hairline, as HairKit's chibi has it: how high (in the skull's own height, -1 to 1) the scalp
# starts, by the angle round the head from the middle of the forehead (0) to the nape (180).
HAIRLINE = ((0.0, 0.42), (30.0, 0.36), (55.0, 0.12), (75.0, -0.12), (88.0, 0.08), (110.0, 0.08),
            (135.0, -0.3), (180.0, -0.62))
# Under the face: the face mask lies within this of the skull, out along its normal (m).
UNDER_FACE_M = 0.08
HAIR_OPTIONS = ["--head", "Skull", "--armature", "girlMain", "--head-bone", "Bone01", "--style", "lank",
                "--length", "0.6", "--save"]


def smooth(e0: float, e1: float, x: float) -> float:
    t = min(max((x - e0) / (e1 - e0), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def hairline(angle: float) -> float:
    for (a0, h0), (a1, h1) in zip(HAIRLINE, HAIRLINE[1:]):
        if angle <= a1:
            return h0 + (h1 - h0) * (angle - a0) / (a1 - a0)
    return HAIRLINE[-1][1]


def load() -> tuple:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=FBX)
    root = bpy.data.objects["girlMain (merge)"]
    root.scale = (1.0, 1.0, 1.0)
    # The FBX's leaf bones and its camera come in as empties: nothing hangs on them.
    for ob in list(bpy.data.objects):
        if ob.type == "EMPTY" and ob is not root:
            bpy.data.objects.remove(ob)
    body = bpy.data.objects["default"]
    body.name = "Body"
    for action in bpy.data.actions:
        if "Idle1" in action.name:
            action.name = "Idle1"
    bpy.context.view_layer.update()
    return body, bpy.data.objects["girlMain"]


def remove_hair(body) -> None:
    # Each of its hair's sheets is a piece of its own, mostly on the hair's bones.
    mesh = body.data
    names = {g.index: g.name for g in body.vertex_groups}
    on_hair = [bool(v.groups) and names[max(v.groups, key=lambda g: g.weight).group] in HAIR_BONES
               for v in mesh.vertices]
    bm = bmesh.new()
    bm.from_mesh(mesh)
    seen = set()
    gone = []
    for start in bm.verts:
        if start.index in seen:
            continue
        piece = [start]
        seen.add(start.index)
        k = 0
        while k < len(piece):
            for edge in piece[k].link_edges:
                other = edge.other_vert(piece[k])
                if other.index not in seen:
                    seen.add(other.index)
                    piece.append(other)
            k += 1
        if sum(on_hair[v.index] for v in piece) > 0.5 * len(piece):
            gone += piece
    bmesh.ops.delete(bm, geom=gone, context="VERTS")
    bm.to_mesh(mesh)
    bm.free()


def add_skull(body, rig):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, radius=1.0)
    skull = bpy.context.active_object
    skull.name = "Skull"
    for v in skull.data.vertices:
        v.co = Vector((v.co.x * SKULL_RADII.x, v.co.y * SKULL_RADII.y, v.co.z * SKULL_RADII.z)) + SKULL_CENTRE
    for poly in skull.data.polygons:
        poly.use_smooth = True
    skull.data.materials.append(bpy.data.materials.new("krasue_scalp"))
    skull.vertex_groups.new(name="Bone01").add(list(range(len(skull.data.vertices))), 1.0, "REPLACE")
    skull.parent = rig
    skull.matrix_parent_inverse = rig.matrix_world.inverted()
    skull.modifiers.new("Armature", "ARMATURE").object = rig
    bpy.context.view_layer.update()
    # The scalp: where the face mask is not over it, above the hairline.
    depsgraph = bpy.context.evaluated_depsgraph_get()
    evaluated = body.evaluated_get(depsgraph)
    mesh = evaluated.to_mesh()
    mw = body.matrix_world
    face = BVHTree.FromPolygons([mw @ v.co for v in mesh.vertices], [tuple(p.vertices) for p in mesh.polygons])
    evaluated.to_mesh_clear()
    scalp = skull.vertex_groups.new(name="Scalp")
    smw = skull.matrix_world
    for v in skull.data.vertices:
        p = smw @ v.co
        out = (smw.to_3x3() @ v.normal).normalized()
        if face.ray_cast(p + out * 0.001, out, UNDER_FACE_M)[0] is not None:
            continue
        n = Vector([(p[i] - SKULL_CENTRE[i]) / SKULL_RADII[i] for i in range(3)]).normalized()
        angle = math.degrees(math.atan2(abs(n.x), -n.y))
        weight = smooth(hairline(angle) - 0.05, hairline(angle) + 0.05, n.z)
        if weight > 0.001:
            scalp.add([v.index], weight, "REPLACE")


def main() -> None:
    body, rig = load()
    remove_hair(body)
    add_skull(body, rig)
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    # The kit's script lays the hair and saves the .blend again.
    sys.argv = [sys.argv[0], "--"] + HAIR_OPTIONS
    runpy.run_path(HAIR_SCRIPT, run_name="__main__")


main()
