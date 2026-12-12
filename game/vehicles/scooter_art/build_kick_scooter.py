"""Build our rideable Willowbrook kick scooter with Blender 5.3+.
blender --background --factory-startup --python build_kick_scooter.py
All authored dimensions below are in scooter-local metres (+Y up, -Z forward).
"""
from math import cos, sin, tau
from pathlib import Path
import sys

import bpy

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "world_props"))
from prop import Prop


PAINT = "FFFFFF"  # Separate material slot; the game chooses the persistent palette.
RUBBER, DARK, STEEL = "28363A", "29474D", "BBCFD0"
LIGHT, REFLECTOR = "FFF4BA", "FF6350"


def bar(prop, a, b, start, end, color, n=10):
    # Extrude a compact cylinder/fork tube along an arbitrary axis.
    from mathutils import Vector
    p, q = Vector(a), Vector(b)
    along = (q - p).normalized()
    ref = Vector((1,0,0)) if abs(along.x) < .9 else Vector((0,1,0))
    u = along.cross(ref).normalized()
    v = along.cross(u)
    def ring(center, r):
        return [tuple(center+r*(cos(i*tau/n)*u+sin(i*tau/n)*v)) for i in range(n)]
    prop.shell(ring(p,start),ring(q,end),color)


def fender(prop, z, first, last, color):
    # Bent sheet follows the tire's shoulder. Closed ends read from the side.
    for i in range(8):
        a,b = [first+(last-first)*t/8 for t in (i,i+1)]
        def point(x,r,f):
            return (x,.10+r*sin(f),z+r*cos(f))
        for x,y,r,k in [(.079,-.079,.202,.202),(-.079,.079,.185,.185)]:
            prop.face([point(x,r,a),point(x,r,b),point(y,k,b),point(y,k,a)],color)
        for x in (-.079,.079):
            face=[point(x,.202,a),point(x,.185,a),point(x,.185,b),point(x,.202,b)]
            prop.face(face if x < 0 else face[::-1],color)
        for edge,t in ((0,first),(7,last)):
            if i == edge:
                face=[point(-.079,.202,t),point(-.079,.185,t),point(.079,.185,t),point(.079,.202,t)]
                prop.face(face if edge == 0 else face[::-1],color)


def deck(prop, y1, y2, inset, color):
    rim = [(-.206,.374),(.206,.374),(.229,.308),(.219,-.20),(.151,-.327),
           (.078,-.392),(-.078,-.392),(-.151,-.327),(-.219,-.20),(-.229,.308)]
    def loop(y):
        return [(x*(1-inset),y,z*(1-inset)) for x,z in rim]
    prop.shell(loop(y1),loop(y2),color)


stock, paint = Prop(), Prop()
deck(stock,.177,.199,.065,DARK)
deck(paint,.193,.248,.012,PAINT)
deck(stock,.248,.265,.066,RUBBER)
for x in (-.141,.141):
    for i in range(5):
        stock.box(x,.266,-.15+i*.079,.044,.003,.006,"5E7274")
for x in (-.223,.223):
    stock.box(x,.223,-.018,.005,.011,.227,LIGHT)

# Curved-looking neck, then steering head tube and a pro-style T bar.
bar(paint,(0,.233,-.285),(0,.272,-.396),.088,.082,PAINT)
bar(paint,(0,.272,-.396),(0,.354,-.493),.083,.070,PAINT)
bar(stock,(0,.327,-.523),(0,.423,-.512),.072,.065,DARK)
bar(stock,(0,.415,-.512),(0,1.04,-.48),.029,.019,STEEL)
bar(paint,(0,.493,-.507),(0,.914,-.487),.037,.027,PAINT)
for y,z in [(.432,-.509),(.928,-.487)]:
    bar(stock,(0,y-.017,z),(0,y+.017,z),.051,.050,DARK)
bar(stock,(-.279,1.04,-.48),(.279,1.04,-.48),.020,.020,STEEL)
for side in (-1,1):
    def grip(x):
        return (side*x,1.04,-.48)
    bar(stock,grip(.158),grip(.283),.033,.032,RUBBER)
    bar(paint,grip(.157),grip(.171),.035,.035,PAINT)
    bar(stock,grip(.282),grip(.290),.034,.031,DARK)
    for i in range(4):
        x=.180+i*.025
        bar(stock,grip(x),grip(x+.004),.034,.034,"536769",n=8)
    bar(paint,(side*.034,.348,-.523),(side*.083,.228,-.570),.034,.032,PAINT,n=8)
    bar(stock,(side*.083,.228,-.570),(side*.096,.10,-.582),.032,.025,DARK,n=8)
    bar(paint,(side*.172,.198,.275),(side*.078,.125,.492),.042,.032,PAINT,n=8)

# One genuine two-prong fork, mudguards, and unobtrusive light/reflector lenses (no light nodes).
fender(paint,-.582,.32,2.31,PAINT)
fender(stock,.505,.43,2.72,DARK)
stock.box(0,.953,-.524,.115,.071,.047,DARK)
stock.box(0,.954,-.549,.083,.045,.006,LIGHT)
stock.box(0,.201,.687,.092,.029,.017,REFLECTOR)
for side in (-1,1):
    for z in (-.582,.505):
        bar(stock,(side*.075,.10,z),(side*.106,.10,z),.024,.019,STEEL,n=8)

# The two axles share this exact wheel mesh. Spokes make rotation visible.
wheel = Prop()
bar(wheel,(-.048,0,0),(.048,0,0),.158,.158,RUBBER,n=16)
bar(wheel,(-.037,0,0),(.037,0,0),.18,.18,RUBBER,n=16)
for side in (-1,1):
    t = float(side)
    bar(wheel,(t*.048,0,0),(t*.051,0,0),.110,.104,"E9DCA8",n=12)
    bar(wheel,(t*.051,0,0),(t*.055,0,0),.087,.087,DARK,n=10)
    for i in range(6):
        a=i*tau/6
        bar(wheel,(t*.056,.041*cos(a),.041*sin(a)),
            (t*.056,.091*cos(a+.157),.091*sin(a+.157)),.012,.009,STEEL,n=4)

bpy.ops.wm.read_factory_settings(use_empty=True)
base = bpy.data.materials.new("ScooterPalette")
accent = bpy.data.materials.new("ScooterPaint")
for mat in (base,accent):
    mat.use_nodes = True
    mat.node_tree.nodes.get("Principled BSDF").inputs["Roughness"].default_value = .83

def mesh(obj_name, parts):
    verts, faces, colors, indices = [], [], [], []
    for geom, idx in parts:
        faces.extend([i+len(verts) for i in f] for f in geom.faces)
        verts += geom.verts
        colors += geom.colors
        indices += [idx]*len(geom.faces)
    data = bpy.data.meshes.new(obj_name)
    data.from_pydata(verts,[],faces)
    data.update()
    palette = data.color_attributes.new(name="Palette",type="FLOAT_COLOR",domain="CORNER")
    data.color_attributes.active_color = palette
    for mat in (base,accent)[:max(indices)+1]:
        data.materials.append(mat)
    for face,rgb,idx in zip(data.polygons,colors,indices):
        face.material_index = idx
        for i in face.loop_indices:
            palette.data[i].color = rgb
    data.calc_loop_triangles()
    return data

def link(name,data,loc=(0,0,0)):
    obj = bpy.data.objects.new(name,data)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = loc
    return obj

frame = mesh("Frame", [(stock,0),(paint,1)])
rubber = mesh("Wheel", [(wheel,0)])
tris = len(frame.loop_triangles)+len(rubber.loop_triangles)*2
if tris > 2700:
    raise ValueError(f"Scooter geometry exceeds budget: {tris} tris")
link("Frame",frame)
link("SpinFront",rubber,(0,.582,.10))
link("SpinRear",rubber,(0,-.505,.10))
bpy.ops.export_scene.gltf(filepath=str(HERE/"willow-kick.glb"),
                          export_format="GLB", export_vertex_color="ACTIVE")
print(f"Willow Kick: {tris} triangles, four draw surfaces per scooter")
