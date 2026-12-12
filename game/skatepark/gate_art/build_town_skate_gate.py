"""Build the Town skate plaza and apron with vertex colours; the summer arch is instanced separately."""
from pathlib import Path
from math import sin, cos, tau
import bpy

HERE=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
TEAL=(.23,.48,.45,1)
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


# One low-poly set behind the practice plaza, not a second playable skatepark.
# The solid mural plinth hides the bottom of the ramp from the sidewalk.
PANEL=(.12,.29,.34,1)
COPING=(.95,.35,.17,1)
PLY=(.82,.54,.28,1)
GOLD=(.96,.74,.31,1)
box(0,1.13,11.02,11.68,2.10,2.44,PANEL,.055)
box(0,2.19,11.02,11.8,.14,2.5,COPING,.04)
box(0,.19,11.02,11.8,.22,2.5,EDGE,.035)
for x in (-5.15,5.15):
    box(x,1.12,9.75,.36,1.7,.20,TEAL,.034)
    box(x,1.78,9.62,.24,.23,.075,GOLD,.019)
for x in (-4.0,4.0):
    box(x,.91,9.78,.34,.12,.10,COPING,.01)

# An extruded ramp profile with flat decks, curved transitions and orange
# coping; everyone skates the full version after the normal scene change.
curve=[(-5.2,3.77),(-3.95,3.77),(-3.80,3.43),(-3.55,3.13),
       (-3.20,2.87),(-2.80,2.65),(-2.32,2.49),(-1.80,2.38),
       (-1.20,2.34),(1.20,2.34),(1.80,2.38),(2.32,2.49),
       (2.80,2.65),(3.20,2.87),(3.55,3.13),(3.80,3.43),
       (3.95,3.77),(5.2,3.77)]
profile=curve+[(5.2,2.25),(-5.2,2.25)]
n=len(profile)
points=[(x,y,z) for z in (10.37,11.92) for x,y in profile]
mesh("Summer pipe silhouette",points,
     [tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+
     [(i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n)],TEAL)
for (x0,y0),(x1,y1) in zip(curve,curve[1:]):
    mesh("Warm plywood",
         [(x0,y0+.012,10.35),(x0,y0+.012,11.94),
          (x1,y1+.012,11.94),(x1,y1+.012,10.35)],
         [(0,1,2,3)],PLY)
for side in (-1,1):
    box(side*3.92,3.77,11.15,.15,.15,1.66,COPING,.035)
    box(side*4.66,3.88,11.92,1.24,.11,.095,GOLD,.028)
    for x in (4.1,5.19):
        box(side*x,4.06,11.92,.065,.60,.065,PANEL)
    box(side*4.66,4.34,11.92,1.24,.075,.075,PANEL,.02)

bpy.ops.object.select_all(action='DESELECT')
for ob in parts: ob.select_set(True)
bpy.context.view_layer.objects.active=parts[0]
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.ops.object.join()
ob=bpy.context.object
ob.name="WillowbrookSkatePlazaAndApron"
ob.data.calc_loop_triangles()
print("Skate gate triangles:",len(ob.data.loop_triangles))
assert len(ob.data.loop_triangles)<1800
bpy.ops.export_scene.gltf(filepath=str(HERE/"town-skate-gate.glb"),export_format='GLB',export_vertex_color='ACTIVE',export_materials='NONE')
