"""Original Skyhill Academy kit. Rebuild with Python 3, no packages required."""
from math import cos, sin, tau, pi, hypot
from pathlib import Path
from random import Random
import sys

# Use the same one-texture palette and triangle winding as the adjoining valley.
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "skyhill" / "art"))
import build_skyhill_art as kit
from build_skyhill_art import Mesh, box
from build_glider import tube, INK, TEAL, AQUA, CREAM, GOLD, RED, ORANGE, STEEL
from alpine import oval, fan, band, chalet, UP, peaks

MINT = "a5ffeb"
IVORY = "fff8e4"
PINE = "155456"
STONE = ["445a70","52687c","64798a","617783","788996"]
TURF = ["74ac51","78af54","79b355","75ad54"]
rng = Random(2481)


def drum(m, x, z, profile, sides=12):
    """Lathe the painted sections, each colour belongs to its lower edge."""
    last = None
    for y, r, color in profile:
        edge = oval(x,y,z,r,r,sides)
        if last:
            band(m,x,z,last,edge,[paint])
        else:
            for i,a in enumerate(edge):
                m.tri(a,edge[i-1],(x,y,z),color,(0,-1,0))
        last, paint = edge, color
    fan(m,edge,(x,y,z),[color])


def stripe(m, a, b, width, y, color):
    x,z = a
    dx,dz = b[0]-x,b[1]-z
    w = width*.5/hypot(dx,dz)
    def end(p,s):
        return (p[0]+s*dz*w,y,p[1]-s*dx*w)
    m.quad(end(a,-1),end(a,1),end(b,1),end(b,-1),color,UP)


def paint(m,x,z,y,r,colors,n=24,inner=0):
    outside = oval(x,y,z,r,r,n)
    if not inner:
        fan(m,outside,(x,y,z),colors)
        return
    inside = oval(x,y,z,inner,inner,n)
    for i,a in enumerate(outside):
        color = colors[i%len(colors)]
        if color:
            m.quad(a,outside[i-1],inside[i-1],inside[i],color,UP)


def star(m, center, u, v, outer, inner, normal):
    def tip(i):
        angle = i*pi/4
        r = inner if i%2 else outer
        return tuple(p + r*(cos(angle)*a + sin(angle)*b) for p,a,b in zip(center,u,v))
    for i in range(8):
        m.tri(center,tip(i),tip(i+1),GOLD if i%2 else IVORY,normal)


def pine(m,x,y,z,h):
    # A tapered solid trunk and alternating boughs, all in one opaque draw.
    box(m,x,y+h*.16,z,h*.066,h*.32,h*.066,"794335")
    for i,(b,r,t) in enumerate([(.22,.26,.62),(.42,.218,.81),(.63,.16,1)]):
        rim = oval(x,y+h*b,z,r*h,r*h,6,i*.45)
        colors = [["134e4d","216252","236c55"],["1a6958","2c805d","237561"],
                  ["40945d","36865c","52a16a"]][i]
        fan(m,rim,(x,y+h*t,z),colors)
        for j,a in enumerate(rim):
            m.tri(a,rim[j-1],(x,y+h*(b+.06),z),PINE,(0,-1,0))


def crag(m,x,y,z,w,d):
    contour = [(cos(tau*i/11)*w*rng.uniform(.82,1.19),
                sin(tau*i/11)*d*rng.uniform(.82,1.19)) for i in range(11)]
    top = [(x+dx,y,z+dz) for dx,dz in contour]
    fan(m,top,(x,y,z),["598957","6b9a54","749f5e"])
    for height,r,palette in [(-.75,1.07,["437451","4c8254"]),(-3,1.04,STONE[2:]),
                             (-5,1.14,STONE[:3]),(-8,1.10,STONE[1:]),(-34,1.46,STONE[:3])]:
        low = [(x+r*dx,y+height+rng.uniform(-.35,.35),z+r*dz) for dx,dz in contour]
        band(m,x,z,low,top,[rng.choice(palette) for _ in low])
        top = low


def observatory(m,x,y,z):
    # Painted band of windows, enamelled half dome and a skyward telescope.
    drum(m,x,z,[(y,5,INK),(y+.6,5,CREAM),(y+.72,4.6,CREAM),(y+3.4,4.6,TEAL),
                (y+3.65,4.8,INK),(y+5,4.8,TEAL),(y+5.35,5.1,GOLD),(y+5.7,5.1,INK),
                (y+6,4.55,IVORY),(y+7.74,4.2,IVORY),(y+9.2,3.25,IVORY),
                (y+10.2,1.74,IVORY),(y+10.52,.18,IVORY)],20)
    for a in range(16):
        box(m,x+4.8*cos(a*tau/16),y+4.3,z+4.8*sin(a*tau/16),.22,1.3,.22,CREAM)
    def point(d):
        return (x+d*.63,y+5.96+d*.62,z+d*.47)
    for a,b,r,c in [(3.2,4.7,1.75,INK),(4.6,7.4,1.18,TEAL),(5.2,5.55,1.24,CREAM),
                      (7.2,8.2,1.45,ORANGE),(8.2,8.45,1.32,INK),(8.45,8.5,1.02,AQUA)]:
        tube(m,point(a),point(b),r,c,12)


TURBINES = [(36,-13,4,1.0), (43,-29,1,.77), (-36,-54,3,.85), (-43,-35,0,.66)]


def rotor():
    m = Mesh()
    for k in range(3):
        a = k*tau/3
        def p(r,s):
            return r*cos(a)-s*sin(a), r*sin(a)+s*cos(a),0
        for r,w,t,v,c in [(.28,.20,1.6,.48,IVORY),(1.6,.48,6.5,.20,IVORY),
                          (6.5,.20,7.2,.14,RED),(7.2,.14,7.8,.07,IVORY)]:
            m.quad(p(r,-w),p(r,w),p(t,v),p(t,-v),c,(0,0,1))
    tube(m,(0,0,-.7),(0,0,.52),.75,CREAM,10)
    tube(m,(0,0,.52),(0,0,.68),.57,ORANGE,10)
    m.save("academy-rotor",double=True)


def skyline():
    m = Mesh()
    peaks(m,rng)
    m.p = [(x*.48-22,y*.49-9,z*.48+15) for x,y,z in m.p]
    # Fine shimmer on the lake at the foot of the canyon.
    m.quad((-164,-19,-160),(164,-19,-160),(164,-19,145),(-164,-19,145),"279fae",UP)
    for _ in range(245):
        x,z = rng.uniform(-72,72),rng.uniform(-83,51)
        fan(m,oval(x,-18.96,z,rng.uniform(.25,2.45),.13,4),(x,-18.96,z),["83deda"])
    for i in range(29):
        a = tau*i/29
        x,z = 92*cos(a),-19+91*sin(a)
        y = rng.uniform(-8,7)
        crag(m,x,y,z,24,24)
        for _ in range(4):
            pine(m,x+rng.uniform(-12,12),y,z+rng.uniform(-10,10),rng.uniform(5,12))
    for x,z,y,w in [(-24,-73,5,16),(16,-76,1,12),(52,11,5,16),(-41,9,-2,13),
                    (-26,36,0,12),(12,46,3,13),(45,-58,7,11),(-49,-15,7,9)]:
        crag(m,x,y,z,w,w*.88)
        if x==-24:
            observatory(m,x,y,z)
        else:
            chalet(m,box,x,y,z,1.03,RED,x in [12,52])
        for i in range(8):
            a = i*tau/8
            pine(m,x+w*.62*cos(a),y,z+w*.56*sin(a),rng.uniform(3,7.5))
    for x,z,y,s in TURBINES:
        crag(m,x,y,z,6,6)
        drum(m,x,z,[(y,1.45*s,RED),(y+1.6*s,1.3*s,IVORY),(y+13*s,.44*s,IVORY)],9)
        tube(m,(x,y+13*s,z-.8*s),(x,y+13*s,z+.6*s),.84*s,INK,8)
        for dx,dz in [(2,2),(-3,-1),(-2,3)]:
            pine(m,x+dx,y,z+dz,rng.uniform(3.0,5.7))
    m.save("academy-skyline")
    rotor()

def plateau(m,w,near,far):
    # These edges match course.gd exactly. The first ledge breaks up the
    # rectangle below the playable surface without moving the scoring line.
    xs = [-w+i*2*w/10 for i in range(11)]
    zs = [near+i*(far-near)/10 for i in range(11)]
    for i,x in enumerate(xs[:-1]):
        for j,z in enumerate(zs[:-1]):
            m.quad((x,0,z),(xs[i+1],0,z),(xs[i+1],0,zs[j+1]),(x,0,zs[j+1]),
                   rng.choice(TURF),UP,rng.choice(TURF))
    line = ([(x,near) for x in xs[:-1]] + [(w,z) for z in zs[:-1]] +
            [(x,far) for x in xs[:0:-1]] + [(-w,z) for z in zs[:0:-1]])
    top = [(x,0,z) for x,z in line]
    center = (near+far)/2
    for y,r,palette in [(-.47,1.02,["508b4e","629a4b"]),(-1.3,1.08,STONE[2:]),
                        (-3.2,1.02,STONE[1:]),(-4.6,1.09,STONE[:3]),(-6.2,1.12,STONE[1:]),
                        (-9.4,1.04,STONE[:3]),(-12,1.24,STONE),(-20,1.20,STONE[:3])]:
        spread = min(abs(y)*.21,1.25)
        def shift():
            return rng.uniform(-spread,spread)
        low = [(x*r+shift(),y+shift(),center+(z-center)*r+shift()) for x,z in line]
        band(m,0,center,low,top,[rng.choice(palette) for _ in low])
        top = low


def pad(m,x,z,accent):
    # Broad concentric shapes stay legible from the 23 m flight ceiling.
    paint(m,x,z,.021,2.7,["50884c"],40)
    paint(m,x,z,.029,2.56,[IVORY],40)
    paint(m,x,z,.037,2.46,[INK],40)
    paint(m,x,z,.042,2.35,[accent]*4+[None],40,2.12)
    paint(m,x,z,.052,2.03,[IVORY],40)
    paint(m,x,z,.061,1.89,["21566a"],40)
    paint(m,x,z,.070,1.55,[CREAM]*3+[None]*2,40,1.46)
    paint(m,x,z,.078,1.22,[accent],32)
    paint(m,x,z,.088,.74,[INK],24)
    star(m,(x,.098,z),(1,0,0),(0,0,1),.68,.225,UP)


def pennant(m,x,z,c,face):
    box(m,x,.19,z,.44,.38,.44,INK)
    tube(m,(x,.32,z),(x,3.89,z),.045,STEEL,6)
    tube(m,(x,3.84,z),(x,3.98,z),.083,GOLD,6)
    for i,col in enumerate((c,IVORY,c)):
        dx = face*.33*i
        y = 3.78-.06*i
        m.quad((x+dx,y,z),(x+dx,y-.77,z),(x+dx+face*.33,y-.83,z+.09),
               (x+dx+face*.33,y-.06,z+.09),col,(0,0,1))


def flowers(m,x,z,dx,dz,count):
    for i in range(count):
        a = tau*rng.random()
        t = rng.random()**.5
        px,pz = x+t*dx*cos(a),z+t*dz*sin(a)
        h = rng.uniform(.11,.34)
        c = rng.choice([IVORY,IVORY,GOLD,ORANGE,"ff8a9e"])
        for vx,vz in [(1,.3),(-.32,1)]:
            m.tri((px-.095*vx,.01,pz-.095*vz),(px+.095*vx,.01,pz+.095*vz),
                  (px+.13*vx,h,pz+.13*vz),rng.choice(["498445","599446"]),UP)
        if i%2:
            fan(m,oval(px,h,pz,.11,.11,5),(px,h+.08,pz),[c])


def campus():
    m = Mesh()
    plateau(m,17,13,-21)
    plateau(m,15,-32,-53)
    # The walk from the gondola passes the orange instructor's spot.
    for a,b in [((10.1,11.1),(2,11.1)),((2,11.1),(-3.95,6)),((-4,6),(0,0)),
                ((-11,8),(-4,6))]:
        stripe(m,a,b,2.25,.009,"cc975e")
        stripe(m,a,b,2.06,.016,"efc583")
        x,z = a
        paint(m,x,z,.019,1.03,["efc583"],16)
    paint(m,-4,6,.03,1.60,[TEAL])
    paint(m,-4,6,.04,1.45,[CREAM])
    paint(m,-4,6,.05,1.32,["cc8350"])
    paint(m,-4,6,.06,1.15,[GOLD])
    paint(m,-4,6,.069,.56,["c97a32"],14)
    # A second target marks the flat, landable part of the roof.
    paint(m,-11,4,3.84,1.55,[IVORY],28)
    paint(m,-11,4,3.853,1.42,[INK],28)
    paint(m,-11,4,3.866,1.27,[ORANGE]*3+[None],28,1.06)
    star(m,(-11,3.88,4),(1,0,0),(0,0,1),.95,.31,UP)
    m.quad((-15.55,.008,-.25),(-6.46,.008,-.25),(-6.46,.008,8.16),
           (-16.77,.008,8.16),"50834a",UP)
    for x,z in [(-7,11.4),(-3,12.26),(5,7.92),(-11,-4.55),(10.5,2.8),(-9,-42),(6,-49)]:
        for j in range(4):
            bx,bz = x+j*.50,z+.29*sin(2*j)
            r = .36+.40*rng.random()
            edge = oval(bx,0,bz,r,r*.85,7)
            high = oval(bx,r*.54,bz,r*.67,r*.62,7,.23)
            band(m,bx,bz,edge,high,["337854","548e43","478442"])
            fan(m,high,(bx,r*.79,bz),["74ab41","8bbe4b","679f48"])
        flowers(m,x+1,z-.65,1.55,.29,18)
    for x,z in [(1.1,10.2),(.1,9.3),(-.95,8.43),(-1.86,7.64)]:
        stripe(m,(x-.45,z+.32),(x-.36,z-.36),.16,.04,TEAL)
        stripe(m,(x+.32,z-.45),(x-.36,z-.36),.16,.04,TEAL)
    for x,z,c in [(0,0,ORANGE),(-8,-8,AQUA),(8,-13,GOLD),(0,-40,ORANGE)]:
        pad(m,x,z,c)
    for x,z,tint in [(-8,-8,AQUA),(8,-13,GOLD)]:
        # Dashed path to each practice pad.
        for i in range(4,int(hypot(x,z))-3):
            f = i/hypot(x,z)
            stripe(m,(x*f,z*f),(x*(f+.032),z*(f+.032)),.16,.018,IVORY)
        for px in [-3.15,3.15]:
            pennant(m,x+px,z-1.4,tint,1 if px>0 else -1)
    for z in [-20.4,-32.7]:
        for i in range(-12,13):
            stripe(m,(i-.28,z),(i+.28,z),.29,.022,CREAM if i%2 else GOLD)
        for side in [-1,1]:
            pennant(m,side*9.4,z,RED,side)
    for z in [-5,-9,-13,-17,-35,-44,-48]:
        for s in (-1,1):
            stripe(m,(s*1.22,z+.51),(0,z-.33),.26,.029,IVORY)
    for x,z,h in [(-15,-18,6.2),(-12.8,-17.8,3.4),(-14,-12,4.5),(-15.2,-5,5),
                  (15,-18.3,5),(13.1,-16.9,3.2),(14.7,-7,4.5),(15.5,-3,6),
                  (14,4,4),(-14.7,11,4.4),(-8.5,11.5,4.8),(-12,-49,5.5),(-10,-50.4,3.7),
                  (-13,-37,4.8),(12.8,-45,6),(10.2,-47,3.2),(11.8,-50,4.5)]:
        paint(m,x,z,.012,h*.29,["538f4b"],11)
        pine(m,x,0,z,h)
        flowers(m,x,z,1.6,1.4,16)
    for x,z,w,d in [(-4,10,1.9,.60),(2.85,8.4,1.9,.82),(-6.1,3,.48,2.1),
                    (-3,-5,1.25,.7),(9,-6,2.8,.95),(-8,-14,3,1),
                    (5,-18,1.7,.7),(-5,-44,3,1),(7,-38,2,1)]:
        flowers(m,x,z,w,d,32)
    # Recessed hangar wall panels, pilaster stripes and a lit crest facing arrivals.
    for x in [-6.74,-15.26]:
        for z in [1.72,4.04,6.35]:
            box(m,x,.79,z,.10,1.16,2.0,TEAL)
            box(m,x,.27,z,.16,.14,2.0,GOLD)
            box(m,x,1.95,z,.07,.86,1.98,"30657c")
            for dz in [-.34,.34]:
                box(m,x,1.94,z+dz,.15,.89,.062,CREAM)
        box(m,x,2.64,4,.18,.44,7.35,INK)
        box(m,x,2.91,4,.24,.09,7.45,GOLD)
    for z in (1.72,4.04,6.35):
        star(m,(-6.675,.86,z),(0,0,1),UP,.49,.19,(1,0,0))
    m.save("academy-grounds",double=True)

def pack():
    # Keep the shared torso socket, display-stand pivot and exhaust spacing.
    m = Mesh()
    box(m,0,.895,-.295,.44,.55,.19,INK)
    box(m,0,.91,-.406,.336,.492,.115,TEAL)
    box(m,0,.90,-.47,.268,.40,.06,INK)
    for x in [-.245,.245]:
        drum(m,x,-.362,[(.48,.123,INK),(.53,.125,STEEL),(.616,.098,INK),
                          (.641,.13,ORANGE),(.707,.139,IVORY),(.91,.14,TEAL),
                          (1.026,.14,GOLD),(1.08,.14,RED),(1.144,.137,ORANGE),
                          (1.201,.119,GOLD),(1.239,.074,CREAM),(1.257,.02,CREAM)])
        for y in (.778,.836):
            box(m,x,y,-.498,.116,.024,.016,INK)
        tube(m,(x,.687,-.32),(x*.43,.618,-.30),.045,INK,7)
        tube(m,(x,1.102,-.34),(x*.37,1.19,-.25),.033,INK,7)
    star(m,(0,.947,-.503),(1,0,0),UP,.124,.049,(0,0,-1))
    for i in [-1,0,1]:
        box(m,i*.061,.773,-.503,.044,.042,.015,MINT)
    m.save("pilot-jetpack")


def beacon():
    # Open, double-sided arcs around a suspended compass star.
    m = Mesh()
    for i in range(40):
        a = i*tau/40
        b = (i+.91)*tau/40
        def p(r,t):
            return (r*cos(t),r*sin(t),0)
        m.quad(p(1.50,a),p(1.50,b),p(1.55,b),p(1.55,a),INK,(0,0,1))
        m.quad(p(1.55,a),p(1.55,b),p(1.69,b),p(1.69,a),GOLD if i%5 else IVORY,(0,0,1))
    star(m,(0,0,0),(1,0,0),UP,.78,.265,(0,0,1))
    m.save("academy-star",double=True,emission=[.12,.06,0])


if __name__ == "__main__":
    kit.OUT = Path(__file__).parent
    skyline()
    campus()
    pack()
    beacon()
