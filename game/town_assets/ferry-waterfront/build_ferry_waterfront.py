"""Build the original ferry promenade and pier in Blender background mode."""
from pathlib import Path
from math import cos, sin, tau, floor
from random import Random
from struct import pack
import zlib
import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
NAVY=(.135,.29,.36,1)
TEAL=(.20,.49,.49,1)
IRON=(.23,.29,.30,1)
CREAM=(.94,.90,.77,1)
GOLD=(.82,.63,.32,1)
RUST=(.79,.39,.27,1)
STONE=(.66,.64,.56,1)
TRIM=(.81,.77,.65,1)
TIMBER=(.53,.36,.25,1)
DAMP=(.39,.30,.24,1)
rng=Random(3187)
groups={}

def pt(x,y,z): return (x,-z,y)

def geometry(group,color,points,faces,uv=None):
    vs, fs, cs, uv_all=groups.setdefault(group,([],[],[],[]))
    n=len(vs)
    vs.extend(pt(*p) for p in points)
    fs.extend(tuple(n+i for i in face) for face in faces)
    cs.extend([color]*len(faces))
    uv_all.extend(uv or [(0,0)]*len(points))

def board(group,color,x,z,w,d,y0,y1,k=0):
    l,r=x-w/2,x+w/2
    f,b=z-d/2,z+d/2
    xy=[(l+k,f),(r-k,f),(r,f+k),(r,b-k),(r-k,b),(l+k,b),(l,b-k),(l,f+k)] if k else [(l,f),(r,f),(r,b),(l,b)]
    xy.reverse()
    n=len(xy)
    verts=[(u,y,v) for y in (y0,y1) for u,v in xy]
    faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
    faces.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
    geometry(group,color,verts,faces)

def prism_tube(group,color,a,b,r1,r2,n=8):
    p,q=Vector(a),Vector(b)
    w=(q-p).normalized()
    u=w.cross(Vector((0,0,1) if abs(w.z)<.8 else (0,1,0))).normalized()
    v=w.cross(u)
    pts=[tuple(c+r*(u*cos(i*tau/n)+v*sin(i*tau/n))) for c,r in ((p,r1),(q,r2)) for i in range(n)]
    fs=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
    fs.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
    geometry(group,color,pts,fs)

def paving(x0,x1,z0,z1,y0,y1):
    points=[(x0,y0,z0),(x0,y1,z1),(x1,y1,z1),(x1,y0,z0)]
    geometry('FerryPavers',(1,1,1,1),points,[(0,1,2,3)],[(x/1.6,z/1.6) for x,y,z in points])

# Original promenade from the new town sidewalk at world z=42 to the
# landing apron at z~56.25. Raise only the visually graded threshold.
paving(-1.635,1.635,-16,-15.31,.029,-.002)
paving(-1.635,1.635,-15.31,-1.74,-.002,-.002)
paving(-5.50,5.50,-1.74,1.92,-.002,-.002)
for x in (-1.65,1.65):
    for i in range(12):
        board('ShoreFurniture',TRIM,x,-15.10+i*1.16,.18,1.13,-.036,.006,.023)
for x,w in ((-3.59,3.48),(3.59,3.48)):
    board('ShoreFurniture',TRIM,x,-1.71,w,.17,-.038,.006,.025)
    board('ShoreFurniture',TRIM,x,1.81,w,.17,-.038,.006,.025)
for x in (-5.39,5.39):
    board('ShoreFurniture',TRIM,x,.05,.19,3.6,-.038,.006,.024)
# Matching lighthouse-style bollards outside the walking lane.
for x,z in ((-1.91,-11.63),(1.91,-11.63),(-1.93,-4.65),(1.93,-4.65),(-3.10,-.99),(3.10,-.99)):
    board('ShoreFurniture',STONE,x,z,.30,.30,-.02,.065,.05)
    prism_tube('ShoreFurniture',NAVY,(x,.065,z),(x,.69,z),.105,.083)
    prism_tube('ShoreFurniture',CREAM,(x,.60,z),(x,.66,z),.095,.095)
    prism_tube('ShoreFurniture',TEAL,(x,.69,z),(x,.75,z),.10,.05)
# Tapered boardwalk fascia and staggered weathered plank joints.
board('WeatheredPier',DAMP,0,2.65,5.70,7.50,-.25,-.082,.11)
for x in (-2.81,2.81):
    board('WeatheredPier',NAVY,x,2.65,.11,7.41,-.23,-.07,.035)
board('WeatheredPier',NAVY,0,6.3,5.6,.15,-.225,-.065,.036)
for row in range(25):
    z=-.99+.30*row
    cut=(-.85,.05,1.10,.45,-1.2)[row%5]
    for a,b in ((-2.79,cut-.014),(cut+.014,2.79)):
        var=rng.uniform(-.09,.12)
        color=(.61+var,.49+var,.39+var*.73,1)
        board('WeatheredPier',color,(a+b)/2,z,b-a,.285,-.085,.067,.013)
        # Dark nailed ends, very sparse so the plank scale reads from the ground.
        if row%4==1:
            for x in (a+.10,b-.10):
                board('WeatheredPier',DAMP,x,z,.045,.041,.066,.071,.008)
for x in (-2.67,2.67):
    # Pier posts are intentionally outside the walking strip.
    for z in ([1.15,2.32,3.52,5.77,6.15] if x>0 else [1.15,2.37,3.58,4.78,6.0]):
        board('WeatheredPier',TIMBER,x,z,.29,.29,-.90,1.08,.045)
        board('WeatheredPier',CREAM,x,z,.33,.33,1.08,1.155,.059)
        board('WeatheredPier',NAVY,x,z,.306,.306,.72,.81,.043)
    # Exact original east opening leaves the folding gangway and boarding clear.
    for z0,z1 in ([(1.15,3.52),(5.77,6.15)] if x>0 else [(1.15,6.0)]):
        board('WeatheredPier',NAVY,x,(z0+z1)/2,.14,z1-z0,.82,.94,.028)
        board('WeatheredPier',TIMBER,x,(z0+z1)/2,.105,z1-z0,.49,.574,.019)
    # Flat non-obstructing yellow and white warning stripe at the seaward cap.
    for j in range(5):
        board('WeatheredPier',CREAM if j%2==0 else GOLD,x,5.92+j*.084,.27,.052,.067,.073)
# An accent stripe to point at the actual gangway lip on the east.
for i in range(5):
    board('WeatheredPier',CREAM,1.52+i*.16,4.97,.086,.16,.067,.075,.016)
prism= [(.0,.075,5.10),(.0,.075,4.84)]
geometry('WeatheredPier',CREAM,[(2.12,.074,4.97),(1.97,.074,4.775),(1.97,.074,5.165)],[(0,1,2)])
# Realistic mooring cleats and dark rubber fenders, outside the gangway span.
for x,z in ((2.53,1.8),(-2.53,4.34),(2.53,6.22)):
    board('WeatheredPier',IRON,x,z,.20,.29,.067,.10,.035)
    prism_tube('WeatheredPier',IRON,(x,.10,z),(x,.18,z),.062,.075)
    prism_tube('WeatheredPier',IRON,(x,.18,z-.22),(x,.18,z+.22),.051,.051)
    board('WeatheredPier',IRON,x*1.13,z,.35,.48,-.40,-.19,.065)
# Existing marine plaque is retained; add new end-grained supports and caps.
for x in (-5.01,-2.29):
    board('ShoreFurniture',TIMBER,x,.95,.165,.191,-.024,2.20,.036)
    board('ShoreFurniture',TEAL,x,.95,.221,.251,2.20,2.248,.040)
    board('ShoreFurniture',CREAM,x,.95,.187,.212,.22,.32,.025)

def make_texture(path):
    """A tiny seamless 256px baked running-bond limestone pattern."""
    n=256
    blocks=[(-9,1,7,3),(2,7,-6,5),(8,-8,1,5),(1,8,-5,-8),
            (-6,5,8,2),(6,-4,1,8),(1,8,-7,3),(8,-7,7,-1)]
    pixels=bytearray()
    for y in range(n):
        pixels.append(0)
        for x in range(n):
            row=(y//32)%8
            q=(x+32*(row%2))%n
            col=q//64
            u,v=q%64,y%32
            edge=min(u,63-u,v,31-v)
            noise=((x*73+y*93+(x*y)*37)%21)-10
            waves=2.5*cos(x*tau/32+y*tau/16)+1.7*cos(y*tau/8)
            drift=blocks[row][col]+noise*.35+waves
            base=(190,177,151)
            if edge<1: base=(111,108,95); drift=noise*.19
            elif edge<2: base=(157,149,132)
            elif u==2 or v==2: base=(200,189,165)
            elif u==61 or v==29: base=(173,165,145)
            for val in base: pixels.append(max(0,min(255,int(val+drift))))
    def chunk(tag,payload):
        return pack(">I",len(payload))+tag+payload+pack(">I",zlib.crc32(tag+payload))
    path.write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",pack(">IIBBBBB",n,n,8,2,0,0,0))+
                     chunk(b"IDAT",zlib.compress(bytes(pixels),9))+chunk(b"IEND",b""))

triangles=0
for name,(verts,faces,colors,uv) in groups.items():
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    paint=mesh.color_attributes.new(name='Paint',type='BYTE_COLOR',domain='CORNER')
    tile=mesh.uv_layers.new(name='PaverUV') if name=='FerryPavers' else None
    for poly,color in zip(mesh.polygons,colors):
        for li in poly.loop_indices:
            paint.data[li].color_srgb=color
            if tile: tile.data[li].uv=uv[mesh.loops[li].vertex_index]
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    mesh.calc_loop_triangles()
    triangles+=len(mesh.loop_triangles)
assert triangles<6500,triangles
make_texture(HERE/'ferry-limestone.png')
print(f"Ferry waterfront: {len(groups)} batches; {triangles} triangles, one 256px limestone texture.")
bpy.ops.export_scene.gltf(filepath=str(HERE/'ferry-waterfront.glb'),export_format='GLB',
                         export_vertex_color='ACTIVE',export_materials='NONE')
