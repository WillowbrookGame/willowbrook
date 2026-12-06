"""Original low-poly Willowbrook spinning rod. Blender: -b -P this file."""
import bpy
from math import sin, cos, tau
from pathlib import Path
from random import Random
from mathutils import Vector

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
parts = {}
group = "ShopShell"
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
def board_front(x,y,z,w,h,panec):
    box(x,y,z,w+.19,h+.20,.15,cream)
    box(x,y,z+.083,w,h,.03,navy)
    box(x,y,z+.105,w-.12,h-.13,.02,panec)
    box(x,y,z+.125,.055,h-.10,.035,cream)
    box(x,y-.34,z+.13,w-.09,.045,.04,cream)

# Normalized +Y axis, exactly between butt (0) and casting tip (1).
group="PierSpinningRod"
coal, cork, cork_hi, gold = "2B3A3E","AA7A4C","C49B62","D8AE66"
teal, mint, alloy, ivory = "347A78","6CB0A0","83999C","F5E4B7"
def lathe_y(rings,color,n=10):
    v=[(r*cos(tau*i/n),y,r*sin(tau*i/n)) for y,r in rings for i in range(n)]
    f=[tuple(reversed(range(n))),tuple(range((len(rings)-1)*n,len(rings)*n))]
    for k in range(len(rings)-1):
        for j in range(n):
            a=k*n+j; b=k*n+(j+1)%n
            f.append((a,b,b+n,a+n))
    mesh(v,f,color)
def tube_loop(cx,cy,cz,R,r,c,n=14,sides=6):
    v=[(cx+(R+r*cos(tau*j/sides))*cos(tau*i/n),cy+r*sin(tau*j/sides),cz+(R+r*cos(tau*j/sides))*sin(tau*i/n)) for i in range(n) for j in range(sides)]
    f=[(i*sides+j,((i+1)%n)*sides+j,((i+1)%n)*sides+(j+1)%sides,i*sides+(j+1)%sides) for i in range(n) for j in range(sides)]
    mesh(v,f,c)
# Real grip taper and reel seat, distinct cork and machined-metal bands.
lathe_y([(0,.012),(.009,.0158),(.025,.0158),(.037,.0139)],coal)
lathe_y([(.036,.0138),(.047,.0156),(.087,.0152),(.126,.0135),(.143,.0134),(.152,.0126)],cork)
for y in (.059,.098,.132): lathe_y([(y,.0154 if y<.1 else .01365),(y+.002,.0154 if y<.1 else .01365)],cork_hi,9)
lathe_y([(.15,.012),(.164,.013),(.201,.011),(.216,.0089)],coal)
lathe_y([(.161,.0133),(.167,.0133)],gold)
lathe_y([(.203,.0108),(.210,.0108)],gold)
lathe_y([(.218,.0094),(.292,.008),(.435,.0058),(.602,.0044),(.790,.0034),(.936,.0022),(.989,.0018),(1.0,.00165)],teal)
lathe_y([(.216,.0094),(.232,.0094)],mint)
for y,r in [(.305,.0080),(.477,.006),(.627,.00455),(.756,.00395),(.864,.0031),(.953,.00252)]:
    lathe_y([(y-.006,r),(y+.006,r*.97)],gold,8)
lathe_y([(.975,.00235),(.988,.00235)],ivory,8)
# Spinning reel hanging beneath the rod: foot, angled stem, rotor, spool, and bail.
reel_start = len(parts[group][0])
box(0,.183,-.012,.017,.050,.010,alloy)
pipe((0,.178,-.013),(0,.157,-.039),.0075,coal,8)
pipe((0,.140,-.046),(0,.181,-.046),.020,teal,12)
pipe((0,.180,-.046),(0,.191,-.046),.022,coal,12)
pipe((0,.189,-.046),(0,.215,-.046),.0158,alloy,12)
pipe((0,.190,-.046),(0,.195,-.046),.0201,gold,12)
pipe((0,.213,-.046),(0,.218,-.046),.0206,gold,12)
pipe((0,.218,-.046),(0,.222,-.046),.0134,teal,10)
tube_loop(0,.194,-.046,.025,.0020,alloy)
for x in (-.024,.024): pipe((x,.194,-.046),(x*.68,.169,-.046),.0036,alloy)
pipe((.017,.153,-.047),(.035,.153,-.047),.0045,gold)
pipe((.035,.153,-.047),(.039,.131,-.055),.0039,alloy)
pipe((.034,.130,-.058),(.048,.130,-.058),.006,coal)
# Clear the large stylized avatar grip while the foot still meets the blank.
vertices = parts[group][0]
for i in range(reel_start,len(vertices)):
    x,y,z = vertices[i]
    vertices[i] = x,y,z+.079
# Tapered guides at practical intervals; the tip guide kisses the casting origin.
for y,r in [(.305,.017),(.477,.012),(.627,.0095),(.756,.0071),(.864,.0055),(.953,.0042)]:
    z=-(r+.0048)
    tube_loop(0,y,z,r,.0016 if y<.63 else .00125,alloy,10,4)
    pipe((0,y-.013,-.003),(0,y,z+r*.80),.0018,coal,5)
    pipe((0,y+.011,-.002),(0,y,z+r*.80),.00155,coal,5)
tube_loop(0,.9985,-.003,.003,.00095,gold,10,4)

material=bpy.data.materials.new("Pier Rod Palette")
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
out=Path(__file__).with_name("pier-spinning-rod.glb")
bpy.ops.export_scene.gltf(filepath=str(out),export_format="GLB",export_materials="EXPORT",export_animations=False,export_vertex_color="MATERIAL",export_normals=True)
print("ROD TRIANGLES",tri)
