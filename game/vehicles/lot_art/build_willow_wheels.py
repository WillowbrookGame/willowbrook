"""Blender source for Willow Wheels. Coordinates match its authored Town lot."""
from pathlib import Path
import bpy

HERE = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
TEAL = (.11,.41,.39,1)
DARK = (.075,.25,.25,1)
CREAM = (.94,.86,.64,1)
GOLD = (.87,.64,.30,1)
CHROME = (.60,.68,.66,1)
ASPHALT = (.37,.40,.42,1)
APRON = (.52,.53,.49,1)
JOIN = (.37,.40,.38,1)
WHITE = (.95,.91,.80,1)
RUBBER = (.20,.23,.23,1)
parts = []

def chamfer(x,z,w,d,k):
    l,r=x-w/2,x+w/2
    f,b=z-d/2,z+d/2
    return [(l+k,f),(r-k,f),(r,f+k),(r,b-k),(r-k,b),(l+k,b),(l,b-k),(l,f+k)] if k else [(l,f),(r,f),(r,b),(l,b)]

def prism(color,outline,y0,y1):
    # Blender XY uses the opposite handedness of the game's ground plane.
    xy=list(reversed(outline))
    n=len(xy)
    vertices=[(x,-z,y) for y in (y0,y1) for x,z in xy]
    faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
    faces.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
    mesh=bpy.data.meshes.new('prism')
    mesh.from_pydata(vertices,[],faces)
    mesh.update()
    pigment=mesh.color_attributes.new(name='Paint',type='BYTE_COLOR',domain='CORNER')
    for p in pigment.data: p.color_srgb=color
    part=bpy.data.objects.new('lot_part',mesh)
    bpy.context.collection.objects.link(part)
    parts.append(part)

def slab(color,x,z,w,d,y0,y1,k=0):
    prism(color,chamfer(x,z,w,d,k),y0,y1)

def batch(name):
    bpy.ops.object.select_all(action='DESELECT')
    for item in parts: item.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]
    bpy.ops.object.join()
    bpy.context.object.name=name
    parts.clear()

# Rounded cream and jade motor-court canopy. It uses the old two column sites.
slab(DARK,19,-.10,4.88,3.26,3.44,3.51,.17)
slab(TEAL,19,-.10,5.04,3.42,3.51,3.80,.20)
slab(GOLD,19,-.10,5.07,3.45,3.51,3.54,.20)
slab(CREAM,19,-.10,5.11,3.48,3.79,3.88,.21)
slab(CREAM,19,-.10,4.70,3.10,3.88,3.94,.18)
for i in range(11):
    xi=17.02+i*.396
    slab(CHROME,xi,-.10,.032,2.95,3.94,3.975,.015)
for x in (16.7,21.3):
    slab(JOIN,x,-1.5,.40,.40,.052,.15,.046)
    slab(CREAM,x,-1.5,.28,.28,.15,.68,.044)
    slab(CHROME,x,-1.5,.27,.27,.68,.73,.04)
    slab(TEAL,x,-1.5,.225,.225,.73,3.46,.037)
    slab(DARK,x,-1.5,.26,.26,3.34,3.46,.04)
# Embossed horizontal "speed lines" confined to the fascia.
for x in (16.85,21.15):
    for y,w in ((3.57,.29),(3.63,.37),(3.69,.43)):
        slab(CREAM,x,1.625,w,.024,y,y+.016,.007)

# Walk-up counter centered on the original solid desk. Both sides remain accessible.
slab(DARK,19,.7,2.20,1.06,.052,.17,.12)
slab(TEAL,19,.7,2.44,1.23,.17,1.12,.132)
slab(CHROME,19,.7,2.49,1.29,.17,.24,.139)
slab(CREAM,19,.7,2.57,1.36,1.12,1.25,.155)
slab(GOLD,19,.7,2.55,1.345,1.12,1.145,.15)
for z in (.083,1.317):
    for i in range(10):
        slab(DARK,18.01+i*.22,z,.04,.021,.29,.83,.008)
    slab(CREAM,19,z+.012*(1 if z>1 else -1),.87,.026,.89,1.04,.01)
slab(DARK,19.68,.61,.29,.20,1.25,1.37,.04)
slab(CHROME,19.68,.61,.23,.145,1.37,1.393,.014)
for i in range(3):
    slab((CREAM,TEAL,WHITE)[i],18.45+i*.19,.81,.15,.26,1.25+i*.007,1.259+i*.007,.012)
batch('MotorCourtCanopyAndDesk')

# Fresh pavement within the old apron; the original ground and collision remain.
slab(APRON,25.6,1.75,18.4,7.9,.032,.054,.17)
for x in (17.45,21.47,25.75,30.05,34.71):
    slab(JOIN,x,1.75,.025,7.57,.054,.056)
slab(JOIN,25.6,-1.87,17.8,.026,.054,.056)
for i,x in enumerate((23.6,27.9,32.2)):
    slab(ASPHALT,x,2.3,3.31,5.55,.054,.080,.13)
    for dx in (-1.61,1.61):
        slab(WHITE,x+dx,2.3,.09,5.21,.080,.082,.01)
    slab(WHITE,x,-.36,3.14,.08,.080,.082,.014)
    slab(RUBBER,x,4.94,1.77,.21,.08,.143,.06)
    for dx in (-.58,0,.58):
        slab(GOLD,x+dx,4.94,.25,.175,.143,.145,.034)
    # Bay numbers as one/two/three cream badge bars facing the sidewalk.
    for j in range(i+1):
        slab(WHITE,x+(j-i/2)*.15,5.36,.085,.25,.080,.082,.009)
# Bridge the original apron to the sidewalk without touching road collision.
slab(CREAM,19,6.757,3.18,2.0,.021,.052,.12)
for z in (6.07,6.65,7.23):
    slab(JOIN,19,z,2.95,.024,.052,.054)
# The pedestrian route reads as a contrasting stripe behind existing road curb.
for x in (17.82,18.41,19.0,19.59,20.18):
    slab(GOLD,x,5.61,.34,.085,.054,.056,.015)
batch('MotorCourtPaintedApron')
count=0
for obj in bpy.context.scene.objects:
    obj.data.calc_loop_triangles()
    count+=len(obj.data.loop_triangles)
assert count < 5000, count
print(f"Willow Wheels: {len(bpy.context.scene.objects)} Blender batches, {count} triangles")
bpy.ops.export_scene.gltf(filepath=str(HERE/'willow-wheels-lot.glb'),export_format='GLB',
                         export_vertex_color='ACTIVE',export_materials='NONE')
