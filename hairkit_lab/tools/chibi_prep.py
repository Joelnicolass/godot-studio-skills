# HairKit lab: the examples' character, made ready for the kit's blender/hair_cards.py from a chibi
# base mesh (models/ChiBi_Base.fbx: one mesh, 12 cm tall, no rig, no face). It is scaled to 1 m and
# gets what the script reads: a rig (Root, Neck, Head) the body is skinned to, the group "Scalp"
# where hair grows, chibi eyes on the head bone, the brows' and the lashes' curves, and a braid's.
#   blender -b --factory-startup -P hairkit_lab/tools/chibi_prep.py -- models/ChiBi_Base.fbx models/chibi.blend
# hairkit_lab/tools/make_examples.sh runs it and then the hair script for each example.
import math
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HEIGHT = 1.0
# The rig's joints (m, Blender's axes: -Y is the front).
NECK = Vector((0.0, 0.04, 0.42))
SKULL = Vector((0.0, 0.04, 0.5))
TOP = Vector((0.0, 0.04, 0.95))
# The eyes: their middles' width apart and height, their size (across, up, how far they bulge).
EYE_X = 0.092
EYE_Z = 0.64
EYE_SIZE = Vector((0.066, 0.086, 0.018))
# The brows: from the inner end out, how high and how far out.
BROW_X = (0.052, 0.142)
BROW_Z = 0.732
# The hairline: how high (in the head's own height, -1 to 1) the scalp starts, by the angle round
# the head from the middle of the forehead (0) to the nape (180).
HAIRLINE = (
    (0.0, 0.42), (30.0, 0.36), (55.0, 0.12), (75.0, -0.12),
    (88.0, 0.08), (110.0, 0.08), (135.0, -0.3), (180.0, -0.62),
)


def smooth(e0, e1, x):
    t = min(max((x - e0) / (e1 - e0), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def hairline(angle):
    for (a0, h0), (a1, h1) in zip(HAIRLINE, HAIRLINE[1:]):
        if angle <= a1:
            return h0 + (h1 - h0) * (angle - a0) / (a1 - a0)
    return HAIRLINE[-1][1]


def material(name, rgb, roughness=0.6, emission=None):
    # rgb in linear values, as Blender (and glTF) keep colours.
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 1.0
    return mat


def load_body(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path)
    body = next(ob for ob in bpy.data.objects if ob.type == "MESH")
    for ob in list(bpy.data.objects):
        if ob is not body:
            bpy.data.objects.remove(ob)
    body.data.transform(body.matrix_world)
    body.matrix_world = Matrix.Identity(4)
    zs = [v.co.z for v in body.data.vertices]
    scale = HEIGHT / (max(zs) - min(zs))
    body.data.transform(Matrix.Translation((0.0, 0.0, -min(zs) * scale)) @ Matrix.Scale(scale, 4))
    body.name = body.data.name = "Body"
    body.data.polygons.foreach_set("use_smooth", [True] * len(body.data.polygons))
    body.data.materials.clear()
    body.data.materials.append(material("skin", (0.71, 0.41, 0.29)))
    return body


def head_shape(body):
    # The skull's middle and radii (from the head's vertices, ears left out), and each ear.
    co = [v.co for v in body.data.vertices if v.co.z > SKULL.z + 0.03]
    lo = Vector((min(p.x for p in co), min(p.y for p in co), min(p.z for p in co)))
    hi = Vector((max(p.x for p in co), max(p.y for p in co), max(p.z for p in co)))
    ears = []
    for side in (-1.0, 1.0):
        far = max(p.x * side for p in co)
        tip = [p for p in co if p.x * side > far - 0.02]
        ears.append(sum(tip, Vector()) / len(tip) - Vector((side * 0.01, 0.0, 0.0)))
    centre = (lo + hi) * 0.5
    radii = (hi - lo) * 0.5
    radii.x = max(abs(e.x - centre.x) for e in ears) - 0.02
    return centre, radii, ears


def skin(body, centre, radii, ears):
    groups = {name: body.vertex_groups.new(name=name) for name in ("Scalp", "Root", "Neck", "Head")}
    for v in body.data.vertices:
        p = v.co
        n = Vector([(p[i] - centre[i]) / radii[i] for i in range(3)]).normalized()
        angle = math.degrees(math.atan2(abs(n.x), -n.y))
        ear = min((p - e).length for e in ears)
        scalp = smooth(hairline(angle) - 0.05, hairline(angle) + 0.05, n.z) * smooth(0.055, 0.075, ear)
        if p.z < SKULL.z:
            scalp = 0.0
        # The head above a line from under the chin to the nape, the neck below it, the rest on Root.
        line = SKULL.z - 0.005 + 0.12 * (p.y - 0.04)
        head = smooth(line - 0.012, line + 0.012, p.z)
        round_neck = math.hypot(p.x, p.y - NECK.y)
        neck = smooth(NECK.z - 0.04, NECK.z + 0.04, p.z) * (1.0 - smooth(0.11, 0.15, round_neck))
        for name, w in (("Scalp", scalp), ("Head", head), ("Neck", (1.0 - head) * neck),
                        ("Root", (1.0 - head) * (1.0 - neck))):
            if w > 0.001:
                groups[name].add([v.index], w, "REPLACE")


def rig_for(body):
    rig = bpy.data.objects.new("Rig", bpy.data.armatures.new("Rig"))
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    bones = rig.data.edit_bones
    for name, head, tail, parent in (
        ("Root", Vector((0.0, NECK.y, 0.0)), NECK - Vector((0.0, 0.0, 0.02)), None),
        ("Neck", NECK, SKULL, "Root"),
        ("Head", SKULL, TOP, "Neck"),
    ):
        bone = bones.new(name)
        bone.head, bone.tail, bone.roll = head, tail, 0.0
        if parent:
            bone.parent = bones[parent]
            bone.use_connect = (bone.head - bones[parent].tail).length < 1e-6
    bpy.ops.object.mode_set(mode="OBJECT")
    body.parent = rig
    body.modifiers.new("Rig", "ARMATURE").object = rig
    return rig


def press(tree, x, z):
    # The face's point in front at (x, z), and its normal (toward the front).
    hit, normal, _, _ = tree.ray_cast(Vector((x, -1.0, z)), Vector((0.0, 1.0, 0.0)))
    return hit, normal


def eyes(body, rig, tree):
    bm = bmesh.new()
    shine = bmesh.new()
    for side in (-1.0, 1.0):
        hit, normal = press(tree, side * EYE_X, EYE_Z)
        # Turned to face out of the face, half sunk into it.
        out = normal.normalized()
        across = Vector((0.0, 0.0, 1.0)).cross(out).normalized()
        up = out.cross(across).normalized()
        turn = Matrix((across, -out, up)).transposed().to_4x4()
        middle = hit - out * EYE_SIZE.z * 0.45
        # Radii across, up and out; the shines on the eye's front, the same side for both eyes.
        for target, radii, at in (
            (bm, EYE_SIZE * 0.5, middle),
            (shine, Vector((0.012, 0.014, 0.004)), hit - across * 0.012 + up * 0.016),
            (shine, Vector((0.005, 0.006, 0.003)), hit + across * 0.013 - up * 0.019),
        ):
            made = bmesh.ops.create_uvsphere(target, u_segments=32, v_segments=16, radius=1.0)
            size = Matrix.Diagonal((radii.x, radii.z, radii.y, 1.0))
            bmesh.ops.transform(target, verts=made["verts"], matrix=Matrix.Translation(at) @ turn @ size)
    made = []
    for name, mesh_bm, mat in (
        ("Eyes", bm, material("eyes", (0.035, 0.022, 0.02), 0.12)),
        ("EyeShine", shine, material("eye_shine", (1.0, 1.0, 1.0), 0.3, (1.0, 1.0, 1.0))),
    ):
        mesh = bpy.data.meshes.new(name)
        # Triangles already, sorted, each quad split the same way: Blender's sphere lists its faces
        # in a different order each run, and the export would split them its own way, so the file
        # would change every time.
        mesh_bm.verts.index_update()
        triangles = []
        for face in mesh_bm.faces:
            ring = [v.index for v in face.verts]
            first = ring.index(min(ring))
            ring = ring[first:] + ring[:first]
            triangles += [(ring[0], ring[k], ring[k + 1]) for k in range(1, len(ring) - 1)]
        triangles.sort()
        mesh.from_pydata([v.co.copy() for v in mesh_bm.verts], [], triangles)
        mesh_bm.free()
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
        mesh.materials.append(mat)
        ob = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(ob)
        group = ob.vertex_groups.new(name="Head")
        group.add(list(range(len(mesh.vertices))), 1.0, "REPLACE")
        ob.parent = rig
        ob.modifiers.new("Rig", "ARMATURE").object = rig
        made.append(ob)
    return made


def curves(name, paths):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    for path in paths:
        spline = data.splines.new("POLY")
        spline.points.add(len(path) - 1)
        for point, p in zip(spline.points, path):
            point.co = (p.x, p.y, p.z, 1.0)
    ob = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def face_curves(tree):
    steps = [i / 12 for i in range(13)]
    brows, lashes = [], []
    for side in (-1.0, 1.0):
        # Each brow an arc, highest a little past its middle; each lash line the eye's upper rim, from
        # its inner corner out.
        brow = []
        for u in steps:
            x = BROW_X[0] + (BROW_X[1] - BROW_X[0]) * u
            hit, _ = press(tree, side * x, BROW_Z + 0.014 * math.sin(math.pi * (0.2 + 0.8 * u)) - 0.008 * u)
            if hit is not None:
                brow.append(hit)
        brows.append(brow)
        lash = []
        for u in steps:
            x = EYE_X - math.cos(math.pi * u) * EYE_SIZE.x * 0.49
            hit, _ = press(tree, side * x, EYE_Z + math.sin(math.pi * u) * EYE_SIZE.y * 0.48)
            if hit is not None:
                lash.append(hit)
        lashes.append(lash)
    return curves("BrowCurves", brows), curves("LashCurves", lashes)


def braid_curve(tree):
    # The braid's path: from the back of the head, down along it a little, then hanging straight
    # down behind the back, kept off the head by the braid's thickness.
    path = []
    for z in (0.71, 0.67, 0.63):
        hit, normal, _, _ = tree.ray_cast(Vector((0.0, 1.0, z)), Vector((0.0, -1.0, 0.0)))
        path.append(hit + normal.normalized() * 0.05)
    last = path[-1]
    path += [last - Vector((0.0, 0.0, 0.035 * k)) for k in range(1, 9)]
    return curves("BraidCurve", [path])


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    body = load_body(argv[0])
    centre, radii, ears = head_shape(body)
    skin(body, centre, radii, ears)
    rig = rig_for(body)
    verts = [v.co.copy() for v in body.data.vertices]
    tree = BVHTree.FromPolygons(verts, [tuple(p.vertices) for p in body.data.polygons])
    eyes(body, rig, tree)
    face_curves(tree)
    braid_curve(tree)
    print("CHIBI head centre %s radii %s ears %s" % (tuple(round(x, 3) for x in centre),
                                                    tuple(round(x, 3) for x in radii),
                                                    [tuple(round(x, 3) for x in e) for e in ears]))
    bpy.ops.wm.save_as_mainfile(filepath=argv[1])


main()
