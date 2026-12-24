"""Build Willowbrook's original push mower in Blender 5.x."""
from pathlib import Path
import math
import bpy

DIR=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(name,rgb,metal=0):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*rgb,1)
    m.use_nodes=True
    bs=m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value=(*rgb,1)
    bs.inputs["Roughness"].default_value=.57
    bs.inputs["Metallic"].default_value=metal
    return m

leaf=mat("Willow teal enamel",(.09,.36,.29),.15)
lime=mat("Mint pinstriping",(.42,.66,.35))
black=mat("Charcoal rubber",(.047,.058,.053))
iron=mat("Steel hardware",(.28,.33,.32),.55)
yellow=mat("Warm safety yellow",(.93,.62,.18))
badge=mat("Ivory badge",(.91,.86,.65))
fabric=mat("Collection bag olive",(.16,.25,.18))

def apply(o,m,r=0):
    o.data.materials.append(m)
    if r:
        mod=o.modifiers.new("Soft workshop edges","BEVEL")
        mod.width=r
        mod.segments=1
        o.modifiers.new("Weighted normals","WEIGHTED_NORMAL")
    return o

def box(name,pos,scale,m,r=.02):
    bpy.ops.mesh.primitive_cube_add(size=1,location=pos)
    o=bpy.context.object
    o.name=name
    o.dimensions=scale
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return apply(o,m,r)

def cyl(name,pos,dims,m,rotation=(0,0,0),verts=16,r=.01):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts,radius=1,depth=1,location=pos,rotation=rotation)
    o=bpy.context.object
    o.name=name
    # Scale in local coordinates so cylinders stay round after rotating.
    o.scale=dims
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return apply(o,m,r)

from mathutils import Vector
def rod(name,a,b,r,m):
    a,b=Vector(a),Vector(b)
    ob=cyl(name,(a+b)*.5,(r,r,(b-a).length),m,verts=10,r=0)
    ob.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
    return ob

# The pushing direction is Blender +Y / Godot -Z.
box("Stamped cutting shroud",(0,.08,.157),(.74,.62,.13),leaf,.085)
box("Front mint lip",(0,.357,.164),(.57,.054,.056),lime,.023)
box("Safety stripe",(0,.384,.159),(.22,.014,.022),yellow,.005)
# Vented motor with a raised starter, a sun-yellow pull knob and a canvas bag.
box("Motor base",(0,.09,.239),(.46,.4,.07),black,.032)
box("Enamel cowling",(0,.09,.312),(.42,.38,.134),leaf,.058)
for side in (-1,1):
    for i in range(4):
        box("Louvre",(side*.209,.024+i*.042,.318),(.011,.022,.052),black,0)
cyl("Starter ring",(0,.09,.377),(.153,.153,.038),badge)
cyl("Recoil",(0,.09,.402),(.132,.132,.037),black)
for i in range(12):
    a=math.tau*i/12
    box("Fan rib",(.098*math.cos(a),.09+.098*math.sin(a),.42),(.045,.012,.008),iron,0).rotation_euler.z=a
cyl("Starter badge",(0,.09,.424),(.066,.066,.024),yellow)
rod("Pull cord",(0,-.093,.34),(0,-.146,.401),.009,black)
rod("Pull knob",(-.06,-.146,.401),(.06,-.146,.401),.017,yellow)
box("Clipping catcher",(0,-.347,.254),(.47,.414,.256),fabric,.041)
box("Catcher lid",(0,-.347,.38),(.49,.435,.056),leaf,.025)
box("Catcher trim",(0,-.347,.36),(.495,.438,.018),lime,.008)
for side in (-1,1):
    box("Canvas seam",(side*.15,-.553,.251),(.022,.014,.176),lime,.006)
    rod("Lower handle",(side*.238,-.137,.231),(side*.277,-.515,.463),.019,iron)
    rod("Upper handle",(side*.277,-.515,.463),(side*.27,-.8,.58),.018,iron)
    cyl("Hinge",(side*.277,-.515,.463),(.042,.042,.061),yellow,(0,math.pi/2,0))
    rod("Bail link",(side*.16,-.8,.58),(side*.16,-.753,.608),.012,yellow)
rod("Handle grip",(-.292,-.8,.58),(.292,-.8,.58),.029,black)
rod("Safety bail",(-.16,-.753,.608),(.16,-.753,.608),.013,yellow)

# Bake rounded edges and batch fixed parts. Only the four axles move.
def combine(parts,name):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in parts:
        ob.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    bpy.context.object.name=name
    return bpy.context.object

combine(list(bpy.context.scene.objects),"Willow deck")
for side in (-1,1):
    for back in (False,True):
        y=-.259 if back else .280
        r=.142 if back else .116
        x=side*.374
        axis=(0,math.pi/2,0)
        parts=[cyl("Tire",(x,y,r),(r,r,.105),black,axis,r=.016),
               cyl("Rim",(x+side*.053,y,r),(r*.66,r*.66,.02),badge,axis),
               cyl("Hub",(x+side*.065,y,r),(r*.49,r*.49,.02),leaf,axis),
               cyl("Cap",(x+side*.077,y,r),(r*.21,r*.21,.014),yellow,axis,r=.005)]
        for i in range(14):
            a=math.tau*i/14
            tread=box("Tread",(x,y+math.sin(a)*(r-.004),math.cos(a)*(r-.004)+r),(.088,.026,.011),black,0)
            tread.rotation_euler.x=-a
            parts.append(tread)
        wheel=combine(parts,"Wheel_"+("L" if side<0 else "R")+("_Back" if back else "_Front"))
        bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
bpy.ops.export_scene.gltf(filepath=str(DIR/"willow-mower.glb"),export_format="GLB",export_yup=True)
