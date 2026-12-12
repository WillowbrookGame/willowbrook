"""Build the original Pet Vet shell. Blender contact coordinates are metres."""
import bpy
import math
import sys
from pathlib import Path
from mathutils import Vector

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
ROOT = Path(__file__).resolve().parent
PALETTE = {
    "sage": (0.34, 0.53, 0.39), "fern": (0.20, 0.35, 0.28),
    "cream": (0.94, 0.86, 0.70), "sand": (0.71, 0.62, 0.48),
    "charcoal": (0.074, 0.14, 0.15), "seam": (0.17, 0.29, 0.30),
    "glass": (0.15, 0.39, 0.44), "shine": (0.35, 0.62, 0.63),
    "darkglass": (0.09, 0.25, 0.28), "gold": (0.76, 0.39, 0.15),
    "plum": (0.38, 0.18, 0.22), "leaf": (0.29, 0.47, 0.24),
    "earth": (0.23, 0.15, 0.11), "paper": (0.88, 0.74, 0.50),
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

# Main shell: outside x +/-3.25, front +3.67, back -3.45.
box("Clinic shell",(0,2.11,.11),(6.50,4.22,7.12),"sage")
box("Pale plinth",(0,.26,.11),(6.56,.52,7.18),"sand",.032)
box("Main roof",(0,4.23,.11),(6.84,.24,7.49),"charcoal",.025)
box("Cream fascia",(0,4.01,.11),(6.73,.14,7.34),"cream",.014)
# Raised charcoal clerestory is inset from the public landing ledge.
box("Clerestory",(0,5.04,-.60),(4.68,1.40,4.75),"fern")
box("Upper roof",(0,5.83,-.60),(5.03,.21,5.04),"charcoal",.025)
box("Upper cream trim",(0,5.68,-.60),(4.91,.12,4.94),"cream",.012)
for x in (-2,-1.34,-.67,0,.67,1.34,2):
    box("Raised roof seam",(x,5.945,-.6),(.035,.035,4.89),"seam")
for x in (-1.8,-.6,.6,1.8):
    box("Clerestory frame",(x,5.21,1.797),(1.0,.65,.095),"cream",.026)
    box("Clerestory pane",(x,5.21,1.85),(.83,.48,.04),"glass",.016)
    box("Clerestory reflection",(x-.26,5.32,1.877),(.064,.18,.012),"shine")

# Slim paneling on the sides and back without dense textures.
for y in (.72,1.0,1.28,1.56,1.84,2.12,2.40,2.68,2.96,3.24,3.52,3.80):
    for x in (-3.253,3.253):
        box("Siding shadow",(x,y,.07),(.018,.021,7.11),"fern")
    box("Rear siding shadow",(0,y,-3.455),(6.48,.021,.018),"fern")
for x in (-3.20,3.20):
    for z in (-3.39,3.60):
        box("Corner trim",(x,2.19,z),(.19,3.50,.19),"cream")

# Left door matches the existing portal. Exterior interaction stays on the step.
door=-1.60
box("Recess trim",(door,1.46,3.685),(1.79,2.79,.14),"cream",.044)
box("Painted entry",(door,1.37,3.754),(1.52,2.58,.10),"fern",.025)
box("Door glass",(door,1.82,3.813),(1.17,1.32,.035),"glass",.021)
box("Door glass highlight",(door-.37,2.03,3.835),(.11,.68,.012),"shine",.014)
box("Door kick plate",(door,.27,3.821),(1.30,.25,.055),"sand",.016)
box("Door pull",(door+.57,1.16,3.876),(.083,.35,.087),"gold",.026)
box("Wide step",(door,.058,3.95),(2.56,.116,.67),"sand",.026)
box("Covered entry",(door,3.02,4.01),(2.70,.25,1.10),"charcoal",.033)
box("Apricot canopy band",(door,2.95,4.56),(2.68,.14,.07),"gold",.012)
for x in (-2.76,-.44):
    prism("Canopy bracket",[(x-.08,2.54),(x+.08,2.54),(x+.08,2.90),(x-.08,2.90)],3.67,3.97,"fern")
    disk("Awning downlight",(x,2.889,4.30),.092,.035,"paper",face="up")

# Right-hand reception window, with opaque highlights and a little pet silhouette.
box("Picture-window frame",(1.12,1.82,3.697),(3.20,2.07,.18),"cream",.054)
box("Deep teal opening",(1.12,1.82,3.794),(2.96,1.82,.04),"darkglass",.020)
for x in (.39,1.85):
    box("Reception pane",(x,1.82,3.824),(1.36,1.70,.025),"glass",.018)
    box("Tall glass reflection",(x-.43,2.10,3.842),(.105,.75,.013),"shine",.018)
box("Window mullion",(1.12,1.82,3.861),(.095,1.82,.080),"cream",.013)
box("Exterior sill",(1.12,.81,3.866),(3.34,.17,.38),"sand",.023)
box("Window counter line",(1.88,1.15,3.849),(1.18,.14,.018),"darkglass")
disk("Friendly cat head",(1.94,1.48,3.855),.20,.025,"darkglass",scale=(1.06,.85))
for x in (1.82,2.05):
    prism("Cat ear",[(x-.095,1.52),(x+.095,1.52),(x,1.75)],3.851,3.875,"darkglass")
box("Reception hours plate",(.04,1.98,3.865),(.38,.26,.046),"paper",.018)
for y,length in ((2.025,.24),(1.967,.17),(1.918,.20)):
    box("Hours rules",(.04,y,3.891),(length,.018,.007),"fern")

# Emblem and title mounting plate are designed as architecture, not floating UI.
box("Clinic name plaque",(.50,3.50,3.69),(4.37,.78,.20),"fern",.065)
disk("Paw badge rim",(-1.28,3.50,3.845),.34,.11,"cream",sides=16)
disk("Paw badge enamel",(-1.28,3.50,3.906),.287,.024,"gold",sides=16)
disk("Paw pad",(-1.28,3.43,3.926),.117,.028,"cream",scale=(1.10,.82))
for dx,dy in ((-.15,.05),(-.058,.14),(.058,.14),(.15,.05)):
    disk("Paw toe",(-1.28+dx,3.49+dy,3.927),.063,.030,"cream",scale=(.85,1.10),sides=10)

for x in (-3.253,3.253):
    box("Side sill",(x,1.23,-.43),(.36,.16,2.53),"sand",.022)
    box("Side frame",(x,1.98,-.43),(.15,1.49,2.44),"cream",.026)
    for z in (-1.15,-.43,.29):
        box("Side glass",(x+math.copysign(.083,x),1.98,z),(.03,1.27,.65),"glass",.016)
        box("Side reflection",(x+math.copysign(.105,x),2.17,z+.17),(.011,.67,.085),"shine")
# A small watering nook and planter stay clear of the doorway.
box("Pet stop base",(2.65,.20,4.36),(1.05,.40,.60),"sand",.04)
box("Planter soil",(2.65,.405,4.36),(.89,.04,.48),"earth",.019)
for x,y,z in ((2.33,.56,4.37),(2.62,.63,4.34),(2.92,.54,4.39)):
    shrub("Low poly greenery",(x,y,z),(.34,.40,.36),"leaf")
    shrub("Bloom",(x,y+.19,z+.026),(.16,.12,.155),"gold")
for x,color in ((1.25,"plum"),(1.69,"glass")):
    disk("Pet bowl",(x,.07,4.27),.18,.12,color,face="up",sides=14)
    disk("Bowl rim",(x,.135,4.27),.191,.036,"cream",face="up",sides=14)
    disk("Inset bowl",(x,.154,4.27),.158,.016,"darkglass",face="up",sides=14)

out=Path(sys.argv[sys.argv.index("--")+1]).resolve() if "--" in sys.argv else ROOT/"pet-vet.glb"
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
        group[0].name="Clinic_"+material.name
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
print("PET_VET_TRIANGLES",tris)
