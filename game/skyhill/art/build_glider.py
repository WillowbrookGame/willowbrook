"""Build the Skyhill compass wing and removable pilot sling with Python 3."""
from math import cos, sin, tau, sqrt
from build_skyhill_art import Mesh

INK = "16344d"
PETROL = "12596b"
TEAL = "008b9c"
AQUA = "23ced1"
CREAM = "fff2cd"
GOLD = "ffbf32"
ORANGE = "ff7824"
RED = "e63841"
STEEL = "94c3cb"
UP = (0, 1, 0)
TIP = 3.72


def unit(v):
    length = sqrt(sum(c*c for c in v))
    return tuple(c/length for c in v)


def cross(a, b):
    return tuple(a[i-2]*b[i-1] - a[i-1]*b[i-2] for i in range(3))


def tube(mesh, start, end, radius, color, sides=6):
    axis = unit(tuple(b-a for a,b in zip(start,end)))
    u = unit(cross(axis, UP if abs(axis[1]) < .9 else (0,0,1)))
    v = cross(axis, u)
    rings = []
    for p in (start, end):
        rings.append([tuple(p[j]+radius*(u[j]*cos(i*tau/sides)+v[j]*sin(i*tau/sides))
                            for j in range(3)) for i in range(sides)])
    a, b = rings
    for i in range(sides):
        k = (i+1) % sides
        mesh.quad(a[i],a[k],b[k],b[i],color,tuple(x-y for x,y in zip(a[i],start)))
    for i in range(1,sides-1):
        mesh.tri(a[0],a[i],a[i+1],color,tuple(-n for n in axis))
        mesh.tri(b[0],b[i],b[i+1],color,axis)


def panel(x, t, lower=False):
    """Shape the chord from the rounded leading edge to a thin trailing hem."""
    s = abs(x)/TIP
    front = -1.46 + 1.92*s + .14*s**12
    rear = .55 + .60*s - .12*sin(s*tau*.5) - .06*s**16
    depth = 1 - .66*s
    crown = .76 - .20*s**1.6 + .18*s**13
    camber = .19*sin(t*tau*.65) - .075*t
    y = crown + camber*depth
    if lower:
        y -= .025 + (.17*sin(t*tau*.5)**.6 + .04*(1-t))*depth
    return (x, y, front+(rear-front)*t)


def canopy(mesh, side):
    # Each row crosses the half-wing. The four-point compass is sewn directly
    # into the center panels, so even an edge-on view has no floating decal.
    rows = []
    for t, star in [(0,0),(.08,0),(.34,0),(.54,.094),(.63,.365),(.72,.094),
                    (.92,0),(.965,0),(1,0)]:
        xs = (0,star,.45+.17*t,.52+.24*t,1.64-.72*t,2.35-.97*t,
              2.96-1.08*t,3.30-.61*t,3.44-.46*t,3.56-.15*t,TIP)
        rows.append([(side*x,t) for x in xs])
    for lower in (False,True):
        for i, (a,b) in enumerate(zip(rows,rows[1:])):
            star = CREAM if (side > 0) == (i < 4) else GOLD
            colors = (INK if lower else star,INK,CREAM,RED,ORANGE,GOLD,CREAM,AQUA,TEAL,INK)
            if i == 0:
                colors = [RED]*8 + [GOLD,RED]
            elif i == 1:
                colors = (INK,INK,CREAM,RED,RED,ORANGE,GOLD,AQUA,TEAL,RED)
            elif i == 7:
                colors = [INK]*9 + [GOLD]
            for j,color in enumerate(colors):
                points = (a[j],a[j+1],b[j+1],b[j])
                mesh.quad(*(panel(x,t,lower) for x,t in points),color,(0,-1 if lower else 1,0))
    for edge,normal,color in [(rows[0],(0,0,-1),"ae2340"), (rows[-1],(0,0,1),INK),
                              ([r[-1] for r in rows],(side,0,0),GOLD)]:
        for a,b in zip(edge,edge[1:]):
            mesh.quad(panel(*a),panel(*b),panel(*b,True),panel(*a,True),color,normal)


def frame(mesh):
    # Dimensions here are in flight space. The shared Trail rig holds the
    # control bar at +/-28 cm, with room for both hands to shift in a bank.
    bar_y, bar_z = -.654, -.266
    def bar(x):
        return (x,bar_y,bar_z)
    tube(mesh,(0,.69,-1.43),(0,.47,.52),.038,INK,8)
    tube(mesh,(0,.61,-.25),(0,.59,-.04),.076,PETROL,8)
    tube(mesh,bar(-.68),bar(.68),.022,STEEL)
    for s in (-1,1):
        tube(mesh,(s*.035,.60,-.13),bar(s*.554),.031,INK)
        tube(mesh,(s*.46,-.43,-.243),(s*.538,-.62,-.263),.039,TEAL)
        tube(mesh,(s*.525,-.584,-.259),(s*.558,-.661,-.267),.043,GOLD)
        tube(mesh,bar(s*.12),bar(s*.43),.035,INK,8)
        tube(mesh,bar(s*.41),bar(s*.45),.04,GOLD,8)
        # Broad tires on short drop forks reach the existing 85 cm clearance.
        axle = (s*.65,-.733,bar_z)
        tube(mesh,bar(s*.56),axle,.032,STEEL)
        for start,end,radius,color in [(.599,.685,.117,INK),(.591,.693,.073,TEAL),
                                       (.585,.699,.041,GOLD)]:
            tube(mesh,(s*start,*axle[1:]),(s*end,*axle[1:]),radius,color,12)
        tube(mesh,(s*.03,.60,-.1),panel(s*2.42,.22,True),.023,PETROL)
        tube(mesh,bar(s*.55),panel(s*2.42,.22,True),.010,INK,4)


def harness():
    # Origin at the suspension point. Leave the back and shoes uncovered so
    # the child's backpack and outfit read clearly from the chase camera.
    mesh = Mesh()
    for s in (-1,1):
        top = (s*.018,0,0)
        hip = (s*.198,-1.07,0)
        tube(mesh,top,hip,.021,INK,5)
        tube(mesh,(s*.17,-.89,0),(s*.182,-.96,0),.036,GOLD)
        tube(mesh,(s*.182,-.95,0),hip,.03,TEAL)
        tube(mesh,hip,(s*.15,-1.19,0),.037,INK,5)
    tube(mesh,(-.15,-1.19,0),(.15,-1.19,0),.046,PETROL,6)
    mesh.save("pilot-sling")


if __name__ == "__main__":
    wing = Mesh()
    for side in (-1,1):
        canopy(wing,side)
    frame(wing)
    # The store and flight scene share a +Z facing prop, pivot at the wheels.
    wing.p = [(-x/.76,(y+.85)/.76,-z/.76) for x,y,z in wing.p]
    wing.n = [(-x,y,-z) for x,y,z in wing.n]
    wing.save("hang-glider")
    harness()
