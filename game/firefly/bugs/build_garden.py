"""Build the Moonwater Conservatory in metres using Godot axes.
Blender --background --factory-startup --python game/firefly/bugs/build_garden.py
A handful of vertex-painted batches keeps the many leaded panes, plants and
lamps affordable on the web. The brook, petals and lanterns move in Godot.
"""
import bpy
import sys
import json
from pathlib import Path
from math import pi, tau, cos, sin, sqrt
from random import Random
from functools import lru_cache
from mathutils import Vector as V

OUT = Path(__file__).parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(OUT))
from build_bugs import Part, angles, xyz
import build_borders

plan = json.loads((OUT.parents[1]/"network/browser/bug_catalog.json").read_text())["museum"]
rng = Random(2210)
random, pick, rand = rng.random, rng.choice, rng.uniform
bpy.ops.wm.read_factory_settings(use_empty=True)
UP = V((0,1,0))
IRON, MINT, GOLD, BRASS = "143649","267375","ffcc70","b66b49"
GLOW, WHITE, BARK, ROSE = "ffea97","fff4d2","6e3e48","ff86ac"
foliage = ["14776d","259477","64b65e","25aa89","8bc767","20635d"]


def ring(t,r=1):
    return V((r*cos(t),0,r*sin(t)))


@lru_cache(None)
def rgb(c):
    return [((int(c[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4)]


class Batch(Part):
    def finish(self):
        # Use point colors. Weld identical painted vertices within each batch.
        indexes, points, colors, faces = {}, [], [], []
        for face, color in zip(self.faces,self.paint):
            row = []
            for j in face:
                p = tuple(round(a,4) for a in self.verts[j])
                key = (p,color)
                if key not in indexes:
                    indexes[key] = len(points)
                    points.append(p)
                    colors.extend(rgb(color)+[1])
                if indexes[key] not in row:
                    row.append(indexes[key])
            if len(row)>=3:
                faces.append(row)
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(points,[],faces)
        mesh.validate()
        layer = mesh.color_attributes.new(name="Pigment", type="BYTE_COLOR",domain="POINT")
        layer.data.foreach_set("color", colors)
        obj = bpy.data.objects.new(self.name,mesh)
        bpy.context.collection.objects.link(obj)
        print(self.name,len(mesh.vertices),len(mesh.polygons))

    def disk(self, at, rx, rz, c, n=32, inner=0):
        rim = [V(at)+V((rx*cos(t),0,rz*sin(t))) for t in angles(n)]
        core = [V(at).lerp(p,inner) for p in rim]
        self.strip(rim,core,c)

    def gem(self, at, w, h, color, n=6):
        at=V(at)
        rim = [at+ring(t,w) for t in angles(n)]
        for j,p in enumerate(rim):
            for d in [-1,1]:
                self.face([p,rim[j-1],at+UP*(d*h)],color)

    def box(self, at, size, c):
        x,y,z=at
        w,h,d=[a/2 for a in size]
        bottom = [(x+i*w,y-h,z+j*d) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
        top = [(x,y+h,z) for x,_,z in bottom]
        self.strip(bottom,top,c)
        self.face(top,c)
        self.face(bottom,c)


stone=Batch("Gallery")
glass=Batch("Opal")
garden=Batch("Garden")
light=Batch("Lights")
water=Batch("Brook")
fall=Batch("Falls")
petals=Batch("Petals")
# Floor tiles under a scalloped grass carpet. Walkable low crossings sit on
# the foundation so keyboard movement and automatic camera clearance stay smooth.
for x in range(-20,20,2):
    for z in range(-18,18,2):
        stone.face([(x,-.026,z),(x+2,-.026,z),(x+2,-.026,z+2),(x,-.026,z+2)],
                   pick(["437f71","407a6b","3c796b","468372"]))
for side in [-1,1]:
    for j in range(3):
        stone.disk((side*11,-.021,9*(j-1)),7.55,5.57,"4d946c")
for x in [-15.6,0,15.6]:
    for j in range(-17,17):
        if x==0 and -15<=j<3 and j not in range(-7,-4): continue
        for k in [-1,0,1]:
            stone.box((x+k*1.16,-.045,j+.5),(1.142,.09,.982),pick(["d49971","e6ae7e","d99f72","eebc84"]))
        for s in [-1,1]:
            stone.box((x+s*1.84,-.05,j+.5),(.22,.09,1),BARK)
            stone.box((x+s*1.84,.001,j+.5),(.055,.012,1),GOLD)
for z in [-13.9,-5.7,4.9,13.6]:
    for j in range(-16,16):
        for k in [-1,0,1]:
            stone.box((j+.5,-.038,z+k*.98),(.983,.09,.963),pick(["bf866c","dc9b73","e8a377","d59575"]))
        for s in [-1,1]:
            stone.box((j+.5,-.04,z+s*1.5),(1,.09,.16),BRASS)
            stone.box((j+.5,.011,z+s*1.5),(1,.012,.046),GOLD)
# Central pool, curving brook and waterfall.
def stream(t):
    return .68*sin(t*.61),1.4+.28*cos(t*1.3)+2.8*max(0,1-((t+1.1)/3.9)**2)**.55
for j in range(81):
    z=-17.6+j*.25
    mid,r=stream(z)
    row=[V((mid+s*r,.013,z)) for s in [-1,1]]
    if j:
        water.face([*prev,*row[::-1]],"36c8c9")
    prev=row
    if abs(z+5.7)<1.75 or abs(z+13.9)<1.7:continue
    for p in row:
        if j%2==0:garden.oval(p,(rand(.24,.48),rand(.16,.34),rand(.34,.58)),pick(["647784","6c9187","476274"]),6,3)
        if random()<.18:
            p=p.lerp(V((mid,.02,z)),rand(.29,.84))
            garden.disk(p+UP*.024,.31,.27,"319770",8)
            light.gem(p+UP*.12,.12,.128,pick([ROSE,GLOW]))
for z in [-13.9,-5.7]:
    for i in range(-6,7):
        stone.box((i*.53,.035,z),(.51,.083,2.72),"a56853" if i%2 else "bb7854")
    for side in (-1,1):
        for i in (-3,3):
            p=V((i,.03,z+side*1.37))
            stone.rod(p,p+UP*.83,.094,IRON,n=6)
            light.gem(p+UP*.89,.156,.21,GLOW)
        stone.rod((-3,.61,z+side*1.37),(3,.61,z+side*1.37),.062,BRASS)
for i in range(47):
    x=rand(-5.3,5.3)
    p=V((x,rand(0,3.7)*(1-abs(x)*.1),-16.65+rand(-.95,.68)))
    radii=(rand(.62,1.6),rand(.68,1.38),rand(.56,1.04))
    p.x=max(-4.95+radii[0],min(4.95-radii[0],p.x))
    garden.oval(p,radii,pick(["32536a","586483","3e706d"]),7,4)
for i in range(15):
    x=i*.235-1.64
    y=4.5-.4*abs(x)+rand(-.18,.18)
    fall.face([(x,y,-16.38),(x+.25,y,-16.38),(x+.25,0,-15.1),(x,0,-15.1)],"76eff1")
    light.oval((x,.13,-15.18),(.4,.32,.36),"b0ffff",6,3)

# Tall bowed glass barrel with double ribs and a divided ridge.
def arch(a,z,offset=0.):
    return V(((20-offset)*cos(a),6.3+(10-offset)*sin(a),z))

for i in range(24):
    a,b=pi*i/24,pi*(i+1)/24
    for j in range(9):
        z=-18+4*j
        glass.face([arch(a,z),arch(a,z+4),arch(b,z+4),arch(b,z)],pick(["1f416f","26487d","38628c","2b517b"]))
    stone.rod(arch(a,-18),arch(a,18),.09,IRON,n=5)
for z in range(-18,19,4):
    for r,w,c in ((.11,.135,IRON),(.32,.049,GOLD)):
        stone.line([arch(k*pi/32,z,r) for k in range(33)],w,c,5)
    for s in [-1,1]:
        base=V((s*19.87,0,z))
        stone.rod(base,base+UP*6.5,.22,IRON)
        for h in (1.26,5.9,6.34):stone.rod(base+UP*h,base+UP*(h+.16),.32,GOLD)
        stone.line([(s*19.8,3.52,z),(s*18.81,6.6,z),(s*17.2,8.24,z),(s*14.6,9.84,z)],.135,MINT)
        for x,y in ((18.98,7.67),(17.76,9.01),(16.1,10.18)):
            light.gem((s*x,y,z),.21,.53,GLOW)
# Etched fanlights with a stepped dusk gradient, a band of distant peaks
# and little rising stars. No transparent sorting against the wing membranes.
for side in [-1,1]:
    for end in [True,False]:
        depth=18 if end else 20
        def point(x,y,d=0):
            return V((x,y,side*(depth-d))) if end else V((side*(depth-d),y,x))
        length=20 if end else 18
        if end:
            for i in range(24):
                a,b=arch(i*pi/24,18*side),arch((i+1)*pi/24,18*side)
                glass.face([a,b,point(0,6.29)],pick(["245381","2c6287","23577a"]))
                stone.rod(a,point(0,6.29,.01),.048,MINT,n=5)
        # Distant pine silhouettes and two continuous rolling ridges.
        # Each layer has its own depth so the view through the glass is stable.
        sky=Random(637+side+depth)
        for layer,c in enumerate(["78587b","435878","225064"]):
            d=.031+.027*layer
            def ridge(x):
                return 3.14-.53*layer+.53*sin(.57*x+layer*2)+.15*sin(x*1.78)
            for k in range(length*4):
                x=-length+k*.5
                glass.face([point(x,1,d),point(x+.5,1,d),point(x+.5,ridge(x+.5),d),point(x,ridge(x),d)],c)
                if layer==2 and sky.random()<.8:
                    for tier in range(3):
                        y=ridge(x)-.21+.18*tier
                        w=.35-.058*tier
                        glass.face([point(x-w,y,.102),point(x+w,y,.102),point(x,y+.63,.102)],c)
        for j in range(-length,length,4):
            for k,c in enumerate(["437d81","75bfb5","ffbd90","d88790","9c80aa","6179a9","456c96"]):
                y=k*.906
                glass.face([point(j,y),point(j+4,y),point(j+4,y+.906),point(j,y+.906)],c)
            for k in [0,2]:
                x=j+k
                stone.rod(point(x,1,.13),point(x,6.36,.13),.14 if not k else .066,IRON)
                for s in [-1,1]:
                    stone.line([point(x+1+s*cos(a),4.31+1.83*sin(a),.15) for a in [0,.48,.95,1.33,1.57]],.048,GOLD,5)
                light.gem(point(x+1,5.43,.21),.154,.36,GLOW)
        for h,r,c in ((1.21,.156,IRON),(1.4,.046,GOLD),(4.36,.068,MINT),(6.27,.126,IRON)):
            stone.rod(point(-length,h,.15),point(length,h,.15),r,c)
        stone.box(point(0,.58,.03),(length*2,1.25,.38) if end else (.38,1.25,length*2),MINT)

# Stained glass monarch over the head of the spring.
def rose(x,y,d=0):
    return V((x,y+9.25,-17.51+d))
for i,t in enumerate(angles(48)):
    a,b=rose(5.85*cos(t),5.85*sin(t)),rose(5.85*cos(t+tau/48),5.85*sin(t+tau/48))
    glass.face([rose(0,0),a,b],"19587b" if i%2 else "216782")
    stone.rod(a,b,.122,GOLD)
    light.gem(a+V((0,0,.07)),.103,.138,GLOW)
for s in [-1,1]:
    for k,outline in enumerate([[(.12,0),(.75,1.66),(2.19,3.22),(4.22,3.54),(4.52,2.02),(4,1.09),(2.4,.24),(.64,-.15)],
                                [(.14,-.04),(1.92,.08),(3.85,.73),(3.73,-.88),(2.42,-2.59),(1.86,-3.74),(.67,-2.47)]]):
        heart=rose(1.67*s,.88 if not k else -1.05,.07)
        rim=[rose(x*s,y,.08) for x,y in outline]
        for i,p in enumerate(rim):
            q=rim[i-1]
            v,w=p.lerp(heart,.25),q.lerp(heart,.25)
            glass.face([p,q,w,v],["ffa34d","ffdc74","f1798c"][i%3])
            light.face([heart,v,w],(["5ceddf","96ffdf","30becf"] if not k else ["ff95c5","f27295","ffbb85"])[i%3])
            stone.rod(p,q,.088,IRON, n=5)
            stone.rod(p,heart,.044,IRON,n=4)
            stone.rod(v,w,.045,BRASS,n=4)
        light.gem(heart+V((0,0,.11)),.46,.56,GLOW)
    stone.line([rose(0,.87,.22),rose(s*.32,1.93,.22),rose(s*.87,2.54,.22)],.085,IRON)
    light.gem(rose(s*.87,2.54,.22),.16,.16,WHITE)
stone.oval(rose(0,-.25,.21),(.315,1.65,.25),IRON,8,6)
light.oval(rose(0,.95,.23),(.28,.28,.24),GLOW,8,4)
# Emblem mosaic in the arrival court.
for z,rx in [(11.55,2.89),(5.4,1.51)]:
    for k,c in enumerate([BARK,GOLD,IRON,MINT,IRON]):
        stone.disk((0,.024+k*.003,z),rx*(1-.052*k),rx*(1-.052*k),c,48)
    for i,t in enumerate(angles(16)):
        p=V((0,.038,z))
        u=ring(t,rx*.76)
        stone.leaf(p+u*.18,p+u,rx*(.095 if i%2 else .13),GOLD if i%2 else "58c8a6",(0,1,0))
    stone.disk((0,.063,z),rx*.17,rx*.17,GOLD,18)
# Folded plant surfaces. Each leaf is one bent midrib with paired blades.
# The two halves catch different light even with the cheap web material.
tones = [
    ("124b47","187464","389669","84be5e","cde781"),
    ("164f5b","146f70","199987","5bd5a6","bcf3bb"),
    ("315734","5d853a","8dab46","c3ce59","ffdf83"),
    ("213f54","275e67","408485","77bda5","b2e4bf"),
    ("382f53","6b4466","a76879","d89d8e","ffd09d"),
]


def blade(root, a, h, reach, width, colors, arch=.28, vein=True):
    forward, cross = ring(a), ring(a+pi/2)
    # Lower leaves droop and broaden, young leaves unroll from upright stems.
    v=V(root)
    skew=rand(-.21,.21)*reach
    rows=[]
    for t,r in ((0,0),(.19,.79),(.47,1),(.76,.72),(1,0)):
        k=sin(pi*t)
        center=v+forward*reach*(t*.48+t*t*.52)+UP*(h*t+arch*k)+cross*skew*k
        w=width*r
        edge=center-UP*w*.35
        rows.append((edge-cross*w,center,edge+cross*w))
    for j in range(4):
        u,v=rows[j],rows[j+1]
        garden.face([u[0],v[0],v[1],u[1]],colors[(0,1,1,2)[j]])
        garden.face([u[1],v[1],v[2],u[2]],colors[(1,2,2,3)[j]])
        if vein:
            mid=UP*.006
            garden.face([u[1]+mid-cross*width*.046,u[1]+mid+cross*width*.046,
                         v[1]+mid+cross*width*.039,v[1]+mid-cross*width*.039],colors[3])
            if j in (1,2):
                for s in [0,2]:
                    at=u[1]+mid
                    garden.face([at,at+(v[1]-u[1])*.094,v[s].lerp(v[1],.19)+mid],colors[3])


def rosette(p,h,palette):
    start=rand(0,tau)
    for j in range(7):
        a=start+j*2.4
        b=j/7
        blade(p,a,h*(.14+.86*b),h*(.83-.56*b),h*(.208-.092*b),
              tones[pick(palette)],h*(.32-.23*b),j%2==0)


def fronds(p,h):
    # Pairs of small, tapered leaflets on arching stems.
    for a in angles(4):
        a+=rand(-.37,.37)
        color=tones[pick((0,1,2))]
        scale=h*rand(.72,1.24)
        def at(t):
            return V(p)+scale*(ring(a,t*.88)+UP*(t*.51+sin(2.95*t)*.49))
        for j in range(5):
            t=.15*j+.18
            u=at(t)
            v=at(t+.15)
            w=ring(a+pi/2,.018*scale)
            garden.face([u-w,u+w,v+w,v-w],color[3])
            for s in [-1,1]:
                length=scale*(.27-.18*t)
                tip=u+ring(a+s*1.08,length)+UP*(.08*scale)
                garden.leaf(u,tip,.34*length,color[1+(j+1)//3],(0,1,0))
        garden.leaf(at(.87),at(1.18),.045*scale,color[3],(0,1,0))


def bloom(p,r,c,n=7):
    # Overlapping spoon-shaped petals with a warm throat.
    for j,t in enumerate(angles(n)):
        u=ring(t,r)
        w=ring(t+pi*.5,r*.29)
        edge=p+u*.67+UP*r*.11
        lip=p+u*.94+UP*(.25*r)
        garden.face([p,edge-w,edge+UP*r*.096,edge+w],"ffb655")
        garden.face([edge-w,lip-w*.6,lip+w*.6,edge+w,edge+UP*r*.096],c)
    light.oval(p+UP*r*.13,(r*.34,r*.155,r*.34),GLOW,7,3)


def flower(p,h,c):
    p=V(p)
    a=rand(0,tau)
    mid=p+UP*h*.52+ring(a,.155*h)
    tip=p+UP*h+ring(a+.37,.25*h)
    garden.line([p,mid,tip],.019*h,"48824c",4)
    for s in [-1,1]:
        blade(mid-UP*((s+1)*.12*h),a+s*1.36,.18*h,.33*h,.094*h,tones[0],.106*h,False)
    bloom(tip,.277*h,c,6)


def nectar(p,i,color):
    # The nectar cup height exported in the shared catalog is the exact
    # contact point for a visiting glasswing.
    for j,(x,y,z) in enumerate(plan["cups"]):
        tip=p+V((x,y,z))
        root=p+V((x,0,z))*.79
        stem=root.lerp(tip,.54)-ring(j*tau/10,.1)
        garden.line([root,stem,tip],.029,"579748",5)
        blade(stem,j*tau/10+.61,.13,.43,.16,tones[1],.14)
        bloom(tip-UP*.04,.313,color if j%3 else WHITE)
        if i==0 and j%2==0:
            # A fallen branch slopes from the turf up to the log.
            v=V((x,0,z)).normalized()
            a=p+v*3.64-UP*.11
            b=p+v*2.16+UP*.63
            garden.rod(a,b,.154,"784746",.123,8)
            garden.oval(a.lerp(b,.47),(.24,.13,.23),"809c54",6,3)
            garden.rod(b,b-v*.31+UP*.22,.112,"955645",.053)
            q=a.lerp(b,.64)
            side=V((-v.z,0,v.x))
            garden.rod(q,q+side*.43+UP*.26,.068,"784746",.026)
            for s in [-1,1]:
                blade(q+side*.41+UP*.24,j*.63+s,.115,.195,.077,tones[2],.054,False)


def mushroom(p,h,c):
    p=V(p)
    tip=p+UP*h
    garden.rod(p,tip,h*.135,"ffcf8e",h*.079,8)
    garden.oval(tip-UP*.08*h,(.45*h,.088*h,.45*h),"ffeca5",10,3)
    garden.oval(tip+UP*.058*h,(.516*h,.26*h,.516*h),c,10,5)
    for t in angles(7):
        light.oval(tip+ring(t,.344*h)+UP*.235*h,(.057*h,.027*h,.057*h),WHITE,5,2)


def willow(p):
    curve=[p,p+V((-.35,1.95,0)),p+V((.33,3.55,.31)),p+V((-.56,5.94,.17)),p+V((-.24,7.1,0))]
    for j in range(4):
        garden.rod(curve[j],curve[j+1],.81-j*.167,BARK,.67-j*.18,10)
    for i,t in enumerate(angles(12)):
        a=curve[1+i%2]
        b=p+ring(t,1.47)+UP*rand(3.66,4.72)
        d=p+ring(t,rand(2.8,4.7))+UP*rand(4.9,7.24)
        garden.rod(a,b,.29,BARK,.162)
        garden.rod(b,d,.17,BARK,.093)
        garden.rod(p+ring(t,1.63),a,.11,BARK,.27)
        for j in range(3):
            at=d.lerp(curve[-1],.34*j)+UP*.39*j
            garden.oval(at,(1.67,1.08,1.58),pick(["f47e9e","ef6689","db507f","fb9aaf"]),8,5)
        for j in range(7):
            v=d+ring(j*tau/7,1.29)
            prev=v
            for k in range(rng.randint(4,10)):
                next=v+ring(t+.6*sin(k),.18*sin(k*.78))-UP*(.38*(k+1))
                garden.rod(prev,next,.084,["ed638f","f588a0","ff9ba1","ffc092"][min(3,k//2)],.039,n=4)
                garden.leaf(prev,next+ring(t+j,.22),.122,ROSE if k%2 else "ffb19f",(0,1,0))
                prev=next
            if j%3==0:light.gem(prev,.093,.193,GLOW)

    # A single cupped blossom petal. Godot instances this mesh under the tree.
    base=V((-.081,0,0))
    mid=V((.006,-.021,0))
    tip=V((.076,.019,0))
    for s in [-1,1]:
        a=V((-.005,.008,.046*s))
        b=V((.061,.026,.04*s))
        petals.face([base,a,mid],"ff9abc")
        petals.face([mid,a,b,tip],"ffd1ce")


def lantern(p,drop,r):
    p=V(p)
    stone.rod(p,p+UP*drop,.017,BRASS,n=4)
    light.oval(p,(r,1.6*r,r),GLOW,8,5)
    for sign in [-1,1]:
        peg=p+UP*1.41*r*sign
        stone.rod(peg,peg+UP*.25*r*sign,.68*r,BRASS,.31*r,8)
    light.gem(p-UP*2.33*r,.21*r,.5*r,WHITE)


# Soften the stone-to-planter joins with ferns growing from the stream bank.
for s in (-1,1):
    for j in range(4):
        fronds(V((s*(4.83-j*.39),.045,-15.94)),.81+j*.08)
# The nursery makes reusable meshes for the four window borders.
build_borders.build(Batch,stone)
for s in [-1,1]:
    for i in range(9):
        x=rand(5.2,14.65)
        y=rand(5.26,8.51)
        roof=6.25+10*sqrt(1-(x/20)**2)
        lantern((x*s,y,i*3.71-14),roof-y,rand(.165,.34))
for i,(x,z) in enumerate(plan["gardens"]):
    p=V((x,0,z))
    color=["ffad55","ff6978","ef8ca5","b494ff","84cdff","ffe6c2"][i]
    stone.disk(p-UP*.011,4.58,4.0,"519672",32)
    stone.disk(p-UP*.005,4.36,3.89,"63a57a",32)
    stone.disk(p,3.88,3.6,"79b36d",32)
    garden.oval(p,(2.04,.48,1.92),"32846d",13,5)
    palette=[(0,2),(0,1,2),(1,3),(3,4),(0,2,3),(1,3)][i]
    nectar(p,i,color)
    for j,t in enumerate(angles(17)):
        q=p+ring(t,rand(1.21,1.67))+UP*.14
        if j%4==1:fronds(q+UP*.12,rand(.72,1.12))
        else:rosette(q+UP*.085,rand(.81,1.38),palette)
        if j%3==0:flower(q,rand(.82,1.25),color if j%2 else WHITE)
        if j%5==0:garden.oval(q,(.58,.43,.62),pick(["566b7b","427373","998779"]),6,3)
    if i==0:
        # Old hollow log with honey-coloured growth rings and shelf fungi.
        a,b=p+V((-1.46,.91,-.71)),p+V((.94,.91,.75))
        for j,c in enumerate([BARK,"e59b5a","ffc682","ad6945","4f3841","281f35"]):
            garden.rod(a,b+(b-a)*(.006*j),.895-.091*j,c,n=13)
        for j in range(8):
            mushroom(p+ring(.78*j,1.4),rand(.49,1.3),"f88a53")
        for j in range(4):
            fronds(a.lerp(b,j/4)+UP*.74,.55)
    elif i==1:
        for j,t in enumerate(angles(7)):
            q=p+ring(t,1.21)
            flower(q,rand(1.94,3.52),"ffac3d" if j%2 else "ff714f")
        for j in range(4):
            lantern(p+ring(j*1.6,1.32)+UP*(3.45+.6*j),10,.205)
    elif i==2:willow(p)
    elif i==3:
        for j,t in enumerate(angles(8)):
            mushroom(p+ring(t,1.33),[4.4,1.63,2.57,1.62,2.93,5.32,2.42,1.68][j],["ac73ff","fc6474","ff9357","ed4987"][j%4])
    elif i==4:
        for j,t in enumerate(angles(9)):
            q=p+ring(t,rand(.45,1.47))
            h=rand(1.7,4.45)
            garden.rod(q,q+UP*h,.089,"477842",.062)
            for r in angles(6):
                blade(q+UP*h,r,rand(-.54,.21),rand(.89,1.35),.264,tones[pick([0,1,2])],.52)
            bloom(q+UP*h,.48,"a4fff6")
    else:
        for j,t in enumerate(angles(12)):
            q=p+ring(t,rand(.36,1.34))
            garden.gem(q+UP*.72,rand(.46,.71),rand(1.1,2.85),pick(["6971ac","42bcb9","62e3e0","6daaf0"]))
            if j%3==0:flower(q,2.6,"fff2cf")
    for k in (-1,1):
        q=p+V((k*2.9,0,2.89))
        garden.rod(q,q+UP*.62,.096,IRON)
        light.gem(q+UP*.76,.147,.23,GLOW)
# A flower bell with a crescent of hammered brass.
p=V((0,0,plan["bell"][1]))
stone.rod(p,p+UP*.21,.59,BRASS,.47,12)
stone.rod(p,p+UP*1.01,.19,MINT,.12)
stone.rod(p+UP*.85,p+UP*1.02,.31,GOLD,.39)
for t in angles(9):
    garden.leaf(p+UP*.89,p+ring(t,.51)+UP*1.36,.177,"ff8462" if t<pi else "ffb954",(0,1,0))
light.oval(p+UP*1.31,(.248,.273,.248),GLOW,9,5)
for i in range(144):
    p=V((rand(-19,19),rand(1.2,12),rand(-17,17)))
    light.gem(p,.028,.066,WHITE,4)
for batch in (stone,glass,garden,water,fall,light,petals):
    batch.finish()
bpy.ops.export_scene.gltf(filepath=str(OUT/"conservatory.glb"),export_format="GLB",export_yup=True,
                          export_vertex_color="ACTIVE",export_normals=False,export_animations=False)
