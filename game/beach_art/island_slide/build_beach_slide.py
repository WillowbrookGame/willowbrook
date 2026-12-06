
"""Author the dry Beach Slide and its surf shack in Blender 5.
Run: blender -b --python build_beach_slide.py
Game-local coordinates: x across, y up, z toward the ride exit.
"""
from collections import defaultdict
from math import cos, sin, pi
from pathlib import Path

import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
root = Path(__file__).resolve().parent
paint = {
    "driftwood": (.43,.235,.106), "cedar": (.62,.389,.204), "sunbleached": (.78,.563,.318),
    "dark timber": (.235,.105,.05), "canvas": (.96,.87,.63), "reef teal": (.059,.49,.49),
    "deep ocean": (.026,.238,.27), "sea glass": (.165,.67,.644), "sunset": (.87,.239,.127),
    "marigold": (.975,.565,.125), "hardware": (.14,.20,.22), "sandstone": (.59,.491,.378),
    "glass blue": (.145,.39,.44), "interior shade": (.138,.106,.092),
}
mats = {}
for name, rgb in paint.items():
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    shader = m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Roughness"].default_value = .57 if name in ("marigold", "sunset") else .82
    mats[name] = m

buffers = defaultdict(lambda: [[], [], []])
def mesh(group, xyz, faces, color):
    verts, polys, colors = buffers[group]
    index = len(verts)
    # Blender -> glTF gives Godot x, y, z. Match the authored map frame.
    verts.extend((x, -z, y) for x,y,z in xyz)
    polys.extend(tuple(index+i for i in face) for face in faces)
    colors.extend(color for face in faces)

def box(g, center, size, c):
    x,y,z = center
    a,b,d = (v*.5 for v in size)
    mesh(g, [(x+i*a,y+j*b,z+k*d) for k in (-1,1) for j in (-1,1) for i in (-1,1)],
         [(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)], c)

def rail(g, a, b, w, c):
    from mathutils import Vector
    origin, stop = Vector(a), Vector(b)
    direction = (stop-origin).normalized()
    side = direction.cross(Vector((0,1,0)))
    if side.length < .001:
        side = direction.cross(Vector((0,0,1)))
    side = side.normalized()*(w*.5)
    up = direction.cross(side).normalized()*(w*.5)
    mesh(g, [tuple(p+i*side+j*up) for p in (origin,stop) for j,i in ((-1,-1),(-1,1),(1,1),(1,-1))],
         [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)], c)

def profile(g, rings, c, cap=True):
    n=len(rings[0])
    faces=[(r*n+i,r*n+(i+1)%n,(r+1)*n+(i+1)%n,(r+1)*n+i) for r in range(len(rings)-1) for i in range(n)]
    if cap:
        faces += [tuple(reversed(range(n))), tuple(range((len(rings)-1)*n,len(rings)*n))]
    mesh(g, [p for ring in rings for p in ring], faces, c)

def deck(g, x, z, w, length, top, rows):
    for i in range(rows):
        box(g,(x,top-.055,z+length*((i+.5)/rows-.5)),(w,.11,length/rows-.012),("cedar","sunbleached","driftwood","sunbleached")[i%4])

# Chute skin takes its exact Y/Z centerline from the existing Beach map.
profile_world = [
 (7.203,3.521),(7.553,3.518),(7.903,3.468),(8.253,3.344),(8.603,3.156),(8.953,2.920),
 (9.303,2.641),(9.653,2.336),(10.003,2.014),(10.353,1.688),(10.703,1.370),(11.053,1.071),
 (11.403,.802),(11.753,.575),(12.103,.405),(12.453,.298),(12.803,.267),(13.503,.266),
]
rings=[]
for zw,y in profile_world:
    z=zw-7.203
    taper = max(0.0,(z-5.55)/.75)
    half=.717 + .16*taper
    lip=.168*(1.0-.77*taper)
    rings.append([
        (-(half+.105),y-.068,z), (-(half+.105),y+lip-.025,z), (-(half+.055),y+lip,z),
        (-half,y+.046,z), (-half+.115,y,z), (0,y,z), (half-.115,y,z), (half,y+.046,z),
        (half+.055,y+lip,z), (half+.105,y+lip-.025,z), (half+.105,y-.068,z),
    ])
for j in range(len(rings)-1):
    for i, c in enumerate(["deep ocean","canvas","sea glass","reef teal","sea glass","sea glass","reef teal","sea glass","canvas","deep ocean"]):
        mesh("ChuteSurface", [rings[j][i],rings[j+1][i],rings[j+1][i+1],rings[j][i+1]],[(0,1,2,3)],c)
    mesh("ChuteSurface", [rings[j][-1],rings[j+1][-1],rings[j+1][0],rings[j][0]], [(0,1,2,3)],"deep ocean")
for ring in (rings[0], rings[-1]):
    mesh("ChuteSurface", ring,[tuple(range(len(ring)))],"deep ocean")
def chute_height(z):
    zw=z+7.203
    for (za,ya),(zb,yb) in zip(profile_world,profile_world[1:]):
        if zw<=zb:
            return ya+(yb-ya)*((zw-za)/(zb-za))
    return profile_world[-1][1]

for z in (1.65,3.0,4.67,5.93):
    # Front edge is downhill: set the entire crossbeam below the skin,
    # not just its center, so it never pokes up through the ride surface.
    beam_top=chute_height(z+.11)-.086
    box("ChuteUnderframe",(0,beam_top-.052,z),(1.75,.104,.22),"dark timber")
    for x in (-.57,.57):
        h=max(.07,beam_top-.04)
        box("ChuteUnderframe",(x,h/2,z),(.17,h,.17),"driftwood")
        box("ChuteUnderframe",(x,.04,z),(.28,.08,.29),"sandstone")

# Tower: tall clearance above the entire walking/climb path; rails outside arm sweep.
for x in (-1.15,1.15):
    for z in (-1.54,-.17):
        box("TowerFrame",(x,2.83,z),(.22,5.66,.22),"driftwood")
        box("TowerFrame",(x,.08,z),(.39,.16,.39),"sandstone")
        for y in (.35,3.5,4.55,5.49):
            box("TowerFrame",(x,y,z),(.25,.07,.25),"deep ocean")
    rail("TowerFrame",(x,.24,-1.54),(x,3.38,-.17),.126,"cedar")
    rail("TowerFrame",(x,.24,-.17),(x,3.38,-1.54),.126,"cedar")
    for z in (-1.23,-.92,-.61,-.30):
        box("TowerFrame",(x,3.89,z),(.12,.70,.06),"driftwood")
    box("TowerFrame",(x,4.27,-.875),(.16,.13,1.4),"sunbleached")
    rail("TowerFrame",(x*.79,.10,-2.205),(x*.79,3.50,-1.10),.142,"deep ocean")
    rail("TowerFrame",(x*.91,.83,-2.39),(x*.91,4.25,-1.16),.115,"sunbleached")
    for i in range(5):
        y=.72+i*.717
        z=-2.205+1.105*(y-.1)/3.4
        rail("TowerFrame",(x*.79,y-.45,z),(x*.91,y+.71,z-.13),.088,"reef teal")
for i in range(11):
    y=(i+1)/11*3.46
    z=-2.103+1.02*y/3.521
    box("ClimbAndDeck",(0,y-.058,z),(1.89,.116,.197),"sunbleached" if i%3 else "cedar")
    box("ClimbAndDeck",(0,y-.015,z-.052),(1.76,.031,.054),"dark timber")
deck("ClimbAndDeck",0,-.551,2.19,1.103,3.514,7)
box("TowerFrame",(0,3.385,-1.06),(2.52,.23,.18),"deep ocean")
box("TowerFrame",(0,3.385,-.12),(2.52,.23,.18),"deep ocean")

# Timber surf shack on the original snack building's shared footprint.
xl,xr=1.19,7.65
back,front=-2.54,4.94
deck("ShackTimber",4.32,1.48,6.9,8.28,.14,29)
for x in (xl,xr):
    for z in (back,front,-.08,2.35):
        box("ShackTimber",(x,1.64,z),(.21,3.28,.21),"driftwood")
        box("ShackTimber",(x,.184,z),(.25,.13,.25),"deep ocean")
for i in range(13):
    y=.28+i*.19
    for where in (back,front):
        box("ShackTimber",(4.42,y,where),(6.32,.182,.16),("canvas","sunbleached","canvas")[i%3])
    box("ShackTimber",(xr,y,1.2),(.16,.182,7.42),("sea glass","reef teal","sea glass")[i%3])
    if i<5 or i>10:
        box("ShackTimber",(xl,y,.885),(.16,.18,6.72),"reef teal")
for y,z in [(1.22,.9),(2.255,.9)]:
    box("ShackTimber",(xl-.165,y,z),(.49,.15,5.4),"cedar")
for z in (-1.5,1.02,3.5):
    box("ShackTimber",(xl,1.79,z),(.13,1.07,.095),"driftwood")
box("ShackTimber",(1.43,1.79,.9),(.22,1.1,5.2),"interior shade")
for x in (2.83,5.98):
    box("ShackTimber",(x,1.88,front+.085),(1.36,1.18,.086),"dark timber")
    for offset in (-.31,.31):
        box("ShackTimber",(x+offset,1.88,front+.154),(.56,1.0,.025),"glass blue")
    box("ShackTimber",(x,1.35,front+.151),(1.51,.12,.31),"sunbleached")
    box("ShackTimber",(x,2.38,front+.117),(1.42,.093,.18),"sunbleached")
    box("ShackTimber",(x,1.89,front+.174),(1.26,.052,.047),"canvas")

# Main two-tone roof with laid corrugations and a separate open lookout canopy.
def roof(g, mid, width, zlo, zhi, low, high):
    x0, xm, x1=mid-width*.5,mid,mid+width*.5
    for j in range(18):
        a=zlo+(zhi-zlo)*j/18
        b=zlo+(zhi-zlo)*(j+1)/18
        for part, (ax,ay,bx,by) in enumerate([(x0,low,xm,high),(xm,high,x1,low)]):
            mesh(g,[(ax,ay,a),(ax,ay,b),(bx,by,b),(bx,by,a)],[(0,1,2,3)],"reef teal" if j%4!=3 else "sea glass")
            rail(g,(ax,ay+.031,a),(bx,by+.031,a),.045,"deep ocean")
            if j==0:
                for z in (zlo,zhi):
                    rail(g,(ax,ay-.018,z),(bx,by-.018,z),.111,"driftwood")
    for edge in (x0,x1):
        rail(g,(edge,low,zlo),(edge,low,zhi),.117,"deep ocean")
    rail(g,(xm,high,zlo),(xm,high,zhi),.129,"deep ocean")
roof("ShackRoof",4.44,7.36,-3.06,5.46,2.86,4.25)

for x,z in [(-1.15,-1.54),(-1.15,-.17),(1.15,-1.54),(1.15,-.17)]:
    box("LookoutCanopy",(x,5.61,z),(.25,.22,.25),"sunbleached")
for j in range(10):
    a=-1.81+j*.198
    b=a+.202
    for e in (-1,1):
        mesh("LookoutCanopy",[(0,6.08,a),(0,6.08,b),(e*1.42,5.68,b),(e*1.42,5.68,a)],[(0,1,2,3) if e==1 else (3,2,1,0)],"canvas" if j%4 in (0,1,2) else "sunset")
for x in (-1.42,1.42):
    rail("LookoutCanopy",(x,5.67,-1.81),(x,5.67,.17),.083,"dark timber")
    for j in range(10):
        box("LookoutCanopy",(x,5.62,-1.72+j*.198),(.044,.11,.198),"canvas" if j%4!=3 else "sunset")
rail("LookoutCanopy",(0,6.08,-1.81),(0,6.08,.17),.088,"driftwood")
for z in (-1.81,.17):
    rail("LookoutCanopy",(-1.42,5.68,z),(0,6.08,z),.083,"driftwood")
    rail("LookoutCanopy",(1.42,5.68,z),(0,6.08,z),.083,"driftwood")

# Distinct beach cues: surfboards, life ring, wave plaque and flags. No textures/fonts.
def surfboard(x,z,w,h,accent):
    rings=[]
    for ny, nw in [(0,.25),(.08,.65),(.30,.96),(.60,1),(.82,.76),(.96,.37),(1,.063)]:
        y=.17+ny*h
        cx=x+.22*ny
        rings.append([(cx+cos(i*2*pi/10)*w*nw*.5,y,z+sin(i*2*pi/10)*.055+.15*ny) for i in range(10)])
    profile("SurfDecor",rings,accent)
    rail("SurfDecor",(x,.29,z+.058),(x+.21,h+.11,z+.212),.047,"canvas")
for x,z,w,h,c in [(6.91,5.18,.57,2.04,"sunset"),(7.42,5.20,.62,1.72,"marigold")]:
    surfboard(x,z,w,h,c)

def lifesaver(x,y,z,rad):
    n,m=24,6
    for i in range(n):
        for j in range(m):
            def tor(a,b):
                t,u=a*2*pi/n,b*2*pi/m
                r=rad+cos(u)*.066
                return (x+cos(t)*r,y+sin(t)*r,z+sin(u)*.066)
            mesh("SurfDecor",[tor(i,j),tor(i+1,j),tor(i+1,j+1),tor(i,j+1)],[(0,1,2,3)],"canvas" if i%6 in (0,1) else "sunset")
lifesaver(4.44,1.95,5.065,.275)

# Wave medallion above the concession windows.
for i in range(14):
    a,b=2*pi*i/14,2*pi*(i+1)/14
    m=(4.44,3.38,5.492)
    mesh("SurfDecor",[m,(m[0]+.49*cos(a),m[1]+.49*sin(a),m[2]),(m[0]+.49*cos(b),m[1]+.49*sin(b),m[2])],[(0,1,2)],"deep ocean")
for i in range(9):
    a,b=i/9,(i+1)/9
    z=5.507
    rail("SurfDecor",(4.13+a*.62,3.38+.095*sin(2*a*pi),z),(4.13+b*.62,3.38+.095*sin(2*b*pi),z),.045,"canvas")

# Fit the pennants to the shack, not above the player/camera path.
for i in range(15):
    a,b=i/15,(i+1)/15
    def point(t): return (1.47+t*6.04,2.72-.29*sin(pi*t),5.12)
    p,q=point(a),point(b)
    rail("SurfDecor",p,q,.018,"dark timber")
    mesh("SurfDecor",[p,(q[0]-.048,q[1],q[2]),((p[0]+q[0])*.5,(p[1]+q[1])*.5-.19,p[2]+.035)],[(0,1,2)],("marigold","sea glass","sunset","canvas")[i%4])

# A short open splash of beach color frames—not changes—the existing boarding marker.
for x in (-1.23,1.23):
    cylinder=[]
    for y,r in [(.02,.20),(.11,.19),(.56,.145),(.62,.12)]:
        cylinder.append([(x+r*cos(i*2*pi/8),y,-2.34+r*sin(i*2*pi/8)) for i in range(8)])
    profile("SurfDecor",cylinder,"cedar")
    box("SurfDecor",(x,.452,-2.34),(.283,.19,.285),"reef teal")

for name,(verts,faces,colors) in buffers.items():
    data=bpy.data.meshes.new(name)
    data.from_pydata(verts,[],faces)
    data.update()
    obj=bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    ids={}
    for color in dict.fromkeys(colors):
        ids[color]=len(obj.data.materials)
        obj.data.materials.append(mats[color])
    for index,c in enumerate(colors):
        data.polygons[index].material_index=ids[c]
bpy.ops.export_scene.gltf(filepath=str(root/"beach-slide.glb"),export_format="GLB")
print(f"Beach slide: {sum(len(faces) for _,faces,_ in buffers.values())} faces, {len(buffers)} mesh groups")
