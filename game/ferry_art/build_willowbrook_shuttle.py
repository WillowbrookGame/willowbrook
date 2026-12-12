"""Original Willowbrook launch. Build: blender --background --python build_willowbrook_shuttle.py."""
from pathlib import Path
from random import Random
from math import sin, cos, tau
import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
batches = {}
rng = Random(276)
NAVY = (.105, .22, .235, 1)
TEAL = (.195, .47, .445, 1)
CREAM = (.93, .855, .685, 1)
RED = (.73, .345, .245, 1)
GLASS = (.21, .40, .435, 1)
GLINT = (.47, .64, .655, 1)
RUBBER = (.13, .164, .177, 1)
BRASS = (.81, .64, .35, 1)
TIMBER = (.54, .40, .285, 1)
SHADOW = (.34, .28, .21, 1)

def shape(batch, color, coords, polygons):
    v, f, c = batches.setdefault(batch, ([], [], []))
    off = len(v)
    # Author in Godot coordinates: X beam, Y up, +Z bow.
    v.extend((x, -z, y) for x,y,z in coords)
    f.extend(tuple(off+i for i in poly) for poly in polygons)
    c.extend([color]*len(polygons))

def rings(batch, colors, rows):
    n = len(rows[0])
    vs = [p for row in rows for p in row]
    shape(batch, colors[0], vs, [tuple(range(n-1,-1,-1))])
    # Side order is CCW from below for the chosen waterline loop.
    for a,color in enumerate(colors[1:]):
        i = a*n
        shape(batch, color, vs[i:i+2*n], [(j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n)])
    shape(batch, colors[-1], vs[-n:], [tuple(range(n))])

def cutbox(batch, color, x0,x1,y0,y1,z0,z1, k=.04):
    loop = [(x0+k,z0),(x0,z0+k),(x0,z1-k),(x0+k,z1),
            (x1-k,z1),(x1,z1-k),(x1,z0+k),(x1-k,z0)]
    rings(batch, [color,color], [[(x,y,z) for x,z in loop] for y in (y0,y1)])

def rod(batch,color,a,b,r,n=6):
    p,q = Vector(a),Vector(b)
    w = (q-p).normalized()
    u = w.cross(Vector((0,1,0) if abs(w.y)<.8 else (0,0,1))).normalized()
    v = w.cross(u)
    rings(batch,[color,color], [[tuple(c+r*(u*cos(i*tau/n)+v*sin(i*tau/n))) for i in range(n)] for c in (p,q)])

outline = [(-1.24,-6.45),(-1.48,-6.07),(-1.48,2.22),(-1.06,3.79),
           (-.58,4.65),(0,5.06),(.58,4.65),(1.06,3.79),(1.48,2.22),
           (1.48,-6.07),(1.24,-6.45)]
rows = [[(x*s,y+(max(z-3.9,0)*.10 if y<.3 else 0),z*.98) for x,z in outline] for y,s in
        [(-.54,.58),(-.22,.86),(.00,1.0),(.075,1.0),(.42,1.0),(.48,1.0),(.55,1.0)]]
rings('Hull', [NAVY,NAVY,RED,RED,TEAL,CREAM,NAVY], rows)

# Flat, flush port boarding lip at x = -1.48, centre z = -4.80. Neither
# rails nor benches cross the marked opening between -5.52 and -4.08.
cutbox('Deck',BRASS,-1.485,-.93,.543,.553,-5.48,-4.12)
for i in range(6):
    cutbox('Deck', NAVY,-1.43+i*.075,-1.394+i*.075,.551,.556,-5.41,-4.19,.01)
for i in range(31):
    z = -6.30+i*.351
    w = 1.40 if z<2.2 else max(.17,1.4*(1-(z-2.2)/3.00))
    port = -.90 if -5.50<z<-4.08 else -w
    drift = rng.uniform(-.085,.078)
    cutbox('Deck', tuple(TIMBER[j]+drift for j in range(3))+(1,),
           port,w,.541,.554,z,z+.331,.018)

for x,segs in [(-1.385,[(-6,-5.53),(-4.07,2.25)]),(1.385,[(-6,2.25)])]:
    for lo,hi in segs:
        for y,rr in [(1.31,.033),(.91,.022)]:
            rod('Fittings',CREAM,(x,y,lo),(x,y,hi),rr)
        for t in range(max(1,int((hi-lo)/1.6))+1):
            z=lo+(hi-lo)*t/max(1,int((hi-lo)/1.6))
            rod('Fittings',NAVY,(x,.55,z),(x,1.32,z),.035)
            cutbox('Fittings',CREAM,x-.05,x+.05,1.29,1.36,z-.05,z+.05,.018)
for y,rr in [(.91,.023),(1.31,.032)]:
    for x in (-1.385,1.385):
        rod('Fittings',CREAM,(x,y,2.24),(x*.65,y,3.65),rr)
        rod('Fittings',CREAM,(x*.65,y,3.65),(0,y,4.66),rr)
    rod('Fittings',CREAM,(-1.385,y,-6),(1.385,y,-6),rr)
for x in (-.90,0,.90):
    rod('Fittings',NAVY,(x,.55,-6),(x,1.35,-6),.035)
for x,z in [(-1.385,2.24),(1.385,2.24),(-.9,3.65),(.9,3.65),(0,4.66)]:
    rod('Fittings',NAVY,(x,.55,z),(x,1.32,z),.035)

# Pilothouse forward, open aft deck like a small harbor utility ferry.
cutbox('Cabin', CREAM,-1.16,1.16,.54,2.40,-2.16,2.04,.20)
cutbox('Cabin', NAVY,-1.16,1.16,.56,.71,-2.18,2.06,.20)
cutbox('Cabin', NAVY,-1.26,1.26,2.35,2.50,-2.32,2.24,.24)
cutbox('Cabin', TEAL,-1.23,1.23,2.48,2.62,-2.29,2.22,.24)
cutbox('Cabin', CREAM,-1.17,1.17,2.60,2.65,-2.23,2.16,.24)
for x in (-1.165,1.165):
    for z in (-1.41,-.34,.73,1.55):
        cutbox('Cabin',NAVY,x-.025,x+.025,1.28,2.21,z-.37,z+.37,.01)
        cutbox('Cabin',GLASS,x-.031,x+.031,1.33,2.155,z-.32,z+.32,.01)
        side = x + (.038 if x>0 else -.038)
        shape('Cabin', GLINT,[(side,1.37,z-.25),(side,2.14,z+.02),(side,2.14,z+.10),(side,1.37,z-.17)],
              [(0,1,2,3) if x<0 else (3,2,1,0)])
    cutbox('Cabin',TEAL,x-.018,x+.018,.75,.91,-1.84,1.74,.004)
for x in (-.66,0,.66):
    cutbox('Cabin',NAVY,x-.29,x+.29,1.31,2.22,2.032,2.073,.015)
    cutbox('Cabin',GLASS,x-.244,x+.244,1.36,2.169,2.073,2.084,.003)
    shape('Cabin',GLINT,[(x-.17,1.40,2.086),(x-.10,1.40,2.086),(x+.14,2.13,2.086),(x+.065,2.13,2.086)],[(0,1,2,3)])
cutbox('Cabin',TEAL,-.42,.42,.56,2.17,-2.19,-2.15,.026)
cutbox('Cabin',GLASS,-.31,.31,1.32,2.07,-2.201,-2.184,.006)
cutbox('Cabin',BRASS,.255,.34,1.12,1.18,-2.23,-2.189,.005)
for x,tint in [(-1.18,RED),(1.18,(.31,.66,.46,1))]:
    cutbox('Fittings',NAVY,x-.115,x+.115,2.50,2.69,1.49,1.75,.03)
    cutbox('Fittings',tint,x-.088,x+.088,2.56,2.68,1.51,1.79,.025)
rod('Fittings',NAVY,(0,2.63,.48),(0,3.33,.48),.044)
rod('Fittings',CREAM,(-.28,3.20,.48),(.28,3.20,.48),.035)
rod('Fittings',CREAM,(0,3.23,.48),(0,3.33,.48),.067)
cutbox('Fittings',RUBBER,-.21,.14,2.63,3.01,-1.64,-1.30,.038)
cutbox('Fittings',CREAM,-.25,.18,3.0,3.075,-1.67,-1.27,.033)

# Sheltered seating and rubber rub pads away from the gangway.
for z in (-5.19,-3.59):
    x = .86
    cutbox('Deck',NAVY,x-.31,x+.31,.554,.96,z-.50,z+.50,.055)
    cutbox('Deck',TIMBER,x-.33,x+.33,.94,1.04,z-.55,z+.55,.055)
    cutbox('Deck',TIMBER,x+.233,x+.333,1.04,1.35,z-.55,z+.55,.035)
for x in (-1.48,1.48):
    for z in (-5.94,-3.66,-.24,1.78):
        cutbox('Fittings',RUBBER,x-.065,x+.065,.16,.404,z-.27,z+.27,.046)
    for i in range(24):
        z = rng.uniform(-5.4,1.95)
        if -5.62 < z < -4.0 and x<0:
            continue
        y = rng.uniform(.11,.38)
        tone = rng.uniform(-.025,.032)
        tint = tuple(v+tone for v in (.29,.5,.448))+(1,)
        cutbox('Fittings',tint,x-.004,x+.004,y,y+rng.uniform(.007,.026),z,z+rng.uniform(.02,.11),.002)
for x,z in [(-1.17,-5.97),(1.17,-5.96),(-.56,3.98),(.56,3.98)]:
    cutbox('Fittings',NAVY,x-.13,x+.13,.55,.62,z-.117,z+.117,.023)
    rod('Fittings',RUBBER,(x,.605,z),(x,.75,z),.05)
    rod('Fittings',NAVY,(x,.74,z-.13),(x,.74,z+.13),.043)

# Simple life rings against the pilot house; six-sided stands and no textures.
for side in (-1,1):
    center=(1.20*side,1.085,-1.51)
    for i in range(12):
        def pt(j):
            a=j*tau/12
            return (center[0], center[1]+.179*sin(a), center[2]+.179*cos(a))
        rod('Fittings',CREAM if i in (1,4,7,10) else RED,pt(i),pt(i+1),.039)

tris=0
for name,(verts,faces,colors) in batches.items():
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    layer=mesh.color_attributes.new(name='Paint',type='BYTE_COLOR',domain='CORNER')
    for face,color in zip(mesh.polygons,colors):
        for li in face.loop_indices:
            layer.data[li].color_srgb=color
    bpy.context.collection.objects.link(bpy.data.objects.new(name,mesh))
    mesh.calc_loop_triangles()
    tris+=len(mesh.loop_triangles)
assert tris < 7500,tris
print(f"Willowbrook Shuttle: {len(batches)} batches; {tris} triangles; no textures.")
bpy.ops.export_scene.gltf(filepath=str(HERE/'willowbrook-shuttle.glb'),export_format='GLB',
                         export_vertex_color='ACTIVE',export_materials='NONE')
