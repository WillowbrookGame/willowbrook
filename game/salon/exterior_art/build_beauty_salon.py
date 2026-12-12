"""Build the original Beauty Salon exterior. Blender contact coordinates are metres."""
import bpy
import math
import sys
from pathlib import Path
from mathutils import Vector

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
ROOT = Path(__file__).resolve().parent
PALETTE = {
    "rose": (0.74,0.44,0.51), "mauve": (0.45,0.225,0.34),
    "cream": (0.94,0.86,0.70), "stone": (0.66,0.55,0.55),
    "plum": (0.17,0.091,0.18), "dust": (0.34,0.22,0.35),
    "jade": (0.17,0.46,0.46), "glint": (0.48,0.69,0.65),
    "deep": (0.10,0.25,0.26), "gold": (0.76,0.47,0.16),
    "leaf": (0.26,0.43,0.28), "pink": (0.82,0.32,0.46),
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

# Deco salon: a rose base with a genuinely bowed reception window.
box("Warm plaster shell",(0,2.15,-.025),(6.84,4.30,7.15),"rose")
box("Fluted plinth",(0,.22,-.025),(6.89,.44,7.20),"mauve",.045)
box("Lower flat roof",(0,4.31,-.025),(7.12,.24,7.45),"plum",.042)
box("Cream roof line",(0,4.12,-.025),(7.02,.115,7.33),"cream",.015)
box("Stepped Deco crown",(0,4.84,-.55),(5.68,.98,5.50),"mauve",.07)
box("Crown cap",(0,5.36,-.55),(5.94,.19,5.75),"plum",.042)
box("Crown inlay",(0,5.24,-.55),(5.86,.065,5.65),"gold",.01)
for x in (-2.30,-1.15,0,1.15,2.30):
    box("Roof seam",(x,5.456,-.55),(.028,.026,5.42),"dust")
# Side trim and window frames echo the curved street bay.
for side in (-1,1):
    x=side*3.421
    for y in (.57,2.96,3.10,3.91):
        box("Side speed line",(x,y,-.02),(.04,.048,7.135),"dust")
    for z in (-1.88,.45):
        box("Side window surround",(x,1.84,z),(.13,1.58,1.52),"cream",.045)
        box("Side turquoise pane",(x+side*.071,1.84,z),(.035,1.34,1.27),"jade",.025)
        box("Side highlight",(x+side*.092,2.02,z+.32),(.014,.76,.071),"glint",.014)
    for z in (-3.48,3.40):
        box("Rounded corner pilaster",(side*3.34,2.23,z),(.20,3.65,.26),"cream",.038)
# Door and canopy align with the unchanged Town entry at local x=-1.6.
door=-1.6
box("Entry surround",(door,1.46,3.548),(1.83,2.81,.18),"cream",.059)
box("Mulberry door",(door,1.39,3.651),(1.52,2.61,.12),"plum",.040)
box("Entry glass",(door,1.91,3.719),(1.20,1.17,.035),"jade",.023)
box("Glass highlight",(door-.41,2.11,3.743),(.09,.62,.012),"glint",.012)
box("Brass push plate",(door,.98,3.728),(.19,.37,.036),"gold",.027)
box("Door handle",(door+.54,1.19,3.76),(.049,.31,.05),"cream",.024)
box("Terrazzo threshold",(door,.049,3.96),(2.34,.098,.59),"stone",.037)
box("Slim wing canopy",(door,3.01,4.04),(2.69,.208,1.16),"plum",.055)
box("Canopy plated edge",(door,2.988,4.609),(2.58,.057,.056),"gold",.017)
for x in (-2.49,-1.6,-.71):
    disk("Warm canopy lamp",(x,2.898,4.22),.085,.035,"cream",face="up",sides=12)
# Recessed curved display bay. Mesh normals follow the curve, no transparent layers.
mid, half=1.30,1.71
N=12
def bow(x):
    return 3.57+.55*math.sqrt(max(0,1-((x-mid)/half)**2))
def band(name,left,right,y0,y1,off,thick,color,steps=N):
    xs=[left+(right-left)*i/steps for i in range(steps+1)]
    n=len(xs)
    verts=[point(x,y,bow(x)+j) for j in (off-thick,off) for y in (y0,y1) for x in xs]
    a=2*n
    faces=[]
    for i in range(steps):
        faces.extend(((i,n+i,n+i+1,i+1),(a+i,a+i+1,a+n+i+1,a+n+i),
                      (i,i+1,a+i+1,a+i),(n+i,a+n+i,a+n+i+1,n+i+1)))
    faces.extend(((0,a,a+n,n),(n-1,2*n-1,4*n-1,3*n-1)))
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
    obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj)
    return add(name,obj,color)

left,right=mid-half,mid+half
band("Deep curved window shell",left,right,.59,2.765,.00,.67,"plum")
band("Bow window glass",left,right,.90,2.50,.024,.031,"jade")
band("Cream rounded display sill",left,right,.69,.89,.105,.65,"cream")
band("Brass sill inlay",left+.015,right-.015,.775,.810,.117,.025,"gold")
band("Outer window head",left,right,2.50,2.735,.080,.60,"cream")
band("Plum window head line",left+.026,right-.026,2.58,2.635,.103,.038,"mauve")
for x in (left+.055,.43,1.30,2.17,right-.055):
    box("Slim bronze mullion",(x,1.69,bow(x)+.055),(.069,1.64,.079),"gold",.018)
for x in (.14,1.00,1.89,2.65):
    band("Window highlight",x,x+.063,1.61,2.31,.039,.012,"glint",2)
# Small silhouettes imply display shelves without revealing or changing the real room.
band("Display shelf",-.02,2.65,1.12,1.185,.045,.015,"deep",9)
for x,y,w,h,c in ((.35,1.185,.14,.23,"cream"),(.54,1.185,.12,.31,"mauve"),
                    (1.48,1.185,.17,.24,"dust"),(1.69,1.185,.13,.34,"cream"),
                    (2.24,1.185,.21,.21,"mauve"),(2.49,1.185,.12,.29,"cream")):
    box("Display bottle",(x,y+h/2,bow(x)+.06),(w,h,.047),c,.018)
    box("Bottle cap",(x,y+h+.027,bow(x)+.06),(w*.67,.054,.04),"gold",.013)
# Floating marquee with a shell-shaped medallion.
box("Rounded salon marquee",(.22,3.53,3.56),(5.46,.88,.25),"plum",.11)
box("Marquee inset",(.22,3.53,3.699),(5.23,.72,.050),"mauve",.08)
disk("Deco crest gold rim",(-1.91,3.53,3.746),.31,.11,"gold",sides=20)
disk("Deco crest enamel",(-1.91,3.53,3.812),.259,.029,"plum",sides=20)
for i in range(-3,4):
    theta=i*math.pi/18
    dx,dy=math.sin(theta),math.cos(theta)
    obj=box("Marquee fan ray",(-1.91+.11*dx,3.38+.16*dy,3.839),(.026,.20,.024),"cream",.009)
    obj.rotation_euler.y=-theta
for y in (3.24,3.82):
    box("Lettering rule",(.70,y,3.740),(3.45,.023,.023),"gold",.008)
# A flower pot beside the display window, out of the walking lane.
for x,z in ((3.40,4.69),(3.02,4.76)):
    disk("Rounded planter",(x,.16,z),.21,.32,"stone",face="up",sides=10)
    disk("Planter rim",(x,.321,z),.237,.066,"cream",face="up",sides=10)
    shrub("Planter foliage",(x,.49,z),(.36,.33,.35),"leaf")
    shrub("Petal detail",(x+.068,.65,z),(.19,.14,.17),"pink")

out=Path(sys.argv[sys.argv.index("--")+1]).resolve() if "--" in sys.argv else ROOT/"beauty-salon.glb"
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
        group[0].name="Salon_"+material.name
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
print("BEAUTY_SALON_TRIANGLES",tris)
