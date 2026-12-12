"""Build the original Willowbrook fish. Run with Python 3 and NumPy."""
from math import cos, sin, pi, tau
from pathlib import Path
import sys

import numpy as np

from glb import save
from paint import blend, paint, rgb

# Half height, half width, tail cut, dorsal cut, seconds per stroke,
# then back, flank, belly, fin, edging and accent in sRGB.
FISH = {
    "Goldfish":       (.347,.26, "veil",  "sail", .87, "ff711d ffb324 fff0ae ff6631 ffe875 fff3bc"),
    "BlueGoldfish":   (.32, .25, "veil",  "curl", .94, "3946bc 3599fa c6fcff 466deb 64f9ec ffc761"),
    "Tetra":          (.226,.16, "fork",  "dart", .52, "203e9b 368bbe d2fcff ff464a ff8863 53ffff"),
    "CardinalFish":   (.278,.176,"fork",  "split",.68, "922b50 f46149 ffbf91 e93547 ffad4a ffdc79"),
    "Betta":          (.252,.168,"silk",  "curl", .98, "381178 2573d7 67e7ed e52864 ff9b87 75fff1"),
    "Clownfish":      (.31, .215,"fan",   "reef", .67, "ff6323 ff8616 ffc95c ff8427 302743 fff0bd"),
    "ZebraClownFish": (.314,.205,"fan",   "reef", .73, "201833 353751 ffbe6d 35253d ffa226 ffeaba"),
    "Flatfish":       (.342,.141,"round", "rim", 1.02, "905036 d89443 ffe2a1 b76629 ffca69 ffd583"),
    "Tang":           (.375,.169,"fork",  "reef", .77, "255475 25d4bb b4fadb 168b9f ffc132 93ffe3"),
    "YellowTang":     (.417,.164,"fan",   "reef", .71, "ffb014 ffe02e fff89e fda216 fff38a ffffbf"),
    "BlueTang":       (.35, .162,"fork",  "reef", .69, "2432bb 3072ff 67c6ff 202141 ffce2f 47ddff"),
    "ButterflyFish":  (.419,.151,"fan",   "reef", .81, "ff9e14 ffdd32 fff0b1 fa9227 30223d fff4b0"),
    "RoyalGramma":    (.245,.166,"round", "reef", .72, "4f127f a137ec db81fa ffbd18 ff8843 ffe389"),
    "Piranha":        (.335,.204,"fork",  "dart", .61, "2a3d53 6284a0 a5c8d3 ff533d 352844 ffc166"),
    "RedSnapper":     (.274,.19, "fork",  "split",.73, "c92243 ff6054 ffc6a7 df2139 ff9e41 ffe1a3"),
    "Turbot":         (.403,.146,"round", "rim", 1.08, "4e446b 9284a7 ffeabb 6a4564 efb079 ffe4ad"),
    "Koi":            (.246,.188,"veil",  "sail", .93, "292743 fff1ca fff3d9 f3442a ffe09a ffffff"),
    "FlowerHorn":     (.363,.226,"round", "reef", .89, "a12860 ff486b ffcbb7 c12962 67edde 9afff2"),
    "ArmoredCatfish": (.244,.246,"fork",  "sail", .92, "1d3158 4a7095 c3e3cd 2d416c 85c3be ffbb59"),
    "Puffer":         (.46, .423,"round", "bud",  .58, "dc8422 ffc934 fff3c5 f69121 ffd856 733c38"),
    "Cowfish":        (.362,.32, "round", "bud",  .63, "fc9325 ffdb32 fff7a3 ffab1b 2c837b 27b8ac"),
    "CoralGrouper":   (.282,.217,"round", "split",.81, "b82c4f f74e41 ff9572 c82750 ffb24a 61faff"),
    "ParrotFish":     (.307,.201,"fan",   "reef", .88, "0b587d 14d9b9 fff3a4 f95872 46ebcc 91f6ef"),
    "MoorishIdol":    (.429,.146,"fork",  "pennant",.84,"ffbf23 fff3c1 fff9df 261b36 ffd735 fffadc"),
    "MandarinFish":   (.257,.21, "fan",   "split",.69, "164cbc 1f99e2 7be5ff fa7735 ffc535 2dfae0"),
    "Lionfish":       (.3,  .211,"round", "crown",.91, "78213d f97748 ffe4b1 e94235 fff0ba ffa64d"),
    "BlackLionFish":  (.306,.221,"round", "crown",.95, "181837 553c79 d288b0 352042 ffc9b1 fd7493"),
    "Humphead":       (.332,.22, "fan",   "reef",1.08, "164877 2cc0af 92e9cd 284aad 3fe99e aeff64"),
    "Tuna":           (.226,.183,"lunate","split",.83, "132a59 317cba e4faff 253875 ffc636 4fc9f1"),
    "Sunfish":        (.466,.202,"clavus","wing",1.48, "315679 72adba fffbd5 3b6286 ffc872 c4e8dc"),
    "Swordfish":      (.19, .14, "lunate","sail", .78, "1d245a 3850aa c9eeff 29316b 50d9f5 ffc648"),
    "Blobfish":       (.317,.278,"round", "bud", 1.19, "ec7795 ffacc1 ffe1c6 ee7099 ffbd96 fff0cc"),
    "Anglerfish":     (.393,.288,"fan",   "bud", 1.04, "231856 5e39a4 da7ce8 341f7b 32ffe7 9afaf8"),
    "Shark":          (.216,.174,"shark", "dart",1.06, "203358 568bb3 fff4d8 3b6b9d 21385b 86d9f2"),
    "GoblinShark":    (.205,.163,"shark", "dart",1.16, "773e70 e7779e ffe3d3 b4437a ffae94 fe94bc"),
}
WHITE = rgb("ffffff")
INK = rgb("15162e")
CREAM = rgb("fff6d8")
# Solid-colored details share the white strip under the flank artwork.
SOLID = (.5, .969)
X, Y, Z = np.eye(3)
STATIONS = np.array([0, .034, .096, .185, .31, .46, .61, .76, .895, .997])
PROFILES = {
    "oval":   (.11,.42,.71,.91,1, .98,.83,.57,.31,.205),
    "round":  (.10,.42,.67,.86,.98,1,.93,.74,.43,.164),
    "slim":   (.08,.31,.545,.78,.95,1,.86,.57,.28,.14),
    "flat":   (.08,.25,.48,.71,.9,1,.94,.75,.41,.18),
    "mola":   (.11,.37,.59,.78,.928,1,.985,.91,.72,.53),
    "squish": (.13,.48,.77,.95,1,.91,.69,.436,.24,.18),
}


def unit(v):
    return v / np.linalg.norm(v)


def pos(t, y=0., x=0.):
    return np.array([x, y, .6-t])


class Fish:
    def __init__(self, name):
        self.name = name
        self.h, self.w, self.tail, self.crest, self.period, codes = FISH[name]
        self.palette = codes.split()
        self.back, self.side, self.belly, self.fin, self.trim, self.flash = map(rgb, self.palette)
        self.vertices, self.faces, self.bones = [], [], []
        self.profile = "oval"
        if self.tail in ("shark", "lunate") or name in ("Tetra", "Koi", "RedSnapper"):
            self.profile = "slim"
        elif name in ("Puffer", "Cowfish", "ButterflyFish", "MoorishIdol", "YellowTang"):
            self.profile = "round"
        elif name in ("Anglerfish", "Blobfish", "ArmoredCatfish", "Humphead", "FlowerHorn"):
            self.profile = "squish"
        elif self.crest == "rim":
            self.profile = "flat"
        elif name == "Sunfish":
            self.profile = "mola"
        self.flat = self.crest == "rim"
        self.root = self.bone("Chest", None, pos(.33))
        self.spine = self.bone("Spine", self.root, pos(.46))
        self.stem = self.bone("Peduncle", self.spine, pos(.735))
        self.caudal = self.bone("Tail", self.stem, pos(.945))
        self.tip = self.bone("TailTip", self.caudal, pos(1.15))
        self.dorsal = self.bone("Dorsal", self.spine, pos(.49, self.h*.78))
        self.pair = [self.bone("Pectoral" + side, self.root, pos(.366,-.03,s*self.w*.91))
                     for s, side in ((-1, "L"), (1, "R"))]
        lip = pos(.05, 0, .057) if self.flat else pos(-.007, self.mid(0)-.034)
        self.mouth = self.bone("Mouth", self.root, lip)
        self.lure = None

    def bone(self, name, parent, pivot):
        self.bones.append((name, parent, pivot))
        return len(self.bones)-1

    def skin(self, t):
        if t < .406:
            return self.root
        if t < .653:
            return self.root, self.spine, (t-.406)/.247
        if t < .92:
            return self.spine, self.stem, (t-.653)/.267
        if t < 1.08:
            return self.stem, self.caudal, (t-.92)/.16
        return self.caudal, self.tip, min(1., (t-1.08)/.24)

    def vertex(self, p, normal, color, bone, uv=SOLID):
        a, b, f = bone if isinstance(bone, tuple) else (bone, 0, 0)
        self.vertices.append((p.copy(), unit(normal), uv, color, (a,b,0,0), (1-f,f,0.,0.)))
        return len(self.vertices)-1

    def face(self, a, b, c):
        p, n = self.vertices[a][:2]
        q, m = self.vertices[b][:2]
        r, k = self.vertices[c][:2]
        cross = np.cross(q-p, r-p)
        if np.linalg.norm(cross) > 1e-9:
            self.faces.append((a,b,c) if np.dot(cross,n+m+k) > 0 else (a,c,b))

    def stitch(self, row, other, close=True):
        for i in range(0 if close else 1, len(row)):
            self.face(row[i-1], row[i], other[i])
            self.face(row[i-1], other[i], other[i-1])

    def cap(self, ring, center):
        for i in range(len(ring)):
            self.face(ring[i-1], ring[i], center)

    def mid(self, t):
        return -.034*max(0,1-3*t) + .016*sin(t*pi*2)

    def shape(self, t, angle):
        radius = np.interp(t, STATIONS, PROFILES[self.profile])
        sy, sx = cos(angle), sin(angle)
        h = self.h
        if self.name in ("FlowerHorn", "Humphead") and sy > 0:
            h *= 1+.38*np.exp(-((t-.237)/.159)**2)
        if self.name == "Cowfish":
            sy, sx = (np.sign(a)*abs(a)**.68 for a in (sy, sx))
        return pos(t, self.mid(t) + sy*h*radius, self.w*sx*radius)

    def body(self):
        last = None
        for t in STATIONS:
            row = []
            for i in range(14):
                a = i*tau/14
                da = self.shape(t,a+.01)-self.shape(t,a-.01)
                dz = self.shape(t+.026,a)-self.shape(t-.026,a)
                normal = np.cross(da,dz)
                uv = (t, (1+min(i,14-i)*118/7)/128)
                row.append(self.vertex(self.shape(t,a), normal, WHITE, self.skin(t), uv))
            if last:
                self.stitch(last,row)
            else:
                self.cap(row,self.vertex(pos(-.008,self.mid(0)),Z,self.side,self.root))
            last = row
        self.cap(last,self.vertex(pos(1.),-Z,self.fin,self.stem))

    def tube(self, points, radii, colors, bone, sides=6):
        last = None
        for i, (p,r,col) in enumerate(zip(points,radii,colors)):
            tangent = unit(points[min(i+1,len(points)-1)] - points[max(i-1,0)])
            if last is None:
                u = Y if abs(tangent[1]) < .9 else X
            v = unit(np.cross(tangent,u))
            u = np.cross(v,tangent)
            ring = []
            for j in range(sides):
                n = u*cos(tau*j/sides) + v*sin(tau*j/sides)
                ring.append(self.vertex(p+n*r,n,col,bone))
            if last:
                self.stitch(last,ring)
            else:
                self.cap(ring,self.vertex(p,-tangent,col,bone))
            last = ring
        self.cap(last,self.vertex(points[-1],tangent,colors[-1],bone))

    def bulb(self,p,r,col,bone):
        self.tube([p+Y*r*s for s in (-.92,-.42,.42,.92)],
                  [r*f for f in (.4,1,1,.4)],[col]*4,bone,8)

    def eye(self, s):
        # Nested bevels, an ink dome and two modeled glints on each side.
        base = self.shape(.185, 1.405)
        base[0] *= s
        n = unit(np.array([s, .16, self.w*1.56]))
        if self.flat:
            base = self.shape(.207, pi*.5 - .47*s)
            n = unit(np.array([1., s*.18, .46]))
        u = unit(np.cross(n,Y)) * (1 if self.flat else s)
        v = unit(np.cross(u, n)) * (1 if self.flat else s)
        r = min(.109, self.h*.306)
        if self.tail in ("shark","lunate"):
            r *= .98
        if self.flat:
            r = .069
        last = None
        for size, lift, color in ((1.08,-.34,INK), (.994,.012,CREAM), (.82,.143,CREAM),
                                  (.795,.16,INK), (.535,.312,INK)):
            ring = []
            for i in range(12):
                a = i*tau/12
                d = cos(a)*u + sin(a)*v
                c = rgb("405988") if sin(a) < -.42 and size == .795 else color
                ring.append(self.vertex(base+r*(size*d+lift*n),n+d*size*.69,c,self.root))
            if last:
                self.stitch(last,ring)
            last = ring
        self.cap(last,self.vertex(base+r*n*.38,n,INK,self.root))
        for x, y, scale in ((.25,.321,.235),(-.314,-.25,.096)):
            p = base + r*(.374*n + x*u + y*v)
            ring = [self.vertex(p + r*scale*(u*cos(i*tau/8)+v*sin(i*tau/8)),n,WHITE,self.root)
                    for i in range(8)]
            self.cap(ring,self.vertex(p+r*.025*n,n,WHITE,self.root))

    def face_details(self):
        for s in (-1,1):
            self.eye(s)
        if self.name == "Blobfish":
            self.bulb(pos(-.028,.007),.082,self.fin,self.root)
        # The smile follows the snout around to both cheeks.
        points = []
        for i in (-3,-2,-1,0,1,2,3):
            t = (.001,.017,.047,.094)[abs(i)]
            h = (-.034,-.043,-.042,-.009)[abs(i)]
            if i == 0:
                p = pos(-.009,self.mid(0)+h)
            else:
                p = self.shape(t,pi*.5)
                p[0] *= np.sign(i)
                p[1] += h
            if self.flat:
                p = pos(.05 + .044*(i/3)**2, i*.027, .057+.008*(i/3)**2)
            points.append(p)
        self.tube(points,[.007,.011,.012,.012,.012,.011,.007],[INK]*7,self.mouth,5)
        if self.name in ("ArmoredCatfish","Koi"):
            for s in (-1,1):
                for k in range(2 if self.name == "ArmoredCatfish" else 1):
                    length = .32 if self.name == "ArmoredCatfish" else .137
                    tip = pos(.15+.07*k,-.164-.078*k,s*length)
                    self.tube([pos(.015,-.068,s*.042),pos(-.03,-.081,s*length*.73),tip],
                              [.017,.013,.004],[self.trim,self.trim,self.fin],self.mouth,5)
        if self.name in ("Swordfish","GoblinShark"):
            reach = .53 if self.name == "Swordfish" else .302
            self.tube([pos(.052,-.01),pos(-.084,-.019),pos(-reach,.014)],
                      [.063,.035,.004],[self.back,self.side,self.trim],self.root)
        if self.name in ("Anglerfish","Piranha"):
            for side in (-1,1):
                for i in range(2):
                    p = points[3+side*(i+1)]
                    self.tube([p, p-Y*.036+Z*.01],[.015,.003],[CREAM]*2,self.mouth,4)
        if self.name == "Anglerfish":
            self.lure = self.bone("Lantern",self.root,pos(.258,.298))
            arc = [pos(.26,.29),pos(.198,.471),pos(.043,.566),pos(-.097,.502),pos(-.125,.382)]
            self.tube(arc,[.03,.024,.021,.017,.016],[self.back,self.fin,self.side,self.trim,self.trim],self.lure)
            self.bulb(arc[-1],.092,self.flash,self.lure)

    def fan(self, pivot, outline, normal, joint, colors, thickness=.026):
        """Two convex skins meet along a contrasting scalloped hem."""
        inner, mid, edge = colors
        normal = unit(normal)
        for sign in (-1,1):
            n = normal*sign
            center = self.vertex(pivot,n,inner,joint(pivot))
            last = None
            for f, color in ((.51,mid),(.819,mid),(.907,edge),(1.,edge)):
                row = []
                for i, tip in enumerate(outline):
                    d = tip-pivot
                    ridge = sin(pi*i/(len(outline)-1))
                    p = pivot + f*d + n*(thickness*ridge*sin(pi*f))
                    c = color
                    if self.tail == "veil" and f > .85 and tip[2] < -.52:
                        c = blend(edge, CREAM, .7) if f == 1 else edge
                    if f < .9 and i % 2 != 0:
                        c = blend(color, inner if f < .8 else edge, .31)
                    row.append(self.vertex(p,n+unit(d)*(.39*f),c,joint(p)))
                if last:
                    self.stitch(last,row,False)
                else:
                    for i in range(1,len(row)):
                        self.face(center,row[i-1],row[i])
                last = row

    def tail_fin(self):
        cuts = {
            "fan": [(1.005,.043),(1.186,.207),(1.325,.231),(1.384,.13),(1.393,0),
                    (1.384,-.13),(1.325,-.231),(1.186,-.207),(1.005,-.043)],
            "round": [(1.005,.036),(1.186,.202),(1.325,.15),(1.37,0),
                      (1.325,-.15),(1.186,-.202),(1.005,-.036)],
            "veil": [(1.01,.051),(1.182,.256),(1.395,.358),(1.534,.328),
                     (1.408,.132),(1.301,.045),(1.437,-.047),(1.597,-.269),
                     (1.473,-.319),(1.25,-.244),(1.006,-.049)],
            "silk": [(1.012,.045),(1.12,.253),(1.337,.447),(1.554,.407),(1.516,.304),
                     (1.702,.175),(1.607,.056),(1.73,-.109),(1.56,-.177),(1.566,-.334),
                     (1.35,-.396),(1.178,-.26),(1.005,-.044)],
            "fork": [(1.001,.03),(1.17,.185),(1.381,.271),(1.314,.14),(1.215,0),
                     (1.314,-.14),(1.381,-.271),(1.17,-.185),(1.001,-.03)],
            "shark": [(1.01,.038),(1.223,.312),(1.457,.461),(1.338,.21),(1.295,.123),
                      (1.347,.093),(1.189,.002),(1.299,-.235),(1.146,-.182),(1.001,-.034)],
            "lunate": [(1.0,.025),(1.123,.22),(1.342,.397),(1.214,.177),(1.159,0),
                       (1.214,-.177),(1.342,-.397),(1.123,-.22),(1.0,-.025)],
            "clavus": [(.94,.269),(1.135,.195),(1.119,.089),(1.17,0),(1.119,-.089),
                       (1.135,-.195),(.94,-.269)],
        }
        outline = [pos(t,y,.043*sin(t*17+y*7) if self.tail in ("silk","veil") else 0.)
                   for t,y in cuts[self.tail]]
        colors = (self.side,self.fin,self.trim)
        if self.name == "BlueTang":
            colors = (self.trim,self.trim,self.back)
        if self.name == "Betta":
            colors = (self.side,self.fin,self.flash)
        self.fan(pos(.905),outline,X,lambda p:self.skin(.6-p[2]),colors,.034)

    def fins(self):
        cuts = {
            "reef": [(.25,.77),(.374,1.227),(.575,1.271),(.782,.979),(.917,.567),(.879,.27)],
            "sail": [(.255,.81),(.441,1.523),(.628,1.653),(.601,1.327),
                     (.801,1.197),(.75,.917),(.895,.486),(.84,.29)],
            "curl": [(.28,.79),(.418,1.394),(.684,1.787),(.971,1.691),(.89,1.34),
                     (1.195,1.16),(1.073,.841),(1.211,.61),(.885,.223)],
            "split": [(.234,.67),(.376,1.67),(.532,1.168),(.581,1.011),
                      (.675,1.348),(.793,.876),(.887,.36),(.86,.21)],
            "rim": [(.137,.37),(.208,.935),(.425,1.287),(.663,1.11),(.931,.487),(.94,.217)],
            "dart": [(.295,.65),(.446,1.89),(.563,2.04),(.578,1.414),(.717,.68)],
            "bud": [(.62,.54),(.749,1.04),(.917,.995),(.873,.47),(.888,.215)],
            "wing": [(.455,.94),(.67,1.63),(.93,2.044),(.956,1.86),(.858,1.22),(.913,.59)],
            "pennant": [(.242,.75),(.425,1.38),(.673,1.759),(1.126,1.8),(1.458,1.55),
                        (1.14,1.651),(.743,1.529),(.78,.982),(.96,.61),(.84,.31)],
            "crown": [(t, .89 + sin((t-.21)*4)*(.9 if i%2 else .286) - max(0,t-.57)*1.61)
                      for i,t in enumerate(np.linspace(.21,.919,15))],
        }
        colors = (self.back,self.fin,self.trim)
        outline = [pos(t,y*self.h) for t,y in cuts[self.crest]]
        pivot = .765 if self.crest in ("bud","wing") else .493
        # The back of the dorsal fin bends with the peduncle.
        def dorsal_skin(p):
            t = .6 - p[2]
            return self.dorsal, self.stem, min(1., max(0., (t-.635)*3.9))
        self.fan(pos(pivot,self.h*.53),outline,X,dorsal_skin,colors)
        if self.crest in ("wing","rim","curl"):
            lower = [pos(t,-y*self.h) for t,y in cuts[self.crest]]
        else:
            lower = [pos(t,-y*self.h) for t,y in ((.528,.77),(.712,1.17),(.904,.93),(.86,.312))]
        self.fan(pos(.706,-self.h*.377),lower,X,lambda p:self.skin(.6-p[2]),colors)
        if self.tail == "lunate":
            for side in (-1,1):
                for t in (.769,.839,.909):
                    start = self.shape(t,0 if side == 1 else pi)
                    self.tube([start-Y*side*.031,start+Y*side*.041-Z*.049],
                              [.042,.003],[self.fin,self.trim],self.stem,4)
        for s, bone in zip((-1,1),self.pair):
            rays = [(.38,.05,.02),(.5,.055,.139),(.682,-.042,.173),
                    (.649,-.129,.147),(.544,-.171,.102),(.399,-.105,.04)]
            if self.flat:
                rays = [(.383,.026,.034),(.555,.056,.073),(.619,-.017,.101),
                        (.537,-.093,.096),(.417,-.084,.056)]
            elif self.crest == "crown":
                rays = [(.396 + (.37 if i%2 else .216)*cos(i*.216-.48),
                         -.021-(.38 if i%2 else .219)*sin(i*.216-.48),
                         (.282 if i%2 else .181)) for i in range(12)]
            elif self.tail in ("lunate","shark"):
                rays = [(.4,.022,.02),(.606,-.064,.261),(.73,-.181,.427),
                        (.604,-.169,.342),(.422,-.103,.083)]
            elif self.tail in ("veil","silk"):
                rays = [(.386,.021,.023),(.528,-.031,.166),(.688,-.214,.192),
                        (.59,-.194,.164),(.601,-.312,.153),(.477,-.218,.124),(.391,-.113,.045)]
            elif self.name == "Puffer":
                rays = [(.42,.041,.08),(.521,.088,.163),(.635,.007,.21),
                        (.58,-.147,.22),(.444,-.158,.158)]
            outline = [pos(t,y,(self.w*.89+x)*s) for t,y,x in rays]
            self.fan(self.bones[bone][2],outline,np.array([s,-.09,.628]),lambda p:bone,
                     (self.side,self.fin,self.trim),.018)
        if self.name in ("Puffer", "Cowfish"):
            for s in (-1,1):
                if self.name == "Cowfish":
                    self.tube([pos(.207,.173,s*.184),pos(.101,.438,s*.256)],
                              [.077,.007],[self.side,self.trim],self.root)
                else:
                    for i,t in enumerate((.225,.405,.586,.758)):
                        for angle in (.289,.826,2.62):
                            p = self.shape(t,angle*s)
                            d = unit(p-pos(.47))
                            self.tube([p-.039*d,p+.078*d],[.052,.005],
                                      [self.side,CREAM], self.skin(t),5)

    def clip(self, caught):
        # A wave travels down the body. The paired fins sweep back, then
        # feather forwards. On the line quick kicks alternate with a rest.
        poses = []
        for a in np.linspace(0,tau,33):
            phase = 3*a + .6*sin(a) if caught else a
            stroke = (.98 + .52*sin(a)) if caught else 1.
            if self.crest == "wing":
                stroke *= .46
            elif self.tail == "silk":
                stroke *= .81
            pose = {
                self.root: (4*sin(phase) if caught else 1.7*cos(phase),
                            4*stroke*sin(phase), (6 if caught else 3)*cos(phase)),
                self.spine: (0, 10*stroke*sin(phase-.97), 0),
                self.stem: (0, 16*stroke*sin(phase-1.86), 0),
                self.caudal: (0, 21*stroke*sin(phase-2.68), 0),
                self.tip: (0, 16*stroke*sin(phase-3.45), 0),
                self.dorsal: (0, 0, (16 if self.crest == "wing" else 7)*cos(phase-.77)),
                self.mouth: (3*sin(phase),0,0),
            }
            for s,bone in zip((-1,1),self.pair):
                pose[bone] = (7*cos(phase),s*21*sin(phase+.35*s),s*18*cos(phase+.35*s))
            if self.lure is not None:
                pose[self.lure] = (8*sin(phase-.42),0,9*cos(phase-1))
            poses.append(pose)
        return ("Catch" if caught else "Swim", max(1.38, self.period*1.92) if caught else self.period, poses)

    def build(self):
        self.body()
        self.face_details()
        self.tail_fin()
        self.fins()
        # Normalize the longest dimension to one meter in the neutral pose.
        points = np.array([v[0] for v in self.vertices])
        extent = np.ptp(points,axis=0).max()
        center = (points.min(axis=0) + points.max(axis=0))*.5
        for p,*_ in self.vertices:
            p -= center
            p /= extent
        for _,_,p in self.bones:
            p -= center
            p /= extent
        path = Path(__file__).resolve().parents[1] / (self.name + ".glb")
        save(path,self.vertices,self.faces,self.bones,[self.clip(False),self.clip(True)],
             paint(self.name,self.palette))
        print(self.name,len(self.faces),"triangles",path.stat().st_size,"bytes")


if __name__ == "__main__":
    for species in sys.argv[1:] or FISH:
        Fish(species).build()
