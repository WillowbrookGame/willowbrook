"""Build Willowbrook's original balloon festival kit in Blender background mode.

All dimensions are in Godot metres. One vertex-colour surface per piece.
Use the small named meshes as reusable stamps, with placements in festival.gd.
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

palette = bpy.data.materials.new("Festival")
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
            paint.data[index].color = color
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(palette)
    print(name, sum(len(f) - 2 for f in faces), "triangles")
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


def basket():
    tube((0, -1.72, 0), (0, -1.33, 0), .25, "994534", 8, .33)
    for y, r in [(-1.66, .28), (-1.40, .35), (-1.32, .37)]:
        tube((0, y, 0), (0, y+.05, 0), r, GOLD, 8)
    for i in range(4):
        a = .25*pi + i*.5*pi
        tube((.30*cos(a), -1.33, .30*sin(a)), (.52*cos(a), -.72, .52*sin(a)), .021, INK, 4)


def kitten():
    # A tabby envelope, with a raised muzzle and ears visible in silhouette.
    basket()
    ginger = "ff9030"
    oval((0, 0, 0), (1.1, 1, 1), ginger, 20, 12)
    for sign in (-1, 1):
        tube((.63*sign, .55, 0), (.87*sign, 1.16, -.03), .43, ginger, 7, .07)
        face([(.37*sign, .76, .34), (.83*sign, 1.07, .10), (.96*sign, .53, .26)], "ef5d69")
        x = .415*sign
        oval((x, .025, .925), (.089, .135, .063), INK, 10, 6)
        oval((x-.018, .081, .987), (.032, .042, .02), "ffffff", 7, 4)
        oval((.626*sign, -.126, .805), (.13, .072, .065), "ff6157")
        oval((.155*sign, -.21, .964), (.242, .185, .113), CREAM, 12, 6)
        for i in range(2):
            tube((.73*sign, -.22-i*.11, .74), (1.16*sign, -.17-i*.23, .69), .021, INK, 5)
        for a, b in [((0, -.18, 1.079), (.064, -.241, 1.084)),
                     ((.064, -.241, 1.084), (.137, -.213, 1.079))]:
            tube((a[0]*sign, *a[1:]), (b[0]*sign, *b[1:]), .017, INK)
    oval((0, -.143, 1.086), (.066, .046, .04), INK)
    for i in [-1, 0, 1]:
        tube((i*.204, .765, .63), (i*.171, .40+.09*abs(i), .916-.06*abs(i)),
             .098, "cb4d22", 7, .046)
    tube((0, -.91, 0), (0, -.783, 0), .51, TEAL, 16, .73)
    star(0, -.88, .695, .196, GOLD)
    finish("Pippin")


def balloon(name, stripes):
    basket()
    profile = [(-1, .29), (-.78, .39), (-.47, .66), (-.13, .87), (.26, .94),
               (.59, .86), (.85, .65), (1.03, .36), (1.08, .03)]
    for i in range(24):
        def seam(j, k):
            y, r = profile[j]
            r *= 1 if k % 2 else .953
            return r*cos(k*tau/24), y, r*sin(k*tau/24)
        for j in range(len(profile)-1):
            color = stripes[(i//2) % len(stripes)] if j > 0 else GOLD
            face([seam(j, i), seam(j+1, i), seam(j+1, i+1), seam(j, i+1)], color)
    finish(name)


kitten()
balloon("Sorbet", [ROSE, CREAM, "ff882e", GOLD])
balloon("SeaGlass", ["02adb8", CREAM, "3db5fa", MINT])
for x, y, w, h in [(-.60, 0, .45, .235), (-.25, .16, .41, .37), (.15, .075, .5, .294),
                   (.57, .01, .41, .194), (-.04, -.075, .77, .165)]:
    oval((x, y, 0), (w, h, w*.67), "fff9f1", 9, 5)
finish("Cloud")

# A field of firs in the gap between the walkable edge and the ridges.
for i in range(16):
    x = (i-7.5)*2.89
    h = rng.uniform(3.4, 7.6)
    z = rng.uniform(-2.7, 2.7)
    tube((x, -.2, z), (x, h*.27, z), .25, "734046", 4)
    for j, color in enumerate(rng.choice([("1a6961", "228676", "53a665"),
                                           ("326967", "298566", "3b9a6a")])):
        tube((x, h*(.1+.23*j), z), (x, h*(.62+.19*j), z),
             h*(.38-.065*j), color, 6, .14)
finish("Forest")

# Existing Town tree anchors keep their solid trunks. Small planting beds
# are soft foliage only, so reaching the path never needs a jump.
def grove(name, leaves):
    tube((0, 0, 0), (0, 3.8, 0), .34, "65383a", 8, .20)
    for i in range(4):
        a = i*1.57 + .4
        x, z = cos(a), sin(a)
        tube((0, 2.38, 0), (x*1.47, 4.1, z*1.47), .16, "834331", 6, .09)
        oval((1.35*x, 4.64 + .27*(i % 3), 1.35*z), (1.81, 1.84, 1.71), leaves[i % 2], 8, 5)
    oval((-.17, 6.18, .12), (2.18, 2.12, 2.14), leaves[2], 9, 6)
    for i in range(17):
        a = i*tau/17
        x, z = 2.62*cos(a), 2.62*sin(a)
        y = 4.83+.60*sin(3*a)
        oval((x, y, z), (.29, .27, .28), leaves[3], 6, 3)
    finish(name)


grove("Peach", ["d64464", "ee617e", "ff8f98", "ffe2c1"])
grove("Pear", ["218452", "5dab39", "9dcb36", "ffbb2d"])


def bed():
    for i in range(6):
        x, z = (i-2.5)*.56, rng.uniform(-.13, .13)
        y = rng.uniform(.16, .32)
        oval((x, y, z), (.65, y+.115, .59), ["147552", "409533", "60ae42"][i % 3], 7, 4)
        for j in range(3):
            a = j*2.09 + i
            px, pz = x+.33*cos(a), z+.33*sin(a)
            py = y*2+.16
            color = [CREAM, "ff4474", "ff8720", GOLD][(i+j) % 4]
            for t in range(5):
                k = t*tau/5
                p = (px+.125*cos(k), py+.042, pz+.125*sin(k))
                q = (px+.125*cos(k+1.1), py+.042, pz+.125*sin(k+1.1))
                tip = (px+.174*cos(k+.55), py+.09, pz+.174*sin(k+.55))
                face([(px, py, pz), q, tip, p], color)
            oval((px, py+.037, pz), (.067, .078, .067), GOLD, 4, 2)
    # A contact shadow tucked into the turf keeps the bank grounded with shadows off.
    for x in [-1.15, 0, 1.15]:
        oval((x, .006, .02), (1.04, .006, .69), "3a813e", 9, 2)
    finish("Blossoms")


bed()


def bunting():
    # The whole street fits under the garland, including the camera arm.
    for sign in [-1, 1]:
        x = sign*6.56
        tube((x, 0, 0), (x, 6.48, 0), .104, TEAL, 8)
        for y in [.12, .43, 4.52, 5.94, 6.36]:
            tube((x, y, 0), (x, y+.12, 0), .163, GOLD, 8)
        tube((x, 0, 0), (x, .49, 0), .28, "214360", 8, .17)
        star(x, 6.81, 0, .52, GOLD)
        for j, color in enumerate([ROSE, GOLD, MINT]):
            a = (x+(j-1)*.5, 3.54 + .63*(j % 2), .16*(j-1))
            tube((x, 2.1, 0), a, .016, CREAM, 4)
            oval(a, (.43, .56, .43), color, 8, 5)
            oval((a[0]-.105, a[1]+.242, a[2]+.354), (.072, .103, .05), CREAM, 6, 4)
            tube((a[0], a[1]-.62, a[2]), (a[0], a[1]-.49, a[2]), .086, color, 5, .032)
    for side in [-1, 1]:
        def point(t):
            return side*t*6.56, 5.50 + .81*t - 3.21*t*(1-t), .01
        for i in range(9):
            a, b = point(i/9), point((i+1)/9)
            tube(a, b, .026, "44344d", 4)
            left, right = point((i+.12)/9), point((i+.88)/9)
            middle = list(point((i+.50)/9))
            middle[1] -= .78 if i % 2 == 0 else .56
            middle[2] += .12
            face([left, middle, right], RAINBOW[(i*3+side) % 8])
            oval(a, (.082, .115, .083), "fff3a8", 5, 3)
    star(0, 5.48, 0, .68, "ffa712")
    for side in [-1, 1]:
        star(0, 5.48, .087*side, .52, "ffdb45")
        for x in [-.117, .117]:
            oval((x, 5.51, .215*side), (.041, .061, .02), INK, 7, 4)
            tube((0, 5.37, .209*side), (x*.6, 5.41, .209*side), .017, INK, 5)
    finish("Garland")


bunting()


def disk(x, z, r, y, color, n=28):
    face([(x+r*cos(i*tau/n), y, z-r*sin(i*tau/n)) for i in range(n)], color)


def sparkle(x, z, r, y, color):
    for i in range(4):
        def p(k, s):
            return (x+s*cos(tau*k/4), y, z-s*sin(tau*k/4))
        face([(x, y, z), p(i, r), p(i+.5, r*.32), p(i+1, r)], color)


def key(i, color):
    # Keep ink rings flush with the street. Resolved keys turn into stars.
    disk(0, 0, 1.19, 0, "324260")
    disk(0, 0, 1.115, .004, CREAM)
    disk(0, 0, 1.02, .008, color)
    for side in [-1, 1]:
        sparkle(side*.735, .16*side, .146, .013, CREAM)
        disk(side*.635, -.26*side, .057, .013, CREAM, 8)
    for dx, dz in [(-.30, .30), (.28, .19)]:
        disk(dx-.056, dz, .191, .014, INK, 16)
        face([(dx-.013, .014, dz), (dx+.134, .014, dz), (dx+.134, .014, dz-.756),
              (dx-.013, .014, dz-.756)], INK)
    face([(-.31, .015, -.27), (.414, .015, -.38), (.414, .015, -.569), (-.31, .015, -.459)], INK)
    finish("Key%d" % i)


for i, color in enumerate(RAINBOW):
    key(i, color)
disk(0, 0, .79, -.005, "344867")
for i in range(10):
    def edge(k):
        r = .78 if k % 2 == 0 else .39
        return (r*sin(k*pi/5), 0, -r*cos(k*pi/5))
    face([(0, .096, 0), edge(i+1), edge(i)], "ffe147" if i % 2 else "ffb22c")
finish("StarStamp")
star(0, 0, 0, .42, GOLD)
for i, color in enumerate(RAINBOW):
    a = tau*i/8
    star(.67*cos(a), .61*sin(a), .05, .125, color)
finish("Burst")
for i, color in enumerate(RAINBOW):
    for j in range(32):
        def arc(k, index):
            r = 1-index*.035
            return r*cos(pi*k/32), r*sin(pi*k/32), 0
        face([arc(j, i), arc(j+1, i), arc(j+1, i+1), arc(j, i+1)], color)
finish("Rainbow")

# Terrazzo dots and little four-point stars lead from one musical key to the next.
for j in range(7):
    for k in [-1, 0, 1]:
        z = -2.35 - 4.7*j + k*.56
        sparkle(.31*cos(j*pi + k*.83), z, .22 if k == 0 else .122, 0, RAINBOW[j+1])
        disk(-.46*cos(j*pi), z, .065, 0, CREAM, 8)
# Two curling lines of confetti and kitten prints, clear of the curbs.
for side in [-1, 1]:
    for j in range(8):
        x = side*(2.04 + .38*sin(j*1.8))
        z = 1.22 - 4.70*j + .38*side
        color = RAINBOW[j]
        disk(x, z, .224, 0, color, 12)
        for k in [-1, 0, 1]:
            disk(x+.246*k, z-.385+.102*abs(k), .096, 0, color, 7)
        for k in range(7):
            px = side*rng.uniform(2.53, 4.29)
            pz = z + rng.uniform(-2.3, 1.36)
            ink = rng.choice([CREAM, color, RAINBOW[(j+2) % 8]])
            if k == 1:
                sparkle(px, pz, .23, 0, ink)
            else:
                a = rng.uniform(0, tau)
                u, v = .125*cos(a), .125*sin(a)
                face([(px+i*u-jj*.38*v, 0, pz+i*v+jj*.38*u)
                      for i, jj in [(-1, -1), (-1, 1), (1, 1), (1, -1)]], ink)
finish("Chalk")

bpy.ops.export_scene.gltf(filepath=str(HERE / "festival.glb"), export_format="GLB",
                          export_yup=True, export_animations=False)
