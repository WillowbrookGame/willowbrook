"""Original Willowbrook glass elevator cabin. CC0-1.0.

Rebuild:
  blender -b -t 2 --python build_bank_glass_elevator.py -- <out.glb> [<design.blend>]

Cabin floor surface is Godot y=0. Origin is at the center of the cabin;
the opposite +X (street) and -X (roof) doorways are intentionally open.
This script authors visual geometry only; the game owns ride/collision.
"""
import argparse
import math
from pathlib import Path
import sys

import bpy

args = argparse.ArgumentParser(description=__doc__)
args.add_argument("glb", type=Path)
args.add_argument("blend", type=Path, nargs="?")
out = args.parse_args(sys.argv[sys.argv.index("--") + 1:])

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = "METRIC"
cabin = bpy.data.collections.new("Bank Elevator Cabin")
scene.collection.children.link(cabin)


def rgb(hex_color):
    def linear(value):
        chan = value / 255.0
        return chan / 12.92 if chan <= 0.04045 else ((chan + 0.055) / 1.055) ** 2.4
    return tuple(linear(int(hex_color[i:i+2], 16)) for i in (0, 2, 4))


def material(name, color, roughness=0.6, metallic=0.0, alpha=1.0, emissive=0.0):
    mat = bpy.data.materials.new(name)
    c = rgb(color)
    mat.diffuse_color = (*c, alpha)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*c, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Alpha"].default_value = alpha
    if alpha < 1.0:
        # BLENDED maps to GLTF alphaMode BLEND; no refractive dependency in Web preview.
        mat.surface_render_method = "BLENDED"
        mat.use_backface_culling = False
    if emissive:
        bsdf.inputs["Emission Color"].default_value = (*c, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emissive
    return mat


teal = material("Willow Bank | painted deep spruce", "23625d")
trim = material("Willow Bank | warm champagne trim", "d5a96c", 0.38, 0.27)
rubber = material("Willow Bank | non-slip sill", "242f36")
wood = [material(f"Willow Bank | cedar {i+1}", h) for i,h in enumerate(("a8754f", "9d6945", "ae7f57"))]
ceiling = material("Willow Bank | pale ceiling", "f3e2bb")
glass = material("Willow Bank | lightly tinted clear safety glass", "83d1cf", 0.22, 0.0, 0.18)
frosted = material("Willow Bank | etched safety accents", "b5e3d8", 0.37, 0.0, 0.42)
lamp = material("Willow Bank | warm cabin lighting", "ffe5a7", 0.55, 0.0, emissive=0.55)

root = bpy.data.objects.new("Bank_Glass_Elevator", None)
cabin.objects.link(root)


def pos(x, y, height):
    # Blender Z-Up / -Y forward becomes Godot Y-Up / +Z forward.
    return (x, -y, height)


def own(obj, name, mat):
    obj.name = name
    for col in list(obj.users_collection):
        col.objects.unlink(obj)
    cabin.objects.link(obj)
    obj.parent = root
    obj.data.materials.append(mat)


def box(name, x, z, y, dx, dz, dy, mat, fillet=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=pos(x, z, y))
    obj = bpy.context.object
    own(obj, name, mat)
    obj.scale = (dx, dz, dy)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if fillet:
        bevel = obj.modifiers.new("Chamfered edges", "BEVEL")
        bevel.width = fillet
        bevel.segments = 1
        normal = obj.modifiers.new("Planar shading", "WEIGHTED_NORMAL")
        normal.keep_sharp = True
    return obj


def window(name, z):
    # One double-sided flat polygon per pane, rather than overlapping transparent faces.
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([pos(-.785,z,.28), pos(.785,z,.28), pos(.785,z,2.44), pos(-.785,z,2.44)], [], [(0,1,2,3)])
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    own(obj, name, glass)


def surface_accents(z):
    # Repeated little diamond etch marks identify the glass without covering the view.
    center = 1.12
    vertices, faces = [], []
    for x in (-0.38, -0.19, 0, 0.19, 0.38):
        i = len(vertices)
        size = .06 if x == 0 else .028
        vertices.extend([pos(x-size,z,center), pos(x,z,center+size), pos(x+size,z,center), pos(x,z,center-size)])
        faces.append((i, i+1, i+2, i+3))
    name = "Glass safety etch"
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    own(bpy.data.objects.new(name, mesh), name, frosted)


box("Beveled floor pan", 0, 0, -.087, 1.8, 2.30, .154, teal, .036)
box("Cedar floor bed", 0, 0, -.024, 1.694, 2.18, .040, wood[1], .010)
for i in range(7):
    box(f"Floor board {i+1:02}", 0, (i-3)*.304, -.006, 1.661, .295, .012, wood[i%3], .002)
for sign in (-1, 1):
    x, z = sign*.852, sign*1.101
    box("Flush doorway sill", x, 0, -.006, .096, 1.95, .012, rubber, .003)
    for i in range(3):
        box("Sill footing strip", x+(i-1)*.025, 0, .0005, .008, 1.91, .001, trim)
    box("Lower side curb", 0, z, .10, 1.77, .096, .248, teal, .023)
    box("Brass waist rail", 0, sign*1.055, 1.0, 1.66, .062, .061, trim, .017)
    box("Upper glass surround", 0, z, 2.456, 1.73, .094, .095, teal, .019)
    box("Canopy belt", 0, z, 2.543, 1.79, .025, .032, trim, .006)
    window("Single-panel panoramic safety glass", z)
    surface_accents(z + sign * .0009)
    for other in (-1, 1):
        box("Corner mullion", x, other*1.10, 1.225, .096, .10, 2.448, teal, .022)
    box("Door header", x, 0, 2.448, .10, 2.29, .144, teal, .021)
    box("Door header fascia", sign*.891, 0, 2.448, .018, .78, .080, trim, .008)
    for channel in range(3):
        box("Header indicator", sign*.905, (channel-1)*.10, 2.449, .008, .053, .030, lamp, .005)
box("Beveled canopy", 0, 0, 2.554, 1.835, 2.31, .160, teal, .044)
box("Cream interior ceiling", 0, 0, 2.467, 1.53, 1.99, .045, ceiling, .014)
for sign in (-1, 1):
    box("Recessed warm strip light", sign*.51, 0, 2.440, .065, 1.73, .032, lamp, .012)
box("Crown carriage cap", 0, 0, 2.626, .85, 1.01, .058, teal, .021)
for sign in (-1, 1):
    box("Carriage bracket", sign*.32, 0, 2.659, .23, .27, .038, trim, .010)

# Join opaque pieces by material after applying chamfers, while keeping the source
# .blend editable and preserving individual single-sided glass layers in the GLB.
bpy.context.view_layer.update()
if out.blend:
    out.blend.parent.mkdir(parents=True, exist_ok=True)
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            space = area.spaces.active
            space.shading.type = "MATERIAL"
            space.region_3d.view_distance = 5.2
            space.region_3d.view_location = (0, 0, 1.22)
    bpy.ops.wm.save_as_mainfile(filepath=str(out.blend.resolve()))

groups = {}
for obj in cabin.objects:
    if obj.type == "MESH":
        groups.setdefault(obj.data.materials[0], []).append(obj)

for mat, objs in groups.items():
    if mat in (glass, frosted):
        continue
    for obj in objs:
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        for mod in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    objs[0].name = mat.name.split(" | ", 1)[-1].replace(" ", "_").title()

out.glb.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(out.glb.resolve()), export_format="GLB",
                          export_yup=True, export_animations=False, export_lights=False,
                          export_cameras=False, export_apply=False)
