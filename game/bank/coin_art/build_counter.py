"""Original Willow Bank walnut teller counter and transaction slip."""
from pathlib import Path
import bpy

ROOT=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name,color,rough=.6,metal=0):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*color,1)
    m.use_nodes=True
    n=m.node_tree.nodes["Principled BSDF"]
    n.inputs["Base Color"].default_value=(*color,1)
    n.inputs["Roughness"].default_value=rough
    n.inputs["Metallic"].default_value=metal
    return m

def box(name,pos,dims,surface,bevel=.008):
    bpy.ops.mesh.primitive_cube_add(size=1,location=pos)
    o=bpy.context.object
    o.name=name
    o.dimensions=dims
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.data.materials.append(surface)
    if bevel:
        mod=o.modifiers.new("Rounded cabinet edges","BEVEL")
        mod.width=bevel
        mod.segments=3
        o.modifiers.new("Face normals","WEIGHTED_NORMAL")
    return o

def export(name):
    bpy.ops.export_scene.gltf(filepath=str(ROOT/(name+".glb")),export_format="GLB",export_yup=True)

walnut=mat("Honey walnut",(.33,.149,.066))
edge=mat("Rounded dark walnut",(.186,.085,.041))
sage=mat("Willow green cabinet paint",(.079,.237,.206))
leather=mat("Sage leather work surface",(.137,.265,.227),.93)
brass=mat("Satin antique brass",(.58,.343,.129),.39,.40)
cream=mat("Cream receipt paper",(.90,.82,.61),.86)
ink=mat("Printed receipt lines",(.22,.28,.24),.90)
box("Walnut slab",(0,0,.614),(1.23,.86,.058),walnut,.021)
box("Trim below slab",(0,0,.576),(1.18,.80,.035),edge)
box("Countertop inset",(-.09,-.021,.645),(.99,.70,.012),leather,.012)
box("Counter cabinet",(0,0,.327),(1.12,.71,.48),sage,.014)
box("Walnut toe kick",(0,0,.077),(1.17,.76,.088),edge)
for x in (-.45,.45):
    for y in (-.27,.27):
        box("Square walnut foot",(x,y,.035),(.13,.13,.07),walnut)
for side in(-1,1):
    for x in(-.27,.27):
        box("Inset drawer panel",(x,.363*side,.34),(.47,.024,.327),sage,.009)
        for dx in(-.203,.203):
            box("Raised panel edging",(x+dx,.379*side,.34),(.018,.012,.30),walnut,.004)
        box("Brass horizontal pull",(x,.386*side,.424),(.095,.022,.017),brass,.005)
export("counter")

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
box("Transaction slip",(0,0,.002),(.132,.202,.004),cream,.002)
for i in range(5):
    box("Printed rule",(-.01,.062-i*.023,.0041),(.076 if i%2==0 else .052,.002,.0008),ink,0)
box("Approval stamp",(.038,-.065,.0047),(.022,.019,.0011),brass,.002)
export("transaction-slip")

