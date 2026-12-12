"""Original low-poly Willowbrook Deep Sea Charters. Blender: -b -P this file."""
import bpy
from math import sin, cos, tau
from pathlib import Path
from random import Random
from mathutils import Vector

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
parts = {}
group = "Deck"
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

# Dock-local coordinates match all existing collision and shore transitions.
blue, fog, white, brass = "4C8090","ADC2BD","F3EAD1","CC9C58"
navy, iron, timber, shadow, teal = "244457","314C50","A98361","624A39","41847F"
group="Deck"
def deck(x0,x1,z0,z1):
    x=(x0+x1)/2
    box(x,1.242,(z0+z1)/2,x1-x0,.274,z1-z0,shadow)
    ns=round((z1-z0)/.43)
    dz=(z1-z0)/ns
    for i in range(ns):
        z=z0+(i+.5)*dz
        mesh([(x0,1.400,z-dz/2+.006),(x1,1.400,z-dz/2+.006),(x1,1.400,z+dz/2-.006),(x0,1.400,z+dz/2-.006)],[(0,1,2,3)],tone.choice(["B38D6A","AC8765","B99470","A47B5A","BA8B63","AA805E"]))
    for xx in (x0+.055,x1-.055):
        box(xx,1.375,(z0+z1)/2,.10,.043,z1-z0,shadow)
deck(-2,2,-10,10)
deck(-7,7,-15,-10)
deck(-11,-2,2,8)

group="PilingsAndRails"
for x in (-1.82,1.82):
    for z in (-8,-4,0,4,8):
        pipe((x,-.54,z),(x,1.48,z),.14,timber)
for x in (-6.83,-4,-1.3,1.3,4,6.83):
    for z in (-14.77,-10.19):
        pipe((x,-.56,z),(x,1.52,z),.16,timber)
for x in (-10.78,-7.5,-4):
    for z in (2.15,7.82):
        pipe((x,.53,z),(x,1.46,z),.16,timber)
def fence(x0,z0,x1,z1,n):
    for j in range(n+1):
        k=j/n
        x=x0+(x1-x0)*k
        z=z0+(z1-z0)*k
        pipe((x,1.29,z),(x,2.58,z),.095,timber,6)
        pipe((x,2.46,z),(x,2.65,z),.109,teal,6)
        pipe((x,2.37,z),(x,2.43,z),.105,white,6)
    for h in (1.90,2.49):
        pipe((x0,h,z0),(x1,h,z1),.043,shadow,6)
for x in (-2.01,2.01):
    fence(x,-10,x,-3,3)
for x in (-7.01,7.01):
    fence(x,-15,x,-10,2)
fence(-7,-15,7,-15,6)
fence(-7,-10,-2,-10,2)
fence(2,-10,7,-10,2)
for x,z in [(-5.8,-13.0),(5.8,-13.0),(-1.63,-5.6),(1.63,-5.6)]:
    box(x,1.45,z,.42,.08,.24,iron)
    pipe((x-.13,1.46,z),(x-.13,1.59,z),.050,iron)
    pipe((x+.13,1.46,z),(x+.13,1.59,z),.050,iron)
    pipe((x-.23,1.59,z),(x+.23,1.59,z),.051,iron)

group="CharterOffice"
# House on the existing shop collider, x=-7.5, z=5, size 5.3x4.4.
x=-7.5
box(x,3.31,5,5.30,3.82,4.40,blue)
box(x,1.54,5,5.28,.29,4.39,navy)
for j in range(10):
    y=1.83+j*.33
    for xx in (-10.155,-4.845): box(xx,y,5,.018,.029,4.22,navy)
    for zz in (2.792,7.208): box(x,y,zz,5.18,.030,.019,navy)
for xx in (-10.08,-4.92):
    for zz in (2.86,7.14): box(xx,3.28,zz,.19,3.9,.19,white)
# Eaves at 5.12, ridge at 6.72 (the original shop collider cap).
roof=[(-10.34,5.12,2.60),(-4.66,5.12,2.60),(-4.66,5.12,7.40),(-10.34,5.12,7.40),
      (x,6.72,2.60),(x,6.72,7.40)]
mesh(roof,[(0,4,5,3),(4,1,2,5),(0,1,4),(3,5,2)],navy)
for z in (2.59,7.41):
    pipe((-10.35,5.11,z),(x,6.72,z),.073,white,6)
    pipe((x,6.72,z),(-4.65,5.11,z),.073,white,6)
for xx in (-10.35,-4.65): box(xx,5.11,5,.14,.11,4.91,white)
for i in range(8):
    z=2.77+i*.64
    pipe((-10.31,5.16,z),(x,6.74,z),.022,"527080",6)
    pipe((x,6.74,z),(-4.69,5.16,z),.022,"527080",6)
# Office door and glazed ticket window, deep sea trips are clearly not open yet.
box(-8.95,2.63,7.27,1.42,2.43,.15,white)
box(-8.95,2.63,7.363,1.14,2.25,.074,teal)
box(-8.95,3.04,7.411,.88,.83,.028,navy)
box(-8.95,3.04,7.432,.78,.72,.017,blue)
box(-8.56,2.39,7.471,.13,.048,.080,brass)
box(-6.33,2.89,7.26,2.04,1.59,.14,white)
box(-6.33,2.89,7.342,1.82,1.36,.038,navy)
for xx in (-6.71,-5.95): box(xx,2.91,7.368,.69,1.14,.019,"6F9AA2")
box(-6.33,2.11,7.36,2.13,.126,.32,white)
box(-6.33,2.57,7.40,1.42,.25,.026,navy)
# Main sign and a painted fish crest in the gable.
box(x,4.68,7.30,4.84,.66,.15,timber)
box(x,4.68,7.386,4.65,.54,.035,white)
box(x,4.68,7.410,4.48,.45,.022,navy)
decal(7.412,[(x-.74,5.66),(x-.96,5.98),(x-.53,5.87),(x-.16,6.01),(x+.42,5.97),(x+.80,5.78),(x+.44,5.63),(x-.15,5.62),(x-.54,5.76),(x-.94,5.53)],teal)
decal(7.424,[(x-.13,5.71),(x+.29,5.73),(x+.60,5.77),(x+.40,5.68),(x-.06,5.65)],white)
box(x+.49,5.83,7.429,.064,.063,.022,white)
# Tackle crates on the far side where they cannot cross the walking path.
for xx,zz,h in [(-10.58,4.20,.46),(-10.57,5.13,.70)]:
    box(xx,1.40+h/2,zz,.62,h,.61,timber)
    for zz2 in (zz-.26,zz+.26): box(xx,1.44+h/2,zz2,.65,h+.06,.053,shadow)
for zz in (3.69,5.84):
    box(-4.816,2.93,zz,.14,1.29,1.13,white)
    box(-4.732,2.93,zz,.046,1.06,.91,navy)
    box(-4.703,2.93,zz,.017,.88,.72,blue)
    box(-4.678,2.93,zz,.022,.92,.060,white)

material=bpy.data.materials.new("Deep Sea Charters Palette")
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
out=Path(__file__).with_name("deep-sea-charters.glb")
bpy.ops.export_scene.gltf(filepath=str(out),export_format="GLB",export_materials="EXPORT",export_animations=False,export_vertex_color="MATERIAL",export_normals=True)
print("CHARTER TRIANGLES",tri)
