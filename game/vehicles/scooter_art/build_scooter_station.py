"""Build the Willowbrook scooter shelter and numbered cradles as one static palette mesh."""
from pathlib import Path
from math import pi
import bpy

HERE=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
TEAL=(.19,.40,.36,1)
DARK=(.13,.25,.24,1)
PALE=(.91,.84,.66,1)
RUBBER=(.25,.33,.33,1)
ALUM=(.43,.57,.52,1)
AMBER=(.93,.64,.26,1)
WHITE=(.96,.93,.80,1)
PAD=(.30,.42,.41,1)

def p(x,y,z): return (x,-z,y)

def color(obj, paint):
    layer=obj.data.color_attributes.new(name="Paint",type="BYTE_COLOR",domain="CORNER")
    for value in layer.data: value.color_srgb=paint

def box(x,y,z,w,h,d,paint):
    bpy.ops.mesh.primitive_cube_add(size=1,location=p(x,y,z))
    obj=bpy.context.object
    obj.scale=(w,d,h)
    color(obj,paint)
    return obj

def tube(a,b,r,paint,n=8):
    from mathutils import Vector
    a,b=Vector(p(*a)),Vector(p(*b))
    axis=b-a
    bpy.ops.mesh.primitive_cylinder_add(vertices=n,radius=r,depth=axis.length,location=(a+b)/2)
    obj=bpy.context.object
    obj.rotation_euler=axis.to_track_quat("Z","Y").to_euler()
    color(obj,paint)

def text(label,x,y,z,size,paint,ground=False):
    bpy.ops.object.text_add(location=p(x,y,z))
    ob=bpy.context.object
    ob.data.body=label
    ob.data.align_x='CENTER'
    ob.data.align_y='CENTER'
    ob.data.size=size
    ob.data.resolution_u=3
    ob.rotation_euler=(0,0,0) if ground else (pi/2,0,0)
    bpy.ops.object.convert(target='MESH')
    color(bpy.context.object,paint)

# Keep the original pad and approach mesh; warm gray finish is a visual overlay.
box(0,.066,3,9.84,.004,4.84,(.61,.66,.60,1))
for x in (-4.85,4.85):
    box(x,.071,3,.037,.004,4.84,PALE)

# Rear-only posts and gussets give a genuine free approach/exit.
for x in (-3.18,3.18):
    box(x,.112,.86,.52,.10,.50,ALUM)
    box(x,1.39,.86,.21,2.56,.23,DARK)
    box(x,.36,.86,.25,.38,.27,TEAL)
    tube((x,1.93,.91),(x,2.59,2.19),.055,TEAL)
    box(x,2.605,2.42,.20,.14,3.35,DARK)

# Raised rear edge, cream folded perimeter, muted standing-seam roof.
roof=box(0,2.762,2.47,7.0,.105,3.66,TEAL)
roof.rotation_euler.x=.042
for x in (-3.49,3.49):
    edge=box(x,2.776,2.47,.085,.105,3.66,PALE)
    edge.rotation_euler.x=.042
for j in range(13):
    seam=box((j-6)*.50,2.825,2.47,.034,.031,3.64,DARK)
    seam.rotation_euler.x=.042
box(0,2.63,.73,6.88,.22,.15,DARK)
box(0,2.647,4.28,7.04,.285,.13,DARK)
box(0,2.780,4.33,7.10,.039,.14,PALE)
box(0,2.511,4.34,7.00,.035,.11,AMBER)
text("SCOOTER STATION",.16,2.645,4.353,.205,WHITE)

# Scooter line icon on the painted fascia.
for x in (-1.62,-1.37):
    tube((x,2.588,4.350),(x,2.588,4.355),.033,WHITE,12)
for a,b in [((-1.63,2.622,4.357),(-1.41,2.622,4.357)),((-1.41,2.622,4.357),(-1.355,2.729,4.357)),((-1.355,2.729,4.357),(-1.422,2.729,4.357))]:
    tube(a,b,.012,WHITE,6)

# Existing box collider is still at z 1.35, x +/- 2.85. Give it a visible low backboard.
box(0,.365,1.35,5.72,.61,.33,DARK)
box(0,.686,1.35,5.75,.052,.39,TEAL)
box(0,.362,1.523,5.69,.05,.019,AMBER)

# Cradles point toward +Z. The narrow wheel guide ends in front of each
# original scooter nose (at z 2.97); it does not intersect the 0.46 m body envelope.
for index,x in enumerate((-2,0,2),1):
    box(x,.072,3.27,1.30,.012,2.82,PAD)
    for offset in (-.62,.62):
        box(x+offset,.081,3.40,.071,.010,2.55,PALE)
    box(x,.081,4.68,1.22,.010,.056,PALE)
    box(x,.113,2.22,.52,.080,1.34,RUBBER)
    for dx in (-.176,.176):
        box(x+dx,.169,2.21,.105,.068,1.34,ALUM)
        box(x+dx,.207,1.83,.10,.02,.41,TEAL)
        # Reflective crown on the exposed guide toe.
        box(x+dx,.205,2.84,.098,.014,.077,AMBER)
    text(str(index),x,.094,4.46,.32,WHITE,ground=True)
    box(x,.52,1.535,.41,.25,.029,TEAL)
    text(str(index),x,.52,1.552,.195,WHITE)

parts=[o for o in bpy.context.scene.objects if o.type=='MESH']
bpy.ops.object.select_all(action='DESELECT')
for obj in parts: obj.select_set(True)
bpy.context.view_layer.objects.active=parts[0]
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bpy.ops.object.join()
ob=bpy.context.object
ob.name="ScooterShelterAndDocks"
ob.data.calc_loop_triangles()
print("Scooter-station triangles:",len(ob.data.loop_triangles))
assert len(ob.data.loop_triangles)<2200
bpy.ops.export_scene.gltf(filepath=str(HERE/"scooter-station.glb"),export_format='GLB',export_vertex_color='ACTIVE',export_materials='NONE')
