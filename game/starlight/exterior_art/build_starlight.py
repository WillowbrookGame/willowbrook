"""Build the original Starlight Stage exterior. Blender contact coordinates are metres."""
import bpy
import math
import sys
from pathlib import Path
from mathutils import Vector

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
ROOT = Path(__file__).resolve().parent
PALETTE = {
    "ink": (.045,.055,.095), "blue": (.117,.196,.30), "indigo": (.119,.105,.267),
    "oak": (.47,.28,.148), "wood": (.35,.185,.112), "brass": (.83,.49,.176),
    "cream": (1,.79,.44), "mint": (.20,.70,.58), "lilac": (.52,.38,.86)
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

# Meter-scale local frame (world 54, 0, -49); +Z faces the audience.
D=.421455
front=3.06618
box("Stone apron",(0,.178,0),(10,.356,6.13236),"ink",.028)
box("Stage deck",(0,.385,0),(10,.07291,6.13236),"oak")
for i in range(17):
    x=(i-8)*.58
    box("Deck board seam",(x,D+.0006,0),(.012,.0012,6.072),"wood")
box("Brass stage nosing",(0,D-.023,3.055),(9.98,.044,.018),"brass",.005)
for x in (-4.14,-2.89,2.89,4.14):
    box("Inlaid front panel",(x,.17,3.067),(1.08,.202,.031),"indigo",.012)
    box("Panel inlay",(x,.17,3.085),(.83,.025,.009),"brass",.003)
run=4.70-front
for i in range(4):
    length=run/4
    h=max(.022,D*(i+1)/4-.024)
    z=4.70-(i+.5)*length
    box("Walk-up stair",(0,h*.5,z),(2.24,h,length+.008),"oak" if i%2 else "wood")
    box("Brass stair nosing",(0,h-.008,z+length*.46),(2.24,.023,.03),"brass")
# Four post centers remain outside the performers' and spectators' paths.
for sx in (-1,1):
    for z in (-3.73,3.73):
        x=sx*5.72
        box("Bandstand post",(x,1.94,z),(.50,3.88,.50),"indigo",.04)
        box("Post footing",(x,.16,z),(.54,.32,.54),"ink",.026)
        box("Brass collar",(x,3.52,z),(.54,.13,.54),"brass",.012)
        box("Vertical post accent",(x,1.93,z+.253),(.053,2.58,.018),"brass",.006)
    box("Side eave beam",(sx*5.72,3.81,0),(.30,.26,7.48),"indigo",.026)
# Faceted copper-roof bands. The same cross-section defines collision.
roof=[(-6,3.97),(-4.78,4.67),(-2.81,5.23),(0,5.43),(2.81,5.23),(4.78,4.67),(6,3.97)]
for i,((x,y),(nx,ny)) in enumerate(zip(roof,roof[1:])):
    prism("Canopy roof panel",[(x,y-.20),(nx,ny-.20),(nx,ny),(x,y)],-4.06,4.06,"indigo" if i%2 else "blue")
    prism("Brass front roof edge",[(x,y-.10),(nx,ny-.10),(nx,ny-.025),(x,y-.025)],4.061,4.092,"brass")
    prism("Front fascia",[(x,y-.33),(nx,ny-.33),(nx,ny-.116),(x,y-.116)],3.83,4.05,"ink")
for i,(x,y) in enumerate(roof):
    box("Standing roof seam",(x,y+.008,0),(.046,.026,8.16),"brass",.009)
box("Marquee mounting beam",(0,4.18,3.82),(11.18,.20,.25),"indigo",.024)
box("Marquee enamel plate",(0,4.30,3.97),(5.80,.77,.24),"indigo",.062)
box("Marquee inset",(0,4.30,4.10),(5.55,.59,.038),"blue",.033)
def star(name,x,y,r,back,front,color):
    xy=[(x+math.cos(math.pi*.5+a*math.pi/5)*(r if a%2==0 else r*.42),y+math.sin(math.pi*.5+a*math.pi/5)*(r if a%2==0 else r*.42)) for a in range(10)]
    prism(name,xy,back,front,color)
for sx in (-1,1):
    star("Marquee star",sx*2.42,4.32,.155,4.12,4.151,"cream")
    for i in range(4):
        x=sx*(3.0+i*.49)
        disk("Warm fascia bulb",(x,4.20,4.00),.088,.091,"cream",sides=10)
# Stage backdrop: fluted indigo panels and an original starburst record medallion.
box("Back shell",(0,1.90,-3.88),(9.60,3.80,.24),"ink")
box("Backdrop frame",(0,2.18,-3.735),(9.63,3.50,.075),"indigo",.025)
for i in range(27):
    x=(i-13)*.342
    box("Shallow acoustic fluting",(x,2.19,-3.685),(.24,3.31,.073),"blue" if i%3==0 else "indigo",.022)
box("Backdrop copper header",(0,3.88,-3.666),(9.55,.073,.094),"brass",.013)
disk("Record medallion rim",(0,2.44,-3.598),1.10,.081,"brass",sides=40)
disk("Record medallion",(0,2.44,-3.542),1.014,.041,"ink",sides=40)
disk("Record label",(0,2.44,-3.513),.82,.029,"indigo",sides=40)
star("Center star",0,2.46,.69,-3.502,-3.466,"brass")
for sx,col in ((-1,"mint"),(1,"lilac")):
    for x,y,r in ((3.05,2.86,.35),(2.01,2.29,.22),(3.87,1.72,.17),(3.75,3.28,.12)):
        star("Backdrop constellation",sx*x,y,r,-3.629,-3.589,col)
    # Floor-standing enclosures don't affect the central rhythm-camera lane.
    x=sx*4.38
    box("Speaker cabinet",(x,D+.79,-1.39),(.83,1.58,.79),"ink",.046)
    box("Speaker grille frame",(x,D+.80,-.991),(.72,1.44,.053),"indigo",.019)
    for y,r in ((.48,.27),(1.08,.235)):
        disk("Speaker cone",(x,D+y,-.955),r,.037,"blue",sides=18)
        disk("Speaker dust cap",(x,D+y,-.928),r*.44,.026,"ink",sides=14)
    box("Speaker badge",(x,D+1.39,-.949),(.20,.058,.045),"brass",.008)
    for y,x2 in ((.75,3.58),(3.54,4.43)):
        disk("Colored fixture accent",(sx*x2,y,-3.606),.15,.12,col,sides=12)
out=Path(sys.argv[sys.argv.index("--")+1]).resolve() if "--" in sys.argv else ROOT/"starlight-stage.glb"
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
        group[0].name="Starlight_"+material.name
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
print("STARLIGHT_TRIANGLES",tris)
