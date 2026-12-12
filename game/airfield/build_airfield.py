"""Original Willowbrook Air Mail models. Run with Blender in background mode.
Coordinates are Godot metres. Palette and mesh helpers adapted from Town Jubilee.
Single opaque vertex-colour material per model, no textures or animation tracks.
"""
from math import cos, pi, sin, tau
from pathlib import Path
from random import Random

import bpy
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
rng = Random(826)
HERE = Path(__file__).resolve().parent
CREAM, GOLD, INK, ROSE = "fff2c8", "ffb51c", "31233f", "f04457"
TEAL, MINT = "087779", "36d5ba"
RAINBOW = [ROSE, "ff802e", GOLD, "75cc3d", "13c6ba", "419cfb", "9156e8", "fb67ab"]

palette = bpy.data.materials.new("Airmail")
palette.use_nodes = True
nodes = palette.node_tree.nodes
shader = nodes.get("Principled BSDF")
vertex = nodes.new("ShaderNodeVertexColor")
vertex.layer_name = "Paint"
palette.node_tree.links.new(vertex.outputs["Color"], shader.inputs["Base Color"])
shader.inputs["Roughness"].default_value = .95
verts, faces, colors = [], [], []


def face(points, color):
    faces.append(tuple(range(len(verts), len(verts) + len(points))))
    verts.extend((x, -z, y) for x, y, z in points)
    colors.append(tuple(v / 255 for v in bytes.fromhex(color)) + (1.,))


def finish(name):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    paint = mesh.color_attributes.new(name="Paint", type="BYTE_COLOR", domain="CORNER")
    mesh.color_attributes.active_color = paint
    for polygon, color in zip(mesh.polygons, colors):
        for index in polygon.loop_indices:
            paint.data[index].color_srgb = color
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(palette)
    print(name, sum(len(f) - 2 for f in faces), "triangles")
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(HERE / (name + ".glb")), use_selection=True,
                              export_format="GLB", export_yup=True, export_animations=False)
    verts.clear()
    faces.clear()
    colors.clear()


def tube(a, b, r, color, n=6, end=None):
    axis = (Vector(b) - Vector(a)).normalized()
    u = axis.orthogonal().normalized()
    v = axis.cross(u)
    offsets = [u * cos(tau*i/n) + v * sin(tau*i/n) for i in range(n)]
    lo = [Vector(a) + p*r for p in offsets]
    hi = [Vector(b) + p*(r if end is None else end) for p in offsets]
    face(lo[::-1], color)
    face(hi, color)
    for i in range(n):
        face([lo[i-1], lo[i], hi[i], hi[i-1]], color)


def oval(at, size, color, n=8, rings=5):
    x, y, z = at
    w, h, d = size
    for j in range(rings):
        def point(k, i):
            a = pi*(k/rings - .5)
            b = tau*(i + .25*(k % 2))/n
            return x+w*cos(a)*cos(b), y+h*sin(a), z+d*cos(a)*sin(b)
        for i in range(n):
            a, b = point(j, i), point(j, i+1)
            c, e = point(j+1, i), point(j+1, i+1)
            if j:
                face([a, c, b], color)
            if j+1 < rings:
                face([c, e, b], color)


def star(x, y, z, r, color):
    edge = []
    for i in range(10):
        s = r if i % 2 == 0 else r*.51
        edge.append((x + s*sin(i*pi/5), y + s*cos(i*pi/5), z))
    for i in range(10):
        face([edge[i], edge[i-1], (x, y, z+.25*r)], color)
        face([edge[i-1], edge[i], (x, y, z-.25*r)], color)




WHITE, NAVY, SKY, RED, YELLOW = "fff9e9", "153453", "48ceec", "ec3641", "ffd233"
SEA, WOOD, TAN, JADE = "187b9e", "975332", "e89f54", "39b784"


def box(x, y, z, w, h, d, color, roll=0, pitch=0):
    def corner(i, j, k):
        a, b, c = i*w/2, j*h/2, k*d/2
        b, c = b*cos(pitch)-c*sin(pitch), b*sin(pitch)+c*cos(pitch)
        return x+a*cos(roll)-b*sin(roll), y+a*sin(roll)+b*cos(roll), z+c

    p = [corner(i, j, k) for k in (-1, 1) for j in (-1, 1) for i in (-1, 1)]
    for ids in [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4),
                (1, 3, 7, 5), (3, 2, 6, 7), (2, 0, 4, 6)]:
        face([p[i] for i in ids], color)


def mast(x, y, z, r, height, color, end=None, n=10):
    tube((x, y, z), (x, y+height, z), r, color, n, end)


def letter(x, y, z, w):
    box(x, y, z, w, w*.65, .09, WHITE)
    for s in [-1, 1]:
        box(x+s*.236*w, y+.122*w, z+.05, w*.54, w*.043, .025, SEA, s*.58)
    box(x+w*.31, y+w*.17, z+.07, w*.14, w*.16, .02, RED)
    tube((x, y-.025*w, z), (x, y-.025*w, z+.09), w*.09, GOLD, 8)


def plane(body, accent):
    # A tapered monocoque with a pinstripe, ribbed cowl and bubble windscreen.
    for z, z2, r, r2, ink in [
            (-2.76, -2.42, .09, .21, accent), (-2.42, -2.24, .21, .24, WHITE),
            (-2.24, -1.85, .24, .31, body), (-1.85, -.35, .31, .61, body),
            (-.35, .94, .61, .64, body), (.94, 1.04, .64, .65, WHITE),
            (1.04, 1.47, .68, .69, accent), (1.47, 1.62, .69, .57, WHITE),
            (1.62, 1.7, .54, .52, NAVY), (1.7, 1.92, .3, .08, body)]:
        tube((0, 1.22, z), (0, 1.22, z2), r, ink, 16, r2)
    oval((0, 1.68, -.06), (.505, .59, .77), NAVY, 14, 8)
    oval((0, 1.72, -.02), (.485, .55, .735), SKY, 14, 8)
    oval((0, 1.705, -.61), (.438, .515, .39), body, 12, 7)
    # Tail fin, rudder, horizontal stabilizers and wingtip marker lights.
    oval((0, 1.64, -2.25), (.091, .83, .43), body, 12, 7)
    box(0, 2.02, -2.29, .19, .12, .735, WHITE)
    box(0, 2.18, -2.29, .156, .16, .59, accent)
    for s in [-1, 1]:
        tube((s*.05, 1.25, -2.22), (s*1.21, 1.28, -2.32), .11, accent, 8, .075)
        oval((s*.61, 1.28, -2.22), (.83, .09, .41), accent)
        tube((s*.27, 1.25, -2.1), (s*.625, 1.29, -.32), .041, WHITE, 5, .076)
        # Each airfoil station has a rounded leading edge and a thin trailing edge.
        stations = [(.23, .83, 1.52), (2.46, .98, 1.32), (2.67, 1., 1.27),
                    (2.94, 1.03, 1.2), (3.11, 1.05, 1.16), (3.36, 1.08, .92), (3.48, 1.1, .47)]
        def rib(point):
            x, y, chord = point
            return [(s*x, y+b, .27-.035*x+chord*a) for a, b in
                    [(-.5, 0), (-.44, .06), (.21, .14), (.445, .088), (.5, .012), (.43, -.065), (-.28, -.064)]]
        for k, paint in enumerate([body, WHITE, accent, WHITE, body, body]):
            a, b = rib(stations[k]), rib(stations[k+1])
            for i in range(7):
                quad = [a[i-1], b[i-1], b[i], a[i]]
                face(quad[::s], paint)
        face(rib(stations[-1])[::s], body)
        oval((s*3.46, 1.11, .1), (.07, .075, .19), RED if s < 0 else MINT, 6, 4)
        # Roundels and swept undercarriage
        mast(s*1.86, 1.02, .38, .36, .05, WHITE, n=14)
        mast(s*1.86, 1.07, .38, .267, .017, accent, n=14)
        mast(s*1.86, 1.087, .38, .139, .012, body)
        tube((s*.27, .93, -.07), (s*.82, .3, .77), .075, NAVY)
        tube((s*.4, .98, .86), (s*.82, .3, .77), .073, NAVY)
        tube((s*.7, .28, .77), (s*.93, .28, .77), .28, INK, 12)
        tube((s*.93, .28, .77), (s*.97, .28, .77), .145, WHITE, 10)
        tube((s*.97, .28, .77), (s, .28, .77), .08, body)
        tube((s*.52, 1.24, 1.19), (s*.67, 1.24, 1.19), .09, NAVY)
    tube((0, 1.09, -1.98), (0, .16, -2.33), .045, NAVY)
    tube((-.064, .14, -2.33), (.064, .14, -2.33), .14, INK, 9)


for n, paint in enumerate([(RED, YELLOW), ("00a59d", "ff9144"), ("8652d9", "ff69a7")]):
    plane(*paint)
    finish("courier_%d" % n)
for s in [-1, 1]:
    tube((0, 0, 0), (0, s*.91, 0), .08, NAVY, 7, .103)
    tube((0, s*.91, 0), (0, s*1.06, 0), .102, GOLD, 7, .072)
finish("propeller")

# The matching Town stop and terminal gate.
box(0, .026, 1.41, 6.1, .05, 4.2, "ffda9b")
for s in [-1, 1]:
    box(s*2.55, 1.85, 0, .26, 3.7, .29, SEA)
    for i in range(5):
        box(s*2.55, .3+i*.51, 0, .285, .25, .313, WHITE)
    box(s*2.55, .25, 0, .55, .5, .58, NAVY)
    oval((s*2.55, 3.76, 0), (.21, .26, .21), GOLD)
    for j in range(4):
        box(s*(1.45+j*.29), .061, 3., .16, .03, .66, WHITE)
box(0, 3.2, 0, 5.65, 1.12, .41, GOLD)
box(0, 3.2, 0, 5.45, .96, .45, NAVY)
for s in [-1, 1]:
    for i in range(3):
        box(2.21*s, 3.05+i*.15, .245, .32+i*.12, .084, .05, GOLD)
for i in range(13):
    shade = RED if i % 2 == 0 else CREAM
    box((i-6)*.443, 3.77, .07, .445, .122, 1.16, shade, pitch=.17)
    box((i-6)*.443, 3.61, .63, .445, .175, .105, shade)
# Postbox and brass handle
box(-2.15, .92, .64, .69, 1.66, .63, RED)
box(-2.15, .23, .64, .79, .36, .73, NAVY)
box(-2.15, 1.79, .64, .8, .15, .74, RED)
box(-2.15, 1.53, .96, .485, .12, .05, NAVY)
letter(-2.15, 1, .975, .47)
for s in [-1, 1]:
    box(0, .084, 2+s*.39, .16, .03, 1.27, WHITE, pitch=0)
box(0, .085, 1.88, 1.39, .03, .27, WHITE)
box(0, .085, 2.78, .65, .03, .18, WHITE)
finish("airmail_gate")

# Hangar with a barrel roof, clerestory windows and chequered trim
box(0, 1.95, 0, 12, 3.9, 7.5, "6ccddd")
box(0, 1.79, 3.8, 11.9, 3.64, .13, NAVY)
for i in range(11):
    x = (i-5)*1.055
    box(x, 1.77, 3.9, .99, 3.36, .16, SEA)
    box(x, 2.48, 4, .795, .72, .07, SKY)
    box(x, .34, 4, 1.054, .32, .08, WHITE)
for i in range(14):
    a, b = pi*i/14, pi*(i+1)/14
    x, y = 6.34*cos(a), 3.72+2.56*sin(a)
    x2, y2 = 6.34*cos(b), 3.72+2.56*sin(b)
    face([(x, y, 4.24), (x2, y2, 4.24), (x2, y2, -4.1), (x, y, -4.1)], RED if i % 2 else "ff6441")
    tube((x, y, 4.25), (x2, y2, 4.25), .16, WHITE)
    for s in [-1, 1]:
        face([(0, 3.7, 4.1*s), (x, y, 4.1*s), (x2, y2, 4.1*s)][::s], CREAM)
for i in range(24):
    for j in range(2):
        box((i-11.5)*.5, 3.61+.25*j, 4.18, .501, .25, .15, RED if (i+j) % 2 else WHITE)
box(0, 4.83, 4.19, 6.9, 1.17, .2, NAVY)
for s in [-1, 1]:
    star(s*2.95, 4.83, 4.32, .33, GOLD)
    box(s*5.89, 1.78, 4, .32, 3.56, .33, WHITE)
    box(s*5.23, .54, 4.59, .93, 1.08, .84, WOOD)
    box(s*5.23, 1.07, 4.59, 1.1, .17, 1, TAN)
    mast(s*5.23, 1.14, 4.59, .39, .24, JADE)
    for j in [-1, 0, 1]:
        oval((s*5.23+j*.24, 1.45, 4.59), (.14, .21, .18), [GOLD, ROSE, RED][j])
finish("hangar")

for i in range(6):
    mast(0, i*1.45, 0, 2.6-i*.11, 1.45, WHITE if i % 2 else RED, 2.49-i*.11, 12)
mast(0, 8.7, 0, 2.16, 1, NAVY, 3.69, 12)
mast(0, 9.7, 0, 3.71, .26, YELLOW, n=12)
mast(0, 9.96, 0, 2.74, 1.9, SEA, 3.12, 12)
for i in range(12):
    u, v = cos(tau*i/12), sin(tau*i/12)
    tube((2.77*u, 9.94, 2.77*v), (3.15*u, 11.87, 3.15*v), .096, WHITE)
    tube((3.56*u, 9.95, 3.56*v), (3.56*u, 10.54, 3.56*v), .04, NAVY)
    tube((3.56*u, 10.54, 3.56*v), (3.56*cos(tau*(i+1)/12), 10.54, 3.56*sin(tau*(i+1)/12)), .04, NAVY)
mast(0, 11.82, 0, 3.68, .32, WHITE, n=12)
mast(0, 12.14, 0, 3.74, 1.12, RED, 1, 12)
mast(0, 13.26, 0, .79, .67, YELLOW)
mast(0, 13.93, 0, .86, .24, NAVY)
mast(0, 14.17, 0, .085, 1.65, NAVY)
box(0, 1.4, 2.45, 1.56, 2.8, .34, NAVY)
box(0, 1.37, 2.66, 1.26, 2.63, .13, SEA)
box(0, 1.91, 2.73, .93, .83, .05, SKY)
box(.47, 1.2, 2.79, .14, .15, .09, GOLD)
finish("tower")


# Grass strip with alternating mowing lines, aiming bars and inset lights.
for i in range(20):
    box(0, .012, (i-9.5)*4.4, 10, .02, 4.4, "8bce5f" if i % 2 else "87c354")
    if 2 <= i <= 17:
        box(0, .036, (i-9.5)*4.4, .26, .02, 2.45, WHITE)
    for s in [-1, 1]:
        box(s*4.68, .039, (i-9.5)*4.4, .155, .025, 4.4, WHITE)
        mast(s*5.05, 0, (i-9.5)*4.4, .18, .16, NAVY, n=6)
        mast(s*5.05, .16, (i-9.5)*4.4, .14, .16, YELLOW, n=6)
for s in [-1, 1]:
    for i in range(10):
        box((i-4.5)*.85, .032, s*40, .49, .02, 4, WHITE)
    for x in [-3, 3]:
        box(x, .032, s*31, .97, .02, 4.72, WHITE)
finish("strip")

for i in range(6):
    tube((.55*i, 0, 0), (.55*i+.55, 0, 0), .53-.055*i,
         RED if i % 2 == 0 else WHITE, 10, .475-.055*i)
finish("sock")
mast(0, 0, 0, .081, 5.9, WHITE)
mast(0, 0, 0, .215, .62, RED)
mast(0, 5.83, 0, .15, .21, GOLD)
finish("pole")
for s, ink in enumerate([RED, MINT, "9954de"]):
    x = (s-1)*1.05
    mast(x, .26, 0, .433, .76, ink)
    mast(x, .97, 0, .451, .13, WHITE)
    mast(x, 1.10, 0, .39, .032, ink)
    box(x, .71, .402, .47, .32, .047, CREAM)
    tube((x, 1, 0), (x+.2, 1.72, 0), .064, WOOD)
    tube((x+.2, 1.72, 0), (x+.23, 1.84, 0), .135, WHITE)
    tube((x+.23, 1.84, 0), (x+.31, 2.1, 0), .114, ink, 6, .042)
box(0, .19, 0, 3.46, .37, 1.15, WOOD)
finish("paints")

for i in range(30):
    a, b = tau*i/30, tau*(i+1)/30
    tube((5.7*cos(a), 5.7*sin(a), 0), (5.7*cos(b), 5.7*sin(b), 0), .24,
         WHITE if i % 5 == 0 else YELLOW, 5)
    if i % 5 == 0:
        star(5.7*cos(a), 5.7*sin(a), 0, .9, YELLOW)
star(0, 0, 0, 1.14, YELLOW)
finish("halo")
letter(0, 0, 0, 1.18)
finish("mail")
for i in range(10):
    a, b = tau*i/10, tau*(i+1)/10
    face([(1.63*cos(a), 2.68, 1.63*sin(a)), (0, 3.72, 0),
          (1.63*cos(b), 2.68, 1.63*sin(b))], CREAM if i % 2 else RED)
    tube((1.63*cos(a), 2.68, 1.63*sin(a)), (0, 0, 0), .026, WHITE, 4)
box(0, 0, 0, 1.43, 1.01, 1.18, TAN)
box(0, 0, 0, 1.46, .19, 1.21, RED)
box(0, 0, 0, .2, 1.045, 1.24, RED)
letter(0, 0, .629, .87)
finish("parcel")

# The three outposts have different skylines, roofs and little gardens.
for i in range(5):
    mast(0, i*2, 0, 2.22-i*.19, 2, RED if i % 2 else WHITE, 2.03-i*.19)
mast(0, 10, 0, 1.26, .72, NAVY, 2.15)
mast(0, 10.72, 0, 2.16, .32, WHITE)
mast(0, 11.04, 0, 1.45, 1.83, YELLOW)
for i in range(8):
    mast(1.4*cos(i*pi/4), 11, 1.4*sin(i*pi/4), .1, 1.9, NAVY)
mast(0, 12.87, 0, 2.12, 1.24, RED, .28)
mast(0, 14.11, 0, .1, 1.26, NAVY)
box(0, 1.15, 2.08, 1.35, 2.3, .29, NAVY)
for i in range(3):
    tube((0, 4.9+i*2, 1.58-.19*i), (0, 4.9+i*2, 1.94-.19*i), .32, NAVY)
finish("light")
mast(0, 0, 0, 3, 8, "ffce71", 1.76)
mast(0, 8, 0, 2.67, 2.8, RED, .3)
box(0, 1.35, 2.81, 1.8, 2.7, .4, WOOD)
box(0, 4.27, 0, 5.22, .37, 5.22, WOOD)
finish("mill")
for i in range(4):
    a = i*pi/2
    box(-2.4*sin(a), 2.4*cos(a), 0, .18, 4.8, .23, WOOD, a)
    box(-3.49*sin(a), 3.49*cos(a), 0, 1.07, 3.38, .19, WHITE, a)
    box(-4.82*sin(a), 4.82*cos(a), 0, 1.09, .48, .21, RED, a)
tube((0, 0, -.31), (0, 0, .33), .58, GOLD)
finish("blades")

box(0, 2.26, 0, 6, 4.52, 5, WOOD)
for s in [-1, 1]:
    box(1.78*s, 4.69, 0, 5.25, .64, 6.65, RED, -s*.775)
    box(1.78*s, 5.14, 0, 5.48, .52, 6.91, WHITE, -s*.775)
    box(s*1.89, 2.06, 2.55, 1.2, 1.37, .21, YELLOW)
    box(s*1.89, 2.06, 2.7, .11, 1.42, .14, WOOD)
    box(s*1.89, 2.06, 2.7, 1.23, .11, .14, WOOD)
box(0, 1.5, 2.54, 1.36, 3, .21, RED)
face([(-3, 4, 2.5), (3, 4, 2.5), (0, 6.7, 2.5)], WOOD)
box(-1.8, 5.9, -.84, 1, 3.5, 1, NAVY)
# Snow pal
for y, r in [(1.29, 1.35), (2.95, .94)]:
    oval((4.25, y, 3), (r, r, r), WHITE, 10, 6)
mast(4.25, 3.69, 3, 1.12, .22, NAVY)
mast(4.25, 3.91, 3, .74, .91, NAVY)
mast(4.25, 3.92, 3, .75, .26, RED)
for s in [-1, 1]:
    oval((4.25+s*.36, 3.15, 3.83), (.121, .13, .109), INK, 6, 4)
tube((4.25, 2.89, 3.8), (4.25, 2.89, 4.67), .16, "ff821a", 6, .02)
finish("lodge")

for i, leaf in enumerate(["409f61", "fe8eaf", "eefaff"]):
    mast(0, 0, 0, .22, 1.8, WOOD, n=6)
    if i == 1:
        oval((0, 2.7, 0), (1.76, 1.78, 1.76), leaf, 7, 5)
        oval((1, 2.17, .36), (1, 1, 1), "ffbbba", 7, 4)
    else:
        for j in range(3):
            mast(0, .8+j*1.12, 0, 1.67-.31*j, 2.32,
                 "278373" if not j else leaf, .08, 7)
    finish(["fir", "cherry", "spruce"][i])


for x, y, z, w in [(0, 0, 0, 3.3), (-3, -.85, 0, 2.5), (2.7, -.54, 0, 2), (4.5, -1, 0, 1.37)]:
    oval((x, y, z), (w, .81*w, w), WHITE, 9, 5)
finish("cloud")
for n, color in enumerate(["70c064", "95d865", "edf7ff"]):
    # Shared concentric beach and foam borders on the islands.
    for y, r, h, c, top in [(-3.1, 1.1, .26, "abf6ee", 1.09),
                             (-2.85, 1.076, 1.31, "ffdf95", 1.012),
                             (-1.54, 1.009, 1.54, color, .961)]:
        mast(0, y, 0, r, h, c, top, 24)
    finish("isle_%d" % n)
for i in range(6):
    for j in range(21):
        a, b = pi*j/21, pi*(j+1)/21
        def arc(t, u):
            r = 22-u*1.13
            return r*cos(t), r*sin(t), 0
        face([arc(a, i), arc(b, i), arc(b, i+1), arc(a, i+1)], RAINBOW[i])
finish("rainbow")
for i in range(12):
    a, b = tau*i/12, tau*(i+1)/12
    for (y, r), (h, q) in zip([(-5, 1.5), (-1, 4), (1, 4.2), (3, 3.44)], [(-1, 4), (1, 4.2), (3, 3.44), (4.3, .05)]):
        face([(r*cos(a), y, r*sin(a)), (q*cos(a), h, q*sin(a)),
              (q*cos(b), h, q*sin(b)), (r*cos(b), y, r*sin(b))],
             [RED, GOLD, WHITE, SEA][i % 4])
    if i % 3 == 0:
        tube((1.5*cos(a), -5, 1.5*sin(a)), (.86*cos(a), -6.3, .86*sin(a)), .049, INK, 4)
mast(0, -7.64, 0, .86, 1.38, WOOD, n=8)
mast(0, -6.39, 0, .92, .23, TAN, n=8)
finish("balloon")
for i in range(5):
    x, z, h = rng.uniform(-.8, .8), rng.uniform(-.5, .5), rng.uniform(.15, .44)
    mast(x, 0, z, .039, h, JADE, n=3)
    mast(x, h, z, .07, .1, [GOLD, WHITE, ROSE][i % 3], .168, 5)
finish("daisies")
mast(0, 0, 0, .77, .51, RED, 1.29, 8)
mast(0, .51, 0, 1.32, .24, WHITE, n=8)
mast(0, .7, 0, .063, 4.47, WOOD)
for s in [-1, 1]:
    face([(.07*s, 1.1, 0), (1.78*s, 1.13, 0), (.07*s, 5 if s > 0 else 4, 0)], WHITE if s > 0 else YELLOW)
finish("sail")
# One batch for all the ripples. Leave a straight horizon beyond them.
for i in range(1040):
    x, z = rng.uniform(-212, 212), rng.uniform(-212, 212)
    w, h = rng.uniform(.25, 2.2), rng.uniform(.07, .38)
    face([(x-w, 0, z), (x, 0, z+h), (x+w, 0, z), (x-.2, 0, z-h)], rng.choice(["42baba", "36a4c8", "b8f4e8"]))
finish("ripples")
for s in [-1, 1]:
    box(1.65*s, .65, 0, .16, 1.3, .16, CREAM)
    mast(s*1.65, 1.3, 0, .13, .22, RED, .04, 4)
for y in [.42, .97]:
    box(0, y, 0, 3.44, .13, .105, WHITE)
finish("fence")


# A little ground crew native to each island. The camera sees them wave
# beside the parcel after touchdown.
def eyes(width, height, z):
    for s in [-1, 1]:
        oval((width*s, height, z), (.122, .169, .095), INK, 8, 5)
        oval((width*s+.027, height+.055, z+.074), (.043, .058, .03), WHITE, 6, 4)


for s in [-1, 1]:
    oval((s*.37, .15, .17), (.32, .152, .41), GOLD)
    oval((s*.74, 1.04, .04), (.35, .59, .42), NAVY)
oval((0, 1, 0), (.85, .98, .75), NAVY, 12, 7)
oval((0, 1.01, .36), (.65, .86, .5), WHITE, 10, 7)
oval((0, 2.09, 0), (1, .96, .92), NAVY, 12, 8)
for s in [-1, 1]:
    oval((s*.31, 2.09, .57), (.52, .68, .43), WHITE, 10, 6)
eyes(.38, 2.22, .986)
oval((0, 1.92, 1), (.31, .18, .21), GOLD)
mast(0, 2.82, 0, .86, .21, WHITE)
mast(0, 3.03, 0, .86, .21, SEA, .76)
oval((0, 2.89, .66), (.76, .085, .66), NAVY)
star(0, 3.11, .853, .17, GOLD)
mast(0, 1.36, 0, 1, .3, RED)
box(.56, 1.17, .84, .31, .74, .12, RED, .18)
box(.6, .91, .91, .31, .113, .06, WHITE, .18)
finish("skipper")

for s in [-1, 1]:
    oval((s*.88, 1.93, -.4), (.77, 1.06, .22), "afe9ff", 9, 6)
    tube((s*.29, 2.17, 0), (s*.55, 2.94, .1), .046, NAVY)
    oval((s*.55, 2.94, .1), (.13, .13, .13), INK)
oval((0, 1.39, 0), (1.04, 1.07, 1.11), YELLOW, 12, 7)
for i in range(2):
    tube((0, 1.39, -.61+i*.63), (0, 1.39, -.4+i*.63), 1.05 if i else .91, INK, 12, 1.05)
eyes(.39, 1.53, 1.01)
for s in [-1, 1]:
    oval((.58*s, 1.27, .91), (.159, .09, .083), ROSE)
    tube((0, 1.11, 1.08), (.18*s, 1.22, 1.08), .04, NAVY)
finish("bumble")

# Snowman's winter post.
for y, r in [(1, 1), (2.24, .76)]:
    oval((0, y, 0), (r, r, r), WHITE, 12, 7)
mast(0, 2.75, 0, .84, .18, RED)
oval((0, 2.86, 0), (.68, .51, .68), RED)
oval((0, 3.37, 0), (.18, .18, .18), WHITE)
eyes(.31, 2.39, .69)
tube((0, 2.18, .69), (0, 2.18, 1.42), .148, "ff8b2a", 7, .02)
for s in [-1, 1]:
    tube((s*.68, 1.28, 0), (s*1.36, 2, .28), .083, WOOD)
    oval((s*1.35, 2, .28), (.29, .39, .28), RED)
    oval((s*1.12, 1.97, .47), (.14, .18, .15), RED)
    mast(s*1.33, 1.69, .28, .256, .13, GOLD)
mast(0, 1.68, 0, .91, .26, SEA)
for y in [.81, 1.21]:
    oval((0, y, .97), (.092, .092, .092), NAVY)
finish("mittens")

# Sunburst landing targets and decorative rock skirts around the coast.
mast(0, .025, 0, 3.76, .035, RED, n=32)
mast(0, .061, 0, 3.17, .035, WHITE, n=32)
mast(0, .097, 0, 2.62, .026, GOLD, n=32)
for s in [-1, 1]:
    box(s*3.76, .184, 0, 1.13, .15, .28, RED)
    box(0, .184, s*3.76, .28, .15, 1.13, RED)
finish("bullseye")
for j in range(7):
    x, z = rng.uniform(-4, 4), rng.uniform(-4, 4)
    oval((x, -.64, z), (rng.uniform(1.8, 4), rng.uniform(1.9, 4.9), 2.7),
         rng.choice(["69909d","8194a6","aab6b9"]), 6, 4)
finish("rocks")
for j in range(8):
    x, z = rng.uniform(-22,22),rng.uniform(-16,16)
    r, h = rng.uniform(5,15),rng.uniform(7,27)
    mast(x, 0, z, r, h*.73, rng.choice(["277796","328797","338996"]), r*.36, 6)
    mast(x, h*.73, z, r*.36, h*.27, "c3ecfa", .8, 6)
finish("peaks")
