"""Build the original Paintball Arena exterior. Blender contact coordinates are metres."""
import bpy
import math
import sys
from pathlib import Path
from mathutils import Vector

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
ROOT = Path(__file__).resolve().parent
PALETTE = {
    "ink": (.04,.065,.082), "navy": (.095,.17,.20), "steel": (.19,.29,.32),
    "teal": (.085,.68,.59), "coral": (.93,.245,.155), "cream": (.99,.85,.63),
    "concrete": (.38,.42,.40), "glass": (.07,.31,.36)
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

# An original low-poly industrial arena. +Z faces Market Street.
box("Metal warehouse shell",(0,3.08,0),(9.24,6.16,12.20),"navy")
box("Concrete plinth",(0,.32,0),(9.30,.64,12.24),"concrete")
box("Main roof",(0,6.183,0),(9.64,.334,12.50),"ink",.035)
box("Roof edge accent",(0,6.045,0),(9.69,.088,12.55),"teal")
box("Raised monitor",(0,7.28,-.36),(3.84,1.86,10.42),"navy")
box("Monitor roof",(0,8.34,-.36),(4.18,.24,10.76),"ink",.038)
box("Monitor edge trim",(0,8.22,-.36),(4.20,.08,10.78),"teal")
for sx in (-1,1):
    for z in (-4.45,-2.36,-.27,1.82,3.90):
        box("Clerestory frame",(sx*1.937,7.49,z),(.063,.87,1.89),"concrete",.013)
        box("Clerestory glass",(sx*1.975,7.49,z),(.022,.69,1.69),"glass")
        box("Clerestory glazing bar",(sx*1.995,7.49,z),(.025,.71,.05),"navy")
        box("Clerestory reflection",(sx*2.002,7.70,z-.34),(.022,.072,.74),"teal")
    for i in range(39):
        z=(i-19)*.298
        box("Folded metal wall rib",(sx*4.638,3.37,z),(.036,5.39,.039),"steel")
    for z in (-4.42,4.42):
        box("Side industrial window",(sx*4.672,4.29,z),(.105,1.31,1.91),"ink",.025)
        box("Side reflective glass",(sx*4.735,4.29,z),(.032,1.12,1.70),"glass",.012)
        box("Side glazing bar",(sx*4.758,4.29,z),(.034,1.16,.052),"steel")
    box("Long lower wall stripe",(sx*4.673,.76,0),(.068,.16,12.23),"teal")
    for z in (-6.14,6.14):
        box("Corner pilaster",(sx*4.37,3.10,z),(.29,5.96,.17),"steel")
for z in (-6.11,6.11):
    for x in [-4.04,-3.78,-3.52,-3.26,-3.0,-2.74,-2.48,2.48,2.74,3.0,3.26,3.52,3.78,4.04]:
        box("Front and rear metal seams",(x,3.31,z),(.035,5.37,.044),"steel")
box("Entrance shutter surround",(0,1.55,6.12),(3.64,3.10,.16),"ink",.027)
box("Entrance shutter face",(0,1.52,6.218),(3.26,2.93,.041),"steel")
for i in range(14):
    box("Shutter seam",(0,.18+i*.207,6.243),(3.24,.025,.019),"navy")
for sx,color in ((-1,"teal"),(1,"coral")):
    box("Accent door jamb",(sx*1.78,1.53,6.23),(.13,3.05,.12),color,.025)
    box("Shaded front window",(sx*3.18,2.05,6.159),(1.60,1.72,.13),"ink",.038)
    box("Front window glazing",(sx*3.18,2.05,6.236),(1.40,1.48,.029),"glass",.018)
    box("Front window crossbar",(sx*3.18,2.05,6.266),(1.41,.047,.03),"steel")
    box("Front window sill",(sx*3.18,1.19,6.231),(1.69,.10,.20),"steel",.018)
    box("Squad color blade",(sx*3.18,.96,6.193),(1.47,.17,.10),color,.021)
box("Street canopy",(0,3.37,6.49),(4.33,.26,1.09),"ink",.03)
box("Street canopy edge",(0,3.38,7.04),(4.34,.108,.075),"teal",.012)
for x in (-1.29,1.29):
    box("Canopy lamp",(x,3.233,6.72),(.42,.044,.18),"cream",.013)
box("Arena sign backing",(0,4.64,6.155),(6.95,1.27,.21),"ink",.065)
box("Arena enamel sign",(0,4.64,6.267),(6.76,1.10,.052),"navy",.036)
box("Arena sign underline",(0,4.225,6.307),(4.5,.052,.024),"teal",.010)
for sx,color in ((-1,"teal"),(1,"coral")):
    cx=sx*2.89
    xy=[(cx+math.cos(a*math.tau/20)*(.37 if a%2==0 else .23),4.64+math.sin(a*math.tau/20)*(.34 if a%2==0 else .21)) for a in range(20)]
    prism("Paint splash crest",xy,6.297,6.342,color)
    for dx,dy,r in ((-.30,.28,.044),(.32,-.25,.053),(.23,.32,.036)):
        disk("Paint fleck",(cx+dx,4.64+dy,6.318),r,.027,color,sides=8)
box("Rear loading shutter",(0,1.49,-6.155),(3.47,2.98,.104),"ink")
for i in range(12):
    box("Rear shutter slat",(0,.17+i*.235,-6.215),(3.22,.033,.038),"steel")
box("Rear loading lintel",(0,3.04,-6.17),(3.62,.15,.15),"coral",.014)
out=Path(sys.argv[sys.argv.index("--")+1]).resolve() if "--" in sys.argv else ROOT/"paintball-arena.glb"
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
        group[0].name="Arena_"+material.name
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
print("PAINTBALL_ARENA_TRIANGLES",tris)
