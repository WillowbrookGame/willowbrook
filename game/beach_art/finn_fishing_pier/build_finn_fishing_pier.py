"""Original low-poly Finn's fishing pier. Blender: -b -P this file."""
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

# Existing deck tops are y=.55; do not alter the terrain, ramp, rails, or Finn.
timber, edge, teal, cream = "A8825F","654A38","408C84","F4E3B6"
navy, zinc, orange = "274D55","45626C","CB7151"
group="TimberDeck"
def deck(x0,x1,z0,z1):
    x=(x0+x1)/2
    box(x,.367,(z0+z1)/2,x1-x0,.334,z1-z0,edge)
    n=round((z1-z0)/.385)
    step=(z1-z0)/n
    for i in range(n):
        z=z0+(i+.5)*step
        mesh([(x0,.550,z-step/2+.006),(x1,.550,z-step/2+.006),(x1,.550,z+step/2-.006),(x0,.550,z+step/2-.006)],[(0,1,2,3)],
             tone.choice(["B88A64","B08764","AC805E","BE9773","B68D68","BC8D62"]))
    for xx in (x0+.08,x1-.08):
        box(xx,.54,(z0+z1)/2,.15,.047,z1-z0,edge)
deck(-2.20,2.20,-22.985,1.20)
deck(-3.25,3.25,-35.02,-22.985)
# Under-deck cross-bracing, plus segmented rails and teal caps.
group="PierRailsAndBraces"
for z in (-1.5,-6,-10.5,-15,-19.5,-24,-29,-33.8):
    width=2.05 if z>-23 else 3.08
    for x in (-width,width): pipe((x,-1.29,z),(x,.49,z),.143,timber,8)
    box(0,.13,z,width*2+.29,.18,.21,edge)
    if z<-2:
        pipe((-width,-.56,z),(width,.24,z),.065,edge,6)
        pipe((-width,.24,z),(width,-.56,z),.065,edge,6)
def rail(x0,z0,x1,z1,n):
    for i in range(n+1):
        k=i/n
        x=x0+(x1-x0)*k
        z=z0+(z1-z0)*k
        box(x,1.07,z,.19,1.12,.19,timber)
        box(x,1.55,z,.194,.074,.194,cream)
        box(x,1.66,z,.23,.14,.23,teal)
    for y in (.96,1.54):
        pipe((x0,y,z0),(x1,y,z1),.040 if y<1 else .055,edge,6)
for s in (-1,1):
    rail(s*2.18,1.12,s*2.18,-22.96,8)
    rail(s*2.18,-22.985,s*3.22,-22.985,1)
    rail(s*3.22,-23.03,s*3.22,-34.98,4)
rail(-3.20,-35.0,3.20,-35.0,3)
# Small shoreline ID sign; the rod pickup on the east side stays unobstructed.
group="PierDetails"
for x in (-4.98,-2.58):
    box(x,1.16,1.75,.17,2.37,.20,timber)
    box(x,2.33,1.75,.21,.13,.24,teal)
box(-3.78,1.91,1.78,2.76,.72,.18,edge)
box(-3.78,1.91,1.883,2.58,.55,.049,cream)
box(-3.78,1.91,1.916,2.46,.44,.022,navy)
# Lifering against the outer rail, not in the casting or walking lane.
def ring(x,y,z,rx,ry,n=16):
    for i in range(n):
        a=tau*i/n
        b=tau*(i+1)/n
        pipe((x+rx*cos(a),y+ry*sin(a),z),(x+rx*cos(b),y+ry*sin(b),z),.072,orange if i//2%2==0 else cream,6)
ring(-2.30,1.23,-5.95,.265,.265)
ring(-3.11,1.23,-34.92,.252,.252)
# Flush fish-measuring board by the far west guard, well away from Finn.
box(-3.02,.60,-29.9,.28,.070,2.18,cream)
for i in range(13):
    box(-3.05+(.022 if i%3 else 0),.638,-30.82+i*.147,.15 if i%3==0 else .085,.007,.023,navy)
# Upright rod rests against the western end rail.
for z in (-27.5,-32.55):
    pipe((-3.12,.58,z),(-3.12,1.15,z),.083,zinc)
    box(-3.12,1.12,z,.22,.12,.22,teal)
    box(-3.12,1.184,z,.084,.012,.11,navy)

material=bpy.data.materials.new("Fishing Pier Palette")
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
out=Path(__file__).with_name("finn-fishing-pier.glb")
bpy.ops.export_scene.gltf(filepath=str(out),export_format="GLB",export_materials="EXPORT",export_animations=False,export_vertex_color="MATERIAL",export_normals=True)
print("PIER TRIANGLES",tri)
