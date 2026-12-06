
"""Build original Willowbrook playground meshes, in Godot local meters.

Run Blender 5+ with --background --factory-startup --python <this file>.
The Town scene owns all ride pivots and collisions; this script exports art only.
"""
import sys
from pathlib import Path
from math import cos, sin, pi
import bpy
from mathutils import Vector

OUT = Path(__file__).parent
bpy.ops.wm.read_factory_settings(use_empty=True)

def material(name, rgb, metal=0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*rgb, 1)
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = .52
    return m

iron = material("Forest enamel", (.053,.20,.16), .25)
sea = material("Lagoon teal", (.078,.42,.39), .12)
gold = material("Marigold", (.85,.39,.053))
oak = material("Honey oak", (.55,.27,.10))
light = material("Sunlit oak", (.71,.40,.19))
dark = material("Seat rubber", (.052,.084,.078))
steel = material("Galvanized chain", (.23,.31,.30), .35)
sand = material("Warm sand", (.76,.58,.31))
cream = material("Cream detailing", (.91,.75,.46))
rocks = material("Stone footings", (.27,.32,.29))

def b(p):
    return Vector((p[0],-p[2],p[1]))

def finish(o, mat, bevel=0):
    o.data.materials.append(mat)
    if bevel:
        mod=o.modifiers.new("Soft edges","BEVEL")
        mod.width=bevel
        mod.segments=1
    return o

def box(p, d, mat, bevel=.025):
    bpy.ops.mesh.primitive_cube_add(size=1, location=b(p))
    o=bpy.context.object
    o.dimensions=(d[0],d[2],d[1])
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return finish(o,mat,bevel)

def rod(a,c,r,mat,steps=8):
    axis=b(c)-b(a)
    bpy.ops.mesh.primitive_cylinder_add(vertices=steps,radius=r,depth=axis.length, location=(b(c)+b(a))/2)
    o=bpy.context.object
    o.rotation_euler=axis.to_track_quat('Z','Y').to_euler()
    return finish(o,mat)

def tube(points,r,mat):
    for a,c in zip(points,points[1:]):
        rod(a,c,r,mat)

def tag(p):
    box(p,(.44,.27,.075),cream,.032)
    x,y,z=p
    for d,h in [(-.12,.062),(-.045,.122),(.045,.084),(.12,.050)]:
        box((x+d,y-.035+h/2,z-.045),(.052,h,.025),sea,.008)

def export(name):
    # Collapse art to one mesh; material surfaces remain independently readable.
    bpy.ops.object.select_all(action='SELECT')
    meshes=[o for o in bpy.context.selected_objects if o.type=='MESH']
    for o in meshes:
        bpy.context.view_layer.objects.active=o
        for mod in tuple(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.context.view_layer.objects.active=meshes[0]
    bpy.ops.object.join()
    m=bpy.context.object
    m.name=name
    bpy.context.scene.cursor.location=(0,0,0)
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+".glb")),export_format="GLB",export_apply=True)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)

# Slide: the deck and drop surface follow the original rider's exact samples.
for x in (-.89,.89):
    for z in (-.80,.68):
        box((x,.035,z),(.36,.07,.36),rocks)
        box((x,1.43,z),(.20,2.8,.20),oak,.045)
        box((x,2.87,z),(.24,.12,.24),gold)
    rod((x,2.30,-.88),(x,2.94,-.88),.045,iron)
    rod((x,2.30,.79),(x,2.94,.79),.045,iron)
    rod((x,2.88,-.88),(x,2.88,.79),.044,iron)
    for z in [-.67,-.38,-.09,.20,.49]:
        box((x,2.58,z),(.10,.52,.09),sea,.018)
    rod((x*.77,.12,-1.52),(x*.77,2.45,-.80),.073,iron)
for i in range(1,9):
    y=.27*i
    z=-1.49+y*.28
    box((0,y,z),(1.34,.095,.17),light,.024)
for i in range(8):
    box((0,2.25,-.82+i*.205),(1.85,.10,.195),light if i%3 else oak)
# Higher roof and wider sides keep a standing rider clear at the top.
ROOF_LIFT = 1.20
for x in (-.86,.86):
    for z in (-.65,.62):
        box((x,3.165+ROOF_LIFT*.5,z),(.12,.66+ROOF_LIFT,.12),iron)
for side in (-1,1):
    for i in range(5):
        z=-.67+i*.35
        coords=[(0,3.93+ROOF_LIFT,z-.19),(side*1.17,3.42+ROOF_LIFT,z-.19),(side*1.17,3.42+ROOF_LIFT,z+.19),(0,3.93+ROOF_LIFT,z+.19)]
        vs=[b(v) for v in coords]+[b((x,y-.075,z)) for x,y,z in coords]
        mesh=bpy.data.meshes.new("Roof panel")
        mesh.from_pydata(vs,[],[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)])
        mesh.validate()
        o=bpy.data.objects.new("Roof tile",mesh)
        bpy.context.collection.objects.link(o)
        if side<0:
            for poly in mesh.polygons: poly.flip()
        finish(o,sea if i%2 else iron)
rod((0,3.94+ROOF_LIFT,-.94),(0,3.94+ROOF_LIFT,1.01),.061,gold)
tag((0,3.28+ROOF_LIFT,-.78))
samples=[(.86,2.30),(1.35,2.00),(1.90,1.79),(2.45,1.33),(3.0,.84),(3.25,.68),(3.70,.54),(4.0,.27),(4.24,.1),(4.36,.08)]
v=[]
for z,y in samples:
    v += [b((x,y+lift,z)) for x,lift in [(-.76,.20),(-.65,0),(.65,0),(.76,.20)]]
m=bpy.data.meshes.new("Slide bed")
m.from_pydata(v,[],[(4*i+j,4*i+j+1,4*i+j+5,4*i+j+4) for i in range(len(samples)-1) for j in range(3)])
o=bpy.data.objects.new("Lagoon slide",m)
bpy.context.collection.objects.link(o)
o.data.materials.append(sea)
o.data.materials.append(iron)
for f in m.polygons:
    f.material_index=0 if f.index%3==1 else 1
    f.flip()
solid=o.modifiers.new("Molded chute thickness","SOLIDIFY")
solid.thickness=.046
for sign in (-1,1):
    tube([(sign*.76,y+.20,z) for z,y in samples],.033,gold)
    rod((sign*.43,0,2.32),(sign*.43,1.35,2.45),.075,iron)
export("willow-slide")
if "--slide-only" in sys.argv:
    raise SystemExit(0)

# Swing gantry and board export separately; Town parents the seat to the
# existing pivot and the plywood top stays exactly at local y=-2.97.
for x in (-1.70,1.70):
    for z in (-1.32,1.32):
        box((x,.055,z),(.38,.11,.38),rocks)
        rod((x,.10,z),(x,3.46,0),.115,oak)
        rod((x,.10,z),(x,.36,z*.92),.132,iron)
    rod((x,1.10,-.91),(x,1.10,.91),.067,iron)
    box((x,3.49,0),(.34,.34,.32),iron,.047)
    box((x,3.67,0),(.31,.09,.29),gold)
box((0,3.58,0),(3.83,.23,.24),iron,.042)
for x in (-.62,.62):
    box((x,3.43,0),(.18,.20,.20),gold)
export("willow-swing-frame")
for x in (-.58,.58):
    rod((x*.86,-.045,0),(x,-2.97,0),.024,steel)
    for y in (-.25,-2.78):
        rod((x*.86+(x-x*.86)*(-y/3),y+.08,0),(x*.86+(x-x*.86)*(-y/3),y-.08,0),.040,steel)
box((0,-3.045,0),(1.41,.15,.76),dark,.050)
for z in (-.235,0,.235):
    box((0,-2.989,z),(1.29,.038,.212),light if z else oak,.018)
for x in (-.61,.61):
    box((x,-3.02,0),(.12,.075,.71),sea,.025)
export("willow-swing-seat")

# Seesaw fulcrum and moving plank. Each seat deck top is at y=.15
# relative to the original pivot.
box((0,.045,0),(1.28,.09,.55),rocks)
for x in (-.44,.44):
    box((x,.28,0),(.18,.46,.30),iron,.046)
rod((-.57,.5,0),(.57,.5,0),.103,steel,12)
for x in (-.59,.59):
    rod((x-.018,.5,0),(x+.018,.5,0),.127,gold,12)
export("willow-seesaw-base")
box((0,-.03,0),(.49,.16,3.78),oak,.049)
for s in (-1,1):
    box((0,.09,s*1.68),(.76,.12,.51),sea,.048)
    for x in (-.215,0,.215):
        box((x,.132,s*1.68),(.192,.036,.438),light,.012)
    tube([(-.24,.03,s*1.29),(-.24,.34,s*1.29),(.24,.34,s*1.29),(.24,.03,s*1.29)],.045,iron)
    rod((-.19,.34,s*1.29),(.19,.34,s*1.29),.062,gold)
    box((0,-.125,s*1.79),(.39,.10,.19),dark)
export("willow-seesaw-beam")

# Timber sandbox, sun-warmed top rail and small geometric sand toys.
N=12
rim=[(1.78*cos(i*2*pi/N),.18,1.78*sin(i*2*pi/N)) for i in range(N)]
for i,p in enumerate(rim):
    q=rim[(i+1)%N]
    # Thick retaining planks under wide oak coping.
    for y,r,mat in [(.102,.128,sea),(.255,.15,light)]:
        rod((p[0],y,p[2]),(q[0],y,q[2]),r,mat,6)
    rod((p[0],-.04,p[2]),(p[0],.34,p[2]),.115,oak)
rod((0,-.06,0),(0,.155,0),1.75,sand,12)
rod((-.75,.15,.30),(-.75,.41,.30),.17,gold,8)
tube([(-.91,.37,.30),(-.86,.52,.30),(-.65,.52,.30),(-.59,.37,.30)],.023,iron)
box((.83,.176,-.53),(.40,.052,.23),sea)
rod((.66,.18,-.57),(.37,.28,-.82),.019,oak,8)
box((-.19,.188,.73),(.21,.071,.25),cream)
export("willow-sandbox")
