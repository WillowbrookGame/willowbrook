"""Original skate park kit. Run with Blender 5.x --background --python build_park.py.
Author in Godot metres (Y up). One vertex-colour material per prop, no physics.
"""
from math import sin, cos, tau, pi
from pathlib import Path
from random import Random
import bpy
import bmesh
from mathutils import Vector

OUT = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
ink, teal, mint = '193952', '127879', '5fd4ba'
red, gold, ivory = 'ef553b', 'ffb635', 'fff3cd'
oak, maple, bark = 'b96538', 'dd934d', '754137'
rng = Random(72)
verts, faces, colors = [], [], []
enamel = bpy.data.materials.new("Skate park enamel")
enamel.use_nodes = True
enamel.use_backface_culling = True
shader = enamel.node_tree.nodes["Principled BSDF"]
shader.inputs['Base Color'].default_value = (1,1,1,1)
shader.inputs['Roughness'].default_value = .94


def part(points, polys, color):
    start = len(verts)
    verts.extend((x,-z,y) for x,y,z in points)
    faces.extend(tuple(start + i for i in f) for f in polys)
    colors.extend([color]*len(polys))


def box(p, size, c):
    x,y,z = p
    u,v,w = (s/2 for s in size)
    part([(x+a*u,y+b*v,z+d*w) for d in (-1,1) for a,b in
          [(-1,-1),(1,-1),(1,1),(-1,1)]],
         [(3,2,1,0),(4,5,6,7),(0,1,5,4),(2,3,7,6),(0,4,7,3),(1,2,6,5)],c)


def pole(a,b,r,c,n=8,end=None):
    axis = (Vector(b)-Vector(a)).normalized()
    u = axis.cross(Vector((1,0,0) if abs(axis.x)<.9 else (0,0,1))).normalized()
    v = axis.cross(u)
    rim = [u*cos(i*tau/n)+v*sin(i*tau/n) for i in range(n)]
    part([Vector(a)+r*p for p in rim]+[Vector(b)+(end if end is not None else r)*p for p in rim],
         [tuple(reversed(range(n))),tuple(range(n,2*n))]+
         [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)],c)


def disc(x,y,z,r,c):
    pole((x,y,z-.05),(x,y,z),r,c,16)


def export(name):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    if name in ('meadow','pennants','grandstand'):
        fabric = enamel.copy()
        fabric.use_backface_culling = False
        mesh.materials.append(fabric)
    else:
        mesh.materials.append(enamel)
    if name == "pennants":
        uv = mesh.uv_layers.new(name="Breeze")
        for face in mesh.polygons:
            if len(face.vertices) == 3:
                for j in face.loop_indices:
                    free = mesh.loops[j].vertex_index == max(face.vertices)
                    uv.data[j].uv = (1 if free else 0,0)
    palette = mesh.color_attributes.new(name="Enamel", type="FLOAT_COLOR",domain="CORNER")
    for poly,key in zip(mesh.polygons, colors):
        srgb = tuple(x/255 for x in bytes.fromhex(key))+(1,)
        for j in poly.loop_indices:
            # Compatibility renderer consumes vertex colours in display space.
            palette.data[j].color = tuple(x**1.16 for x in srgb)
    mesh.color_attributes.active_color = palette
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+".glb")),export_format="GLB",
                              use_selection=True,export_vertex_color="ACTIVE")
    bpy.data.objects.remove(obj,do_unlink=True)
    verts.clear()
    faces.clear()
    colors.clear()


# Board-shaped entry fascia with laminated edge, trucks and wheel hubs.
def deck(y,z,r,c):
    points = [(s*2.65+r*cos(a),y+r*sin(a),z+d)
              for d in (-.09,0) for s in (1,-1)
              for a in [(i/10-.5)*pi+(pi if s<0 else 0) for i in range(11)]]
    part(points,[tuple(reversed(range(22))),tuple(range(22,44))]+
         [(i,(i+1)%22,(i+1)%22+22,i+22) for i in range(22)],c)


def entrance():
    for s in (-1,1):
        x = 3.6*s
        box((x,1.76,0),(.48,3.5,.63),teal)
        box((x,1.7,.321),(.32,2.7,.025),ink)
        for y,w,h,c in [(.22,.62,.38,ink),(.44,.58,.075,gold),(.57,.52,.08,mint),
                        (2.84,.55,.11,gold),(3.25,.58,.48,ink),(3.57,.64,.15,red),
                        (3.72,.55,.16,oak),(3.84,.65,.10,gold)]:
            box((x,y,0),(w,h,w+.16),c)
        for y in (.8,2.58):
            disc(x,y,.365,.067,ivory)
        for y in (1.48,1.76,2.04):
            for k in (-1,1):
                pole((x+k*.14,y-.14,.35),(x,y,.35),.052,gold,6)
        for z in (-.23,.22):
            pole((x,2.45,z),(s*2.55,3.4,z),.105,oak)
        # Wheel brackets on the back of the sign.
        box((s*2.52,2.94,.35),(.25,.47,.17),ink)
        for r,z,c in [(.24,.475,ink),(.187,.5,ivory),(.118,.53,red),(.055,.56,ink)]:
            disc(s*2.52,2.86,z,r,c)
    box((0,3.44,0),(7.94,.34,.6),bark)
    box((0,3.59,0),(8.04,.095,.66),maple)
    for r,z,c in [(.68,.36,ink),(.64,.405,red),(.59,.44,gold),(.535,.465,ink)]:
        deck(3.5,z,r,c)
    for s in (-1,1):
        for x in (2.69,2.89):
            for y in (3.38,3.62):
                disc(x*s,y,.49,.043,ivory)
        for i in range(3):
            for j in range(4):
                if (i+j)%2 == 0:
                    box((s*(2.16+.14*i),3.29+j*.14,.47),(.14,.14,.012),mint)
    # Finished reverse face, visible while riding back to the gate.
    deck(3.5,-.30,.64,ink)
    for s in (-1,1):
        for i in range(3):
            box((s*(2.24+.15*i),3.5,-.397),(.076,.55,.025),[mint,gold,red][i])
    export('board-gate')


def awning():
    # Cantilevered over the existing seats from beyond the perimeter.
    for x in (-5.5,0,5.5):
        pole((x,0,5.7),(x,5.1,5.7),.17,teal)
        pole((x,2.3,5.7),(x,4.2,-.8),.10,ink)
        pole((x,4.84,5.7),(x,3.65,-5.15),.092,maple)
        for y in (.28,2.05,4.72):
            pole((x,y,5.7),(x,y+.17,5.7),.205,gold)
    for z in (-3.8,-.7,2.5):
        y = 3.57+(z+5.25)*.1124
        pole((-6.6,y,z),(6.6,y,z),.075,teal)
    for i in range(18):
        x = -6.75+i*.75
        c = (red,'fff3d4')[i%2]
        # Alternating canvas panels, with a scalloped valance.
        part([(x,5,5.6),(x+.75,5,5.6),(x+.75,3.78,-5.25),(x,3.78,-5.25),
              (x,3.49,-5.25),(x+.12,3.37,-5.25),(x+.63,3.37,-5.25),
              (x+.75,3.49,-5.25),(x,3.7,-5.20),(x+.75,3.7,-5.20),
              (x+.75,4.92,5.6),(x,4.92,5.6)],
             [(0,1,2,3),(3,2,7,6,5,4),(8,9,10,11),
              (3,8,11,0),(1,10,9,2)],c)
    pole((-6.78,3.65,-5.09),(6.78,3.65,-5.09),.08,ink)
    pole((-6.78,4.91,5.6),(6.78,4.91,5.6),.10,ink)
    export('grandstand')


def workshop():
    # Match the existing deck display exactly. Keep the front clear for Riley.
    box((0,.5,0),(1.75,.78,.74),ink)
    for i in range(6):
        box((0,.185+i*.115,0),(1.77,.103,.77),oak if i%2 else maple)
    for s in (-1,1):
        box((.83*s,.49,0),(.12,.92,.83),teal)
        box((.83*s,.12,0),(.16,.14,.85),gold)
        box((.83*s,1.65,.30),(.09,2.6,.09),bark)
        pole((.83*s,2.2,.30),(.83*s,2.72,-.5),.04,oak)
    box((0,.9,0),(1.94,.14,.91),bark)
    box((0,.966,0),(1.96,.045,.93),maple)
    for s in (-1,1):
        box((0,.51,s*.4),(1.15,.48,.05),ink)
        box((0,.51,s*.433),(1.07,.4,.025),teal)
    for i in range(9):
        x = (i-4)*.27
        c = (gold,ivory)[i%2]
        box((x,2.85,0),(.27,.10,1.6),c)
        for s in (-1,1):
            box((x,2.74,s*.79),(.27,.16,.07),c)
            pole((x,2.66,s*.79-.035),(x,2.66,s*.79+.035),.135,c,12)
    box((0,2.98,0),(.83,.18,.65),teal)
    for s in (-1,1):
        box((0,2.464,s*.756),(1.42,.28,.035),ink)
    export('board-shop')


def coping():
    pole((-4,3.188,-1.78),(4,3.188,-1.78),.061,'adc1cd',12)
    # Painted fascia, captive bolts and plywood edge laminations.
    for y,h,c in [(.11,.2,ink),(2.91,.13,gold),(3.04,.13,red),(3.15,.09,maple)]:
        box((0,y,-4.012),(8.02,h,.05),c)
    for x in (-3.85,3.85):
        box((x,1.57,-4.056),(.16,3.13,.10),teal)
        for y in (.4,1.6,2.8):
            pole((x,y,-4.13),(x,y,-4.10),.046,ivory)
    export('pipe-trim')


entrance()
awning()
workshop()
coping()

def ovoid(x,y,z,w,h,d,c,detail=1):
    # Reuse the same low-poly silhouette with a different turn for each crown.
    if detail not in rocks:
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm,subdivisions=detail,radius=1.0)
        bm.verts.index_update()
        rocks[detail] = ([tuple(v.co) for v in bm.verts],
                         [tuple(v.index for v in face.verts) for face in bm.faces])
        bm.free()
    points,polys = rocks[detail]
    a = rng.random()*tau
    part([(x+(u*cos(a)-v*sin(a))*w,y+t*h,z+(v*cos(a)+u*sin(a))*d)
          for u,v,t in points],polys,c)


rocks = {}


def tower():
    for a in range(4):
        x,z = cos(a*pi/2+.785),sin(a*pi/2+.785)
        pole((x*3,0,z*3),(x*2,9,z*2),.24,bark)
        for y in (0,4):
            r = 3-y/9
            pole((x*r,y,z*r),(-z*(r-.45),y+4,x*(r-.45)),.10,oak)
            pole((x*r,y,z*r),(z*(r-.45),y+4,-x*(r-.45)),.10,oak)
    for h,r,slope,c,depth in [(8,2.9,2.9,bark,.36),(8.35,2.7,2.85,red,4.55),
                               (8.63,2.78,2.78,gold,.2),(9.15,2.80,2.8,ivory,3.05),
                               (12.56,2.91,2.91,gold,.2),(12.86,3.3,3.3,ink,.26),
                               (13.12,3.3,.37,teal,1.65),(14.77,.39,.39,ink,.36)]:
        pole((0,h,0),(0,h+depth,0),r,c,20,slope)
    for i in (0,1,2,3):
        u = Vector((cos(i*pi/2),0,sin(i*pi/2)))
        v = Vector((-u.z,0,u.x))
        line = [u*2.81+v*x+Vector((0,y,0)) for x,y in
                [(-1.21,11.62),(-.63,9.73),(0,11.2),(.63,9.73),(1.21,11.62)]]
        for a,b in zip(line,line[1:]):
            pole(a,b,.22,teal,8)
    pole((0,15,0),(0,17,0),.055,ink)
    for d in (.0,.02):
        part([(0,16.97,d),(0,15.87,d),(2.16,16.42,d)],[(0,1,2) if d == 0 else (2,1,0)],red)
    export("water-tower")


def horizon():
    # Mountain meadows and a second, cooler ridge line. Leave a clear strip
    # behind every fence for the camera, even when it orbits outside the park.
    for i in range(27):
        a = tau*i/27
        h = rng.uniform(19,37)
        ovoid(134*cos(a),-6,101*sin(a),43,h,37,rng.choice(['668ea9','6894ad','73a1bc']),2)
    for i in range(26):
        a = tau*(i+.4)/26
        h = rng.uniform(11,23)
        ovoid(106*cos(a),-4,68*sin(a),26,h,22,rng.choice(['47867c','569780','519389']),2)
    for s in (-1,1):
        for i in range(14):
            x = rng.uniform(-71,71)
            ovoid(x,-2,s*rng.uniform(40,48),rng.uniform(10,20),rng.uniform(5,10),12,
                  rng.choice(['8fbc56','6dae66','74ae55']),1)
        for i in range(7):
            ovoid(s*rng.uniform(79,85),-2,rng.uniform(-43,43),11,rng.uniform(7,12),14,'79ab59',1)
    export('foothills')
    for i in range(13):
        a = tau*(i+.25)/13
        x,z,h = 111*cos(a),88*sin(a),rng.uniform(23,43)
        for j in range(-2,3):
            r = rng.uniform(3.3,5.6)*(1.5 if j==0 else 1)
            ovoid(x-4*j*sin(a),h+r*.52,z+4*j*cos(a),r*1.45,r*.78,r*1.45,'fff8ea',1)
    export('cloudbank')


def grove():
    # A 20 m repeat along the outer fence. A loose row of conifers plus
    # grouped broadleaf trees and a hedge underneath.
    for i in range(8):
        x, z = i*2.6-9+rng.uniform(-.7,.7),rng.uniform(-9,-5)
        h = rng.uniform(5,9.3)
        pole((x,-.2,z),(x,h*.74,z),.22,bark,6)
        leaf = rng.choice([['266458','33816a','539757'],['23565a','246c62','388474']])
        for j in range(3):
            pole((x,h*(.21+.18*j),z),(x,h*(.69+.16*j),z),h*(.23-.042*j),leaf[j],8,.055)
    for x,z,h,c in [(-6,-2.8,5.6,'89ae42'),(-2.9,-3.4,4,'579c56'),(6,-3,6.7,'78aa48')]:
        pole((x,-.3,z),(x,h*.84,z),.22,bark,7)
        for dx,dy,size in [(-.22,.62,.28),(.25,.68,.31),(0,.91,.32)]:
            pole((x,h*.33,z),(x+dx*h,h*dy,z),.11,bark,6)
            ovoid(x+dx*h,h*dy,z,h*size,h*size,h*size,c,1)
    for i in range(12):
        x = rng.uniform(-10,10)
        ovoid(x,.39,rng.uniform(-2,-.8),rng.uniform(1.1,2.6),rng.uniform(.61,1.54),1.17,
              rng.choice(['49834f','749b3f','659d47','84ae42']))
    export('grove')


def border():
    box((0,.33,0),(6,.52,1.96),oak)
    box((0,.52,0),(6.04,.11,2),maple)
    box((0,.33,0),(6.03,.09,1.99),bark)
    for x in (-2.88,-.94,.94,2.88):
        box((x,.31,0),(.11,.6,2.03),teal)
    for i in range(20):
        x,z = rng.uniform(-2.72,2.72),rng.uniform(-.58,.58)
        ovoid(x,.65,z,.68,rng.uniform(.36,.78),.51,rng.choice(['378358','64a14a','82b734']))
    for i in range(36):
        x,z = rng.uniform(-2.8,2.8),rng.choice((-.78,.78))
        y = rng.uniform(.74,1.16)
        pole((x,.56,z),(x,y,z),.024,'50924e',5)
        ovoid(x,y,z,.15,.117,.14,rng.choice([ivory,gold,red]))
    export('flower-box')


tower()
horizon()
grove()
border()

# Low flowers on grass shoulders, outside the run-up.
def meadow():
    for i in range(42):
        x,z = rng.uniform(-2.9,2.9),rng.uniform(-.78,.78)
        for j in range(4):
            a = j*tau/4+x
            h = rng.uniform(.10,.32)
            dx,dz = .15*cos(a),.15*sin(a)
            part([(x-dz*.32,.007,z+dx*.32),(x+dz*.32,.007,z-dx*.32),
                  (x+dx,h,z+dz)],[(0,1,2)],
                 rng.choice(['39754c','71a636','b9d447','55944f']))
        if i%2:
            pole((x,0,z),(x,.22,z),.015,'3e9447',4)
            c = rng.choice([ivory,ivory,gold,red])
            pole((x,.2,z),(x,.247,z),.049,c,7,.113)
            pole((x,.245,z),(x,.27,z),.05,gold,6,.031)
    export("meadow")


def pennants():
    # The line spans 14 m. The first component of UV0 marks free corners.
    n = 17
    def point(i):
        t = i/n
        return Vector((14*t,-4*t*(1-t)*.98,0))
    for i in range(n):
        a,b = point(i),point(i+1)
        pole(a,b,.016,ink,5)
        tip = (a+b)*.5+Vector((0,-.65,.08))
        part([a.lerp(b,.10),a.lerp(b,.90),tip],[(0,1,2)],
             [red,gold,ivory,teal,mint,gold][i%6])
    pole((14,-3.9,0),(14,.08,0),.067,teal)
    pole((14,.08,0),(14,.23,0),.105,gold)
    export("pennants")


def frame():
    box((0,0,-.14),(12.46,5.26,.24),ink)
    for y in (-2.46,2.46):
        box((0,y,-.03),(12.38,.113,.11),oak)
    for x in (-6.1,6.1):
        box((x,0,.02),(.18,5.3,.22),teal)
        box((x,2.68,.02),(.26,.10,.27),gold)
    export("mural-frame")


meadow()
pennants()
frame()


def wayfinder():
    """Double-sided enamel on a stepped rim. Leave both faces free for type."""
    def plate(inset, depth, colour):
        contour = []
        for index, (x,y) in enumerate(((1.125,.185),(-1.125,.185),
                                        (-1.125,-.185),(1.125,-.185))):
            for i in range(5):
                a = (index + i/4) * pi/2
                contour.append((x+(.1-inset)*cos(a), y+(.1-inset)*sin(a)))
        n = len(contour)
        part([(x,y,z) for z in (-depth,depth) for x,y in contour],
             [tuple(reversed(range(n))),tuple(range(n,2*n))] +
             [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)], colour)

    plate(0,.049,ink)
    plate(.013,.058,gold)
    plate(.033,.070,ink)
    # A sleeve under the plaque meets either a timber post or a fence rail.
    box((0,-.308,0),(.22,.094,.19),teal)
    box((0,-.351,0),(.235,.035,.20),gold)
    for side in (-1,1):
        for y in (-.162,.162):
            x = 1.11*side
            pole((x,y,side*.067),(x,y,side*.081),.023,gold)
    export('wayfinder')


wayfinder()
