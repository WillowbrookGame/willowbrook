"""Build the Bank block streetscape. Layout is world metres around (-48, 0, -36)."""
from pathlib import Path
import sys
import math
import random
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
colors={
    "asphalt": (.104,.118,.149), "asphalt_b": (.109,.124,.154),
    "gutter": (.153,.177,.189), "stone": (.39,.339,.265),
    "curb": (.52,.473,.394), "joint": (.265,.241,.20),
    "paint": (.91,.872,.753), "yellow": (.86,.57,.192), "iron": (.076,.10,.12),
}
groups={k:([],[]) for k in colors}

def poly(color, *points):
    verts, faces=groups[color]
    ids=tuple(range(len(verts),len(verts)+len(points)))
    verts.extend((x,-z,y) for x,y,z in points)
    faces.append(ids)

def surface(color, x0,z0,x1,z1,y):
    poly(color,(x0,y,z0),(x0,y,z1),(x1,y,z1),(x1,y,z0))

def patch(color,x,z,width,depth,y,angle=0):
    c,s=math.cos(angle),math.sin(angle)
    poly(color,*[(x+u*c-v*s,y,z+u*s+v*c) for u,v in (
        (-width/2,-depth/2),(-width/2,depth/2),(width/2,depth/2),(width/2,-depth/2))])

def disk(color,x,z,r,y,sides=16):
    poly(color,*[(x+r*math.cos(-i*math.tau/sides),y,z+r*math.sin(-i*math.tau/sides)) for i in range(sides)])

# Existing straight street and its south-facing T. Both connect to stock tiles
# without moving the road, its curb face, or the shared ground collider.
Y=.018
surface("asphalt",-18,-4.80,18,4.80,Y)
surface("asphalt",7.20,4.80,16.80,6,Y)
surface("gutter",-18,-4.80,18,-4.39,Y+.001)
surface("gutter",-18,4.39,7.20,4.80,Y+.001)
surface("gutter",16.80,4.39,18,4.80,Y+.001)
surface("gutter",7.20,4.80,7.61,6,Y+.001)
surface("gutter",16.39,4.80,16.80,6,Y+.001)
rng=random.Random(94)
for _ in range(240):
    x,z=rng.uniform(-17.8,17.8),rng.uniform(-4.29,4.29)
    patch("asphalt_b",x,z,rng.uniform(.08,.29),rng.uniform(.024,.085),Y+.002,rng.uniform(-.9,.9))

def sidewalk(start,end,edge,side,ramps=(),vertical=False):
    out=edge+side*1.20
    points=[start,end]
    for center in ramps:
        points += [center-1.08,center-.72,center+.72,center+1.08]
    count=math.ceil((end-start)/2.2)
    for n in range(1,count):
        loc=start+(end-start)*n/count
        if all(abs(loc-r)>1.12 for r in ramps):
            points += [loc-.011,loc+.011]
    points=sorted(x for x in points if start<=x<=end)
    def level(x):
        if not ramps: return .097
        return .032 + .065*min(1,max(0,(min(abs(x-r) for r in ramps)-.72)/.36))
    def ribbon(k,a,b,za,zb,h0,h1,h2,h3):
        pts=[(a,h0,za),(a,h1,zb),(b,h2,zb),(b,h3,za)]
        if vertical: pts=[(z,y,x) for x,y,z in pts]
        poly(k,*(pts if (side>0) != vertical else pts[::-1]))
    for a,b in zip(points,points[1:]):
        h,l=level(a),level(b)
        ribbon("curb",a,b,edge,edge+.09*side,Y,h,l,Y)
        ribbon("curb",a,b,edge+.09*side,edge+.17*side,h,h,l,l)
        ribbon("stone" if b-a>.03 else "joint",a,b,edge+.17*side,out,h,.097,.097,l)
    for c in ramps:
        for i in range(8):
            for j in range(3):
                a=c+(i-3.5)*.147
                b=edge+side*(.185+j*.071)
                # Muted tactile dots modeled as flat inlaid markers.
                elevation=.032+(.097-.032)*((abs(b-edge)-.17)/1.03)+.001
                disk("yellow",b if vertical else a,a if vertical else b,.028,elevation,6)

# At this tile seam the southbound curb owns the two corner squares.
# Do not overlap it with the horizontal sidewalk slab.
sidewalk(-18,18,-4.8,-1,(4.82,))
sidewalk(-18,6.0,4.8,1,(4.82,))
sidewalk(4.8,6,7.2,-1,vertical=True)
sidewalk(4.8,6,16.8,1,vertical=True)
for i in range(11):
    z=(i-5)*.77
    patch("paint",4.82,z,.91,.43,Y+.004)
for i in range(9):
    patch("yellow",-16.85+i*2.53,0,1.28,.084,Y+.004)
# Two understated parallel bays. Paint only; no parking behavior changes.
for x in (-3.7,1.2):
    patch("paint",x,-2.46,4.32,.045,Y+.004)
    for dx in (-2.16,2.16):
        patch("paint",x+dx,-2.88,.045,.88,Y+.004)
for x,z in ((-14.22,-4.56),(-1.15,4.57),(4.45,-4.55),(8.86,5.73)):
    patch("iron",x,z,.58,.25,Y+.005)
    for i in range(7):
        patch("gutter",x+(i-3)*.073,z,.024,.179,Y+.006)
disk("iron",.6,1.42,.31,Y+.004,20)
disk("gutter",.6,1.42,.255,Y+.005,20)
for i in range(5):
    patch("iron",.6+(i-2)*.075,1.42,.019,.25,Y+.006)
# Shared palette, one render mesh and surface per color, no image textures.
for k,(verts,faces) in groups.items():
    if not faces: continue
    mesh=bpy.data.meshes.new(k)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    mat=bpy.data.materials.new(k)
    mat.diffuse_color=(*colors[k],1)
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value=(*colors[k],1)
    shader.inputs["Roughness"].default_value=.94
    # Ground courses are intentionally two-sided for corners with mirrored grades.
    mat.use_backface_culling=False
    obj=bpy.data.objects.new(k,mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(mat)

i=sys.argv.index("--")+1 if "--" in sys.argv else len(sys.argv)
out=Path(sys.argv[i]) if i<len(sys.argv) else Path(__file__).with_name("bank-block-street.glb")
if i+1<len(sys.argv): bpy.ops.wm.save_as_mainfile(filepath=sys.argv[i+1])
bpy.ops.export_scene.gltf(filepath=str(out),export_format="GLB",export_yup=True,export_animations=False)
print("STREET_TRIANGLES",sum(len(p.vertices)-2 for obj in bpy.context.scene.objects for p in obj.data.polygons))
