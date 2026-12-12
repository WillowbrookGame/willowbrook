"""Original Willow Bank play coins and trays, generated in Blender 5.x."""
import math
from pathlib import Path
import bpy

DIR=Path(__file__).resolve().parent
def material(name, rgb, metallic=.0):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*rgb,1)
    m.use_nodes=True
    bs=m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value=(*rgb,1)
    bs.inputs["Roughness"].default_value=.53
    bs.inputs["Metallic"].default_value=metallic
    return m

def soft(ob,mat,r=.003):
    ob.data.materials.append(mat)
    if r:
        bevel=ob.modifiers.new("Small rounded edges","BEVEL")
        bevel.width=r
        bevel.segments=2
        ob.modifiers.new("Weighted normals","WEIGHTED_NORMAL")
    return ob

def box(name,xyz,dims,mat,r=.003):
    bpy.ops.mesh.primitive_cube_add(size=1,location=xyz)
    ob=bpy.context.object
    ob.name=name
    ob.dimensions=dims
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return soft(ob,mat,r)

def disk(name,z,radius,depth,mat,verts=40):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts,radius=radius,depth=depth,location=(0,0,z))
    ob=bpy.context.object
    ob.name=name
    return soft(ob,mat,.0008)

def stamp(words,z,size,mat,xy=(0,0)):
    bpy.ops.object.text_add(location=(*xy,z))
    ob=bpy.context.object
    ob.data.body=words
    ob.data.align_x="CENTER"
    ob.data.align_y="CENTER"
    ob.data.size=size
    ob.data.extrude=.0003
    ob.data.materials.append(mat)
    bpy.ops.object.convert(target="MESH")

def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)

def export(name):
    bpy.ops.export_scene.gltf(filepath=str(DIR/(name+".glb")),export_format="GLB",export_yup=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
dark=material("Dark stamped letters",(.115,.084,.053),.25)
for denomination,radius,col in (
    (1,.038,(.62,.255,.125)),(5,.041,(.61,.64,.66)),
    (10,.035,(.52,.64,.69)),(25,.044,(.66,.73,.74))):
    coin=material(str(denomination)+" cent alloy", col,.48)
    face=material(str(denomination)+" cent raised face",tuple(min(1,c*1.17) for c in col),.33)
    disk("Raised edge",.004,radius,.009,coin)
    disk("Stamped face",.009,radius-.003,.002,face)
    stamp(str(denomination)+"¢",.0106,radius*.96,dark)
    for a in range(10):
        t=(a+.5)*math.tau/10
        pip=box("Edge dash",(math.cos(t)*(radius-.005),math.sin(t)*(radius-.005),.0101),(.0038,.0011,.0008),dark,0)
        pip.rotation_euler.z=t
    export("coin-"+str(denomination))
    clear()
frame=material("Walnut drawer",(.30,.147,.073))
felt=material("Deep sage felt",(.09,.24,.195))
brass=material("Brushed brass",(.68,.41,.18),.45)
box("Rounded wooden base",(0,0,.008),(.231,.174,.018),frame,.008)
box("Felt bed",(0,0,.017),(.198,.143,.005),felt)
for side in (-1,1):
    box("Long rounded rail",(0,side*.080,.035),(.226,.015,.045),frame,.006)
    box("Short rounded rail",(side*.105,0,.035),(.017,.153,.045),frame,.006)
for x in (-.093,.093):
    for y in (-.064,.064):
        box("Brass corner cap",(x,y,.021),(.012,.011,.004),brass)
export("teller-tray")

for denomination,col in ((1,(.20,.42,.29)),(5,(.29,.36,.54))):
    clear()
    ink=material("$"+str(denomination)+" ink",col)
    paper=material("Parchment",(.72,.78,.58))
    box("Printed outer edge",(0,0,.001),(.124,.068,.002),ink,.0006)
    box("Inset paper",(0,0,.002),(.114,.058,.001),paper,.0005)
    stamp("$"+str(denomination),.003,.043,ink)
    for x in (-.043,.043):
        box("Ornament",(x,0,.003),(.010,.027,.0006),ink,.002)
    export("bill-"+str(denomination))
