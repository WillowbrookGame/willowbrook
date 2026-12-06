"""Build the Town skate entrance as one Blender/Godot vertex-colour batch."""
from pathlib import Path
from math import pi, sin, cos, tau
import bpy

HERE=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
IRON=(.16,.24,.26,1)
TEAL=(.23,.48,.45,1)
DEEP=(.18,.37,.36,1)
CREAM=(.97,.89,.71,1)
TERRACOTTA=(.79,.38,.25,1)
WOOD=(.72,.54,.34,1)
CONCRETE=(.72,.69,.62,1)
EDGE=(.59,.57,.51,1)
JOINT=(.51,.52,.47,1)
INK=(.46,.58,.54,1)
parts=[]

def p(x,y,z): return (x,-z,y)

def color(obj,c):
    color_layer=obj.data.color_attributes.new(name="Paint",type="BYTE_COLOR",domain="CORNER")
    for corner in color_layer.data: corner.color_srgb=c
    parts.append(obj)

def mesh(name, points, faces, paint):
    m=bpy.data.meshes.new(name)
    m.from_pydata([p(*v) for v in points],[],faces)
    m.update()
    obj=bpy.data.objects.new(name,m)
    bpy.context.collection.objects.link(obj)
    color(obj,paint)
    return obj

def slab(name, shape, paint):
    # Author all slabs looking down from above; no physics nodes are exported.
    return mesh(name,shape,[tuple(range(len(shape)-1,-1,-1))],paint)

def box(x,y,z,w,h,d,paint,bevel=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=p(x,y,z))
    ob=bpy.context.object
    ob.scale=(w,d,h)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if bevel:
        mod=ob.modifiers.new("Cast edge","BEVEL")
        mod.width=bevel
        mod.segments=1
        bpy.ops.object.modifier_apply(modifier=mod.name)
    color(ob,paint)
    return ob

def button(x,y,z,r,paint):
    bpy.ops.mesh.primitive_cylinder_add(vertices=8,radius=r,depth=.028,location=p(x,y,z),rotation=(pi/2,0,0))
    color(bpy.context.object,paint)

def title(label,x,y,z,size,paint,rear=False):
    bpy.ops.object.text_add(location=p(x,y,z))
    ob=bpy.context.object
    ob.data.body=label
    ob.data.align_x='CENTER'
    ob.data.align_y='CENTER'
    ob.data.size=size
    ob.data.resolution_u=3
    ob.rotation_euler=(pi/2,0,0 if rear else pi)
    bpy.ops.object.convert(target="MESH")
    color(bpy.context.object,paint)

# Existing post feet/colliders remain centered at +/-2.21. Bolt shoes and
# inside brackets read as formed steel without taking up the opening.
for s in (-1,1):
    x=s*2.21
    box(x,1.466,0,.342,2.91,.44,DEEP,.032)
    box(x,.100,0,.48,.19,.52,IRON,.028)
    box(x,.20,-.194,.315,.050,.07,TERRACOTTA,.012)
    box(x,1.49,-.223,.097,2.54,.027,TEAL,.009)
    box(x,2.63,-.124,.54,.130,.25,IRON,.02)
    for y in (.31,2.47,2.69):
        button(x,y,-.24,.039,CREAM)

# A raised nose and tail give the horizontal marquee a recognisable deck silhouette.
outline=[(-2.74,2.86),(-2.67,3.02),(-2.48,3.13),(-2.16,3.15),(-1.82,3.05),
         (1.82,3.05),(2.16,3.15),(2.48,3.13),(2.67,3.02),(2.74,2.86),
         (2.67,2.70),(2.48,2.59),(2.13,2.58),(1.82,2.64),
         (-1.82,2.64),(-2.13,2.58),(-2.48,2.59),(-2.67,2.70)]
rings=[]
for z,scale in ((-.270,.966),(-.247,1),(-.095,1),(-.072,.966)):
    rings.extend((x*scale,2.86+(y-2.86)*scale,z) for x,y in outline)
n=len(outline)
bottom=[tuple(range(n))]
top=[tuple(range(n*4-1,n*3-1,-1))]
sides=[((j+1)*n+i,(j+1)*n+(i+1)%n,j*n+(i+1)%n,j*n+i) for j in range(3) for i in range(n)]
mesh("Deck spine",rings,bottom+sides+top,WOOD)
def face(name,z,scale,paint):
    coords=[(x*scale,2.86+(y-2.86)*scale,z) for x,y in outline]
    mesh(name,coords,[tuple(range(n)) if z<-.25 else tuple(range(n-1,-1,-1))],paint)
face("Front color",-.273,.951,TEAL)
face("Back color",-.069,.951,DEEP)
title("WILLOWBROOK",0,2.950,-.279,.152,CREAM)
title("S K A T E   P A R K",0,2.762,-.279,.225,CREAM)
for x in (-2.32,2.32):
    button(x,2.86,-.282,.075,TERRACOTTA)
    for dx in (-.164,.164):
        button(x+dx,2.86,-.281,.024,CREAM)

# Low concrete walls remain aligned to the four original Arch collision shapes.
for s in (-1,1):
    x=s*3.88
    box(x,.402,0,3.0,.804,.36,CONCRETE,.035)
    box(x,.801,0,3.0,.098,.367,EDGE,.02)
    for offset in (-.76,.72):
        box(x+offset,.405,-.183,.019,.71,.006,JOINT)
    for offset in (-.21,0,.21):
        tag=box(x+offset,.402,-.189,.104,.27,.018,TEAL,.008)
        tag.rotation_euler.y=-s*.40

# Replace the unbroken bright plaza with a quiet cast-concrete grid, at the
# exact height and footprint of the authored 21 x 16 m plaza.
box(0,.04,4.0,21,.08,16,(.62,.60,.56,1))
for ri in range(5):
    z0=-4+ri*3.2
    for ci in range(7):
        x0=-10.5+ci*3.0
        # Skip the slabs below the entry apron until its rear seam.
        if ri==0 and ci==3:
            continue
        colorway=(.77+((ri*3+ci)%4)*.008,.745+((ri+ci)%3)*.008,.687+((2*ri+ci)%4)*.008,1)
        slab("Cast plaza panel",[(x0+.014,.082,z0+.014),(x0+2.986,.082,z0+.014),
                                 (x0+2.986,.082,z0+3.186),(x0+.014,.082,z0+3.186)],colorway)

# 3m apron: the first slope starts flush at the Town sidewalk's 42m edge.
rows=[(-4.0,-3.77,.094,.128),(-3.77,-2.95,.128,.129),(-2.95,-2.05,.129,.129),(-2.05,-1.0,.129,.129),(-1.0,0.08,.129,.084)]
for row,(z0,z1,y0,y1) in enumerate(rows):
    for col in range(3):
        a=-1.5+col; b=a+1
        c=CONCRETE if (row+col)%3 else (.69,.67,.59,1)
        slab("Scored apron",[(a+.008,y0,z0),(b-.008,y0,z0),(b-.008,y1,z1-.009),(a+.008,y1,z1-.009)],c)
    if row>1 and row<4:
        for x in (-1.23,1.23):
            slab("Faded painted edge",[(x-.027,y0+.002,z0+.02),(x+.027,y0+.002,z0+.02),(x+.027,y1+.002,z1-.03),(x-.027,y1+.002,z1-.03)],INK)

# Monochrome deck-and-wheels stencil, flush with the slabs.
def mark(name, xy, paint):
    slab(name,[(x,.132,z) for x,z in xy],paint)
mark("Deck stencil",[(-.57,-2.4),(-.43,-2.51),(.46,-2.51),(.56,-2.40),(.44,-2.34),(-.42,-2.34)],INK)
for x in (-.32,.32):
    mark("Wheel stencil",[(x+.086*cos(i*tau/10),-2.575+.077*sin(i*tau/10)) for i in range(10)],INK)
for s in (-1,1):
    x=.76*s
    mark("Stencil bracket",[(x,-2.52),(x+.035*s,-2.52),(x+.18*s,-2.40),(x+.132*s,-2.40)],INK)

bpy.ops.object.select_all(action='DESELECT')
for ob in parts: ob.select_set(True)
bpy.context.view_layer.objects.active=parts[0]
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.ops.object.join()
ob=bpy.context.object
ob.name="WillowbrookDeckGateAndApron"
ob.data.calc_loop_triangles()
print("Skate gate triangles:",len(ob.data.loop_triangles))
assert len(ob.data.loop_triangles)<2500
bpy.ops.export_scene.gltf(filepath=str(HERE/"town-skate-gate.glb"),export_format='GLB',export_vertex_color='ACTIVE',export_materials='NONE')
