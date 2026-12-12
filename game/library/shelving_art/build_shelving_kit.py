"""Build the original low-poly return cart and category books. Blender 5.x."""
import math, sys
from pathlib import Path
import bpy

HERE = Path(__file__).resolve().parent

def material(name, rgb, metallic=0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    bs = m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = (*rgb, 1)
    bs.inputs["Roughness"].default_value = .68
    bs.inputs["Metallic"].default_value = metallic
    return m

def box(name, xyz, dims, mat, bevel=.02):
    bpy.ops.mesh.primitive_cube_add(size=1, location=xyz)
    ob = bpy.context.object
    ob.name = name
    ob.dimensions = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        b = ob.modifiers.new("Soft edges", "BEVEL")
        b.width = bevel
        b.segments = 2
        ob.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    ob.data.materials.append(mat)
    return ob

def cylinder(name, xyz, radius, depth, mat, turn=0, verts=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=xyz, rotation=(turn, 0, 0))
    ob = bpy.context.object
    ob.name = name
    ob.data.materials.append(mat)
    return ob

def export(name):
    bpy.ops.export_scene.gltf(filepath=str(HERE/(name + ".glb")), export_format="GLB", export_yup=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
wood = material("Honey oak", (.43,.22,.105))
frame = material("Sage paint", (.10,.25,.19))
rubber = material("Slate wheels", (.065,.083,.085))
brass = material("Warm brass", (.77,.50,.24), .34)
for x in (-.45,.45):
    for y in (-.245,.245):
        box("Rounded upright", (x,y,.55), (.055,.055,.88), frame)
        cylinder("Caster", (x,y,.105), .10,.055,rubber,math.pi/2)
        cylinder("Brass hub", (x,y-.036,.105), .032,.013,brass,math.pi/2)
for z in (.29,.79):
    box("Oak tray", (0,0,z), (1.01,.62,.075),wood)
    for y in (-.29,.29):
        box("Tray lip", (0,y,z+.048), (1.015,.04,.07),frame)
    for x in (-.48,.48):
        box("End rail", (x,0,z+.053), (.045,.56,.08),frame)
box("Push handle", (.45,0,1.01), (.075,.63,.08), frame)
for y in (-.28,.28):
    box("Handle support", (.45,y,.94), (.048,.05,.17), frame)
# Small brass trim is below the original pickup tray and its box collision.
box("Return cart front brass rail", (0,-.311,.310), (.83,.015,.035), brass, .006)
box("Return cart handle grip", (.45,0,1.048), (.05,.36,.014), wood, .005)
export("returns-cart")
if "--cart-only" in sys.argv:
    sys.exit(0)

for group, color in (("stories",(.62,.18,.155)),("nature",(.10,.35,.50))):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    cloth = material(group+" cloth",color)
    paper = material("Cream page block",(.89,.78,.61))
    gold = material("Stamped gold",(.94,.64,.31),.13)
    box("Page block",(.018,0,.19),(.229,.073,.341),paper,.007)
    for y in (-.048,.048):
        box("Cloth cover",(0,y,.19),(.272,.02,.38),cloth,.009)
    box("Rounded spine",(-.128,0,.19),(.036,.115,.38),cloth,.014)
    for z in (.07,.095,.29,.312):
        box("Spine foil",(-.147,0,z),(.006,.104,.006),gold,.001)
    if group=="stories":
        for angle in (0,math.pi/4, math.pi/2, 3*math.pi/4):
            beam=box("Story sparkle",(.012,-.060,.218),(.014,.008,.122),gold,.003)
            beam.rotation_euler.y=angle
    else:
        leaf=cylinder("Leaf badge",(.006,-.059,.22),.06,.008,gold,math.pi/2)
        leaf.scale.x=.52
        leaf.rotation_euler.y=.50
        beam=box("Leaf vein",(.014,-.065,.215),(.006,.006,.078),cloth,.002)
        beam.rotation_euler.y=.50
    export(group+"-book")
