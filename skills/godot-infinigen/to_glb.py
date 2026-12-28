"""Turns a heavy procedural .blend into one light, textured .glb for a game.

blender -b scene.blend --python to_glb.py -- --list
blender -b scene.blend --python to_glb.py -- --objects Boulder --tris 3000 --size 1024 --out /ABS/rock.glb

The chosen objects are realized (modifiers and instances), joined and decimated;
colour, roughness, metallic and normal are baked from the full mesh onto the light
one. The origin goes to the middle of the base. The .blend is never saved.
Not for glass, thin leaves or anything rigged: only solid, opaque surfaces.
"""

import argparse
import sys

import bpy
from mathutils import Vector


def parse_args():
    parser = argparse.ArgumentParser(prog="to_glb.py")
    parser.add_argument("--list", action="store_true", help="print the meshes and quit")
    parser.add_argument("--objects", nargs="+", default=[], help="names to export, joined")
    parser.add_argument("--tris", type=int, default=5000, help="triangle budget")
    parser.add_argument("--levels", type=int, default=3, help="cap for subdivision levels")
    parser.add_argument("--size", type=int, default=1024, help="texture side in pixels")
    parser.add_argument("--cage", type=float, default=0.03, help="bake reach, as a part of the size")
    parser.add_argument("--out", help="absolute path of the .glb")
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    return parser.parse_args(argv)


def fail(message):
    print("ERROR:", message)
    sys.exit(1)


def realize_group():
    """A geometry node group that turns instances into real geometry."""
    group = bpy.data.node_groups.new("to_glb_realize", "GeometryNodeTree")
    group.interface.new_socket("Geometry", in_out="INPUT", socket_type="NodeSocketGeometry")
    group.interface.new_socket("Geometry", in_out="OUTPUT", socket_type="NodeSocketGeometry")
    start = group.nodes.new("NodeGroupInput")
    realize = group.nodes.new("GeometryNodeRealizeInstances")
    end = group.nodes.new("NodeGroupOutput")
    group.links.new(start.outputs[0], realize.inputs[0])
    group.links.new(realize.outputs[0], end.inputs[0])
    return group


def full_mesh(sources, levels):
    """A joined copy of everything the sources show when rendered."""
    group = realize_group()
    copies = []
    for source in sources:
        for modifier in source.modifiers:
            # A saved scene may keep heavy modifiers off in the viewport: use the render ones.
            modifier.show_viewport = modifier.show_render
            if modifier.type in {"SUBSURF", "MULTIRES"}:
                modifier.levels = min(modifier.render_levels, levels)
        source.modifiers.new("to_glb_realize", "NODES").node_group = group
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for source in sources:
        evaluated = source.evaluated_get(depsgraph)
        mesh = bpy.data.meshes.new_from_object(evaluated, depsgraph=depsgraph)
        copy = bpy.data.objects.new(source.name + "_full", mesh)
        copy.matrix_world = source.matrix_world.copy()
        bpy.context.scene.collection.objects.link(copy)
        copies.append(copy)
    select(copies, copies[0])
    if len(copies) > 1:
        bpy.ops.object.join()
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return copies[0]


def select(objects, active):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = active


def triangles(mesh):
    return sum(len(polygon.vertices) - 2 for polygon in mesh.polygons)


def lighten(light, budget):
    """Decimates the copy and gives it one set of UVs."""
    select([light], light)
    total = triangles(light.data)
    if total > budget:
        modifier = light.modifiers.new("decimate", "DECIMATE")
        modifier.ratio = budget / total
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    while light.data.uv_layers:
        light.data.uv_layers.remove(light.data.uv_layers[0])
    while light.data.color_attributes:
        light.data.color_attributes.remove(light.data.color_attributes[0])
    light.data.uv_layers.new(name="UVMap")
    bpy.ops.object.shade_smooth()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")


def principled_of(material):
    """The Principled node plugged straight into the output, or None."""
    if not material or not material.node_tree:
        return None, None
    output = material.node_tree.get_output_node("CYCLES")
    if not output or not output.inputs["Surface"].links:
        return None, output
    node = output.inputs["Surface"].links[0].from_node
    return (node if node.type == "BSDF_PRINCIPLED" else None), output


def bake_input(materials, socket_name, image, bake):
    """Bakes one input of the Principled nodes by showing it as light."""
    undo = []
    for material in materials:
        principled, output = principled_of(material)
        tree = material.node_tree
        emission = tree.nodes.new("ShaderNodeEmission")
        socket = principled.inputs[socket_name]
        if socket.links:
            tree.links.new(socket.links[0].from_socket, emission.inputs["Color"])
        elif socket_name == "Base Color":
            emission.inputs["Color"].default_value = socket.default_value
        else:
            emission.inputs["Color"].default_value = [socket.default_value] * 3 + [1.0]
        tree.links.new(emission.outputs[0], output.inputs["Surface"])
        undo.append((tree, emission, principled, output))
    bake("EMIT", image)
    for tree, emission, principled, output in undo:
        tree.links.new(principled.outputs[0], output.inputs["Surface"])
        tree.nodes.remove(emission)


def bake_all(sources, light, size, cage):
    # From the sources themselves: procedural patterns move if the mesh is joined first.
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 4
    scene.cycles.use_denoising = False
    painted = [slot.material for slot in light.material_slots if slot.material]
    material = bpy.data.materials.new(light.name)
    material.use_nodes = True
    tree = material.node_tree
    principled = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    light.data.materials.clear()
    light.data.materials.append(material)
    for polygon in light.data.polygons:
        polygon.material_index = 0
    reach = max(light.dimensions) * cage
    select([*sources, light], light)

    def picture(name, data):
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = bpy.data.images.new(name, size, size, alpha=False, is_data=data)
        return node

    def bake(kind, node):
        tree.nodes.active = node
        filters = {"pass_filter": {"COLOR"}} if kind == "DIFFUSE" else {}
        bpy.ops.object.bake(
            type=kind,
            use_selected_to_active=True,
            cage_extrusion=reach,
            max_ray_distance=reach * 2.0,
            margin=8,
            **filters,
        )

    color = picture("albedo", False)
    roughness = picture("roughness", True)
    normal = picture("normal", True)
    readable = bool(painted) and all(principled_of(m)[0] for m in painted)
    metallic = None
    if readable:
        bake_input(painted, "Base Color", color, bake)
        metallic = picture("metallic", True)
        bake_input(painted, "Metallic", metallic, bake)
    else:
        print("WARNING: a material is not a plain Principled: metallic stays at 0")
        bake("DIFFUSE", color)
    bake("ROUGHNESS", roughness)
    bake("NORMAL", normal)

    bump = tree.nodes.new("ShaderNodeNormalMap")
    tree.links.new(color.outputs["Color"], principled.inputs["Base Color"])
    tree.links.new(roughness.outputs["Color"], principled.inputs["Roughness"])
    if metallic:
        tree.links.new(metallic.outputs["Color"], principled.inputs["Metallic"])
    tree.links.new(normal.outputs["Color"], bump.inputs["Color"])
    tree.links.new(bump.outputs["Normal"], principled.inputs["Normal"])


def rest_on_floor(light):
    corners = [Vector(corner) for corner in light.bound_box]
    low = Vector(min(c[i] for c in corners) for i in range(3))
    high = Vector(max(c[i] for c in corners) for i in range(3))
    base = Vector(((low.x + high.x) / 2.0, (low.y + high.y) / 2.0, low.z))
    for vertex in light.data.vertices:
        vertex.co -= base


def main():
    args = parse_args()
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and not o.hide_render]
    if args.list:
        for obj in meshes:
            x, y, z = obj.dimensions
            print(f"MESH {obj.name!r} {x:.2f} x {y:.2f} x {z:.2f} m")
        return
    if not args.objects or not args.out:
        fail("pass --objects and --out (--list prints the names)")
    names = {obj.name: obj for obj in meshes}
    missing = [name for name in args.objects if name not in names]
    if missing:
        fail(f"not in the scene: {missing}; there is {sorted(names)}")
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")

    sources = [names[name] for name in args.objects]
    light = full_mesh(sources, args.levels)
    before = triangles(light.data)
    if before == 0:
        fail("the chosen objects have no faces")
    lighten(light, args.tris)
    light.name = bpy.path.display_name_from_filepath(args.out).replace(" ", "_")
    light.data.name = light.name
    bake_all(sources, light, args.size, args.cage)
    rest_on_floor(light)
    select([light], light)
    bpy.ops.export_scene.gltf(
        filepath=args.out, export_format="GLB", use_selection=True, export_animations=False
    )
    x, y, z = light.dimensions
    print(f"DONE {args.out}: {before} -> {triangles(light.data)} triangles, {x:.2f} x {y:.2f} x {z:.2f} m")


main()
