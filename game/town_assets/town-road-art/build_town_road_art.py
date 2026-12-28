"""Author the complete Town road grid as Blender color batches.
Run from this folder in Blender background mode. The Town scene owns layout
and physics; this generator only replaces the render surface.
"""
from pathlib import Path
import json, math, random, re, sys
import bpy
from mathutils import Vector

HERE=Path(__file__).resolve().parent
SCENERY=HERE.parents[1]/"town_scenery.tscn"
options = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
FERN = "--fern" in options
BIRCH = "--birch" in options
HOLLOW = "--maple" in options
EXTENSION = HOLLOW or FERN or BIRCH
CEDAR = EXTENSION or "--cedar" in options
bpy.ops.wm.read_factory_settings(use_empty=True)
s=SCENERY.read_text(encoding="utf-8")
pattern=r'^\[node name="(Road_(-?\d+)_(-?\d+))"[^\n]+parent="Roads"[^\n]+\]\s+transform = Transform3D\(([^\n]+)\)'
tiles={}
for name, ix, iz, bits in re.findall(pattern,s,re.M):
    data=list(map(float,bits.split(",")))
    ix,iz=int(ix),int(iz)
    assert tuple(data[-3:])==(ix*12,.015,iz*12), name
    tiles[ix,iz]=name
assert len(tiles)>=60 and len(tiles)==len(set(tiles.values()))
if CEDAR:
    # Local to the block. The last tile replaces Town's (-6,-1) T junction.
    tiles={(i,0): f"Cedar_{i}" for i in range(-3,6 if EXTENSION else 7)}
CARDINAL=((1,0),(0,1),(-1,0),(0,-1))
BANK_TILES={(-5,-3),(-4,-3),(-3,-3)}
# The already approved three-tile Bank feature is retained verbatim.
COLORS={
    "asphalt": (.104,.118,.149), "variation": (.114,.127,.158),
    "gutter": (.153,.177,.189), "slab": (.39,.339,.265),
    "curb": (.52,.473,.394), "joint": (.265,.241,.20),
    "paint": (.91,.872,.753), "yellow": (.86,.57,.192), "iron": (.076,.10,.12),
}
batches={}
Y=.018
TOP=.094

# Use the same block-local survey as cedar_grove.gd and cedar_lane.mjs.
# Insert a 16 m gap between the middle plots. The connector is centred
# at -8. All T junctions are built straight, outside the bending strips.
def street_x(x):
    return x-8+8*max(-1,min(1,x/1.5))

def street_z(x,z,maple):
    side = -1 if maple else 1
    t = max(0,min(1,(27-abs(x))/21))
    weight = 1-.16*max(0,min(5,-side*z-6))
    return z+side*8.5*t*t*(3-2*t)*weight

def polygon(batch,color,points):
    if CEDAR and batch[0] in (0,1,4,6):
        # Bend the long strips at sub-metre intervals. Do not connect
        # the corners of a 12 m tile with one straight asphalt chord.
        maple = EXTENSION and not FERN and batch[0]!=1
        def emit(pts):
            face(batch,color,[(street_x(x),y,street_z(x,z,maple)) for x,y,z in pts])
        if len(points)==4 and points[0][0]==points[1][0] and points[2][0]==points[3][0]:
            a,b,c,d=points
            n=math.ceil(abs(d[0]-a[0])/.65)
            def lerp(p,q,t):
                return tuple(v+(u-v)*t for v,u in zip(p,q))
            for j in range(n):
                emit([lerp(a,d,j/n),lerp(b,c,j/n),lerp(b,c,(j+1)/n),lerp(a,d,(j+1)/n)])
            return
        emit(points)
        return
    face(batch,color,points)

def face(batch,color,points):
    verts,faces,cols=batches.setdefault(batch,([],[],[]))
    pts=[(x,-z,y) for x,y,z in points]
    if (Vector(pts[1])-Vector(pts[0])).cross(Vector(pts[2])-Vector(pts[0])).z<0:
        pts.reverse()
    faces.append(tuple(range(len(verts),len(verts)+len(pts))))
    verts.extend(pts)
    cols.append(COLORS[color])

def box(batch,color,x0,z0,x1,z1,y):
    if x1-x0<.0001 or z1-z0<.0001: return
    polygon(batch,color,[(x0,y,z0),(x0,y,z1),(x1,y,z1),(x1,y,z0)])

def disk(batch,color,x,z,r,y,n=12):
    polygon(batch,color,[(x+r*math.cos(i*math.tau/n),y,z+r*math.sin(i*math.tau/n)) for i in range(n)])

# Intersection of the street edges on the 8.4 m turnaround park circle.
ROUND_X = -46
RADIUS = 8.4
JOIN = ROUND_X + math.sqrt(RADIUS**2 - 4.8**2)

def turnaround(batch):
    angle = math.asin(4.8/RADIUS)
    def section(i):
        a = angle + (math.tau-2*angle)*i/48
        def point(r,h):
            if i in (0,48):
                return (JOIN,h,(1 if i==0 else -1)*(4.8+r-RADIUS))
            return (ROUND_X+r*math.cos(a),h,r*math.sin(a))
        return point
    for i in range(48):
        p,q = section(i),section(i+1)
        polygon(batch,"asphalt",[(ROUND_X,Y,0),p(RADIUS,Y),q(RADIUS,Y)])
        for color,r0,h0,r1,h1 in (
            ("gutter",8.04,Y+.001,8.4,Y+.001),
            ("curb",8.4,Y+.001,8.56,TOP),
            ("slab",8.56,TOP,9.6,TOP)):
            polygon(batch,color,[p(r0,h0),p(r1,h1),q(r1,h1),q(r0,h0)])
    # Close the chord where the two straight lanes meet the circle.
    polygon(batch,"asphalt",[(ROUND_X,Y,0),(JOIN,Y,4.8),(JOIN,Y,-4.8)])

for (ix,iz), label in sorted(tiles.items()):
    if (ix,iz) in BANK_TILES: continue
    x,z=12*ix,12*iz
    batch=(0 if x<-24 else 1 if x<24 else 2,0 if z<0 else 1)
    # Town swaps this tile for the gated Neighborhood Lane at runtime.
    if (ix,iz)==(-6,-1): batch=(-1,-1)
    arms={(dx,dz) for dx,dz in CARDINAL if (ix+dx,iz+dz) in tiles}
    if CEDAR:
        if ix==0: continue  # custom T tile below
        batch = (0,0) if ix>=1 else (4 if EXTENSION else 1,0)
        arms = set(CARDINAL) if ix==6 else {(-1,0),(1,0)}
    if len(arms)<2: raise ValueError(f"unrecognized road topology: {label}")
    grid=(-6,-4.8,4.8,6)
    xgrid=grid
    if CEDAR and ix==-3:
        xgrid=(JOIN-x, JOIN-x, 4.8, 6)
        turnaround((6,0))
    if EXTENSION and ix==5:
        xgrid=(-6,-4.8,4.8,118+2*ROUND_X-JOIN-x)
    paved={(1,1)}|{(1+dx,1+dz) for dx,dz in arms}
    straight=arms in ({(-1,0),(1,0)},{(0,-1),(0,1)})
    vertical=arms=={(0,-1),(0,1)}
    rand=random.Random(3081+ix*131+iz*1759)
    # Mark a few good through-crossings instead of blanketing every junction.
    crossing={(2,-3):3.80,(-2,-1):3.80,(1,1):-3.80,(4,3):-3.80,(0,0):3.80}
    if CEDAR: crossing={(3,0):2.2,(1,0):-3.0}
    cross=crossing.get((ix,iz))
    for i in range(3):
        for j in range(3):
            a,b=x+xgrid[i],x+xgrid[i+1]
            c,d=z+grid[j],z+grid[j+1]
            if a==b: continue
            if (i,j) in paved:
                box(batch,"asphalt",a,c,b,d,Y)
                continue
            # Every sidewalk rectangle owns its own edges. At a corner one
            # bevel tapers to the next, avoiding overlapping coplanar slabs.
            west=(i-1,j) in paved
            east=(i+1,j) in paved
            north=(i,j-1) in paved
            south=(i,j+1) in paved
            aa,bb=a+.16*west,b-.16*east
            cc,dd=c+.16*north,d-.16*south
            cuts=[aa,bb] if not vertical else [cc,dd]
            length=cuts[-1]-cuts[0]
            if length>1.8:
                start,end=cuts[0],cuts[-1]
                cuts=sorted([start,end]+[t for q in range(1,math.ceil(length/2.4)) for t in (
                    start+q*length/math.ceil(length/2.4)-.013,start+q*length/math.ceil(length/2.4)+.013)])
            for f,g in zip(cuts,cuts[1:]):
                if vertical: box(batch,"slab" if g-f>.03 else "joint",aa,f,bb,g,TOP)
                else: box(batch,"slab" if g-f>.03 else "joint",f,cc,g,dd,TOP)
            for active,side,edge,inner,l,r in (
                (west,"x",a,aa,c,d),(east,"x",b,bb,c,d),
                (north,"z",c,cc,aa,bb),(south,"z",d,dd,aa,bb)):
                if not active: continue
                def bevel(u,v,low0,low1):
                    # Cedar has grass below the road instead of a paved base.
                    # Join the bevel to its gutter so grass cannot show through.
                    if CEDAR:
                        low0 = low1 = Y+.001
                    pts=[(edge,low0,u),(inner,TOP,u),(inner,TOP,v),(edge,low1,v)]
                    if side=="z": pts=[(z,y,x) for x,y,z in pts]
                    polygon(batch,"curb",pts)
                if cross is not None and (side=="x")==vertical:
                    mid=(z if vertical else x)+cross
                    e0,e1=mid-.88,mid+.88
                    bevel(l,e0,.071,.071)
                    bevel(e0,e0+.20,.071,Y+.01)
                    bevel(e0+.20,e1-.20,Y+.01,Y+.01)
                    bevel(e1-.20,e1,Y+.01,.071)
                    bevel(e1,r,.071,.071)
                    for u in range(7):
                        t=mid+(u-3)*.165
                        t2=inner+(inner-edge)*.68
                        disk(batch,"yellow",t2 if vertical else t,t if vertical else t2,.036,TOP+.002,6)
                else: bevel(l,r,.071,.071)
                if side=="x":
                    gl,gr=(edge-.36,edge) if west else (edge,edge+.36)
                    box(batch,"gutter",gl,l,gr,r,Y+.001)
                else:
                    gt,gb=(edge-.36,edge) if north else (edge,edge+.36)
                    box(batch,"gutter",l,gt,r,gb,Y+.001)
    # Restrained color mottling, not a unique texture per road segment.
    for n in range(14):
        u,v=rand.uniform(-4.27,4.27),rand.uniform(-4.27,4.27)
        if CEDAR and x+u<JOIN: continue
        box(batch,"variation",x+u,z+v,x+u+rand.uniform(.045,.24),z+v+.039,Y+.002)
    if straight:
        for a in (-4.75,-1.58,1.59,4.76):
            if CEDAR and (x+a-.57<JOIN or x+a+.57>x+xgrid[-1]): continue
            if cross is not None and abs(a-cross)<1.37: continue
            if vertical: box(batch,"yellow",x-.042,z+a-.57,x+.042,z+a+.57,Y+.004)
            else: box(batch,"yellow",x+a-.57,z-.042,x+a+.57,z+.042,Y+.004)
        if cross is not None:
            for n in range(11):
                t=(n-5)*.77
                if vertical: box(batch,"paint",x+t-.215,z+cross-.455,x+t+.215,z+cross+.455,Y+.004)
                else: box(batch,"paint",x+cross-.455,z+t-.215,x+cross+.455,z+t+.215,Y+.004)
        if (ix+iz)%3==0:
            dx,dz=(4.53,-.95) if vertical else (-.95,-4.53)
            box(batch,"iron",x+dx-.22,z+dz-.13,x+dx+.22,z+dz+.13,Y+.006)
            for n in range(5):
                u=x+dx+(n-2)*.071
                box(batch,"gutter",u-.010,z+dz-.09,u+.010,z+dz+.09,Y+.007)
    elif (ix+iz)%2==0:
        disk(batch,"iron",x+.65,z+1.23,.25,Y+.004)
        disk(batch,"gutter",x+.65,z+1.23,.196,Y+.005)

# The pond is a single opaque batch beside Maple's green. The water,
# lily pads, stones and duck family need only the existing street shader.
if CEDAR:
    direction=1 if EXTENSION and not FERN else -1
    center=58*direction
if EXTENSION:
    batch_id=(2,0)
    COLORS.update(water=(.044,.39,.50), shallow=(.10,.58,.60), shore=(.66,.49,.25),
                  leaf=(.16,.49,.19), lily=(.99,.36,.35), white=(.98,.91,.65),
                  bill=(.99,.35,.03),head=(.02,.23,.16),reed=(.37,.55,.10))
    def oval(color,x,z,w,d,y):
        polygon(batch_id,color,[(x+w*math.cos(i*math.tau/36),y,z+d*math.sin(i*math.tau/36)) for i in range(36)])
    def lump(color,x,y,z,w,h,d):
        def band(level):
            return [(x+w*math.cos(k*math.tau/8)*math.cos(level),y+h*math.sin(level),
                     z+d*math.sin(k*math.tau/8)*math.cos(level)) for k in range(8)]
        bottom=band(-1.23)
        for angle in (0,.86,1.34):
            top=band(angle)
            for j in range(8):
                # Winding faces out for the lower half as well.
                verts,faces,cols=batches.setdefault(batch_id,([],[],[]))
                pts=[bottom[j-1],top[j-1],top[j],bottom[j]]
                faces.append(tuple(range(len(verts),len(verts)+4)))
                verts.extend((a,-c,b) for a,b,c in pts)
                cols.append(COLORS[color])
            bottom=top
        polygon(batch_id,color,bottom)
    if HOLLOW:
        oval("shore",0,0,5,3.7,.024)
        oval("shallow",0,0,4.74,3.45,.031)
        oval("water",0,0,4.30,3.14,.036)
        for i in range(3):
            x,z=1.45-i*1.18,.4-i*.32
            k=1 if i==0 else .65
            oval("shallow",x,z,.69*k,.37*k,.042)
            lump("white" if not i else "yellow",x,.20*k,z,.48*k,.29*k,.29*k)
            lump("head" if not i else "yellow",x+.29*k,.53*k,z,.22*k,.23*k,.21*k)
            lump("bill",x+.52*k,.50*k,z,.13*k,.064*k,.13*k)
            for side in [-1,1]: lump("iron",x+.39*k,.60*k,z+side*.184*k,.035*k,.035*k,.035*k)
        for i in range(9):
            a=i*2.41
            x,z=math.cos(a),math.sin(a)
            disk(batch_id,"leaf",3.3*x,2.35*z,.33,.052,9)
            if i%2: lump("lily",3.3*x,.12,2.35*z,.16,.13,.14)
            lump("slab",4.9*x,.07,3.6*z,.41,.24,.33)
            for j in range(3):
                lump("reed",4.67*x+.13*j,.21,3.46*z,.066,.32+.08*j,.06)

    # A single canopy batch frames the horizon behind the lots. Keep the
    # approach clear so the sign, parking pads and front doors stay readable.
    batch_id=(3,0)
    COLORS.update(bark=(.25,.115,.056), amber=(.93,.36,.055), honey=(.99,.58,.095),
                  copper=(.72,.17,.045), lime=(.52,.70,.12), moss=(.19,.48,.14))
    rand=random.Random(146)
    COLORS.update(ivory=(.95,.89,.72),mark=(.12,.09,.085),wood=(.44,.225,.085),
                  timber=(.61,.34,.15),violet=(.47,.24,.82),daisy=(1,.94,.75),spruce=(.075,.32,.16))
    def beam(color,x,y,z,w,h,d):
        bottom=[(x+i*w/2,y,z+j*d/2) for i,j in ((-1,-1),(-1,1),(1,1),(1,-1))]
        top=[(a,b+h,c) for a,b,c in bottom]
        face(batch_id,color,top)
        for j in range(4):
            face(batch_id,color,[bottom[j-1],bottom[j],top[j],top[j-1]])
    def tree(x,z,h):
        if BIRCH:
            beam("ivory",x,0,z,.046*h,h*.75,.046*h)
            for k in range(4):
                beam("mark",x+(-1)**k*.009*h,h*(.09+k*.114),z,.032*h,.011*h,.048*h)
            lump(rand.choice(["lime","moss","honey"]),x,.66*h,z,h*.23,h*.33,h*.22)
            lump("lime",x-.06*h,.85*h,z,h*.16,h*.22,h*.16)
            return
        tint=rand.choice(["amber","copper","lime","moss"])
        if FERN: tint=rand.choice(["spruce","moss"])
        light="lime" if tint in ("lime","moss") else "honey"
        lump("bark",x,h*.28,z,h*.052,h*.34,h*.052)
        lump(tint,x,h*.65,z,h*.4,h*.32,h*.37)
        lump(light,x-.10*h,h*.82,z+.06*h,h*.29,h*.25,h*.30)
        lump(tint,x+.26*h,h*.62,z-.06*h,h*.24,h*.21,h*.25)
    for side in (-1,1):
        for x in range(-42,57,8):
            if abs(street_x(x)+8)>10:
                tree(street_x(x),street_z(x,side*rand.uniform(18,21),not FERN),rand.uniform(6.8,10))
        for x in range(-39,52,8):
            if side==-direction and abs(x)<3: continue
            tree(street_x(x),center+side*rand.uniform(35,39),rand.uniform(7,11))
        for x in (-31,-21,-13,12,21,33):
            tree(x-8,center+side*4,rand.uniform(4.1,6.3))
        for x in (-15,3,21,38):
            if abs(street_x(x)+8)<10: continue
            tree(street_x(x),street_z(x,side*9.9,not FERN),rand.uniform(4.5,5.7))
    for z in (-20,-12,12,20) if BIRCH else ():
        tree(-80,z,rand.uniform(7,9))

if CEDAR:
    if EXTENSION:
        # A straight replacement for Cedar's end cap. Its western edge
        # shares a chord with the first Maple tile.
        bridge=(1,0)
        lo,hi=2*ROUND_X-JOIN,JOIN
        box(bridge,"asphalt",lo,-4.8,hi,4.8,Y)
        for side in (-1,1):
            for color,u,v,h in (("slab",4.94,6,TOP),("gutter",4.44,4.8,Y+.001),("curb",4.8,4.94,TOP)):
                box(bridge,color,lo,min(side*u,side*v),hi,max(side*u,side*v),h)
        for x in range(-51,-39,3):
            box(bridge,"yellow",x-.56,-.045,x+.56,.045,Y+.004)

    # Approach and common are joined by a two-way road with flared mouths.
    # Work in metres from the centre of the T, positive toward the houses.
    junction=(4 if EXTENSION else 1,0)
    def pave(color,left,right,start,end,y):
        z0,z1=sorted((direction*start,direction*end))
        face(junction,color,[(x-8,y,z) for x,z in ((left,z0),(left,z1),(right,z1),(right,z0))])
    def kerb(a,b,normal):
        for material,u,v,h,k in (("gutter",-.25,0,Y+.002,Y+.002),("curb",0,.16,Y+.002,TOP),("slab",.16,1.2,TOP,TOP)):
            def corner(p,r,height):
                return (p[0]-8+r*normal[0],height,direction*(p[1]+r*normal[1]))
            face(junction,material,[corner(a,u,h),corner(a,v,k),corner(b,v,k),corner(b,u,h)])
    pave("asphalt",-14,14,-13.3,-3.7,Y)
    kerb((-14,-13.3),(14,-13.3),(0,-1))
    pave("asphalt",-4,4,-3.7,42,Y)
    for side in (-1,1):
        kerb((side*6,-3.7),(side*14,-3.7),(0,1))
        kerb((side*4,-1.7),(side*4,40),(side,0))
        # Quarter-circle curb returns cut into the sidewalks at both ends.
        for edge,d in ((-3.7,1),(42,-1)):
            def point(i,r,h):
                a=math.pi*.5*i/10
                return (side*(6-r*math.sin(a))-8,h,direction*(edge+d*(2-r*math.cos(a))))
            for j in range(10):
                face(junction,"asphalt",[(side*4-8,Y,edge*direction),point(j,2,Y),point(j+1,2,Y)])
                for mat,r,t,h,k in (("gutter",2.25,2,Y+.002,Y+.002),("curb",2,1.84,Y+.002,TOP),("slab",1.84,.8,TOP,TOP)):
                    face(junction,mat,[point(j,r,h),point(j,t,k),point(j+1,t,k),point(j+1,r,h)])
    for x in (-12,-9,9,12):
        pave("yellow",x-.56,x+.56,-8.545,-8.455,Y+.004)
    for t in range(4,39,3):
        pave("yellow",-.045,.045,t,t+1.1,Y+.004)
    for t in (.5,38.8):
        for j in range(10):
            x=(j-4.5)*.74
            pave("paint",x-.19,x+.19,t-.43,t+.43,Y+.004)
    for side in (-1,1):
        x=side*2
        pave("paint",x-1.68,x+1.68,1.65 if side==direction else 37.45,1.85 if side==direction else 37.65,Y+.004)

    street=(5,0)
    COLORS.update(path=(.63,.52,.35), border=(.45,.34,.20),grass=(.34,.56,.23))
    points=[]
    for j,(x,z) in enumerate(((42,3),(-52,3),(-52,-3),(42,-3))):
        for k in range(17):
            a=(j+k/16)*math.pi/2
            points.append((x,z,math.cos(a),math.sin(a)))
    def ring(v,r,y):
        x,z,u,w=v
        return x+r*u,y,center+z+r*w
    def strip(p,q,lo,hi,y,h,color):
        face(street,color,[ring(p,lo,y),ring(q,lo,y),ring(q,hi,h),ring(p,hi,h)])
    for j,p in enumerate(points):
        q=points[(j+1)%len(points)]
        a,b=ring(p,9,Y),ring(q,9,Y)
        mouth=abs(a[0]-b[0])>40 and (a[2]-center)*direction<0
        strip(p,q,5,13,Y,Y,"asphalt")
        strip(p,q,5,5.3,Y+.001,Y+.001,"gutter")
        strip(p,q,4.8,5,TOP,Y+.001,"curb")
        strip(p,q,3.6,4.8,TOP,TOP,"slab")
        if mouth:
            for left,right in ((-44,-6),(6,50)):
                kerb((left,42),(right,42),(0,-1))
        else:
            strip(p,q,12.7,13,Y+.001,Y+.001,"gutter")
            strip(p,q,13,13.2,Y+.001,TOP,"curb")
            strip(p,q,13.2,14.4,TOP,TOP,"slab")
        if abs(a[0]-b[0])>40:
            sign=1 if a[2]>center else -1
            for x in range(-50,43,3):
                if min(abs(x+25),abs(x-9))>1 and (not mouth or abs(x+8)>5):
                    box(street,"yellow",x-.56,a[2]-.045,x+.56,a[2]+.045,Y+.004)
            for x in (-25,9):
                for k in range(10):
                    t=a[2]+(k-4.5)*.75
                    box(street,"paint",x-.42,t-.2,x+.42,t+.2,Y+.004)
                t=center+sign*6.7
                box(street,"path",x-.83,min(t,center),x+.83,max(t,center),.038)
        elif j%4==1:
            strip(p,q,8.95,9.05,Y+.003,Y+.003,"yellow")
    # Both ends turn beyond the entire frontage, including the
    # 2.84 m flared driveway lips. Keep the corner curbs continuous.
    for lo,hi in ((-45,-15),(-1,35)) if HOLLOW else ((-45,35),):
        box(street,"path",lo,center-.8,hi,center+.8,.034)
    # A sand play area and a shoreline footpath use the street palette.
    if not EXTENSION:
        disk(street,"path",-7.75,center,5.25,.037,32)
    elif HOLLOW:
        for j in range(48):
            def rim(k,r):
                a=math.tau*k/48
                return -8+7.9*r*math.cos(a),.041,center+5.15*r*math.sin(a)
            face(street,"path",[rim(j,1),rim(j+1,1),rim(j+1,1.16),rim(j,1.16)])

    # Both greens keep the path clear between the two crosswalks. Only
    # plant in the common and outside the permanent residential footprints.
    if FERN or BIRCH:
        batch_id=street
        def rail(x,z,n,spacing):
            for j in range(n+1):
                beam("wood",x+j*spacing,0,z,.17,1,.17)
                beam("timber",x+j*spacing,1,z,.18,.07,.18)
            for y in (.32,.75):
                beam("timber",x+n*spacing/2,y,z,n*spacing,.14,.11)
    if FERN:
        for side in (-1,1):
            for x in (-20,-4):
                rail(x,center+side*2,4,2)
            for x in (-40,-33,-18,-13,-8,-3,2,18,24,30):
                for j in range(10):
                    u=x+rand.uniform(-2,2)
                    v=center+side*rand.uniform(2.3,5.4)
                    h=rand.uniform(.31,.68)
                    beam("reed",u,0,v,.055,h,.055)
                    color=rand.choice(["violet","lily","daisy","yellow"])
                    disk(street,color,u,v,.17,h,6)
                    disk(street,"honey",u,v,.075,h+.008,5)
                    for sign in (-1,1):
                        face(street,color,[(u-.15,h,v),(u,h-.13,v+.11*sign),(u+.15,h,v)])
    if BIRCH:
        # A shallow stream under the plank walk, ending in two reed pools.
        def course(v,w,y):
            return (-8+.8*math.sin(v*.85)+w,y,center+v)
        for width,y,color in ((1.9,.042,"shore"),(1.65,.046,"shallow"),(1.24,.05,"water")):
            for k in range(-10,10):
                face(street,color,[course(v,w,y) for v,w in
                    ((k/2,-width),(k/2,width),(k/2+.5,width),(k/2+.5,-width))])
            for side in (-1,1):
                x,_,z=course(side*5,0,y)
                oval(color,x,z,width+.4,width*.67,y+.001)
        for side in (-1,1):
            rail(-11,center+side*1.12,4,1.5)
            for k in range(16):
                x,_,z=course(side*rand.uniform(2,5),rand.choice([-1,1])*rand.uniform(1.7,2.1),0)
                lump("reed" if k%3 else "slab",x,.14,z,.13,rand.uniform(.2,.52),.12)
        for j in range(18):
            beam("wood" if j%3==0 else "timber",-11+(j+.5)/3,.04,center,.327,.075,2.32)

    # Distant banks cover the horizon through the spaces between homes.
    # Small flowering shrubs frame the two walks, outside driveway flares.
    COLORS.update(bank=(.16,.36,.22), far_bank=(.13,.29,.24), fern=(.11,.33,.08),
                  sage=(.24,.48,.11), bloom=(.97,.48,.18), aster=(.92,.35,.48))
    def mound(x,y,z,w,h,d,color,n=6):
        points=[(x+w*math.cos(k*math.tau/n),y,z+d*math.sin(k*math.tau/n)) for k in range(n)]
        rim=[(x+.65*(u-x),y+h*.78,z+.65*(v-z)) for u,_,v in points]
        for j in range(n):
            face((5,0),color,[points[j-1],points[j],rim[j],rim[j-1]])
            face((5,0),color,[rim[j-1],rim[j],(x,y+h,z)])
    rand=random.Random(351 if EXTENSION else 422)
    for sign in (-1,1):
        # Only the outer bank belongs here. An opposite bank can intrude
        # on the adjacent loop when viewed past the seam.
        for j in range(7 if sign==direction else 0):
            x=-51+j*14+rand.uniform(-3,3)
            mound(x,-1,sign*(114+j%2*6),18,rand.uniform(6,13),9,
                  "bank" if j%2==0 else "far_bank",9)
        for x in (-30,14):
            # Keep the front of the green open to the street.
            z=center+sign*4.6
            for j in range(4):
                u=x-.9+j*.57
                v=z+rand.uniform(-.2,.2)
                height=rand.uniform(.45,.77)
                mound(u,0,v,.55,height,.44,"fern" if j%2 else "sage")
                for k in (-1,1):
                    mound(u+.21*k,height*.8,v-.13*sign,.105,.12,.105,
                          "aster" if EXTENSION else "bloom",4)
    # Keep the original concrete, brick joints and curb flares. Bake eight
    # pads as a single surface so the mouths follow the new curb exactly.
    pad=HERE.parents[1]/"home/neighborhood/driveway_art/neighborhood-driveway.glb"
    bpy.ops.import_scene.gltf(filepath=str(pad))
    for obj in list(bpy.context.scene.objects):
        if obj.type=="MESH":
            for poly in obj.data.polygons:
                mat=obj.data.materials[poly.material_index]
                COLORS[mat.name]=tuple(mat.diffuse_color[:3])
                original=[obj.matrix_world @ obj.data.vertices[j].co for j in poly.vertices]
                for x in (-36.1,-18.1,15.9,33.9):
                    for sign in (-1,1):
                        pts=[]
                        for u,v,h in original:
                            # Shorten the old lip where it projected into the travel lane.
                            px,pz=x-sign*u,sign*(10.6+v+.72*max(0,-v-5.8))
                            pts.append((px,h+.045,center+sign*12+pz))
                        face((7,0) if EXTENSION else (5,0),mat.name,pts)
        bpy.data.objects.remove(obj,do_unlink=True)

material=bpy.data.materials.new("Town street palette")
material.use_nodes=True
mat=material.node_tree.nodes.get("Principled BSDF")
mat.inputs["Roughness"].default_value=.94
source=material.node_tree.nodes.new("ShaderNodeVertexColor")
source.layer_name="StreetColor"
material.node_tree.links.new(source.outputs["Color"],mat.inputs["Base Color"])
count=0
for (column,row),(verts,faces,colors) in sorted(batches.items()):
    name="NeighborhoodRoadTile" if (column,row)==(-1,-1) else f"TownRoad_{column}_{row}"
    if CEDAR: name = "Approach" if column==0 else "ParkStreet"
    if CEDAR and column==6: name="Turnaround"
    if CEDAR and column==5: name="Frontages"
    if EXTENSION: name = ("MapleEast","CedarLink","DuckPond","Canopy","MapleWest","Frontages","Turnaround","Driveways")[column]
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    attrs=mesh.color_attributes.new(name="StreetColor",type="FLOAT_COLOR",domain="CORNER")
    mesh.color_attributes.active_color=attrs
    # Match the original Bank variant: Blender's material factors are
    # linear but Godot Compatibility's vertex-color multiplier is RGB.
    def display(c):
        return 12.92*c if c<=.0031308 else 1.055*(c**(1/2.4))-.055
    for p,col in zip(mesh.polygons,colors):
        col=tuple(display(c) for c in col)
        for loop in p.loop_indices: attrs.data[loop].color=(*col,1)
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(material)
    count+=sum(len(p.vertices)-2 for p in mesh.polygons)
assert count<(29000 if EXTENSION else 12000), count
asset = "fern-road-art.glb" if FERN else "birch-road-art.glb" if BIRCH else "maple-road-art.glb" if EXTENSION else "cedar-road-art.glb" if CEDAR else "town-road-art.glb"
bpy.ops.export_scene.gltf(filepath=str(HERE/asset),export_format="GLB",
                         export_yup=True,export_animations=False)
if not CEDAR:
    (HERE/"road_tiles.json").write_text(json.dumps({"tiles":sorted(tiles.values()),"triangles":count,"chunks":len(batches)},indent=2)+"\n",encoding="utf-8")
print(asset,len(tiles),"tiles;",count,"triangles;",len(batches),"batches")
