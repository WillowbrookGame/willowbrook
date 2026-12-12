"""Original low-poly Marina's Boardwalk Snacks kiosk. Blender: -b -P this file."""
import bpy
from math import sin, cos, tau
from pathlib import Path
from random import Random
from mathutils import Vector

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
parts = {}
group = "KioskShell"
tone = Random(8086)
navy, teal, cream, white = "204457", "357F82", "F2DDB2", "FFF5DC"
mint, pink, brass, dark, wood = "80BDB3", "CF6650", "D8AB61", "24424A", "A97F59"
def rgb(hex):
    c = [int(hex[i:i+2], 16)/255 for i in (0,2,4)]
    return tuple(x/12.92 if x < .04045 else ((x+.055)/1.055)**2.4 for x in c)+(1,)
def mesh(vertices, faces, color):
    vs, fs, cs = parts.setdefault(group, ([], [], []))
    k = len(vs)
    vs.extend((x,-z,y) for x,y,z in vertices)
    fs.extend(tuple(k+i for i in face) for face in faces)
    cs.extend([rgb(color)]*len(faces))
def box(x,y,z,w,h,d,c):
    a,b,k = w/2,h/2,d/2
    v = [(x+dx*a,y+dy*b,z+dz*k) for dy in (-1,1) for dx,dz in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    mesh(v,[(0,1,2,3),(7,6,5,4),(4,5,1,0),(5,6,2,1),(6,7,3,2),(7,4,0,3)],c)
def decal(z, points, c):
    mesh([(x,y,z) for x,y in points],[tuple(range(len(points)))],c)
def pipe(a,b,r,c,n=8):
    a,b=Vector(a),Vector(b)
    axis=(b-a).normalized()
    u=axis.cross(Vector((0,1,0)) if abs(axis.y)<.9 else Vector((1,0,0))).normalized()
    w=axis.cross(u)
    v=[tuple(q+r*(u*cos(tau*i/n)+w*sin(tau*i/n))) for q in (a,b) for i in range(n)]
    mesh(v,[tuple(range(n)),tuple(reversed(range(n,2*n)))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],c)
# Kiosk collider: x +/-4.90, z +.20..7.00, roof at 4.80. Service faces -Z.
navy, orange, peach, white = "244E51","DD754C","F2B988","FFF1CE"
sea, gold, plank, shadow = "4E9284","E6A94F","AF7F58","70503C"
group="KioskShell"
for x in (-4.79,4.79):
    box(x,1.94,3.60,.22,3.88,6.80,peach)
    for y in [.35,.72,1.09,1.46,1.83,2.2,2.57,2.94,3.31,3.68]:
        box(x+(.115 if x>0 else -.115),y,3.60,.025,.023,6.62,orange)
    box(x,2.0,.27,.23,4.00,.20,white)
box(0,1.94,6.88,9.58,3.88,.24,peach)
box(0,.16,3.62,9.72,.32,6.84,plank)
# Clear full service opening, with a low counter and broad covered roof.
box(0,.54,.30,9.80,1.08,.21,orange)
for x in range(-9,10):
    xx=x*.50
    box(xx,.49,.187,.038,.78,.027,peach)
box(0,1.06,.33,9.94,.15,.89,navy)
box(0,1.15,.36,9.92,.070,.84,white)
for x in (-4.37,4.37):
    box(x,2.45,.28,.23,2.80,.25,white)
box(0,3.91,.28,9.80,.31,.25,white)
box(0,3.96,3.61,9.98,.22,7.04,navy)
# A low rounded standing-seam roof, level with the original collider at the crown.
points=[(-5.02,4.03),(-4.1,4.35),(-2.9,4.62),(-1.5,4.75),(0,4.80),(1.5,4.75),(2.9,4.62),(4.1,4.35),(5.02,4.03)]
for i,((x0,y0),(x1,y1)) in enumerate(zip(points,points[1:])):
    mesh([(x0,y0,.06),(x1,y1,.06),(x1,y1,7.14),(x0,y0,7.14)],[(0,1,2,3)],"D89059" if i%2 else "DFA36A")
    for z in (.06,7.14): mesh([(x0,4.04,z),(x1,4.04,z),(x1,y1,z),(x0,y0,z)],[(0,1,2,3)],orange)
    if i: pipe((x0,y0+.017,.04),(x0,y0+.017,7.15),.030,white,6)
# Shopfront sign and striped scalloped canvas.
group="CounterDetails"
box(0,4.23,-.065,7.89,.61,.15,navy)
box(0,4.23,-.151,7.63,.47,.037,white)
box(0,4.23,-.178,7.49,.38,.021,navy)
for i in range(13):
    cx=-4.65+(i+.5)*(9.30/13)
    half=9.30/26
    c=(orange,white,gold,white)[i%4]
    mesh([(cx-half,3.87,.07),(cx+half,3.87,.07),(cx+half,3.16,-1.10),(cx-half,3.16,-1.10)],[(0,1,2,3)],c)
    decal(-1.10,[(cx-half,3.16),(cx+half,3.16),(cx+half,3.07),(cx+half*.72,2.96),(cx,2.92),(cx-half*.72,2.96),(cx-half,3.07)],c)
for x in (-4.58,4.58):
    pipe((x,3.85,.28),(x,3.16,-1.12),.043,navy)
    pipe((x,2.86,.28),(x,3.16,-1.12),.027,navy)
# Side-facing hours plaques and service counter features, no obstacles in the queue.
for x in (-3.43,3.43):
    box(x,.65,.17,1.56,.39,.088,navy)
    box(x,.65,.112,1.44,.28,.037,sea)
for x,z in [(-3.37,.52),(3.50,.63)]:
    box(x,1.245,z,1.45,.16,.54,plank)
for i in range(4):
    x=-3.84+i*.29
    pipe((x,1.31,.49),(x+.013,1.56,.49),.103,("E7A655","E88665","EDCF76","EC9C55")[i],10)
    pipe((x,1.56,.49),(x,1.59,.49),.109,white,10)
    pipe((x,1.58,.49),(x+.04,1.70,.49),.017,sea)
for i in range(3):
    x=3.13+i*.30
    box(x,1.48,.63,.23,.36,.28,(peach,gold,orange)[i])
    box(x,1.675,.63,.24,.042,.30,white)
box(-2.60,2.19,6.72,3.1,1.68,.166,plank)
box(-2.60,2.19,6.61,2.90,1.50,.061,navy)
box(2.95,1.01,6.32,2.65,2.00,1.09,sea)
box(2.95,2.01,6.32,2.82,.12,1.18,white)
for x in (2.45,3.18,3.65): box(x,2.21,6.18,.27,.33,.33,peach)
# Littoral decal reads as a little sunrise at either side of the sign.
for x in (-3.43,3.43):
    n=14
    decal(-.197,[(x+.12*cos(tau*i/n),4.23+.12*sin(tau*i/n)) for i in range(n)],gold)
# Low boardwalk spur: join south edge of the promenade (world z=21.94).
group="Approach"
n=21
step=8.20/n
for j in range(n):
    z=-8.06+(j+.5)*step
    box(0,.021,z,3.06,.049,step-.014,tone.choice(["AB825D","B58763","BB8963","C09168","BF906D"]))
for x in (-1.47,1.47): box(x,.035,-3.96,.12,.041,8.20,shadow)
for x in (-1.65,1.65):
    for z in (-6.95,-3.65):
        pipe((x,.015,z),(x,.57,z),.090,plank)
        pipe((x,.42,z),(x,.49,z),.093,white)
        pipe((x,.53,z),(x,.62,z),.096,sea)

material=bpy.data.materials.new("Marina Snacks Vertex Palette")
material.use_nodes=True
nodes=material.node_tree.nodes
a=nodes.new("ShaderNodeVertexColor")
a.layer_name="Palette"
material.node_tree.links.new(a.outputs["Color"],nodes.get("Principled BSDF").inputs["Base Color"])
nodes.get("Principled BSDF").inputs["Roughness"].default_value=.90
tri=0
for name,(v,f,colors) in parts.items():
    m=bpy.data.meshes.new(name);m.from_pydata(v,[],f);m.update()
    o=bpy.data.objects.new(name,m);bpy.context.collection.objects.link(o)
    o.data.materials.append(material)
    color=m.color_attributes.new(name="Palette",type="FLOAT_COLOR",domain="CORNER")
    for pol,c in zip(m.polygons,colors):
        tri+=len(pol.loop_indices)-2
        for i in pol.loop_indices: color.data[i].color=c
out=Path(__file__).with_name("marina-snacks.glb")
bpy.ops.export_scene.gltf(filepath=str(out),export_format="GLB",export_materials="EXPORT",export_animations=False,export_vertex_color="MATERIAL",export_normals=True)
print("SNACK SHOP TRIANGLES",tri)
