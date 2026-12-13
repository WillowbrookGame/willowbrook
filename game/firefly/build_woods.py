"""Original low-poly scenery for Firefly Woods. Run with Python 3, no dependencies.
Y is up, Z points toward Town. Colour and soft contact shading are baked per vertex.
"""
import json
import math
import random
import struct
from math import cos, sin, tau, sqrt, hypot, exp, pi
from pathlib import Path

ROOT = Path(__file__).parent
rng = random.Random(65)
pick, uni = rng.choice, rng.uniform
UP = (0, 1, 0)
ZERO = (0, 0, 0)


def add(a, b):
    return tuple(x+y for x, y in zip(a, b))


def mul(a, s):
    return tuple(x*s for x in a)


def sub(a, b):
    return add(a, mul(b, -1))


def cross(a, b):
    return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])


def unit(a):
    return mul(a, 1/max(1e-8, math.hypot(*a)))


def rgb(c):
    if isinstance(c, str):
        return tuple(bytes.fromhex(c))
    return c


def tint(c, v):
    return mul(rgb(c), v)


def mix(a, b, k):
    return add(tint(a, 1-k), tint(b, k))


def radial(r, a, y=0):
    return (r*cos(a), y, r*sin(a))


def around(p, r, a, y=0):
    return add(p, radial(r, a, y))


def glb(name, parts):
    """One material, indexed flat facets. No skeletons, textures or external buffers."""
    data, views, access, meshes, nodes = bytearray(), [], [], [], []

    def stream(src, fmt, kind, code, **info):
        start = len(data)
        pack = struct.Struct('<'+fmt).pack
        for row in src:
            data.extend(pack(*row))
        views.append(dict(buffer=0, byteOffset=start, byteLength=len(data)-start))
        data.extend(bytes(-len(data) % 4))
        access.append(dict(bufferView=len(views)-1, componentType=code, type=kind, count=len(src), **info))
        return len(access)-1

    for key, part in parts.items():
        pos, colors, indices, used = [], [], [], {}
        for pts, cs in part.faces:
            ix = []
            for p, c in zip(pts, cs):
                color = tuple(round(min(255, max(0, v))**1.57/255**.57) for v in c)+(255,)
                if (p, color) not in used:
                    used[p, color] = len(pos)
                    pos.append(p)
                    colors.append(color)
                ix.append(used[p, color])
            for i in range(2, len(ix)):
                indices.extend([(ix[0],), (ix[i-1],), (ix[i],)])
        xyz = list(zip(*pos))
        attr = dict(POSITION=stream(pos, 'fff', 'VEC3', 5126, min=list(map(min, xyz)), max=list(map(max, xyz))),
                    COLOR_0=stream(colors, 'BBBB', 'VEC4', 5121, normalized=True))
        wide = len(pos) > 65535
        idx = stream(indices, 'I' if wide else 'H', 'SCALAR', 5125 if wide else 5123)
        nodes.append(dict(name=key, mesh=len(meshes)))
        meshes.append(dict(name=key, primitives=[dict(attributes=attr, indices=idx, material=0)]))
    meta = dict(asset=dict(version='2.0'), buffers=[dict(byteLength=len(data))], bufferViews=views,
                accessors=access, nodes=nodes, meshes=meshes, scenes=[dict(nodes=list(range(len(nodes))))], scene=0,
                extensionsUsed=['KHR_materials_unlit'],
                materials=[dict(name='Twilight', doubleSided=True, extensions=dict(KHR_materials_unlit={}))])
    head = json.dumps(meta, separators=(',', ':')).encode()
    head += b' ' * (-len(head) % 4)
    (ROOT/(name+'.glb')).write_bytes(struct.pack('<4sIIII', b'glTF', 2, 28+len(head)+len(data), len(head),
                                                0x4e4f534a) + head + struct.pack('<I4s', len(data), b'BIN\0') + data)


class Art:
    def __init__(self):
        self.faces = []

    def face(self, pts, c, shade=1):
        self.faces.append((pts, [tint(c, shade)]*len(pts)))

    def beam(self, a, b, r, c, end=None, n=7, turn=0):
        d = unit(sub(b, a))
        u = unit(cross(d, UP if abs(d[1]) < .98 else (0, 0, 1)))
        v = cross(d, u)
        if end is None:
            end = r
        def ring(p, rad):
            w, h = rad if isinstance(rad, tuple) else (rad, rad)
            return [add(p, add(mul(u, cos(tau*i/n+turn)*w), mul(v, sin(tau*i/n+turn)*h))) for i in range(n)]
        lo, hi = ring(a, r), ring(b, end)
        self.face(lo, c, .67)
        if end:
            self.face(hi, c, 1.12)
        for i in range(n):
            pts = [lo[i-1], lo[i], hi[i]]
            if end:
                pts.append(hi[i-1])
            self.face(pts, c, .85+.15*sin(tau*i/n+.1)+.09*cos(tau*i/n))

    def box(self, p, size, c, yaw=0, roll=0):
        x, y, z = mul(size, .5)
        def point(i, j, k):
            a, h = i*cos(roll)-j*sin(roll), j*cos(roll)+i*sin(roll)
            return add(p, (a*cos(yaw)-k*sin(yaw), h, k*cos(yaw)+a*sin(yaw)))
        q = [point(i, j, k) for i in (-x, x) for j in (-y, y) for k in (-z, z)]
        for f, light in [('0132', .73), ('5764', .85), ('0462', .83), ('1375', 1), ('0145', .63), ('2376', 1.11)]:
            self.face([q[int(i)] for i in f], c, light)

    def bulb(self, p, size, c, n=7, rough=.09):
        x, y, z = size
        lo = [add(p, (0, -y, 0))]*n
        for level, scale, light in [(-.38, .87, .66), (.34, .97, .87), (.79, .61, 1), (1, 0, 1.1)]:
            hi = []
            for i in range(n):
                a = tau*i/n+.28*level
                r = scale*uni(1-rough, 1+rough)
                hi.append(add(p, (x*r*cos(a), y*(level+uni(-rough, rough)*scale), z*r*sin(a))))
            for i in range(n):
                pts = [lo[i-1], lo[i], hi[i], hi[i-1]]
                self.face(list(dict.fromkeys(pts)), c, light*uni(.93, 1.07))
            lo = hi

    def lantern(self, p, s=1, color='ffcb58'):
        def at(h):
            return add(p, (0, h*s, 0))
        self.beam(at(-.27), at(.25), .195*s, color, .23*s, 8)
        self.beam(at(.24), at(.41), .32*s, '75414a', .08*s, 8)
        self.beam(at(-.32), at(-.24), .19*s, '563456', .25*s)
        self.beam(at(-.19), at(.18), .227*s, 'fff592', n=8)

    def rope(self, a, b, sag=.5, n=12, flags=False):
        last = a
        for i in range(1, n+1):
            t = i/n
            p = add(add(mul(a, 1-t), mul(b, t)), (0, -sag*4*t*(1-t), 0))
            self.beam(last, p, .021, 'ae715a', n=4)
            mid = mul(add(last, p), .5)
            if flags:
                self.face([last, p, add(mid, (0, -.44, .1))], ['ef6970','58ddcf','ffbb58'][i%3])
            elif i % 2:
                self.lantern(add(mid, (0, -.21, 0)), .55)
            last = p


def pine(m, h, base):
    m.beam(ZERO, (0, h*.89, 0), h*.048, '593653', h*.018, 8)
    for j in range(4):
        r = h*(.275-j*.043)
        y = h*(.22+j*.155)
        c = tint(base, .76+.11*j)
        foot = [(0, y+.06*h, 0)]*12
        for k, width, up in [(.55, 1, 0), (.93, .71, .09), (1.12, .31, .23), (1.28, 0, .36)]:
            lip = [radial(width*r*uni(.82, 1.08), tau*i/12+j+.4*up,
                          y+h*up+(.047*h*(i%2) if up == 0 else 0)) for i in range(12)]
            for i in range(12):
                m.face(list(dict.fromkeys([foot[i-1], foot[i], lip[i], lip[i-1]])), c, k*uni(.88, 1.1))
            foot = lip


def gate():
    m = Art()
    for s in [-1, 1]:
        x = s*2.36
        m.beam((x, 0, 0), (x, 4.9, 0), .28, 'a55b3e', .21, 9)
        for y in [.45, .65, 3.52, 3.72, 4.55]:
            m.beam((x, y, 0), (x, y+.11, 0), .3, 'ffbb68')
        m.beam((x, 2.7, 0), (s*1.1, 4, 0), .14, 'a56b42')
        m.lantern((s*1.88, 3.15, .27), 1.24)
        m.box((s*1.46, 5.04, 0), (3.36,.29,1.39), '17655c', roll=-.23*s)
        m.box((s*1.46, 5.16, .69), (3.43,.13,.14), '8cd65d', roll=-.23*s)
        m.box((s*1.46, 4.88, .56), (3.4,.13,.15), 'ffb446', roll=-.23*s)
        for i in range(5):
            m.bulb((x+s*uni(.1,1.5), .32, uni(-.8, .8)), (.65,.59,.65), pick(['38896e','589945','5aaa60']))
        for j in range(8):
            a = uni(0, tau)
            stem = (x+s*uni(.05,1.72), uni(.31,.94), uni(.95,1.3))
            m.beam((stem[0],0,stem[2]), stem, .028,'67a24c', n=4)
            m.bulb(stem, (.16,.13,.16), pick(['ffe85f','ffaedc','ff7771']), 5)
    m.box((0,4.14,0), (5.3,1,.44),'773f38')
    m.box((0,4.14,.24), (4.83,.91,.12),'ffcd71')
    m.box((0,4.14,.32), (4.65,.78,.08),'18495a')
    for j in [-1,1]:
        m.bulb((j*.24,5.1,.74),(.27,.14,.1),'b3ffea')
    m.bulb((0,5.03,.86),(.16,.25,.17),'fff45f')
    # Gravel trail continues into the backdrop past the threshold.
    for j in range(6):
        m.box((.28*sin(j),.011,-j*1.56), (3.25,.025,1.73),'d7a963',yaw=.07*sin(j))
    glb('trailhead', {'Trailhead':m})


def bridge(m):
    for j in range(27):
        z = (j-13)*.35
        m.box((0,.01,z), (3.88+uni(0,.14),.17,.336),pick(['b07866','b7866a','995e56']))
        for s in [-1,1]:
            m.box((s*1.37,.099,z),(.12,.02,.055),'613855')
    for s in [-1,1]:
        x = s*1.77
        m.box((x,-.06,0),(.25,.39,9.37),'633e47')
        for j in range(-2,3):
            z = j*2.18
            m.beam((x,-1,z),(x,1.11,z),.132,'85444b',n=8)
            m.beam((x,.91,z),(x,1.03,z),.158,'ffac57')
            if not j%2:
                m.lantern((x,1.47,z))
            for y in [.55,.73,.82]:
                m.beam((x,y,z),(x,y+.055,z),.15,'d69862',n=8)
        for j in range(-2,2):
            for y in [.6,.95]:
                last = (x, y, j*2.18)
                for i in range(1,6):
                    pt = (x,y-.23*sin(pi*i/5),(j+i/5)*2.18)
                    m.beam(last,pt,.047,'d29a6a',n=4)
                    last = pt


def mill(m, rotor):
    for z in [-.45,.45]:
        for r in [1.92, 2.17]:
            for i in range(24):
                a, b = i*tau/24, (i+1)*tau/24
                rotor.box((r*cos(a),r*sin(a),z),(.135, r*.273,.16),'d88440' if r>2 else '9e5344',roll=a)
        for i in range(8):
            a = tau*i/8
            rotor.box((cos(a),sin(a),z),(2,.185,.15),'c47548',roll=a)
            rotor.bulb((1.95*cos(a),1.95*sin(a),z*1.24),(.1,.1,.06),'ffce69',5)
    for i in range(12):
        a = tau*i/12
        if i%3:
            rotor.box((2.09*cos(a),2.09*sin(a),0),(.68,.15,1.24),'dc8052',roll=a)
    for z in [-.56,.56]:
        rotor.beam((0,0,z),(0,0,z*1.57),.52,'713e49',.33,12)
        rotor.beam((0,0,z*1.58),(0,0,z*1.76),.25,'ffce47',.22,8)
    for s in [-1,1]:
        for x in [-1,1]:
            m.beam((x*1.29,-1,s*1.11),(0,1.91,s*1.11),.19,'8a4840')
        m.box((0,1.91,s*1.11),(.55,.55,.46),'3b3358')
        m.box((0,2.17,s*1.11),(.67,.13,.57),'ffa34a')
        m.beam((0,1.92,0),(0,1.92,s*1.42),.146,'f79743')
        x = s*3.02
        m.beam((x,-1,1.4),(x,3.56,1.4),.15,'8c4950')
        m.lantern((x,3.98,1.4),1.42)
        for y in [3.42,.45,.6]:
            m.beam((x,y,1.4),(x,y+.09,1.4),.18,'e3a659')
    for i in range(8):
        m.box((0,-.013,2.53+i*.32),(4.12,.2,.30),pick(['975552','be7757','b26e57']))
    for x in [-1.92,1.92]:
        m.beam((x,-1,2.63),(x,.54,2.63),.133,'865045')
        m.lantern((x,.87,2.63),.95)


def camp(m):
    for dx, dz, color in [(-4,-2,'fb7444'), (2,-4,'499ab3')]:
        for s in [-1,1]:
            m.box((dx+s*1.04,1.37,dz),(3.56,.12,4.28),color,roll=-s*.93)
            for z in [-2.12,2.12]:
                m.beam((dx+s*2.11,0,dz+z),(dx,2.82,dz+z),.09,'ffcd7b')
            m.face([(dx+s*2.05,0,dz+2),(dx,2.79,dz+2),(dx+s*.76,0,dz+2)],'ffc263')
            m.beam((dx+s*2.1,0,dz+3.1),(dx+s*1.04,1.38,dz+2),.026,'ffcc92',n=4)
        m.face([(dx-2,0,dz-2),(dx+2,0,dz-2),(dx,2.78,dz-2)],'994968')
        m.box((dx,.03,dz), (3.99,.06,4.1),'603450')
        m.lantern((dx,2.05,dz+2.04),.78)
        # Keep the bedding separate so campers can choose its fabric.
        for s in [-1,1]:
            for zz in [-1.64, 1.64]:
                m.box((dx+s*1.04,1.394,dz+zz),(3.56,.136,.11),'ffe197',roll=-s*.93)
            for j in range(5):
                # Bright stitched edging on the open flap.
                y = .12+j*.29
                m.beam((dx+s*(.85-y*.274),y,dz+2.014),
                       (dx+s*(.85-(y+.13)*.274),y+.13,dz+2.014),.026,'fff6c8',n=4)
        m.bulb((dx,.22,dz+.1),(.54,.24,.35),'fff3db')
    for s in [-1,1]:
        m.beam((s*6,0,2),(s*6,4.45,2),.103,'ab6552')
        m.lantern((s*6,4.78,2))
        a,b = (s*2.45,.31,1.8),(s*1.67,.31,4.15)
        m.beam(a,b,.32,'7a4749',n=10)
        m.beam(b,add(b,(-s*.02,0,.04)),.27,'f6b275',n=9)
    m.rope((-6,4.32,2),(6,4.32,2),.88,20)
    for i in range(11):
        p = around((0,.11,2),1.03,i*tau/11)
        m.bulb(p,(.38,.31,.38),pick(['956476','b47469','796187']),6)
    # Preserve the downstream scenery random stream when rebuilding the camp.
    state = rng.getstate()
    for j in range(52):
        m.bulb(around((0,.17+uni(-.06,.08),2),uni(.07,.79),j*2.4),(.16,.10,.16),pick(['ff9136','c94424','ffbe50','703035']),5)
    for i in range(5):
        a = i*tau/5+.45
        foot = around((0,.32,2),.91,a)
        top = around((0,.55+i*.053,2),.22,a+pi-.46)
        m.beam(foot,top,.157,'63343b',.145,9)
        for k in range(5):
            offset = radial(.145,k*1.21,.064*sin(k*1.21))
            m.beam(add(foot,offset),add(top,offset),.026,'8c4c3c' if k%2 else '492739',n=5)
        for r,c in [(.13,'d58247'),(.085,'904335'),(.052,'ffb355')]:
            foot=add(foot,mul(unit(sub(foot,top)),.009))
            m.beam(add(foot,mul(unit(sub(top,foot)),.008)),foot,r,c,n=9)
    rng.setstate(state)
    m_dummy=Art()
    m_dummy.bulb((0,.44,2),(.67,.61,.67),'ff9741')


def mushroom(m, color):
    m.beam(ZERO,(0,1,0),.42,'e4b3a5',.25,8)
    m.bulb((0,.97,0),(1.25,.22,1.25),'ffe7c4',10)
    m.bulb((0,1.21,0),(1.26,.58,1.26),color,11)
    for i in range(8):
        m.bulb(radial(.82,tau*i/8,1.63),(.17,.08,.17),'fffac2',5)
    m.bulb((0,1.77,0),(.23,.087,.23),'fff7ad',6)


def cabin(m):
    # The deck faces the creek. A tree grows through the back wall.
    m.beam((0,-.5,-1.67),(0,13,-1.67),1.48,'593049',.67,11)
    for i in range(9):
        a = i*tau/9
        p = around((0,9,-1.67),uni(3,5),a,uni(1,4))
        m.beam((0,7,-1.67),p,.49,'6a3751',.24)
        m.bulb(p,(3.2,2.1,3.53),pick(['408270','359384','458686','6dad74']),8)
        m.beam((0,2,-1.67),around((0,0,-1.67),2.4,a),.47,'774055',.21)
    m.bulb((0,14,-1),(4.5,2.38,4.6),'6caa81',9)
    for s in [-1,1]:
        for z in [-3,3]:
            m.beam((s*.62,1.8,-1.58),(s*3.54,3.93,z),.24,'a5554c')
            m.beam((s*3.64,3.75,z),(s*3.64,6.22,z),.13,'a35d4a')
            m.lantern((s*3.64,6.5,z))
        m.rope((s*3.64,6.22,-3),(s*3.64,6.22,3),.63,10,True)
        m.rope((s*3.64,6.22,3),(0,7.7,2.23),.67,7)
        m.box((s*3.61,4.84,0),(.18,.14,6.32),'f6a05f')
        m.box((s*2.46,4.84,3),(2.37,.14,.18),'f6a05f')
        m.box((s*1.3,4.49,3),(.15,1.1,.15),'a65a4d')
        for j in range(10):
            m.box((s*2.31,4.2+j*.28,-.43),(.18,.26,4.2),pick(['9c5145','b95d48','bf684a']))
        m.box((s*1.26,7.64,-.46),(3.46,.23,5.33),'387583',roll=-s*.61)
        for i in range(6):
            x = i*.49
            m.box((s*x,8.64-x*.7,-.46),(.57,.111,5.31),pick(['469498','4cabb0','3b838f']),roll=-s*.61)
        m.beam((s*2.8,6.68,2.24),(0,8.77,2.24),.15,'ffc575')
        m.box((s*1.58,5.5,1.64),(1.42,3,.16),'b9704d')
        m.box((s*1.58,5.6,1.75),(.96,1.12,.14),'ffcc53')
        m.box((s*1.58,5.6,1.84),(.089,1.1,.11),'8c4353')
        m.box((s*1.58,5.6,1.86),(1.06,.1,.11),'8c4353')
        m.box((s*1.58,5,1.85),(1.29,.16,.32),'ffbb68')
        m.lantern((s*.79,6.09,2),.77)
        m.beam((s*.56,0,3.12),(s*.56,4.46,3.12),.087,'ca835a')
    for j in range(11):
        m.beam((-.59,j*.36+.28,3.16),(.59,j*.36+.28,3.16),.055,'fed280')
    for i in range(19):
        m.box((0,3.91,(i-9)*.355),(7.63,.18,.337),pick(['ad6b4c','b87754','d79258']))
    m.box((0,5.42,-2.48),(4.71,2.83,.28),'85464c')
    m.face([(-2.55,6.75,2),(2.55,6.75,2),(0,8.52,2)],'8c4652')
    m.beam((0,7.47,2.05),(0,7.47,2.15),.55,'fda754',.4,12)
    m.beam((0,7.47,2.15),(0,7.47,2.19),.37,'fffcae',n=12)
    m.box((0,4.02,.15),(3.97,.033,1.98),'b73558')


def willow(m):
    m.beam(ZERO,(.38,4,0),1.34,'764568',.91,10)
    m.beam((.38,3.7,0),(-.33,8,0),.99,'845179',.57,10)
    for i in range(12):
        a = tau*i/12
        m.beam((0,1.2,0),radial(uni(2,3),a),.51,'784465',.1)
        branch = radial(uni(4,6),a,uni(6.7,9))
        middle = radial(2,a,uni(4.7,5.8))
        m.beam((0,3.8,0),middle,.56,'92537a',.43)
        m.beam(middle,branch,.46,'9c5d81',.18)
        m.bulb(branch,(3,2.12,3.11),pick(['af619c','d475ab','a162b8','de80b8']),9)
        for j in range(4):
            start = around(branch,uni(1.3,2.45),a+uni(-.75,.75),0)
            end = add(start,(.23,-uni(2,5.8),0))
            m.beam(start,end,.13,'d985c6',.034,4)
            for k in range(6):
                p = add(start,mul(sub(end,start),k/6))
                m.beam(p,add(p,((-1)**k*.29,-.56,0)),.19,pick(['ef93cd','c07acc','fa9cc1']),0,4)
            m.bulb(end,(.12,.28,.12),'fff39a',5)
    m.bulb((0,10,0),(5.3,2.5,5.3),'ed94cf',9)
    for i in range(8):
        m.rope(radial(2.5,i*tau/8,4),radial(2.5,(i+1)*tau/8,4),.41,4)


def grotto(m):
    for s in [-1,1]:
        for j in range(6):
            y = j*1.3
            for x in [-5,-1,2]:
                p = (x+uni(-.63,.63),y,s*uni(4.7,5.6))
                m.bulb(p,(2.86,1.74,2.58),pick(['4e476d','464b70','54517a','594d74']),7)
                if j==5:
                    m.bulb(add(p,(0,1,0)),(2.88,1.21,2.57),'307879')
    for z in [-3,0,3]:
        m.bulb((-6,3,z),(2.65,6.2,3.2),'4e416a')
        m.bulb((-2,6.66,z),(4.45,2.04,3.3),'454266')
        m.bulb((-2,8.37,z),(4.6,1.26,3.54),'358486')
    for j in range(41):
        p = (uni(-3.8,3.66),-.55,pick([-1,1])*uni(1.83,3.96))
        t = add(p,(uni(-.4,.4),uni(.63,2.34),uni(-.48,.48)))
        c = pick(['b58bff','73f7ff','4fa6ee','c05bee'])
        m.beam(p,t,.36,c,.19,5)
        m.beam(t,add(t,mul(sub(t,p),.31)),.19,mix(c,'ffffff',.45),0,5)


def kit():
    group = {}
    def part(name):
        group[name] = Art()
        return group[name]
    for i, c in enumerate(['276977','398477','375582','226064']):
        pine(part('Fir'+str(i)),10,c)
    for i, c in enumerate(['fa546b','62ebec','c56af7']):
        mushroom(part('Cap'+str(i)), c)
    for i in range(3):
        m = part('Brush'+str(i))
        for j in range(12):
            a = uni(0,tau)
            p = radial(uni(.1,.54),a)
            t = around(p,uni(.12,.47),a,uni(.26,.82))
            tip = pick(['47b794','2f9e91','66b978','4998a7'])
            mid = mul(add(p,t),.5)
            m.faces.append(([p,around(mid,.11,a+1.57,.12),t,around(mid,.11,a-1.57,.12)],
                            [rgb('194358'),tint(tip,.7),rgb(tip),tint(tip,.7)]))
        if i:
            for j in range(4):
                p = radial(uni(.16,.42),j,uni(.47,.84))
                m.beam((p[0],0,p[2]),p,.023,'52a86e',n=3)
                m.bulb(p,(.112,.137,.112),pick(['ff99af','ffdb5e','faf5ad'] if i==1 else ['51ffe0','a498ff']),5)
    m = part('Rock')
    m.bulb(ZERO,(1,.78,.94),'525a78')
    m.bulb((.04,.37,0),(.95,.49,.87),'368370')
    m = part('Pad')
    m.beam(ZERO,(0,.023,0),.49,'409371',.57,9)
    for i in range(7):
        m.beam((0,.03,0),radial(.21,i*tau/7,.22),.08,'ffa3cf',0,4)
    m.bulb((0,.21,0),(.1,.09,.1),'fff39b',6)
    m = part('Star')
    for i in range(8):
        def tip(j):
            r = .39 if j%2==0 else .13
            return (r*cos(j*pi/4),r*sin(j*pi/4),0)
        for sign in [-1,1]:
            m.face([tip(i),tip(i+1),(0,0,.11*sign)],'fff795' if i%2 else 'ffbc48')
    m = part('Gravel')
    for dx, dz, s in [(0,0,1),(.22,-.13,.43),(-.25,-.19,.55)]:
        m.bulb((dx,0,dz),(.18*s,.025,.11*s),pick(['b29393','e4ae88','ca9982']),5)
    m = part('Flame')
    for j in range(8):
        a = tau*j/8
        m.beam(radial(.28,a),radial(.21,a+.41,uni(.42,1.07)),.21,'ff8f27',0,5)
    m.beam(ZERO,(0,1.22,0),.51,'ffe974',0,7)
    m = part('Foam')
    for i in range(8):
        m.bulb((uni(-.29,.29), .02, i*.29),(.41,.29,.37),pick(['a1f2ff','cefcff','82d9f0']),5)
    m = part('Paddle')
    m.box(ZERO,(.68,.15,1.24),'f4aa51')
    for z in [-.43,.43]:
        m.box((0,.015,z),(.68,.165,.088),'58ecd7')
    # A leather loop and brass clasp hold the carried version to the pack.
    packed = part('PackedPaddle')
    packed.faces.extend(m.faces)
    packed.box((0, -.024, 0), (.695, .25, .121), '673647')
    packed.box((0, .111, 0), (.189, .035, .171), 'ffd562')
    packed.box((0, .132, 0), (.12, .022, .096), '8f514a')
    # A single draw for the whole trolley. Grips sit at the TrailWalker palms.
    m = part('Trolley')
    for s in [-1, 1]:
        m.beam((0, 2.045, 0), (.69*s, 1.69, -.073), .026, '653953')
        m.beam((.69*s, 1.69, -.073), (.69*s, 1.045, -.073), .027, '653953')
        for y in [1.13, 1.61]:
            m.beam((.69*s, y, -.073), (.69*s, y+.064, -.073), .036, 'ffcb50')
        m.beam((.38*s, 1.045, -.073), (.73*s, 1.045, -.073), .049, 'ffbd38')
        m.beam((.412*s, 1.045, -.073), (.636*s, 1.045, -.073), .052, '249c9d')
        m.beam((.69*s, 1.69, -.12), (.69*s, 1.69, -.026), .055, 'ffb438')
    m.beam((-.071, 2.193, 0), (.071, 2.193, 0), .095, '373351', n=10)
    for s in [-1, 1]:
        m.box((.081*s, 2.112, 0), (.047, .22, .14), 'e17a32')
        m.beam((.104*s, 2.193, 0), (.125*s, 2.193, 0), .045, 'fff68a')
    m.box((0, 2.04, 0), (.21, .081, .14), 'ffbd38')
    m = part('Wish')
    m.beam(ZERO,(0,.73,0),.26,'ffb147',.35,8)
    m.beam((0,.06,0),(0,.52,0),.285,'fff396',.34,8)
    m.beam((0,.69,0),(0,.75,0),.36,'e17c54',n=8)
    m = part('Fox')
    m.bulb((0,.48,-.15),(.32,.35,.59),'e87339')
    for s in [-1,1]:
        for z in [-.41,.14]:
            m.beam((s*.15,.04,z),(s*.15,.39,z),.068,'462c48',.094)
        m.beam((s*.21,1,.26),(s*.31,1.36,.23),.177,'ee783b',0,5)
    m.bulb((0,.86,.27),(.47,.43,.41),'ff853e',8)
    for s in [-1,1]:
        m.bulb((s*.18,.71,.53),(.209,.142,.158),'fff3cb')
        m.bulb((s*.16,.91,.645),(.052,.063,.051),'241837')
    m.bulb((0,.76,.68),(.069,.054,.083),'231f39')
    m.beam((0,.35,-.58),(.17,.69,-1.01),.15,'f68239',.24)
    m.beam((.17,.69,-1.01),(.18,.93,-1.23),.24,'fff3cf',0)
    glb('woodland',group)


gate()
kit()
for name, build in [('bridge',bridge),('camp',camp),('treehouse',cabin),('willow',willow),('grotto',grotto)]:
    mesh = Art()
    build(mesh)
    glb(name,{name.title():mesh})
frame, wheel = Art(), Art()
mill(frame,wheel)
glb('mill',{'Frame':frame})
glb('wheel',{'Rotor':wheel})


def dusk():
    """A small seamless original sound bed of running water and paired cricket calls."""
    import wave
    rate = 16000
    calls = [(t, uni(2350,3310), uni(.018,.038)) for t in (1,2,2.5,4.2,7.4,8,8.6,11)]
    water = 0
    data = bytearray()
    for i in range(12*rate):
        t = i/rate
        water = .96*water + uni(-.024,.024)
        sample = water*(.58+.12*sin(t*tau/6)) + uni(-.011,.011)
        for start, pitch, level in calls:
            u = t-start
            if 0 < u < .35:
                chirp = sin(pi*u/.35)**2 * sin(tau*u*6)**6
                sample += level*chirp*sin(tau*u*(pitch+34*sin(u*12)))
        # Cross the loop boundary at zero amplitude.
        sample *= min(1,t*20,(12-t)*20)
        data.extend(struct.pack('<h', round(sample*32767)))
    with wave.open(str(ROOT/'dusk.wav'), 'wb') as f:
        f.setparams((1,2,rate,0,'NONE','not compressed'))
        f.writeframes(data)


dusk()


def hearth():
    # The tips respond independently in the vertex shader. The base stays
    # anchored to the coal bed. Warm cores lick between the larger flames.
    fire = Art()
    for i in range(17):
        a = i*2.4
        outer = i < 9
        p = radial(.52 if outer else (.24 if i<16 else 0), a)
        r = uni(.145,.23) if outer else uni(.23,.32)
        h = uni(.49,1.01) if outer else uni(.88,1.59)
        last = None
        for level, size, shift in [(0,.68,0),(.25,1,.02),(.55,.65,-.06),(.81,.31,.07),(1,.012,-.07)]:
            center = add(mul(p,1-level*.46),radial(shift,a+.3,level*h))
            ring = [around(center,size*r,tau*j/7+a) for j in range(7)]
            if last:
                for j in range(7):
                    fire.face([last[j-1],last[j],ring[j],ring[j-1]], (i*15,255*level,0))
            last=ring
    glb("hearth",{"Flames":fire})


def crackle():
    import wave
    rate = 22050
    samples = [0.]*(rate*9)
    bass = mid = 0
    for i in range(len(samples)):
        noise = uni(-1,1)
        bass += .028*(noise-bass)
        mid += .17*(noise-mid)
        samples[i] = (bass*1.45+mid*.22+noise*.019)*(.85+.15*sin(tau*4*i/len(samples)))
    for j in range(280):
        start = rng.randrange(len(samples))
        vol = uni(.13,.76) * (.33 if j%6 else 1)
        length = int(uni(.007,.067)*rate)
        pitch = uni(360,2100)
        for i in range(length):
            t = i/length
            samples[(start+i)%len(samples)] += vol*math.exp(-7*t)*(
                .54*sin(tau*pitch*i/rate*(1-.62*t)) + uni(-.66,.66))
    data = bytearray()
    for i,v in enumerate(samples):
        data.extend(struct.pack('<h',int(29500*math.tanh(v)*min(1,i/160,(len(samples)-1-i)/160))))
    with wave.open(str(ROOT/"crackle.wav"),'wb') as f:
        f.setparams((1,2,rate,0,'NONE',''))
        f.writeframes(data)


hearth()
crackle()
