"""Original, low-poly Willowbrook world tree kit. Run with Blender 5.x.

    blender --background --factory-startup --python game/trees/build_world_trees.py

One vertex-colored mesh surface per tree. Units: one metre from the ground
anchor to the crown tip; the authored scenes determine size and orientation.
"""
from collections import Counter
from math import cos, pi, sin, tau
from pathlib import Path
from random import Random

import bpy
from mathutils import Vector

OUT = Path(__file__).resolve().parent
GOLDEN_ANGLE = pi * (3 - 5 ** .5)
Z = Vector((0, 0, 1))
bpy.ops.wm.read_factory_settings(use_empty=True)

def palette(name, rgb, two_sided=False):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*rgb, 1)
    p.inputs["Roughness"].default_value = .94
    m.use_backface_culling = not two_sided
    return m

BARK = palette("Warm ridged bark", (.24, .128, .063))
BIRCH = palette("Silver maple bark", (.327, .254, .16))
TROPICAL = palette("Cocoa palm bark", (.37, .235, .129))
PINE = [
    palette("Spruce shade", (.042, .17, .118)),
    palette("Spruce needles", (.076, .255, .167)),
    palette("Spruce tips", (.133, .329, .209)),
]
CEDAR = [
    palette("Cedar shade", (.073, .188, .118)),
    palette("Cedar boughs", (.132, .308, .166)),
    palette("Cedar tips", (.215, .369, .182)),
]
MAPLE = [
    palette("Maple shade", (.22, .295, .075)),
    palette("Maple leaves", (.337, .434, .10)),
    palette("Sunlit maple", (.473, .519, .147)),
]
PALM = [
    palette("Palm frond shade", (.086, .226, .099), True),
    palette("Palm frond green", (.162, .385, .164), True),
    palette("Palm frond tips", (.294, .488, .178), True),
]
STANDARD = palette("Tree palette - baked vertex colors", (1, 1, 1))
PALM_STANDARD = palette("Palm palette - baked vertex colors", (1, 1, 1), True)

class Model:
    def __init__(self, name, mats, seed):
        self.name, self.mats, self.rng = name, mats, Random(seed)
        self.vertices, self.faces, self.face_materials = [], [], []

    def add(self, pts, faces, colors):
        offset = len(self.vertices)
        self.vertices.extend(pts)
        self.faces.extend(tuple(offset + i for i in face) for face in faces)
        self.face_materials.extend(colors if isinstance(colors, list) else [colors] * len(faces))

    def tube(self, points, widths, color=0, sides=7):
        points = list(map(Vector, points))
        pts = []
        for i, (point, width) in enumerate(zip(points, widths)):
            direction = (points[min(i+1, len(points)-1)] - points[max(i-1, 0)]).normalized()
            side = direction.cross(Vector((1, 0, 0)) if abs(direction.x)<.8 else Vector((0, 1, 0))).normalized()
            across = direction.cross(side).normalized()
            for j in range(sides):
                a = tau*j/sides
                pts.append(point + width*(1+.07*cos(a*3))*(side*cos(a) + across*sin(a)))
        faces = [tuple(reversed(range(sides)))]
        for i in range(len(points)-1):
            for j in range(sides):
                n = (j+1)%sides
                faces.append((i*sides+j, i*sides+n, (i+1)*sides+n, (i+1)*sides+j))
        faces.append(tuple(range(len(pts)-sides, len(pts))))
        self.add(pts, faces, color)

    def lobed(self, center, dims, n=8, phase=0, palette_start=1):
        """A faceted crown cluster, with taper and asymmetry in the two shoulders."""
        cx, cy, cz = center
        rx, ry, rz = dims
        pts = [(cx, cy, cz-rz)]
        for h, width in ((-.55, .66), (-.03, 1.), (.53, .81)):
            for j in range(n):
                a = phase+tau*j/n
                jag = self.rng.uniform(.83, 1.19)
                pts.append((cx+rx*width*jag*cos(a), cy+ry*width*jag*sin(a), cz+rz*(h+self.rng.uniform(-.12,.12))))
        pts.append((cx+rx*.14, cy-ry*.13, cz+rz))
        faces = []
        for j in range(n):
            a, b = j+1, (j+1)%n+1
            faces.extend(((0,b,a),(a,b,b+n),(a,b+n,a+n),(a+n,b+n,b+2*n),(a+n,b+2*n,a+2*n),(a+2*n,b+2*n,len(pts)-1)))
        self.add(pts, faces, [palette_start+i%6//2 for i in range(len(faces))])

    def export(self):
        mesh = bpy.data.meshes.new(self.name)
        lo = min(v[2] for v in self.vertices)
        height = max(v[2] for v in self.vertices)-lo
        vertices = [(x/height,y/height,(z-lo)/height) for x,y,z in self.vertices]
        mesh.from_pydata(vertices, [], self.faces)
        mesh.update()
        ob = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(ob)
        mesh.materials.append(PALM_STANDARD if self.name.endswith("-palm") else STANDARD)
        colors = mesh.color_attributes.new(name="TreePalette", type="FLOAT_COLOR", domain="CORNER")
        for face, index in zip(mesh.polygons, self.face_materials):
            color = self.mats[index].diffuse_color
            for loop in face.loop_indices:
                colors.data[loop].color = color
        mesh.color_attributes.active_color = colors
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.export_scene.gltf(filepath=str(OUT / (self.name+".glb")), export_format="GLB", use_selection=True, export_vertex_color="ACTIVE")
        mesh.calc_loop_triangles()
        width = max(v[0] for v in vertices)-min(v[0] for v in vertices)
        depth = max(v[1] for v in vertices)-min(v[1] for v in vertices)
        print(f"TREE {self.name}: {width:.4f}x1x{depth:.4f}, {len(mesh.loop_triangles)} triangles, {dict(Counter(self.face_materials))}")

def evergreen(name, colors, seed, cedar=False):
    m = Model(name, [BARK, *colors], seed)
    m.tube([(0,0,0),(.009,0,.07),(-.009,-.006,.31),(.006,.004,.61),(.025,-.006,.91)], [.049,.032,.024,.014,.003])
    for i in range(4):
        a = i*tau/4
        m.tube([(.006,0,.045),(.045*cos(a),.045*sin(a),.016),(.079*cos(a),.079*sin(a),.006)],[.018,.012,.002],sides=5)
    # Shade needles close the spaces on the main stem without widening the silhouette.
    # The smaller interior skirt fades toward the new growth at the top.
    outer_recipe = m.rng.getstate()
    for ring in range(5):
        h = .32 + ring*.121
        width = (.120 if cedar else .103) - ring*.014
        m.lobed((.004*cos(ring),.006*sin(ring),h),(width,width*.91,.098),7,ring*GOLDEN_ANGLE)
    m.rng.setstate(outer_recipe)
    # Different species are built from separate branch plans, rather than palette swaps.
    for ring in range(6):
        h = .22 + ring * (.112 if cedar else .117)
        spread = (.274 if cedar else .245) * (1-ring*.139)
        count = (5 if cedar else 6) - ring//3
        for j in range(count):
            a = ring*GOLDEN_ANGLE + tau*j/count + m.rng.uniform(-.15,.15)
            u = Vector((cos(a),sin(a),0)); v = Vector((-sin(a),cos(a),0))
            root = Z*(h+m.rng.uniform(-.018,.018))
            tip = root + u*spread*m.rng.uniform(.84,1.17) + Z*(-.039 if cedar else .022)
            center = root.lerp(tip,.55)
            shoulder = spread*(.28 if cedar else .32)
            if ring<3: m.tube([root,center,tip],[.009,.006,.001],sides=5)
            pts = [root, root.lerp(tip,.27)+v*shoulder, root.lerp(tip,.63)+v*shoulder*.77-Z*.013,
                   tip,root.lerp(tip,.66)-v*shoulder*.73,root.lerp(tip,.25)-v*shoulder,
                   center+Z*(.047 if cedar else .077),center-Z*.031]
            top = [((i+1)%6,i,6) for i in range(6)]
            lower = [(i,(i+1)%6,7) for i in range(6)]
            m.add(pts,top+lower,[2,2,3,3,2,3]+[1]*6)
    m.lobed((.019,0,.879),(.055,.060,.121),7,pi/6)
    m.export()

def maple():
    m = Model("sun-maple", [BIRCH, *MAPLE], 268)
    m.tube([(0,0,0),(-.009,0,.07),(-.025,0,.29),(.017,-.014,.51),(.055,.004,.68)], [.052,.038,.031,.022,.011],sides=8)
    for i in range(5):
        a=i*tau/5
        m.tube([(-.002,0,.065),(.053*cos(a),.053*sin(a),.020),(.087*cos(a),.087*sin(a),.007)],[.020,.016,.003],sides=5)
    for i in range(7):
        a = i*GOLDEN_ANGLE
        d = Vector((cos(a), sin(a), 0))
        base = Vector((-.013,0,.37+i%3*.065))
        elbow = base+d*(.10+i%2*.04)+Z*.13
        tip = elbow+d*.111+Z*(.10 if i%2 else .16)
        m.tube([base,elbow,tip],[.019,.013,.004],sides=6)
        m.lobed(tuple(tip+Z*.031),(.16+i%2*.037,.133+i%3*.021,.129+i%3*.024),8,a)
    m.lobed((.034,.006,.838),(.197,.173,.162),9,.43)
    m.export()

def palm(name, bend, seed):
    m = Model(name, [TROPICAL,*PALM], seed)
    def trunk(t):
        return Vector((bend*t*t, -.038*sin(pi*t), .82*t))
    points = [trunk(t/13) for t in range(14)]
    radii = [(.047-.016*t/13)*(1.055 if t%2 else 1) for t in range(14)]
    m.tube(points,radii,sides=8)
    canopy = trunk(1)
    m.lobed(tuple(canopy),(.056,.052,.075),7,.34)
    for i in range(8):
        a=i*GOLDEN_ANGLE+.50
        u = Vector((cos(a),sin(a),0)); v = Vector((-sin(a),cos(a),0))
        length = m.rng.uniform(.26,.39)
        end = m.rng.uniform(-.16,-.068) if i<5 else m.rng.uniform(.01,.091)
        arch = .088+i%3*.023
        def stalk(t):
            return canopy + u*(length*t) + Z*(arch*sin(pi*t)+end*t*t)
        m.tube([stalk(t/5) for t in range(6)],[.010,.009,.007,.005,.003,.0007],2,4)
        for j in range(7):
            t = .17+j*.111
            at = stalk(t)
            width = .096*sin(pi*t)**.78
            down = .021+.023*t
            for side in [-1,1]:
                lateral = v*side
                point = at+u*(.041+.019*t)+lateral*width-Z*down
                mid = at.lerp(point,.52)
                pts = [at,mid-u*.025,point,mid+u*.021,mid+Z*.012]
                m.add(pts,[(0,1,4),(1,2,4),(2,3,4),(3,0,4)],[1,2,3,2])
    m.export()

evergreen("silver-spruce", PINE, 49)
evergreen("ridge-cedar", CEDAR, 83, cedar=True)
maple()
palm("shore-palm", .03, 16)
palm("bent-palm", .205, 27)

