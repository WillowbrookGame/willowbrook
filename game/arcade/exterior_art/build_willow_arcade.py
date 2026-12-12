"""Build the original Willow Arcade exterior. Blender contact coordinates are metres."""
import bpy
import math
import sys
from pathlib import Path
from mathutils import Vector

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
ROOT = Path(__file__).resolve().parent
PALETTE = {
    "ink": (.065,.08,.155), "blue": (.115,.19,.33), "glass": (.04,.22,.29),
    "aqua": (.12,.76,.76), "fuchsia": (.88,.12,.40), "gold": (1.0,.62,.16),
    "cream": (.97,.89,.70), "slate": (.23,.30,.46)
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

def shrub(name, xyz, dims, color):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=1,location=point(*xyz))
    obj=bpy.context.object
    obj.dimensions=dims[0],dims[2],dims[1]
    return add(name,obj,color)

# Corner storefront in the original 10-by-8-meter lot. +Z is Market Street.
box("Midnight brick shell",(0,1.58,0),(9.94,3.16,8),"ink")
box("Dark blue foundation",(0,.23,0),(10,.46,8.02),"blue",.025)
box("Low roof membrane",(0,3.26,-.035),(10.08,.28,8.15),"slate",.04)
box("Floating crown",(0,3.17,-.025),(10.13,.135,8.17),"ink",.02)
for y,c in ((2.99,"fuchsia"),(3.082,"aqua")):
    box("Continuous fascia piping",(0,y,-.025),(10.11,.038,8.15),c,.009)
box("Center parapet",(0,3.73,-.69),(5.90,.78,5.67),"blue",.035)
box("Parapet coping",(0,4.16,-.69),(6.04,.12,5.80),"ink",.02)
for x in (-2.48,2.48):
    box("Rooftop vent housing",(x,4.34,-1.92),(.77,.24,.67),"slate",.032)
    for z in (-2.11,-1.98,-1.85,-1.72):
        box("Rooftop vent slot",(x,4.463,z),(.63,.015,.032),"ink")
# Bulb-lined angular marquee with separate, accessible Godot lettering.
sign=[(-3.5,3.39),(-3.16,3.12),(3.16,3.12),(3.5,3.39),(3.5,4.13),
      (3.17,4.49),(-3.17,4.49),(-3.5,4.13)]
prism("Marquee sculpted border",sign,3.80,4.40,"gold")
mid=3.81
prism("Fuchsia inlay",[(x*.973,mid+(y-mid)*.88) for x,y in sign],4.39,4.44,"fuchsia")
prism("Midnight lettering face",[(x*.932,mid+(y-mid)*.76) for x,y in sign],4.43,4.48,"ink")
for i in range(19):
    x=(i-9)*.345
    for y in (3.25,4.35):
        box("Warm marquee bulb",(x,y,4.489),(.076,.055,.036),"cream",.012)
for s in (-1,1):
    x=s*2.94
    prism("Fabricated star badge",[(x,4.16),(x+.08,3.90),(x+.28,3.80),(x+.08,3.70),
          (x,3.49),(x-.08,3.70),(x-.28,3.80),(x-.08,3.90)],4.479,4.52,"aqua")
# A stylized original controller badge sits behind the marquee.
box("Marquee support",(0,4.68,3.48),(3.18,.63,.30),"blue",.065)
outline=[(-1.48,4.40),(-1.56,4.73),(-1.45,5.25),(-1.18,5.48),(1.18,5.48),
         (1.45,5.25),(1.56,4.73),(1.48,4.40),(1.15,4.39),(.69,4.69),(-.69,4.69),(-1.15,4.39)]
prism("Original controller silhouette",outline,3.46,3.72,"gold")
prism("Controller inset",[(x*.92,4.98+(y-4.98)*.82) for x,y in outline],3.715,3.78,"blue")
box("D pad horizontal",(-.88,5.06,3.805),(.55,.14,.058),"aqua",.018)
box("D pad vertical",(-.88,5.06,3.823),(.14,.55,.068),"aqua",.018)
for x,y,c in ((.72,4.99,"fuchsia"),(1.04,5.16,"gold")):
    disk("Arcade action button",(x,y,3.824),.12,.086,c)
for x in (-.18,.03,.24):
    box("Speaker grille",(x,5.11,3.791),(.07,.095,.028),"slate",.009)
# Ground-floor portal: no raised threshold or obstruction in the walk-up lane.
box("Entry surround",(0,1.37,3.996),(2.13,2.73,.12),"blue",.035)
for sx in (-1,1):
    x=sx*.46
    box("Double door",(x,1.29,4.054),(.90,2.50,.07),"ink",.025)
    box("Entry glass",(x,1.58,4.096),(.75,1.56,.032),"glass",.020)
    box("Entry glass highlight",(x+sx*.15,1.76,4.119),(.06,1.08,.016),"slate")
    box("Push plate",(x,1.13,4.120),(.37,.085,.045),"gold",.014)
    box("Perimeter door lamps",(sx*1.02,1.45,4.079),(.05,1.91,.025),"fuchsia",.009)
    box("Entry frame post",(sx*1.13,1.45,4.034),(.12,2.86,.14),"aqua",.018)
box("Entry lintel",(0,2.783,4.042),(2.36,.115,.15),"aqua",.015)
# Window displays are relief art, not playable copies of the interior games.
for sx,col in ((-1,"fuchsia"),(1,"aqua")):
    x=sx*3.02
    box("Display window frame",(x,1.68,4.001),(2.87,1.98,.12),"blue",.035)
    box("Slate window highlight",(x,1.68,4.069),(2.67,1.78,.026),"slate",.026)
    box("Opaque display glass",(x,1.68,4.09),(2.56,1.66,.024),"glass",.018)
    for cx,cc,top in ((x-.57,col,"gold"),(x+.61,"gold",col)):
        box("Cabinet display plinth",(cx,1.04,4.118),(.59,.36,.026),"ink",.018)
        prism("Cabinet display silhouette",[(cx-.31,.97),(cx+.31,.97),(cx+.28,1.60),
              (cx+.22,1.76),(cx+.33,2.15),(cx-.34,2.15),(cx-.34,1.51)],
              4.109,4.149,cc)
        box("Cabinet display monitor",(cx,1.83,4.164),(.46,.38,.027),"ink",.018)
        box("Cabinet display header",(cx,2.10,4.168),(.49,.06,.024),top,.008)
        for n,py in enumerate((1.77,1.82,1.88,1.82,1.77)):
            box("Screen pixels",(cx+(n-2)*.061,py,4.181),(.047,.047,.016),"cream")
        box("Control panel",(cx,1.55,4.169),(.44,.045,.033),"ink",.008)
    box("Display corner mullion",(sx*4.76,1.59,4.04),(.18,2.66,.18),col,.022)
    box("Window sill",(x,.69,4.09),(2.93,.10,.23),"blue",.023)
    for z in (2.04,-.58,-3.12):
        box("Wrapped side window surround",(sx*4.98,1.73,z),(.10,1.62,1.86),"blue",.033)
        box("Wrapped side window",(sx*5.04,1.73,z),(.026,1.42,1.64),"glass",.027)
        box("Side window upright",(sx*5.062,1.73,z),(.026,1.37,.047),"slate")
        box("Side window upper reflection",(sx*5.063,2.27,z+.29),(.016,.065,.79),"slate")
    for y in (.63,.78):
        box("Retro colored side stripe",(sx*4.993,y,0),(.07,.064,8.03),col,.011)
# Unobtrusive rear staff door and insets for aerial views.
box("Service door surround",(0,1.26,-4),(1.48,2.41,.12),"blue",.02)
box("Service door",(0,1.22,-4.074),(1.32,2.29,.05),"slate",.015)
box("Service door latch",(.49,1.30,-4.115),(.08,.18,.04),"gold",.01)
out=Path(sys.argv[sys.argv.index("--")+1]).resolve() if "--" in sys.argv else ROOT/"willow-arcade.glb"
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
        group[0].name="Arcade_"+material.name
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
print("WILLOW_ARCADE_TRIANGLES",tris)
