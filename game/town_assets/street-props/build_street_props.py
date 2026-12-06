"""Build the Café-to-Bank street furniture as low-poly vertex-color batches."""
from pathlib import Path
import json
from math import sin, cos, tau
import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
GREEN=(.19,.33,.27,1)
GOLD=(.59,.42,.19,1)
CREAM=(.95,.8,.50,1)
IRON=(.23,.27,.27,1)
WHITE=(.95,.94,.81,1)
STONE=(.47,.40,.32,1)

def pt(x,y,z): return (x,-z,y)
def P(x,y,z): return Vector(pt(x,y,z))
parts=[]
placements=[]

def box(x,y,z,a,b,c,color):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pt(x,y,z))
    obj=bpy.context.object
    obj.scale=(a,c,b)
    record(color)

def tube(a,b,r,s,color,n=8):
    start,end=P(*a),P(*b)
    delta=end-start
    bpy.ops.mesh.primitive_cone_add(vertices=n,radius1=r,radius2=s,depth=delta.length,location=(start+end)/2)
    bpy.context.object.rotation_euler=delta.to_track_quat('Z','Y').to_euler()
    record(color)

def record(color):
    obj=bpy.context.object
    layer=obj.data.color_attributes.new(name="Paint",type='BYTE_COLOR',domain='CORNER')
    for corner in layer.data: corner.color_srgb=color
    parts.append(obj)

def lamp(x,z):
    placements.append(('lamp',x,z,.22,.22))
    tube((x,.094,z),(x,.23,z),.205,.17,STONE)
    tube((x,.23,z),(x,.45,z),.135,.097,GREEN)
    tube((x,.45,z),(x,2.64,z),.073,.047,GREEN)
    for y in (.47,2.52,2.64):
        tube((x,y,z),(x,y+.045,z),.09,.09,GOLD)
    tube((x,2.67,z),(x,2.76,z),.135,.175,GREEN,4)
    tube((x,2.76,z),(x,3.05,z),.175,.215,CREAM,4)
    for dx,dz in ((1,0),(-1,0),(0,1),(0,-1)):
        tube((x+.175*dx,2.76,z+.175*dz),(x+.216*dx,3.07,z+.216*dz),.017,.022,GREEN,4)
    tube((x,3.05,z),(x,3.24,z),.24,.065,GREEN,4)
    tube((x,3.24,z),(x,3.32,z),.067,.032,GOLD)

GLYPHS={
    'A': ('010','101','111','101','101'), 'B': ('110','101','110','101','110'),
    'C': ('011','100','100','100','011'), 'E': ('111','100','110','100','111'),
    'F': ('111','100','110','100','100'), 'K': ('10001','10010','11100','10010','10001'),
    'N': ('10001','11001','10101','10011','10001'),
}

def pixel(x,y,z,face,across=False):
    corners=[pt(x,y+b*.017,z-a*.0125) if across else pt(x+a*.0125,y+b*.017,z)
             for a,b in ((-1,-1),(-1,1),(1,1),(1,-1))]
    if face > 0: corners.reverse()
    mesh=bpy.data.meshes.new("PaintPixel")
    mesh.from_pydata(corners,[],[(0,1,2,3)])
    obj=bpy.data.objects.new("PaintPixel",mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    record(WHITE)

def sign(x,z,way,label):
    placements.append((label,x,z,.15,.15))
    width=max(1.28, 1.28+max(len(label)-4,0)*.174)
    tube((x,.094,z),(x,.20,z),.136,.116,STONE)
    tube((x,.20,z),(x,2.03,z),.052,.052,GREEN)
    tube((x,2.32,z),(x,2.40,z),.065,.039,GOLD)
    xc=x+.27*way
    box(xc,2.16,z,width,.32,.062,GREEN)
    for face in (-1,1):
        box(xc,2.16,z+.034*face,width-.08,.268,.008,GOLD)
        box(xc,2.16,z+.039*face,width-.12,.22,.007,GREEN)
        for k,letter in enumerate(label):
            for row,pixels in enumerate(GLYPHS[letter]):
                for col,on in enumerate(pixels):
                    if on == '1':
                        u=(k*6+col+(5-len(pixels))/2-(len(label)-1)*3-2)*.029
                        pixel(xc+face*u-.075*way,2.16+(2-row)*.034,z+.046*face,face)
        vx=xc+(width*.5-.16)*way
        tube((vx-.23*way,2.16,z+.046*face),(vx,2.16,z+.046*face),.014,.014,WHITE,4)
        for dy in (-.065,.065):
            tube((vx-.10*way,2.16+dy,z+.046*face),(vx,2.16,z+.046*face),.016,.016,WHITE,4)

GLYPHS.update({
    'D': ('1110','1001','1001','1001','1110'),
    'Y': ('101','101','010','010','010'),
    'I': ('111','010','010','010','111'),
    'L': ('100','100','100','100','111'),
    'M': ('10001','11011','10101','10001','10001'),
    'O': ('0110','1001','1001','1001','0110'),
    'R': ('1110','1001','1110','1010','1001'),
    'S': ('011','100','010','001','110'),
    'T': ('111','010','010','010','010'),
    'W': ('10001','10001','10101','11011','10001'),
})

def street_blade(x,y,z,label,across):
    # The two original road names stay readable from both sides.
    ox,oz=(0,.79) if across else (-.79,0)
    x,z=x+ox,z+oz
    for depth, thickness, width, height, color in ((0,.064,1.72,.33,GREEN),(.036,.009,1.65,.27,GOLD),(.043,.009,1.59,.225,GREEN)):
        for side in ((1,) if depth==0 else (-1,1)):
            if across: box(x+side*depth,y,z,thickness,height,width,color)
            else: box(x,y,z+side*depth,width,height,thickness,color)
    glyphs=[GLYPHS[c] if c!=' ' else ('00',)*5 for c in label]
    total=sum(len(g[0])+1 for g in glyphs)-1
    for side in (-1,1):
        cursor=0
        for glyph in glyphs:
            for row,bits in enumerate(glyph):
                for column,on in enumerate(bits):
                    if on!='1': continue
                    u=(cursor+column-(total-1)/2)*.027*side
                    cy=y+(2-row)*.034
                    if across: pixel(x+side*.049,cy,z-u,side,across=True)
                    else: pixel(x+u,cy,z+side*.049,side)
            cursor+=len(glyph[0])+1

def street_names(x,z):
    placements.append(('street_post',x,z,.15,.15))
    tube((x,.094,z),(x,.20,z),.136,.116,STONE)
    tube((x,.20,z),(x,3.11,z),.055,.049,GREEN)
    tube((x,3.11,z),(x,3.22,z),.067,.030,GOLD)
    street_blade(x,2.56,z,"MARKET STREET",False)
    street_blade(x,2.94,z,"WILLOW LANE",True)

def rack(x,z):
    placements.append(('rack',x,z,1.0,.30))
    # Three inverted hoops on a narrow mounting strip, parallel to the curb.
    box(x,.108,z,1.88,.028,.45,STONE)
    for dx in (-.62,0,.62):
        a=[(x+dx,.12,z+.17),(x+dx,.69,z+.17)]
        a.extend((x+dx,.69+.17*sin(i*tau/12),z+.17*cos(i*tau/12)) for i in range(1,7))
        a.append((x+dx,.12,z-.17))
        for i in range(len(a)-1): tube(a[i],a[i+1],.039,.039,IRON,6)
def batch(name):
    bpy.ops.object.select_all(action='DESELECT')
    for p in parts: p.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    bpy.ops.object.join()
    bpy.context.object.name=name
    parts.clear()

# Keep furniture at the outer curb edge or outside the 12 m road tile.
lamp(8,17.11); lamp(21.2,17.11); rack(11.3,18.22); sign(7.0,17.16,1,"CAFE")
street_names(5.2,17.2)
batch("CafeFrontage")
for z in (5,-5,-21): lamp(-5.18,z)
sign(-5.23,-28.95,-1,"BANK")
street_names(-5.2,6.8)
batch("MarketWalk")
for x in (-12,-23,-43,-57): lamp(x,-30.80)
rack(-52.0,-29.37); sign(-30.7,-30.81,-1,"BANK")
batch("BankBlock")
for x,z in ((7.5,-29),(24.5,-19)): lamp(x,z)
batch("VillageGreenLanterns")
# Block-sized batches keep distant props out of view and preserve uncluttered corners.
for x,z in ((-5.17,-41.15),(5.17,-42.0),(8.3,-30.75),(21.2,-41.15),(29.6,-41.15),(43.6,-41.15)):
    lamp(x,z)
rack(4.65,-45.63)
sign(7.15,-41.13,-1,"ARCADE")
batch("ArcadeAndNorth")

for x,z in ((-8.0,-16.98),(-20.95,-17.05),(-28.4,-6.8)):
    lamp(x,z)
rack(-18.83,-17.92)
sign(-10.10,-17.16,-1,"LIBRARY")
batch("LibraryBlock")

for x,z in ((-21.5,17.1),(-8.0,17.12),(-28.3,17.13)):
    lamp(x,z)
rack(-12.65,18.60)
sign(-9.45,17.15,-1,"STORE")
batch("TownStoreBlock")

for x,z in ((7.1,-6.79),(17.4,-6.85),(28.0,-17.17),(29.2,6.82),(30.82,19.8),(29.1,41.14)):
    lamp(x,z)
batch("EastMarketAndPlayground")

# Residential corners, not every house. Keep both north/south driveway rows open.
for x,z in ((-66.8,-17.2),(-66.8,6.80),(-66.8,17.2),(-66.8,30.8)):
    lamp(x,z)
batch("WestResidential")

for x,z in ((66.8,-17.2),(66.8,6.80),(66.8,17.2),(66.8,30.8)):
    lamp(x,z)
batch("EastResidential")
count=0
for ob in bpy.context.scene.objects:
    ob.data.calc_loop_triangles()
    count+=len(ob.data.loop_triangles)
assert count < 20000, count
print(f"Street furniture: {len(bpy.context.scene.objects)} batches, {count} triangles.")
bpy.ops.export_scene.gltf(filepath=str(HERE/"cafe-bank-street-props.glb"),export_format='GLB',export_vertex_color='ACTIVE',export_materials='NONE')
(HERE/"placement-audit.json").write_text(json.dumps(placements, indent=2)+chr(10), encoding="utf-8")
