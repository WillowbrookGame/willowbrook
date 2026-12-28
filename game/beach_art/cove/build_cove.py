"""Bake the cove in Godot coordinates with Blender 5.x -b -P build_cove.py.
All dressing is static. One vertex-colour surface per view sector, plus shade.
"""
import bpy
from math import cos, sin, pi, tau, sqrt
from pathlib import Path
from random import Random

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
rng = Random(1947)
pick, rand = rng.choice, rng.uniform
parts = {}
sector = 'Strand'
cream, coral, gold, mint, ink = 'fff0c5', 'ff6249', 'ffbd36', '37c5ac', '225368'


def tint(color, gain=1, alpha=1):
    def linear(i):
        v = int(color[i:i+2], 16)/255
        return min(1, ((v+.055)/1.055)**2.4 * gain)
    return (linear(0), linear(2), linear(4), alpha)


def face(points, color, gain=1, batch=None):
    verts, faces, colors = parts.setdefault(batch or sector, ([], [], []))
    faces.append(list(range(len(verts), len(verts)+len(points))))
    verts.extend((x, -z, y) for x, y, z in points)
    colors.extend([tint(color, gain)]*len(points) if isinstance(color, str) else color)


def oval(x, y, z, w, d, n=8):
    return [(x+w*cos(i*tau/n), y, z+d*sin(i*tau/n)) for i in range(n)]


def shadow(x, z, w, d, alpha=.32, y=.014):
    # Fade at the edges of each baked contact patch.
    edge = oval(x, y, z, w, d, 7)
    core = oval(x, y, z, .68*w, .68*d, 7)
    dark = tint('572f46', alpha=alpha)
    clear = tint('572f46', alpha=0)
    face(core, [dark]*len(core), batch='Shade')
    for i in range(7):
        face([core[i-1], edge[i-1], edge[i], core[i]], [dark, clear, clear, dark], batch='Shade')


def bands(rows, colors, contrast=.25):
    for a, b, col in zip(rows, rows[1:], colors):
        for i in range(len(a)):
            f = 1-contrast*(.5+.5*cos(tau*(i-.5)/len(a)+.6))
            face([a[i-1], b[i-1], b[i], a[i]], col, f)


def post(x, z, y, h, r, color, top=1, n=6):
    a, b = oval(x, y, z, r, r, n), oval(x, y+h, z, r*top, r*top, n)
    bands([a, b], [color], .38)
    face(b[::-1], color)


def mound(x, y, z, w, h, d, color, n=7, shift=0):
    a = oval(x, y, z, w, d, n)
    b = oval(x+shift, y+h*.72, z, w*.72, d*.68, n)
    bands([a, b], [color], .34)
    for i in range(n):
        face([b[i-1], (x+shift, y+h, z), b[i]], color, rand(.96, 1.12))


def fan(x, y, z, scale, angle, reach, lift, bend, width, color, palm=False):
    u, v = cos(angle), sin(angle)
    def p(t, side=0):
        a = reach*t*scale
        b = side*scale
        return (x+a*u-b*v, y+scale*(lift*t-bend*t*t-abs(side)*.55), z+a*v+b*u)
    # Raised spine and dropped tips give leaves a folded silhouette.
    for side in (-1, 1):
        gain = .70 if side < 0 else 1
        if palm:
            for i, w in enumerate([.6, 1, .66]):
                t = i/3
                tail = .43 if i != 2 else .3
                face([p(t), p(t+1/3), p(t+tail, side*w*width),
                      p(t+.085, side*w*.85*width)], color, gain*(.77+.09*i))
        else:
            face([p(0), p(.55), p(.46, side*width)], color, gain*.77)
            face([p(.55), p(1), p(.46, side*width)], color, gain)


def bush(x, z, s, bloom=True):
    shadow(x, z, s, s*.76, .33)
    for j in range(10):
        a = j*2.4
        fan(x, 0, z, s, a, rand(.52, 1), rand(1.05, 1.7), .91, .19,
            pick(['147869','23966b','70bd43','afd84b','48ab52']))
    if bloom:
        petal = pick(['ff6360','ff8454','ffe571','fff3c6'])
        for j in range(3):
            a = j*2.4
            u, v = x+s*.39*cos(a), z+s*.39*sin(a)
            h = s*rand(.44,.72)
            for k in range(5):
                b = k*tau/5
                r = .145*s
                face([(u,h,v),(u+r*cos(b-.75),h+r*.55,v+r*sin(b-.75)),
                      (u+1.24*r*cos(b),h+r*.7,v+1.24*r*sin(b)),
                      (u+r*cos(b+.75),h+r*.55,v+r*sin(b+.75))], petal)
            face(oval(u,h+.066*s,v,.058*s,.058*s,5),gold)


def palm(x, z, h, lean, dz=0, beach=True):
    rings = []
    count = 7 if beach else 3
    for i in range(count+1):
        t = i/count
        r = h*(.036-t*.018)
        rings.append(oval(x+lean*t*(2-t),h*t,z+dz*t,r,r,6))
    bands(rings, ['885744','b97b45','ae7441','bb854d']*2, .42)
    x1, z1 = x+lean, z+dz
    for i in range(11 if beach else 7):
        fan(x1, h, z1, h/6, i*2.4, rand(2.2,3.4), rand(1,2.2) if i%2 else 3.6,
            rand(2.4,3.3), .61, pick(['248c63','46ab50','9fcd3c','7ac543','45b757']), beach)
    if beach:
        shadow(x,z,.85,.68)
        shadow(x1+h*.24,z1-h*.18,h*.5,h*.37,.18)
        for k in range(3):
            mound(x1+.21*cos(k*2),h-.44,z1+.21*sin(k*2),.22,.46,.22,'bf7935',5)
        bush(x,z,1.16)
        bush(x-.72,z+.31,.73,False)


def rope(x1, x2, z, h, sag, count):
    def at(t, y=0):
        return (x1+(x2-x1)*t, h-4*sag*t*(1-t)+y, z)
    for i in range(count):
        a, b = i/count, (i+1)/count
        face([at(a),at(b),at(b,.035),at(a,.035)],ink)
        face([at(a+.035/count),at(b-.035/count),at((a+b)/2+.012,-.52)],
             [coral,gold,cream,mint,'f35067'][i%5])


# Dense growth at the edges frames clear paths from the ferry to the activities.
for x,z,h,dx,dz in [(-5.4,29,6.6,-1.65,-.3),(6.7,28,7.3,2,-.9),
                    (-7.7,14.2,6.5,1.75,.5),(9.3,13.7,7.8,-2.4,.3),
                    (11.4,13,4.6,1.15,-.1),(-11.7,7.2,5.1,-1.1,-.6),
                    (19,6.6,6.2,-1.8,-.5),(-31.6,7.4,6.6,-1.4,1),
                    (-35,25,5.2,-1,1),(-11.5,35,5.5,1.6,-.1),
                    (18,29,6,-2,-1),(36,16,5,2,0)]:
    palm(x,z,h,dx,dz)
for x,z,s in [(-4.1,31.8,.96),(4.1,31.3,1),(-3.9,27.8,.75),(4,26,.8),
              (-5.9,24.3,.9),(5.94,24,.96),(-4,16.4,.87),(4,16.4,.9),
              (-6.7,14.8,.73),(8,14,.84),(-3.2,6,.67),(5.4,8.6,.8),
              (-4.7,2.2,.76),(4.7,2,.7),(-20,12,.84),(-29.2,12,.83),
              (-13.4,16.7,.7),(13,23.4,.8),(21,16.4,1),(28,23.4,.85),
              (-13.3,30,1.1),(-24.5,30,1.3),(-25.5,31,.8),(-38,11,.93),
              (21.3,12,.9),(27.6,12,.79),(35.5,14,.86),(-39,28,1.2),
              (-47,18,1.2),(43,25,1.2),(48,19,1.1),(40,36,1.25)]:
    bush(x,z,s)
for x in (-52,-15,14,43):
    shadow(x+.36,4.68,2.05,1.8,.26)
for x,z,w,d in [(-19,33,6.9,5),(-25,8,6.25,5.7),(24.5,9,4.9,4.45),(-43,9,5,5.2)]:
    shadow(x+.61,z-.56,w,d,.35)
for x,z in [(-2.84,32.35),(2.84,32.35),(-4.95,23.55),(5,23.55),(4.29,8.3),(-3.78,1.83)]:
    shadow(x+.22,z-.24,1.5,.62,.22)
# Strings of festival flags flanking the thoroughfare.
for left,right,z,h in [(-14.1,-3.1,25.6,4.35),(3.1,15.1,25.6,4.35),
                       (-14,-3,10,4.25),(3,14,10,4.25),(-5.5,5.5,1.6,4.65)]:
    for x in (left,right):
        post(x,z,0,h+.18,.081,'a5724e')
        shadow(x,z,.34,.23)
        post(x,z,h-.09,.24,.11,cream)
        post(x,z,h+.14,.16,.15,coral,.3)
    rope(left,right,z,h,.75 if left*right>0 else .52,14)
# A striped loaner bucket and paired surfboards.
post(2.8,2,0,.43,.265,'1b949c',1.18,10)
post(2.8,2,.27,.092,.315,cream,1,10)
post(2.8,2,.42,.07,.345,gold,1,10)
post(2.8,2,.488,.017,.29,ink,1,10)
for x,z,angle,col in [(4.84,2.2,.18,'f85f49'),(5.55,2.07,.43,'1ca7ac'),
                      (-19.25,9,.16,gold),(-18.42,8.8,.38,'eb5561')]:
    def surf(t,side):
        return (x+t*angle+side,t,z+.18*t)
    ys = [0,.35,1.24,1.66,1.78,2.12,2.54,2.72]
    ws = [.18,.31,.385,.36,.34,.29,.15,0]
    for i in range(7):
        for sign in (-1,1):
            side = sign*ws[i]
            end = sign*ws[i+1]
            pts = [surf(ys[i],0),surf(ys[i],side),surf(ys[i+1],end)]
            if end: pts.append(surf(ys[i+1],0))
            face(pts, [col,col,cream,col,gold,col,col][i], .9 if sign<0 else 1)
    shadow(x,z,.6,.34)
sector = 'Pennants'
for side in (-1,1):
    for z in (-5,-17,-32):
        x = (3.22 if z < -23 else 2.18)*side
        post(x,z,.68,2.51,.045,'995632')
        post(x,z,3.12,.15,.081,gold,.5)
        for k in range(3):
            y = 3.1-k*.24
            face([(x,y,z),(x+side*.93,y-.13,z+.2),(x,y-.28,z)],
                 [coral,cream,mint][k])
sector = 'Strand'
# Small treasures by the tide line, well below the silhouette of the player.
for i in range(48):
    x, z = rand(-55,55), rand(1.1,8.5)
    if abs(x)<3 or abs(x-32)<3: continue
    # Only the loose shells move inland to clear the curved surf.
    # Strand also contains palms, flags and the fishing pole bucket.
    x, z = x*.86, z+2.3
    s = rand(.12,.29)
    if i%3==0:
        for k in range(5):
            a = k*tau/5
            def point(b,r):
                return (x+cos(b)*s*r,.02,z+sin(b)*s*r)
            face([point(a-.65,.4),point(a,1),(x,.11,z)],'ff8353')
            face([point(a+.65,.4),point(a,1),(x,.11,z)],'ed5943')
    else:
        mound(x,.01,z,s,s*.47,s*.74,pick([cream,'f2b790','edc689']),5)

# Misty banks and flat-bottomed cumulus banks sit beyond the play area.
# Split by coast so the engine can cull the opposite shore. Each sector's
# bounds also remain entirely outside the flight paths over the lagoon.
def coast(x,z):
    if abs(z) > abs(x):
        return 'North' if z < 0 else 'South'
    return 'West' if x < 0 else 'East'



for i in range(14):
    angle = tau*(i+.12)/14
    if sin(angle)<-.95: continue
    r = rand(180,211)
    x,z = r*cos(angle), r*sin(angle)
    sector = coast(x,z)
    y = rand(12,41)
    s = rand(5.5,14.5)
    for j in range(-1,3):
        w = s*rand(.62,1.28)
        h = s*rand(.38,.77)*(2.4-abs(j)*.83)
        xx, zz = x+j*s*sin(angle), z-j*s*cos(angle)
        rows = [oval(xx,y-.14*s,zz,w*.65,w*.65,6),oval(xx,y,zz,w,w,6),
                oval(xx,y+h*.63,zz,w*.84,w*.84,6),oval(xx,y+h,zz,.34*w,.34*w,6)]
        bands(rows,['b7e5f8','effaff','fffef3'],.075)
        face(rows[0],'b7e5f8')
        face(rows[-1],'fffef3')
for i in range(25):
    a = tau*(i+.5)/25
    x,z = 160*cos(a),160*sin(a)
    sector = coast(x,z)
    if z>0 and abs(x)<42: continue
    mound(x,-2,z,rand(25,45),rand(7,17),rand(23,39),pick(['73b7ca','82c8d0','9cd5d9']),8,rand(-14,14))


def isle(x,z,w,h,d):
    # Skirts of bright shallows at the bases of the stacks.
    rows = [oval(x,y,z,w*r,d*r,7) for y,r in [(-.12,1.19),(-.07,1.06),(.67,1),(h*.78,.81),(h,.56)]]
    bands(rows,['68d9ce','fff5c9','639395','3a9882'],.28)
    face(rows[-1],'76c36c')
    for j in range(6):
        a=j*tau/6
        r=rand(.19,.38)
        mound(x+w*.81*cos(a),-.12,z+d*.81*sin(a),r*w,h*rand(.23,.81),r*d,
              pick(['719999','7fa09c','54888c']),4)
        mound(x+w*.45*cos(a),h*.91,z+d*.45*sin(a),w*r,rand(.18,.44)*h,d*r,
              pick(['5ca94c','459d66','7ac572','2b966f']),4)


for args in [(-95,-68,25,15,16),(-74,-61,13,8,8),(-107,-79,16,24,14),
             (-104,-4,19,9,14),(-112,13,20,17,14),(-98,71,20,13,16),
             (83,-66,20,11,16),(103,-56,24,25,15),(97,6,18,8,13),(92,69,18,18,16),
             (73,82,10,7,9),(9,-128,10,3.4,7),(58,-105,12,6,6)]:
    sector = coast(args[0],args[1])
    isle(*args)
# A sea arch off Finn's right rail, with a gap wide enough to see the sky.
sector = 'North'
rows = []
for i in range(13):
    a = pi*i/12
    u,v = cos(a),sin(a)
    rows.append([(34+u*w*rand(.96,1.04),-.9+v*h*rand(.97,1.04),-91+dz) for w,h,dz in
                 [(8.1,12,1),(10,12.8,4.7),(16,19,3.9),(14.5,21,-.4),
                  (15,17,-4.4),(9,12,-3.7)]])
for j in range(12):
    for k,col in enumerate(['68808c','a7ada2','dfc397','a2b273','668f93','407986']):
        face([rows[j][k-1],rows[j][k],rows[j+1][k],rows[j+1][k-1]], col,rand(.86,1.04))
for i in range(10):
    a = .47+i*.23
    mound(34+14*cos(a),19*sin(a)-.7,-91,rand(1.8,3.1),rand(3.2,5.1),3.9,
          pick(['49a76a','6cbb53','37936c']),6)
isle(48,-89,9,10,7)
isle(19,-91,6,4,5)
for x,z,h in [(12,-127,11),(6,-127,8),(85,-65,18),(74,-64,15),
              (-73,-62,16),(-80,-60,13),(-94,-6,14),(95,2,14),(50,-91,15)]:
    sector = coast(x,z)
    palm(x,z,h,rand(-4,4),beach=False)


def yacht(x,z,yaw,s,color):
    def at(u,v,offset=0):
        return (x+s*(u*cos(yaw)-offset*sin(yaw)),v*s,z+s*(u*sin(yaw)+offset*cos(yaw)))
    for sign in (-1,1):
        a,b,c,d = at(-2.65,.84),at(-1.58,0,sign*.64),at(1.75,0,sign*.64),at(2.4,.84,sign*.80)
        face([a,b,c,d],ink)
        face([a,d,at(2.15,.52,sign*.79),at(-2.21,.52,sign*.3)],cream)
    post(x,z,.65*s,6.5*s,.062*s,ink)
    for i in range(5):
        y = 1.19+i*1.12
        face([at(.12,y),at(2.41-i*.46,y,.32),at(1.95-i*.46,y+1.12,.32),at(.12,y+1.12)],
             color if i%2==0 else cream)
    face([at(-2.32,1.2),at(-.14,1.2),at(-.14,6.4)],'ffffed')
    face([at(0,7.12),at(1.36,6.84),at(0,6.57)],coral)


for args in [(10,-72,.1,1,coral),(-56,-68,.32,1.45,gold),(-64,-22,1.2,1,coral),
             (74,-28,-1,.81,gold),(67,-36,-1.25,1.27,'ff5253')]:
    sector = coast(args[0],args[1])
    yacht(*args)

for name, (v, f, c) in parts.items():
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(v, [], f)
    assert not mesh.validate(verbose=True)
    attr = mesh.color_attributes.new(name='Color', type='FLOAT_COLOR', domain='POINT')
    for i, color in enumerate(c):
        attr.data[i].color = color
    mesh.color_attributes.active_color = attr
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.calc_loop_triangles()
    print(name, len(mesh.loop_triangles), 'triangles')

bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name('cove.glb')), export_format='GLB',
                          export_vertex_color='ACTIVE', export_texcoords=False,
                          export_tangents=False, export_materials='NONE')
