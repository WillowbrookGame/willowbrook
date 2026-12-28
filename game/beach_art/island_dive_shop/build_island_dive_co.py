"""Original low-poly Island Dive Co. exterior. Blender: -b -P this file."""
import bpy, sys
walk_in = "--walk-in" in sys.argv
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

# Fixed 8.8 x 7 m gameplay envelope. Wall faces align with the existing collider.
if walk_in:
    # Four thin walls around the actual shop. Leave the centre clear for the leaf.
    box(0,2.20,-3.47,8.8,4.44,.06,mint)
    for side in (-4.37,4.37):
        box(side,2.20,0,.06,4.44,7,mint)
    for lo,hi in [(-4.4,-.08),(1.78,4.4)]:
        box((lo+hi)/2,2.2,3.47,hi-lo,4.44,.06,mint)
        box((lo+hi)/2,.15,3.49,hi-lo,.30,.04,wood)
    box(.85,3.64,3.47,1.86,1.56,.06,mint)
else:
    box(0,2.20,0,8.8,4.44,7,mint)
    box(0,.15,0,8.82,.30,7.02,wood)
box(0,4.63,0,8.85,.50,7.04,navy)
box(0,4.95,0,8.98,.18,7.16,cream)
# Four-sided shallow standing-seam roof, solid top stays at y=5.30.
roof=[(-4.55,5.00,-3.63),(4.55,5.00,-3.63),(4.55,5.00,3.63),(-4.55,5.00,3.63),
      (-4.38,5.30,-3.49),(4.38,5.30,-3.49),(4.38,5.30,3.49),(-4.38,5.30,3.49)]
mesh(roof,[(7,6,5,4),(0,1,2,3),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],navy)
for j in range(12):
    box(-4.1+j*.747,5.311,0,.027,.022,6.93,"426474")
for i in range(1,13):
    y=.32+i*.30
    box(0,y,-3.506,8.69,.038,.015,"529C97")
    for sx in (-1,1): box(sx*4.407,y,0,.016,.038,6.88,"529C97")
    for lo,hi in [(-4.37,-.21),(1.89,4.37)]: box((lo+hi)/2,y,3.507,hi-lo,.035,.015,"529C97")
for x in (-4.34,4.34):
    for z in (-3.44,3.44): box(x,2.26,z,.19,4.34,.19,cream)
# Plinth remains trim, not a new step that requires collision.
box(-2.24 if walk_in else -1.73,.44,3.515,4.12 if walk_in else 5.15,.15,.062,teal)
box(3.13,.44,3.515,2.27,.15,.062,teal)
# Front entrance exactly aligned to existing portal, with display windows both sides.
group="Shopfront"
door=.85
if walk_in:
    for x in (-.15,1.85):
        box(x,1.45,3.25,.15,2.9,.77,white)
    box(door,2.95,3.25,2.15,.18,.77,white)
    group="DoorLeaf"
else:
    box(door,1.47,3.545,2.13,2.90,.14,white)
box(door,1.46,3.632,1.81,2.81,.086,navy)
box(door,1.66,3.682,1.61,1.97,.026,"4D919D")
box(door,1.66,3.709,.045,1.95,.025,cream)
box(door,1.12,3.712,1.63,.075,.032,teal)
box(door+.44,.97,3.74,.23,.038,.078,brass)
if walk_in:
    box(door,1.62,3.575,1.56,1.82,.04,"4D919D")
    box(door,1.37,3.54,1.36,.08,.07,brass)
    box(door,1.67,3.54,.05,1.76,.025,cream)
    group="Shopfront"
    box(door,.024,3.21,1.91,.052,.98,wood)
box(door,.06,3.64,2.15,.08,.28,wood)
for x,w in [(-2.20,2.72),(3.10,1.68)]:
    board_front(x,1.99,3.55,w,1.99,"417384")
    box(x,.94,3.74,w+.25,.10,.41,cream)
# Window graphics: underwater horizon and recognizable flippers / fins.
decal(3.676,[(-3.48,2.61),(-3.16,2.66),(-2.65,2.13),(-3.08,2.23)],"619FAB")
decal(3.678,[(2.45,2.43),(2.66,2.58),(3.32,2.04),(3.13,1.90)],"639DA8")
for x,col in [(-2.68,pink),(-1.79,brass)]:
    decal(3.686,[(x-.18,1.94),(x+.12,1.93),(x+.31,1.27),(x-.36,1.27)],col)
    box(x,1.93,3.696,.35,.17,.032,navy)
# Trimmed canvas awning over threshold; head height at front is 2.8 m.
for j in range(9):
    x=-1.12+(j+.5)*.438
    w=.437
    col=(teal,white)[j%2]
    mesh([(x-w/2,3.46,3.56),(x+w/2,3.46,3.56),(x+w/2,2.96,4.40),(x-w/2,2.96,4.40)],[(0,1,2,3)],col)
    box(x,2.87,4.40,w,.18,.049,col)
for x in (-1.1,2.83):
    pipe((x,3.44,3.51),(x,2.95,4.40),.037,navy)
    pipe((x,2.80,3.58),(x,2.95,4.40),.025,navy)
# Facade sign with flag badge; actual letters are one Godot Label3D.
box(0,4.15,3.58,7.30,.88,.17,wood)
box(0,4.15,3.682,7.10,.72,.045,cream)
box(0,4.15,3.713,6.93,.62,.026,navy)
box(-2.90,4.15,3.739,.64,.39,.018,pink)
decal(3.753,[(-3.22,4.345),(-3.07,4.345),(-2.58,3.955),(-2.74,3.955)],white)
# Side portholes and corner lanterns, decorative only.
for sx in (-1,1):
    for z in (-2.02,.20):
        pipe((sx*4.398,2.28,z),(sx*4.47,2.28,z),.57,cream,16)
        pipe((sx*4.46,2.28,z),(sx*4.49,2.28,z),.49,navy,16)
        pipe((sx*4.48,2.28,z),(sx*4.51,2.28,z),.41,"6299AA",16)
        box(sx*4.52,2.29,z,.035,.042,.77,cream)
for x in (-.47,2.20):
    box(x,2.67,3.56,.14,.20,.15,navy)
    box(x,2.52,3.69,.16,.22,.17,brass)
    box(x,2.65,3.69,.21,.043,.21,navy)
    box(x,2.40,3.69,.20,.045,.20,navy)
# Visible dive rack with paired cylinders below the western display.
for x, color in [(-3.18,"599CA7"),(-2.75,"729FB3"),(-2.30,"D4AF5C")]:
    pipe((x,.18,3.80),(x,.92,3.80),.173,color,12)
    pipe((x,.92,3.80),(x,1.02,3.80),.063,navy)
    pipe((x-.09,1.035,3.80),(x+.08,1.035,3.80),.034,brass)
box(-2.74,.16,3.80,1.39,.16,.41,wood)
box(-2.74,.55,3.971,1.39,.082,.055,navy)
# Flag stands close against the building, off the threshold and boarding lane.
px=-3.91
pipe((px,.17,3.62),(px,5.72,3.62),.052,navy)
pipe((px,5.72,3.62),(px,5.82,3.62),.075,brass)
decal(3.645,[(px,5.55),(px+1.06,5.42),(px+1.57,5.50),(px+1.57,4.88),(px+1.06,4.82),(px,4.96)],pink)
decal(3.653,[(px,5.55),(px+.27,5.52),(px+1.57,5.00),(px+1.57,4.88),(px+1.35,4.85)],white)
# Rejoin the exact north edge of the existing boardwalk at world z=18.06.
group="Approach"
n=18
step=(10.06-3.70)/n
for j in range(n):
    col=tone.choice(["AB825D","B58763","BB8963","C09168","BF906D","C09370"])
    box(.85,.023,3.70+(j+.5)*step,2.62,.045,step-.013,col)
for x in (-.40,2.10): box(x,.034,6.88,.12,.044,6.36,"704E38")
for x in (-.62,2.32):
    for z in (5.65,9.52):
        pipe((x,.02,z),(x,.60,z),.086,wood)
        pipe((x,.44,z),(x,.51,z),.090,cream)
        pipe((x,.54,z),(x,.63,z),.091,teal)

material=bpy.data.materials.new("Island Dive Vertex Palette")
material.use_nodes=True
nodes=material.node_tree.nodes
a=nodes.new("ShaderNodeVertexColor")
a.layer_name="Palette"
material.node_tree.links.new(a.outputs["Color"],nodes.get("Principled BSDF").inputs["Base Color"])
nodes.get("Principled BSDF").inputs["Roughness"].default_value=.90
tri=0
for name,(v,f,colors) in parts.items():
    if walk_in and name in ("ShopShell","Shopfront"):
        # Fit the 12.46 m room inside. Keep hinges, canopy and boardwalk fixed.
        def widen(x,depth,y):
            x += min(0,x+.30)*.83 + max(0,x-2.1)*.35
            return x, depth+max(0,depth+3.1)*.57, y
        v=[widen(*point) for point in v]
    m=bpy.data.meshes.new(name);m.from_pydata(v,[],f);m.update()
    o=bpy.data.objects.new(name,m);bpy.context.collection.objects.link(o)
    o.data.materials.append(material)
    color=m.color_attributes.new(name="Palette",type="FLOAT_COLOR",domain="CORNER")
    for pol,c in zip(m.polygons,colors):
        tri+=len(pol.loop_indices)-2
        for i in pol.loop_indices: color.data[i].color=c
out=Path(__file__).with_name("walk-in-shop.glb" if walk_in else "island-dive-co.glb")
bpy.ops.export_scene.gltf(filepath=str(out),export_format="GLB",export_materials="EXPORT",export_animations=False,export_vertex_color="MATERIAL",export_normals=True)
print("DIVE SHOP TRIANGLES",tri)
