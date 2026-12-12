"""Build the original Willow Bank exterior. Blender contact coordinates are metres."""
import bpy
import math
import sys
from pathlib import Path
from mathutils import Vector

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
ROOT = Path(__file__).resolve().parent
PALETTE = {
    "basalt": (.115,.145,.148), "forest": (.045,.21,.156), "stone": (.62,.556,.423),
    "cream": (.80,.72,.56), "gold": (.82,.53,.22), "glass": (.105,.275,.309),
    "glint": (.29,.44,.455)
}
M = {}
for key, rgb in PALETTE.items():
    material = bpy.data.materials.new(key)
    material.diffuse_color = (*rgb, 1)
    material.use_nodes = True
    node = material.node_tree.nodes.get("Principled BSDF")
    node.inputs["Base Color"].default_value = (*rgb, 1)
    node.inputs["Roughness"].default_value = .84
    M[key] = material

def point(x, y, z):
    return (x, -z, y)

def add(name, obj, color):
    obj.name = name
    obj.data.materials.append(M[color])
    return obj

def box(name, xyz, size, color, bevel=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=point(*xyz))
    obj = bpy.context.object
    obj.dimensions = size[0], size[2], size[1]
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        mod = obj.modifiers.new("Small eased edges", "BEVEL")
        mod.width = bevel
        mod.segments = 1
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return add(name, obj, color)

def prism(name, xy, back, front, color):
    n=len(xy)
    verts=[point(x,y,z) for z in (back,front) for x,y in xy]
    faces=[tuple(range(n-1,-1,-1)),tuple(range(n,n*2))]
    faces.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    return add(name,obj,color)

def disk(name, xyz, radius, depth, color, face="front", scale=(1,1), sides=12):
    rot=(math.pi/2,0,0) if face=="front" else (0,0,0)
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides,radius=radius,depth=depth,
                                       location=point(*xyz),rotation=rot)
    obj=bpy.context.object
    obj.scale.x,obj.scale.y=scale
    return add(name,obj,color)

# Local +Z faces Market Street. Keep art below y=11.766 and clear of
# the independent east elevator shaft (x>=3.9), including roof trim.
box("Basalt footing",(0,.27,-.19),(6.26,.54,6.98),"basalt",.035)
box("Limestone bank shell",(0,5.58,-.19),(6.18,10.76,6.94),"stone")
box("Shadowed cornice",(0,10.83,-.19),(6.36,.25,7.10),"forest",.041)
box("Limestone cornice",(0,11.025,-.19),(6.48,.24,7.20),"cream",.04)
box("Stepped roof crown",(0,11.25,-.19),(6.22,.23,7.00),"stone",.035)
box("Second roof step",(0,11.47,-.19),(6.06,.22,6.82),"forest",.028)
box("Flat roof membrane",(0,11.665,-.19),(5.94,.202,6.72),"basalt",.028)
box("Front entrance plinth",(0,.40,3.291),(6.20,.22,.17),"forest",.015)
box("Dark storefront fascia",(0,3.20,3.265),(6.17,.74,.20),"forest",.045)
box("Top fascia trim",(0,3.57,3.329),(6.20,.056,.099),"gold",.012)
box("Bottom fascia trim",(0,2.84,3.329),(6.20,.048,.099),"gold",.012)
# The interaction doorway is left of center, aligned with the original path.
x=-1.39
box("Recessed entrance panel",(x,1.44,3.294),(2.00,2.79,.14),"basalt",.041)
for offset in (-.415,.415):
    box("Dark bronze door",(x+offset,1.32,3.373),(.80,2.54,.071),"forest",.023)
    box("Entry glass",(x+offset,1.57,3.416),(.62,1.59,.026),"glass",.020)
    box("Entry glass reflection",(x+offset-.18,1.92,3.434),(.051,.72,.012),"glint")
    box("Entry pushbar",(x+offset,1.18,3.45),(.52,.049,.055),"gold",.007)
for sx in (-1,1):
    box("Stone entrance jamb",(x+sx*1.01,1.40,3.336),(.17,2.80,.23),"cream",.022)
box("Entry headstone",(x,2.755,3.341),(2.19,.22,.21),"cream",.022)
box("Foundation window frame",(1.37,1.56,3.29),(2.49,1.97,.16),"basalt",.024)
box("Foundation window inset",(1.37,1.56,3.378),(2.23,1.67,.045),"glass",.018)
for wx in (.94,1.80):
    box("Lobby window mullion",(wx,1.56,3.412),(.044,1.68,.042),"gold")
box("Lobby window sill",(1.37,.55,3.343),(2.59,.105,.22),"cream",.017)
for edge in (-2.89,2.89):
    box("Facade pier",(edge,5.47,3.303),(.34,10.38,.16),"cream",.024)
    for j in (-.08,.08):
        box("Vertical pier flute",(edge+j,6.87,3.395),(.035,6.32,.041),"stone",.005)
for wx in (-1.95,0,1.95):
    box("Reeded tower bay",(wx,6.95,3.315),(1.58,6.66,.083),"forest",.028)
    for level in (4.55,6.19,7.83,9.47):
        box("Tower window bronze frame",(wx,level,3.368),(1.34,1.32,.045),"gold",.014)
        box("Tower window glass",(wx,level,3.394),(1.17,1.15,.031),"glass",.017)
        box("Tower window central bar",(wx,level,3.417),(.045,1.16,.025),"forest")
        box("Upper glass shine",(wx-.34,level+.17,3.418),(.055,.70,.025),"glint")
    for level in (5.39,7.03,8.67):
        box("Window spandrel",(wx,level,3.378),(1.30,.17,.073),"basalt",.012)
# Small willow-leaf reliefs at each end of the street sign.
for sx in (-1,1):
    cx=sx*2.37
    disk("Willow badge",(cx,3.195,3.393),.23,.075,"gold",sides=18)
    disk("Badge enamel",(cx,3.195,3.445),.188,.041,"forest",sides=18)
    prism("Willow trunk",[(cx-.014,3.067),(cx+.014,3.067),(cx+.008,3.293),(cx-.005,3.293)],3.465,3.478,"gold")
    for dx in (-1,1):
        prism("Willow leaf",[(cx,3.245),(cx+dx*.09,3.283),(cx+dx*.139,3.241),(cx+dx*.119,3.162),(cx+dx*.066,3.202)],3.464,3.482,"gold")
for sx in (-1,1):
    for z in (-2.35,-.28,1.85):
        box("Side pilaster",(sx*3.11,5.52,z+.85),(.12,10.01,.16),"cream",.024)
        box("Recessed side window band",(sx*3.106,6.61,z),(.066,7.02,1.46),"forest",.022)
        for y in (3.9,5.52,7.14,8.75):
            box("Bronze side window",(sx*3.153,y,z),(.052,1.20,1.21),"gold",.013)
            box("Side glazing",(sx*3.186,y,z),(.029,1.04,1.04),"glass",.015)
            box("Side mullion",(sx*3.211,y,z),(.027,1.05,.051),"forest")
for x in (-1.79,0,1.79):
    box("Rear window bay",(x,6.70,-3.68),(1.13,6.76,.08),"forest",.02)
    for y in (4.15,5.79,7.43,9.07):
        box("Rear window glazing",(x,y,-3.738),(.94,1.22,.055),"glass",.013)
        box("Rear window lintel",(x,y+.63,-3.763),(1.07,.076,.041),"cream")
out=Path(sys.argv[sys.argv.index("--")+1]).resolve() if "--" in sys.argv else ROOT/"willow-bank.glb"
out.parent.mkdir(parents=True,exist_ok=True)
# Consolidate by palette; one draw surface per color, no texture maps.
for material in M.values():
    group=[o for o in bpy.context.scene.objects if o.type=="MESH" and o.data.materials[0]==material]
    bpy.ops.object.select_all(action="DESELECT")
    for obj in group:
        obj.select_set(True)
    if group:
        bpy.context.view_layer.objects.active=group[0]
        if len(group)>1:
            bpy.ops.object.join()
        group[0].name="Bank_"+material.name
bpy.ops.object.select_all(action="SELECT")
if "--" in sys.argv and len(sys.argv)>sys.argv.index("--")+2:
    blend=Path(sys.argv[sys.argv.index("--")+2]).resolve()
    blend.parent.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(blend))
bpy.ops.export_scene.gltf(filepath=str(out),export_format="GLB",export_yup=True,export_apply=True)
tris=0
for obj in bpy.context.scene.objects:
    obj.data.calc_loop_triangles()
    tris+=len(obj.data.loop_triangles)
print("WILLOW_BANK_TRIANGLES",tris)
