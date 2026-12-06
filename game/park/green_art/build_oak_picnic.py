"""Generate the shared Willowbrook oak-and-iron picnic table (dimensions in meters).

From the repository root:
  blender -b -t 2 --factory-startup --python game/park/green_art/build_oak_picnic.py
"""
from pathlib import Path
from math import pi
import bpy
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, rgb, roughness, metallic=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb, 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


iron = material("Deep green cast iron", (.10, .218, .183), .26, .58)
hardware = material("Dark iron carriage bolts", (.068, .12, .104), .36, .66)
oak = [
    material("Oiled oak %d" % i, rgb, .42)
    for i, rgb in enumerate(((.46, .24, .10), (.55, .30, .13), (.39, .19, .07)))
]


def box(name, center, dims, mat, bevel=.012):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    ob = bpy.context.object
    ob.name = name
    ob.dimensions = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    ob.data.materials.append(mat)
    mod = ob.modifiers.new("Softened casting edges", "BEVEL")
    mod.width = bevel
    mod.segments = 2
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return ob


def tube(name, path, radius):
    spline = bpy.data.curves.new(name, "CURVE")
    spline.dimensions = "3D"
    spline.resolution_u = 4
    spline.bevel_depth = radius
    spline.bevel_resolution = 2
    spline.use_fill_caps = True
    stroke = spline.splines.new("BEZIER")
    stroke.bezier_points.add(len(path) - 1)
    for bp, coordinate in zip(stroke.bezier_points, path):
        bp.co = coordinate
        bp.handle_left_type = bp.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, spline)
    bpy.context.collection.objects.link(obj)
    spline.materials.append(iron)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.convert(target="MESH")
    return bpy.context.object


def bolt(x, y, z):
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=.010, depth=.004, location=(x,y,z))
    obj = bpy.context.object
    obj.name = "Inset carriage bolt"
    obj.data.materials.append(hardware)
    return obj


def batch(name, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    objects[0].name = name


# Blender X = cross-table width; Blender Z = height. The existing Skyhill
# collider is 2.02 x .78 x 1.64m. Seat markers must stay centered on the
# paired plank assemblies at x +/- .86 and top .468m.
table = []
metal = []
bolts = []
for i in range(6):
    x = (i - 2.5) * .146
    table.append(box("Rounded tabletop plank", (x, 0, .746), (.138, 1.592, .068), oak[(i+1)%3]))
    for y in (-.56, .56):
        bolts.append(bolt(x, y, .778))
batch("OakTabletop", table)
for side, name in ((1, "EastOakSlats"), (-1, "WestOakSlats")):
    group = []
    # The central slat is deliberately under the actual sit marker.
    for i, x in enumerate((.744, .86, .968)):
        width = .103 if i != 2 else .076
        group.append(box("Rounded seat slat", (side*x,0,.437), (width,1.57,.062), oak[i], .016))
        for y in (-.56,.56):
            bolts.append(bolt(side*x,y,.466))
    batch(name, group)
    for y in (-.56,.56):
        metal.append(box("Tabletop bracket", (side*.192,y,.700), (.36,.095,.029), iron))
        metal.append(box("Seat bracket", (side*.848,y,.390), (.309,.098,.034), iron))
        metal.append(box("Cast foot", (side*.377,y,.024), (.20,.133,.048), iron,.015))
        metal.append(box("Seat support foot", (side*.885,y,.023), (.155,.125,.046), iron,.015))
        metal.append(tube("Swept table trestle", [(side*.377,y,.040),(side*.333,y,.190),(side*.251,y,.385),(side*.179,y,.579),(side*.165,y,.697)],.041))
        metal.append(tube("Curved outer seat brace", [(side*.885,y,.039),(side*.833,y,.175),(side*.820,y,.300),(side*.862,y,.390)],.033))
        metal.append(tube("Arched table-to-seat brace", [(side*.338,y,.18),(side*.510,y,.210),(side*.674,y,.320),(side*.785,y,.389)],.027))
metal.append(box("Lengthwise iron stretcher", (0,0,.35), (.083,1.12,.075), iron))
for y in (-.56,.56):
    metal.append(box("Cross frame", (0,y,.503), (.542,.092,.067), iron))
batch("CastIronTrestle", metal)
batch("CarriageBolts", bolts)

bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name("oak-picnic.glb")),
    export_format="GLB", export_apply=True, export_lights=False, export_cameras=False,
    export_yup=True)
