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
        mod.segments=3
        o.modifiers.new("Weighted normals","WEIGHTED_NORMAL")
    return o

def box(name,pos,scale,m,r=.02):
    bpy.ops.mesh.primitive_cube_add(size=1,location=pos)
    o=bpy.context.object
    o.name=name
    o.dimensions=scale
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return apply(o,m,r)

def cyl(name,pos,dims,m,rotation=(0,0,0),verts=24,r=.01):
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
    ob=cyl(name,(a+b)*.5,(r,r,(b-a).length),m,verts=12,r=.003)
    ob.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
    return ob

# The pushing direction is Blender +Y / Godot -Z.
box("Stamped cutting shroud",(0,.08,.157),(.74,.62,.13),leaf,.085)
box("Front mint lip",(0,.357,.164),(.57,.054,.056),lime,.023)
box("Safety stripe",(0,.384,.159),(.22,.014,.022),yellow,.005)
box("Engine shell",(0,.092,.289),(.36,.33,.20),iron,.055)
box("Enamel engine cover",(0,.092,.396),(.325,.295,.07),leaf,.035)
box("Refuel cap",(.10,.106,.440),(.079,.070,.028),black,.013)
for i in range(4):
    box("Motor cooling vent",(-.079+i*.036,.14,.432),(.014,.123,.012),black,.003)
box("Clipping catcher",(0,-.35,.288),(.49,.43,.33),fabric,.041)
box("Canvas seam",(0,-.563,.288),(.43,.020,.038),lime,.008)
for side in (-1,1):
    rod("Lower handle", (side*.238,-.137,.231),(side*.273,-.613,.66),.018,iron)
    rod("Upper handle", (side*.273,-.613,.66),(side*.265,-.925,1.034),.018,iron)
    box("Folding hinge",(side*.275,-.616,.661),(.069,.070,.064),leaf,.012)
rod("Handle grip",(-.267,-.925,1.034),(.267,-.925,1.034),.031,black)
rod("Safety bail",(-.216,-.864,1.067),(.216,-.864,1.067),.014,yellow)
for side in (-1,1):
    # Empty pivot persists as a named Godot node and lets wheels visibly roll.
    for back in (False,True):
        y=-.259 if back else .280
        r=.142 if back else .116
        x=side*.374
        bpy.ops.object.empty_add(type="PLAIN_AXES",location=(x,y,r))
        pivot=bpy.context.object
        pivot.name="Wheel_"+("L" if side<0 else "R")+("_Back" if back else "_Front")
        wheel=cyl("Tread",(x,y,r),(r,r,.105),black,(0,math.pi/2,0),verts=24,r=.012)
        hub=cyl("Wheel hub",(x+side*.056,y,r),(r*.58,r*.58,.022),iron,(0,math.pi/2,0),verts=20,r=.008)
        cap=cyl("Axle cap",(x+side*.07,y,r),(r*.23,r*.23,.014),lime,(0,math.pi/2,0),verts=14,r=.005)
        for ob in (wheel,hub,cap):
            matrix=ob.matrix_world.copy()
            ob.parent=pivot
            ob.matrix_world=matrix
bpy.ops.export_scene.gltf(filepath=str(DIR/"willow-mower.glb"),export_format="GLB",export_yup=True)
