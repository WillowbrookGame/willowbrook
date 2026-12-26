"""Willowbrook • A Sky Full of Wonders. Original faceted miniatures in metres.
Generate the editable .blend gallery and one GLB collection per course region.
Blender 5.3, factory settings. No external assets or add-ons.
"""
from contextlib import contextmanager
from math import cos, sin, pi, sqrt, radians
from pathlib import Path
from random import Random
import sys
import bpy
from mathutils import Matrix, Vector as V

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'game/balloon_climb/art'
OUT.mkdir(exist_ok=True)
TAU=2*pi
NAMES=['Postcard Row','Windmill Bend','Cloud Express','Kite Meadow','The Rigging',
       'Cloud Ferry','Honeycomb','Jetstream','Thunderheads','Sunset Relay',
       'Polar Lights','Shooting Stars','Karman Gate','Solar Array','Orbital Dock']
W='fff6dc'; SNOW='fffdff'; CREAM='ffdc9d'; GOLD='ffb22d'; LIGHT='fff780'
RED='ef3550'; CORAL='ff6155'; ROSE='ff648e'; RUST='aa3945'; INK='212246'; COAL='333566'
TEAL='16bcb6'; AQUA='4ef6df'; BLUE='2962d4'; CYAN='7aefff'; SKY='45bffb'; NAVY='253c77'
VIOLET='8865e9'; LILAC='c3a5ff'; PINK='ff8be9'; PEACH='ffae88'; BRASS='d57936'
MOSS='418762'; LEAF='96d947'; MINT='62d9a0'; WOOD='87405a'; STONE='716591'; BROWN='b96644'
SIDES=(-1,1)
def rgb(c):
    if type(c)!=str: return V(c)
    return V(tuple(v/255 for v in bytes.fromhex(c)))

def tint(c,d,t):
    return rgb(c).lerp(rgb(d),t)

def circle(n):
    for i in range(n):
        yield TAU*i/n,TAU*(i+1)/n

def xyz(q):
    return (q.x,-q.z,q.y)

def tr(p,rx=0,ry=0,rz=0,s=1):
    def rot(angle,axis):
        return Matrix.Rotation(radians(angle),4,axis)
    return Matrix.Translation(p)@rot(rz,'Z')@rot(ry,'Y')@rot(rx,'X')@Matrix.Scale(s,4)

@contextmanager
def at(p=(0,0,0),rx=0,ry=0,rz=0,s=1):
    global xf
    orig=xf
    xf=xf@tr(p,rx,ry,rz,s)
    yield
    xf=orig

def begin():
    global xf,verts,faces,inks,indices,normals
    xf=Matrix.Identity(4)
    verts=[]; faces=[]; inks=[]; indices={}; normals=[]


def bake(me):
    """Short AO rays from each corner and three warm key rays per vertex.
    No shadow casters, normal maps or lighting probes in the shipping scene.
    """
    from mathutils.bvhtree import BVHTree
    bvh=BVHTree.FromPolygons(verts,faces)
    coords=[V(co) for co in verts]
    attrs=me.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='CORNER')
    data=attrs.data
    dirs=[]
    for j in range(30):
        y=(2*j+1)/30-1
        q=sqrt(1-y*y)
        dirs.append(V((q*cos(j*2.39996),q*sin(j*2.39996),y)))
    sun=[V(p).normalized() for p in [(-.51,-.26,.94),(-.74,-.6,.87),(-.51,-.9,.72)]]
    avg=[V((0,0,0)) for _ in coords]
    for face,(normal,soft,lit) in zip(faces,normals):
        if soft:
            for i in face: avg[i]+=normal
    avg=[v.normalized() for v in avg]
    j=0
    cache={}
    for face,(normal,soft,lit) in zip(faces,normals):
        for i in face:
            col=V(inks[j])
            n=(normal*.26+avg[i]*.74).normalized() if soft else normal
            point=coords[i]
            if lit:
                key=(i,tuple(round(k,1) for k in n))
                if key not in cache:
                    origin=point+normal*.026+n*.022
                    value=total=direct=0
                    for d in dirs:
                        weight=n.dot(d)
                        if weight<.07:continue
                        dist=bvh.ray_cast(origin,d,2.4)[3]
                        value+=0 if dist is None else weight/(1+dist*.94)
                        total+=weight
                    ao=min(.88,value/max(.2,total))
                    for d in sun:
                        if n.dot(d)>0 and bvh.ray_cast(origin,d,8)[3] is None:
                            direct+=n.dot(d)/3
                    fill=.53+.16*n.z-.08*n.y
                    rim=max(0,n.y*.59+n.x*.61+n.z*.55)**4
                    gain=fill+.46*direct
                    cache[key]=(V((.31+.75*gain,.38+.68*gain,.56+.42*gain))*(1-.49*ao),
                                V((.15,.105,.069))*(rim+.3*direct)+V((.012,.022,.052))*(1-direct))
                mul,extra=cache[key]
                col=col*mul+extra
            data[j].color_srgb=(*col,1.)
            j+=1

def finish(title,part,center=(0,0,0)):
    me=bpy.data.meshes.new(title)
    me.from_pydata(verts,[],faces)
    me.update()
    bake(me)
    me.materials.append(palette)
    ob=bpy.data.objects.new(f'{part}_{region:02}_{title}',me)
    ob.location=xyz(V(center))
    ob['art_role']=part
    collection.objects.link(ob)
    ob.select_set(True)
    begin()

def poly(pts,c,normal=None,fade=None,lit=True,soft=False):
    world=[xf@V(p) for p in pts]
    normal=(xf.to_3x3()@V(normal) if normal is not None else
            (world[1]-world[0]).cross(world[-1]-world[0])).normalized()
    if normal.length<.0001: return
    normals.append((V(xyz(normal)),soft,lit))
    color=rgb(c)
    face=[]
    for j,p in enumerate(world):
        key=xyz(p)
        if key not in indices:
            indices[key]=len(verts)
            verts.append(key)
        face.append(indices[key])
        pigment=tint(color,fade,float(j>=2)) if fade is not None else color
        inks.append(tuple(min(1,v) for v in pigment))
    faces.append(face)

def tile(pts,c,d=None):
    poly(pts,c,(0,0,1),d,False)

def box(p,size,c,d=None):
    mid=V(p)
    for i in range(3):
        n=V((0,0,0)); n[i]=1
        a=V((0,0,0)); a[(i+1)%3]=size[(i+1)%3]*.5
        b=V((0,0,0)); b[(i+2)%3]=size[(i+2)%3]*.5
        for side in SIDES:
            q=mid+n*(side*size[i]*.5)
            points=[q-a-b,q+a-b,q+a+b,q-a+b]
            if side<0: points.reverse()
            poly(points,d if i==1 and side>0 and d else c,n*side)

def rod(a,b,r,c,t=None,n=6,d=None):
    delta=V(b)-V(a)
    if delta.length<1e-5:return
    up=delta.normalized()
    side=up.orthogonal().normalized()
    depth=side.cross(up)
    def point(phi):
        return cos(phi)*side+sin(phi)*depth
    if t is None:t=r
    for i,j in circle(n):
        u,v=point(i),point(j)
        a1,a2=V(a)+r*u,V(a)+r*v
        b1,b2=V(b)+t*u,V(b)+t*v
        normal=(u+v).normalized()+up*((r-t)/delta.length)
        if t>0:
            poly([a2,a1,b1,b2],c,normal,d)
            poly([V(b),b2,b1],d or c,up)
        else:poly([a2,a1,b1],c,normal,d)
        poly([V(a),a1,a2],c,-up)

def pole(p,h,r,c,t=None,n=10,d=None):
    rod(p,V(p)+V((0,h,0)),r,c,t,n,d)

def form(p,profile,c,n=12,z=1,shift=0):
    # Lathed rings (height, radius [, x offset, z offset]) with painted gores.
    def pt(row,a):
        return V(p)+V((row[1]*cos(a)+(row[2] if len(row)>2 else 0),row[0],
                       row[1]*sin(a)*z+(row[3] if len(row)>3 else 0)))
    for k,(a,b) in enumerate(circle(n)):
        a+=shift; b+=shift
        for j,(lo,hi) in enumerate(zip(profile,profile[1:])):
            pigment=c(k,j) if callable(c) else c
            low,high=pigment if type(pigment)==tuple else (pigment,None)
            points=[pt(lo,b),pt(lo,a),pt(hi,a),pt(hi,b)]
            if lo[1]==0: points.pop(0)
            if hi[1]==0: points.pop()
            poly(points,low,fade=high,soft=True)

def oval(p,r,c,n=12,bands=7):
    if isinstance(r,(int,float)): r=(r,r,r)
    rows=[(-r[1]*cos(pi*k/bands),r[0]*sin(pi*k/bands) if k not in (0,bands) else 0) for k in range(bands+1)]
    form(p,rows,c,n,r[2]/r[0])

def hoop(p,r,w,c,n=24,z=.28):
    # View down +Z. Inlaid face and deep bevel.
    for j,(a,b) in enumerate(circle(n)):
        ink=c(j) if callable(c) else c
        u,v=V((cos(a),sin(a),0)),V((cos(b),sin(b),0))
        mid=V(p); depth=V((0,0,z*.5))
        for sign in SIDES:
            q=mid+depth*sign
            poly([q+u*r,q+v*r,q+v*(r+w),q+u*(r+w)],ink,(0,0,sign))
            radius=r+(w if sign>0 else 0)
            poly([mid-depth+u*radius,mid-depth+v*radius,mid+depth+v*radius,mid+depth+u*radius],ink,(u+v)*sign)

def jewel(p,r,c=LIGHT,points=4):
    for i,(a,b) in enumerate(circle(2*points)):
        def pt(x,s):
            return V(p)+V((sin(x)*s,cos(x)*s,0))*r
        tile([p,pt(a,.37 if i%2 else 1),pt(b,1 if i%2 else .37)],c if i%2 else tint(c,SNOW,.55))

def ribbon(points,width,c,d=None):
    for a,b in zip(points,points[1:]):
        v=(V(b)-V(a)).normalized()
        n=V((v.y,-v.x,0))*width*.5
        tile([V(a)-n,V(b)-n,V(b)+n,V(a)+n],c,d)

def bunting(a,b,k=9,depth=.85):
    def point(t):
        return V(a).lerp(V(b),t)-V((0,sin(t*pi)*depth,0))
    for i in range(k):
        p,q=point(i/k),point((i+1)/k)
        ribbon([p,q],.065,CREAM)
        tile([p.lerp(q,.13),p.lerp(q,.87),(p+q)*.5-V((0,.68,0))],[RED,GOLD,TEAL,W][i%4])

def puff(p,s,c=W):
    with at(p,s=s):
        for x,h,r in [(-1.26,0,1),(0,.45,1.56),(1.62,0,.9)]:
            oval((x,h,0),(r*1.32,r*.75,r),c,7,3)

def plume(start,drift,s=1,c=SNOW):
    for i in range(5):
        q=V(start)+V((drift*i**1.3,i*s*.86,-i*.28))
        oval(q,(.48+i*.23)*s,c,7,3)

def pennant(x,y,z,c):
    for i in range(4):
        u=x+.8*i; v=y+sin(i*1.4)*.32; h=y+sin((i+1)*1.4)*.32
        tile([(u,v,z),(u+.8,h,z),(u+.8,h-.96+i*.15,z),(u,v-1.1+i*.15,z)],c,GOLD)

def cable(a,b,drop,w,c,n=10):
    def f(t):
        return V(a).lerp(V(b),t)-V((0,sin(pi*t)*drop,0))
    for j in range(n):
        rod(f(j/n),f((j+1)/n),w,c,n=4)

def studs(p,w,h,c,n=12):
    x,y,z=p
    for a,_ in circle(n):
        oval((x+w*cos(a),y+h*sin(a),z),.089,c,5,3)

def lamp(p,s):
    with at(p,s=s):
        form((0,0,0),[(-1,0),(-.55,.37),(-.46,.61),(.58,.61),(.67,.81),(1.07,.15),(1.42,0)],
            lambda i,j:[BRASS,WOOD,(GOLD,LIGHT),GOLD,RUST,GOLD][j],8)
        for a,_ in circle(4):pole((cos(a)*.58,-.48,sin(a)*.58),1.15,.048,BRASS,n=4)

def bear():
    # The little pilot sits inside the gondola. Brass goggles, silk scarf.
    with at((0,-4.95,1.05),s=.93):
        oval((0,.09,0),(.92,.82,.61),RUST)
        oval((0,.94,0),(.92,.84,.71),'ce7535')
        oval((0,.66,.65),(.47,.31,.13),CREAM)
        oval((0,.8,.84),(.16,.12,.1),INK,8,4)
        for s in SIDES:
            oval((s*.74,1.58,0),.34,BROWN,9,4)
            oval((s*.76,1.58,.24),.21,PEACH,8,4)
            oval((s*.38,.97,.67),.104,INK,6,4)
            oval((s*.45,.77,.61),(.14,.08,.07),ROSE,7,3)
            oval((s*.7,-.06,.4),.29,'dc8b4e',8,4)
            hoop((s*.34,1.52,.58),.23,.082,GOLD,12,.21)
            oval((s*.34,1.52,.62),(.26,.26,.11),NAVY,8,5)
            oval((s*.34-.06,1.6,.74),.084,CYAN,6,3)
        pole((0,.06,0),.27,.79,RED,n=12)
        ribbon([(-.51,.26,0),(-1.56,.48,0),(-2.12,.33,0),(-2.93,.69,0)],.31,RED,GOLD)

def balloon(c=RED,c2=W):
    big=region==0
    rings=[(-3.79,.79),(-3.1,1.32),(-2.32,1.93),(-1.35,2.92),(-.5,3.65),(.42,4.15),
           (1.38,4.42),(2.32,4.44),(3.31,4.24),(4.22,3.75),(5.04,3.02),(5.68,2.18),(6.07,1.18),(6.19,0)]
    for i,(a,b) in enumerate(circle(16)):
        def seam(j,u):
            h,r=rings[j]
            radius=r*(1+.044*sin(u*pi))
            return (radius*cos(a+(b-a)*u),h,radius*sin(a+(b-a)*u))
        panels=4 if big else 2
        for j in range(len(rings)-1):
            for k in range(panels):
                u,v=k/panels,(k+1)/panels
                cloth=c if i%2 else c2
                if j==0:cloth=BRASS
                if j==1:cloth=c
                if j==2:cloth=GOLD if i%2 else c
                if j==11:cloth=tint(cloth,GOLD,.36)
                if j==12:cloth=c
                points=[seam(j,v),seam(j,u),seam(j+1,u),seam(j+1,v)]
                if j==12:points.pop()
                poly(points,cloth,soft=True)
        if i%2:continue
        def festoon(u,h,r):
            return (r*cos(a+u*pi/4),h,r*sin(a+u*pi/4))
        for j in range(10):
            def point(t):return festoon(t,1.66-1.34*sin(pi*t),4.71-.21*sin(pi*t))
            pa,pb=point(j*.1),point((j+1)*.1)
            ribbon([pa,pb],.108,GOLD,LIGHT)
            if big: ribbon([V(pa)+V((0,.31,.08)),V(pb)+V((0,.31,.08))],.046,W)
        rod(festoon(0,-.51,3.71),festoon(0,-5.25,1.39),.042,WOOD,n=5)
        if big:
            oval(festoon(0,1.65,4.5),.23,BRASS,7,4)
            pole(festoon(0,1.06,4.5),.5,.23,GOLD,.058,6)
    pole((0,6,0),.29,1.11,GOLD,.74)
    if big:
        pole((0,6.22,0),1.62,.064,BRASS)
        pennant(0,7.85,0,TEAL)
        hoop((0,2.19,4.59),1.22,.14,GOLD,24,.15)
        rod((0,2.19,4.29),(0,2.19,4.54),1.26,TEAL,n=24)
        jewel((0,2.19,4.74),1.08,W,5)
        studs((0,2.19,4.71),1.27,1.27,LIGHT)
    form((0,0,0),[(-7.22,0),(-7.13,1.12),(-6.87,1.27),(-5.75,1.48),(-5.47,1.59),(-5.22,1.59),(-5.21,0)],
         lambda i,j:[WOOD,GOLD,BRASS if i%2 else BROWN,WOOD,GOLD,WOOD][j],12)
    if big:
        for j in range(4):
            pole((0,-6.85+j*.32,0),.083,1.33+j*.055,CREAM,n=12)
        bear()
    else:pole((0,-5.24,0),1.49,.34,LIGHT,0,7)
    for s in SIDES:
        oval((s*.94,-6.2,1.08),(.36,.55,.31),CREAM,7,4)
        if big:lamp((s*1.69,-4.87,.18),.58)

def pine(p,s):
    with at(p,s=s):
        pole((0,0,0),2.8,.19,WOOD,.085,5)
        for j in range(3):
            pole((0,.33+.71*j,0),1.69-j*.12,1.1-.21*j,[MOSS,'4ac47a',LEAF][j],.02,7)

def tree(p,s,c):
    with at(p,s=s):
        pole((0,0,0),2,.19,BROWN,.13,6)
        for j in SIDES:
            rod((0,.8,0),(j*.68,1.77,0),.14,BROWN,.071,5)
            oval((j*.63,1.91,0),(.88,1,.96),c,8,5)
        oval((0,2.67,0),(1.11,1.07,1.13),tint(c,W,.16),9,5)
        for j in range(5):
            oval((rng.uniform(-.71,.71),rng.uniform(1.78,2.72),.89),.125,GOLD if j%2 else CORAL,5,3)

def island(r,cap=LEAF):
    # Overhanging turf and basalt prisms. Trailing leaves give the cliff scale.
    form((0,0,0),[(-r*1.43,0,-.19*r),(-r*.77,.52*r),(-r*.21,.92*r),(-.43,r),(0,.98*r),(0,0)],
         lambda i,j:[COAL,tint(STONE,WOOD,rng.random()*.5),MOSS,cap,cap][j],14,.83)
    for i,(a,b) in enumerate(circle(18)):
        x,z=cos(a)*r*.76,sin(a)*r*.64
        depth=rng.uniform(.38,.89)*r
        k=rng.uniform(.14,.226)*r
        form((x,0,z),[(-depth,0,-x*.52,-z*.52),(-depth*.72,k*.76,-x*.19,-z*.19),
             (-1.1,k),(-.69,k*1.1),(-.38,k*1.17),(-.19,k),(-.23,0)],
             lambda m,j:[INK,STONE,STONE,MOSS,cap,LEAF][j],6)
        if z>0:
            x,z=x*1.27,z*1.28
            if abs(x)>1.25:
                l=rng.uniform(1.85,4.81)
                rod((x,-.13,z),(x-.28,-l,z),.049,MOSS,n=4)
                for j in range(6):
                    h=l*j/6
                    oval((x-.2*j/6+(-1)**j*.17,-h,z),(.32,.36,.21),LEAF if j%2 else MINT,5,3)
            for j in range(5):
                col=[W,GOLD,CORAL,ROSE,W][j]
                oval((x+rng.uniform(-.63,.63),.08+rng.random()*.32,z*.9),.18,col,5,3)
    for _ in range(6):
        x=rng.uniform(-r,r)
        oval((x,-r*rng.uniform(.72,1.42),.28),rng.uniform(.24,.55),STONE,5,3)

def cottage(p,s,c=RED):
    with at(p,s=s):
        box((0,1,0),(3,2,2.6),W)
        for j in SIDES:
            with at((j*.94,2.53,0),rz=-j*34):
                box((0,0,0),(2.38,.32,3.4),RUST)
                for i in range(4):
                    box((j*(i*.56-.86),.24,.01),(.61,.19,3.65),tint(c,GOLD,i*.051))
                box((0,.066,1.86),(2.45,.24,.14),CREAM)
            x=j*.97
            box((x,1.06,1.31),(.73,.89,.08),BROWN)
            box((x,1.06,1.36),(.54,.66,.09),GOLD)
            box((x,1.06,1.42),(.081,.79,.09),W)
            box((x,1.06,1.42),(.53,.075,.09),W)
            box((x,.55,1.52),(.78,.28,.42),WOOD)
            for k in range(4):
                oval((x-.284+.18*k,.77,1.61),.14,[MOSS,RED,GOLD,LEAF][k],5,3)
            box((j*1.47,1,1.31),(.15,2,.19),BRASS)
            tile([(-1.55,1.98,1.3*j),(1.55,1.98,1.3*j),(0,3.23,1.3*j)],CREAM)
        box((0,1.91,1.42),(3.17,.15,.16),BROWN)
        box((0,.78,1.34),(.83,1.6,.1),WOOD)
        box((0,.71,1.41),(.63,1.46,.13),TEAL)
        hoop((0,2.46,1.39),.24,.093,WOOD,10,.14)
        oval((0,2.46,1.41),(.23,.23,.09),CYAN,7,4)
        box((1.01,2.83,-.72),(.5,1.6,.55),WOOD)
        box((1.01,3.62,-.72),(.72,.25,.78),RUST)

def village(mill=False):
    island(6.35)
    for i in range(9):
        a=TAU*(i+.18)/9
        x,z=cos(a)*5.32,sin(a)*3.78
        if z>1 and abs(x)<1.74:continue
        if z<1:pine((x,0,z),rng.uniform(1.35,1.94))
        else:tree((x,0,z),rng.uniform(.56,.92),[MINT,MOSS,LEAF,GOLD][i%4])
    if mill:
        with at((-3.5,0,.5),ry=25):cottage((0,0,0),.95,TEAL)
        pole((0,0,0),7.55,2.45,W,1.37,16)
        for y in [0,3.84,6.94]:pole((0,y,0),.25,2.61-y*.14,BRASS)
        pole((0,7.4,0),2.34,2.2,RED,.26,16)
        for j in range(4):pole((0,7.44+j*.45,0),.14,2.24-j*.36,RUST)
        pole((0,9.58,0),2,.086,WOOD)
        pennant(0,11.58,0,CORAL)
        for j in range(3):
            box((0,1.15+2*j,2.28-.29*j),(.7,1.22,.26),WOOD)
            box((0,1.15+2*j,2.44-.29*j),(.46,1,.12),GOLD)
        for a,b in circle(15):
            x,z=cos(a)*3.23,sin(a)*3.23
            pole((x,3.7,z),1.1,.088,WOOD,n=5)
            rod((x,4.74,z),(cos(b)*3.23,4.74,sin(b)*3.23),.094,CREAM,n=4)
        pole((0,3.52,0),.29,3.44,WOOD,n=15)
    else:
        with at((0,0,-.62),ry=-13):cottage((0,0,0),1.83)
        plume((1.77,6.28,-1.68),.52,.76)
        for j in SIDES:
            for k in range(6):
                x=j*(1.6+k*.6)
                pole((x,0,3.86),.96,.097,CREAM,n=5)
            box((j*3.02,.64,3.86),(3.11,.18,.18),W)
        for i in range(10):
            x=-1.28+i*.27
            c=CYAN if i%3 else W
            tile([(x,.052,1.67),(x+.28,.052,1.67),(x+.29,.045,5.55),(x,.045,5.55)],TEAL,c)
            tile([(x,.045,5.55),(x+.29,.045,5.55),(x+.37,-7.9,6.24),(x-.18,-7.9,6.24)],c,BLUE)
            oval((x,.09,5.45),.23,W,6,3)
        puff((0,-7.55,6.23),1.23)
        for j in range(11):oval((rng.uniform(-2,2),rng.uniform(-7.5,-5.54),6.73),rng.uniform(.1,.36),CYAN,6,3)
    bunting((-4,2.2,3.68),(4,2.45,4.1),10,1.48)

def sails():
    for j in range(4):
        with at(rz=j*90+18):
            box((0,2.72,0),(.21,5.68,.3),WOOD)
            box((.72,3.45,0),(1.3,4.14,.17),W)
            box((.72,5.25,.03),(1.39,.61,.22),RED)
            for i in range(4):
                box((.72,1.65+i*.82,.14),(1.42,.09,.1),BRASS)
    oval((0,0,0),.67,GOLD,10)

def train():
    # Brass boiler, cowcatcher and two short carriages on a floating rail.
    for i in range(3):
        x=2.3-i*5.8
        box((x,-1,0),(5.76,.54,2.55),BRASS)
        if i:
            box((x,.53,0),(5.08,2.7,2.49),[RED,TEAL,RED][i])
            box((x,1.9,0),(5.47,.5,2.88),INK)
            for j in range(3):
                box((x-1.58+1.56*j,.82,1.27),(1.16,1.15,.14),CREAM)
                box((x-1.58+1.56*j,.76,1.36),(.95,.87,.12),BLUE)
        for dx in (-1.7,1.7):
            q=(x+dx,-1.35,1.28)
            rod(q,(q[0],q[1],1.63),.99,INK,n=12)
            hoop((q[0],q[1],1.67),.62,.15,RED,12,.16)
            oval((q[0],q[1],1.83),.36,GOLD,6,3)
        box((x,-1.35,1.93),(3.34,.16,.17),W)
    box((.26,.57,0),(2.32,3,2.66),RED)
    box((.26,1,1.36),(1.38,1.29,.12),CYAN)
    box((.26,2.2,0),(2.86,.42,3.28),INK)
    rod((1,.28,0),(5,.28,0),1.12,TEAL,n=12)
    for x in [1.54,4.6,5.12]:
        rod((x,.28,0),(x+.24,.28,0),1.16,GOLD,n=12)
    oval((5.36,.32,0),.67,LIGHT)
    pole((4,1,0),1.8,.41,INK,.83)
    pole((4,2.7,0),.24,.91,RED)
    plume((4,3.44,0),-.94,1.3)
    for s in SIDES:
        box((-3,-2.47,s*1.13),(23,.34,.29),NAVY)
    for j in range(18):box((7.5-j*1.27,-2.71,0),(.38,.26,3.37),BROWN)
    for i in range(3):
        puff((3-i*7.5,-3.46,-.8),1.68)

def eyes(p,r):
    x,y,z=p
    oval(p,r,INK,9,4)
    oval((x-r*.22,y+r*.26,z+r*.9),r*.37,SNOW,6,3)
    oval((x-r*.21,y-r*1.47,z-.16*r),(r*.88,r*.4,r*.43),ROSE,7,3)

def fin(pts,s,ink,base):
    for p,q in zip(pts,pts[1:]+pts[:1]):tile([p,q,s],ink,base)

def carp(whale=False,c=RED):
    with at(rz=6):
        coat='148cc4' if whale else c
        rows=[(-7.7,.02,1.1),(-6.52,.72,.8),(-5.35,.84,.46),(-3.42,1.35,.17),(-1.7,2.1,.04),
              (.46,2.74,0),(2.24,3.06,0),(4.38,3.01,0),(5.72,2.63,0),(6.83,1.86,0),(7.42,1,0),(7.56,0,0)]
        def painted(i,j):
            if whale:
                if 21<=i or i<=3:return 'fff1c7'
                if i in (4,20):return CYAN
                return ('3ab8d9' if i in [5,19] else coat if i<9 or i>15 else '2956a7')
            if j in (0,1,5,10):return GOLD if j==10 else W
            return W if (j+round(sin(i*1.27)))%6 in (0,1) or i<=2 else coat
        with at(rz=-90):
            form((0,0,0),[(a,r,-z) for a,r,z in rows],lambda i,j:painted(i,j),24,.9)
        def hull(x,y):
            for (u,r,f),(v,s,g) in zip(rows,rows[1:]):
                if x<=v:
                    t=(x-u)/(v-u)
                    return .90*sqrt(max(0,(r+(s-r)*t)**2-(y-f*(1-t)-t*g)**2))+.034
            return 0
        # Curved flukes with swept ribs, a forked trailing edge and a gold tip.
        for sign in SIDES:
            for j in range(10):
                def edge(t,k):
                    return (-6.23-3.55*t-2.35*k*(1-t),1+sign*(3.83*t**.86+.46*sin(t*pi)*k),.24+.68*sin(pi*t)-.38*k)
                lo,hi=j*.1,(j+1)*.1
                poly([edge(lo,0),edge(hi,0),edge(hi,1),edge(lo,1)],coat if j<8 else GOLD,(0,.3,1),CYAN if whale else W,soft=True)
            ribbon([edge(i/10,0) for i in range(11)],.104,LIGHT)
        for sign in SIDES:
            with at((4.92,.35,sign*hull(4.92,.35)),ry=0 if sign>0 else 180):
                oval((0,0,0),(.75,.81,.18),NAVY if whale else GOLD)
                eyes((0,0,.134),.61)
                oval((.14,-.13,.693),.093,CYAN,6,4)
        ribbon([(x,-.66+.21*sin(1.5*x),hull(x,-.66+.21*sin(1.5*x))+.114) for x in np_range(5.39,7.42,9)],.104,INK)
        if whale:
            for j in range(7):
                x=.02+j*.85
                pts=[]
                for t in np_range(0,1,6):
                    a=x+t*.26
                    y=-1.54-t*(.72 if j in [0,6] else 1.03)
                    pts.append((a,y,hull(a,y)+.047))
                ribbon(pts,.06,'dfb993')
            for i in range(26):
                x=rng.uniform(-4.66,3.35)
                y=rng.uniform(.21,1.15+.18*x)
                jewel((x,y,hull(x,y)+.03),rng.uniform(.075,.27),W if i%2 else CYAN)
            ribbon([(x,1.62+.47*sin(x*1.47),hull(x,1.62+.47*sin(x*1.47))+.035) for x in np_range(-.25,4.68,21)],.082,GOLD)
            cottage((1.63,2.93,0),1.01,CORAL)
            for s in SIDES:
                pole((1.6+s*2.65,2.37,1.2),3.85,.086,WOOD)
                lamp((1.6+s*2.65,5.95,1.23),.55)
            bunting((-1,5.76,1.19),(4.2,5.76,1.32),7,1.18)
            for s in SIDES:
                for j in range(7):
                    x=-1.47+s*j*.37
                    oval((x,2.41+j*1.26-j*j*.156,-.23),(.18,.38,.2),CYAN,7,4)
        else:
            for j in range(3):
                for i in range(6):
                    x=-3.3+i*.96+.22*(j%2)
                    y=(j-1)*.74+.03
                    pts=[]
                    for a in np_range(-pi*.42,pi*.42,7):
                        u=x-.54*cos(a); v=y+sin(a)*.51
                        pts.append((u,v,hull(u,v)+.017))
                    ribbon(pts,.084,GOLD if j!=2 else LIGHT)
            for k in range(3):
                ribbon([(-7-i*.65,-k*.9+.54*sin(i*.84+k)-.1*i,k*.12) for i in range(15)],.38,[GOLD,c,W][k])
            rod((7.37,0,0),(10,-6,.2),.042,CREAM,n=4)
            fin([(-3,1.42,0),(-2,3.65,0),(1.85,2.34,0)],(-.54,2.5,.45),c,CREAM)
        for j in range(9):
            def flipper(t,k):
                return (2.06-t*4.74-k*.92*sin(t*pi),-.47-t*3.11-t*(1-t)*3.4*k-.23*k,2.5+t*1.61+.43*sin(pi*t))
            poly([flipper(j/9,0),flipper((j+1)/9,0),flipper((j+1)/9,1),flipper(j/9,1)],coat,(0,1,1),CYAN if whale else GOLD)
        ribbon([flipper(i/9,.87) for i in range(10)],.115,W)

def np_range(a,b,count):
    return [a+(b-a)*i/(count-1) for i in range(count)]

def kites():
    for j in range(3):
        with at((4*j-4,2.3*sin(j*3-1),-2*j),rz=26+j*9,s=.89+j*.078):
            for i in SIDES:
                tile([(0,2.5,0),(i*2,0,.36),(0,0,.83)],GOLD if i>0 else TEAL)
                tile([(0,-3,0),(i*2,0,.36),(0,0,.83)],W if i>0 else RED)
            ribbon([(0,2.5,.18),(0,0,.85),(0,-3,.12)],.09,INK)
            ribbon([(sin(i*.72)*.8,-3-i*.67,.17) for i in range(13)],.115,W)
            for i in range(1,12,2):
                x,h=sin(i*.72)*.8,-3-i*.67
                for s in SIDES: tile([(x,h,.3),(x+.65*s,h+.29,.36),(x+.65*s,h-.29,.36)],CORAL if j!=1 else TEAL)

def ship():
    form((0,0,0),[(-5,0),(-4,4),(-2.12,7.51),(-1.7,7.94),(-1.36,8),(-1.36,0)],
         lambda i,j:[WOOD,BROWN,NAVY,GOLD,WOOD][j],16,.38)
    for i in range(-3,4):
        oval((i*1.76,-2.64,2.79*sqrt(1-(i*.24)**2)),.4,GOLD,8,4)
    box((-5,-.32,0),(3.45,1.88,2.95),WOOD)
    box((-5,.64,0),(3.92,.34,3.38),GOLD)
    for i in range(3):box((-6+i,.02,1.49),(.58,.85,.08),LIGHT)
    for x,h,w,c in [(-4,5.44,2.2,TEAL),(.55,8.07,3,W),(5,4.24,1.56,CORAL)]:
        pole((x,-1.4,0),h+1.4,.19,WOOD,.12,7)
        pennant(x,h,0,RED)
        rod((x-w-.25,h-1.52,0),(x+w+.25,h-1.52,0),.135,BRASS,n=5)
        for j in range(6):
            points=[]
            for f in (j,j+1):
                t=f/6
                v=h-1.58-t*(h-1.5)
                z=.2+sin(pi*t)*1.35
                points+=[(x+e*(w-t*.29)+.53*sin(t*pi),v,z) for e in (SIDES if f==j else reversed(SIDES))]
            tile(points,c,tint(c,BLUE,.15))
    for s in SIDES:
        rod((s*8,-1.54,.5),(.55,7.92,.5),.046,WOOD,n=4)
        bunting((s*7,-1.36,2.2),(0,2.65,2.58),9,1.06)
    jewel((1,3.58,1.75),1.64,RED,5)
    for i in range(3):puff((5*i-5,-4.84,-.5),1.8)

def plane(c=RED):
    with at(rz=-6):
        with at(rz=-90):
            form((0,0,0),[(-6,0),(-5.5,.48),(-3,.59),(1.64,1.48),(4.5,1.62),(5.05,1.45),(5.16,0)],
                lambda i,j:[GOLD,c,c,c,W,NAVY][j],12)
        box((-4.55,.02,0),(2.6,.25,5.9),c)
        oval((-4.72,.78,0),(1.41,1.65,.35),c,9)
        jewel((-4.72,1.3,.36),.78,W,5)
        oval((1.55,1.34,0),(1.35,1.02,.85),CYAN)
        for y in [-1,2.64]:
            box((1.41,y,0),(2.8,.26,14.45),c)
            for s in SIDES:
                box((1.41,y,6.41*s),(2.84,.28,.79),W)
        for s in SIDES:
            for x in [.42,2.36]:
                rod((x,-.91,s*4.54),(x,2.72,s*5.3),.094,INK,n=5)
            rod((2,-1,s*.73),(1.3,-2.13,s*1.85),.16,INK)
            rod((1.3,-2.13,s*1.64),(1.3,-2.13,s*2.15),.67,INK,n=10)
        oval((5.41,0,0),.58,GOLD)
        for s in SIDES:
            with at((5.35,0,0),rx=41):
                oval((0,1.63*s,0),(.2,1.64,.39),NAVY,6,3)
        ribbon([(-6-i*.75,.53*sin(.72*i),0) for i in range(12)],.57,c,W)

def bee():
    # One continuous striped shell. Keep all facial features in the same
    # turned head space so the goggles stay seated from either approach.
    with at(rz=-90):
        form((0,0,0),[(-5.28,0),(-4.94,1.22),(-4.27,2.03),(-3.15,2.65),
             (-2.03,2.92),(-.75,2.93),(.32,2.65),(1.12,2.1),(1.42,0)],
             lambda i,j:[INK,GOLD,INK,GOLD,INK,GOLD,INK,INK][j],16)
        form((0,0,0),[(.13,2.59),(.25,2.86),(.56,2.87),(.84,2.61),(.89,2.1)],RED,16)
    rod((-6.32,.12,0),(-4.95,0,0),.04,INK,.6,8)
    for s in SIDES:
        # Two pairs of overlapping, scalloped wings with pearly tips.
        for i in range(2):
            with at((-.82,1.67,s*.85),rz=32+30*i,rx=s*26,s=1-i*.31):
                form((0,0,0),[(0,0),(.71,.46),(2.8,1.28),(4.41,1.61),(5.34,1.23),(5.95,.69),(6.12,0)],
                     lambda k,j:[SKY,CYAN,'b2faff','e1fdff',SNOW,SNOW][j] if s>0 else SKY,10,.22)
                if s>0:
                    ribbon([(0,.53,.21),(0,3.54,.41),(-.47,4.97,.38)],.123,W)
                    ribbon([(0,2.52,.4),(.91,3.83,.36)],.09,SNOW)
        for x in (-3.35,-1.43,.35):
            with at((x,-1.81+(.46 if x<-3 else 0),s*1.2),rz=-22):
                oval((0,-.55,0),(.46,.91,.52),INK,8,5)
    # The scarf comes out at the knot on the far side of the collar.
    oval((0,2.03,-1.79),.74,CORAL,8,5)
    ribbon([(0,2,-1.8),(-3.26,2.91,-1.68),(-6.2,2.01,-1.57),(-8.74,2.19,-1.1),(-11,3.82,-1.06)],1.06,RED,CORAL)
    ribbon([(-6.1,2.05,-1.51),(-8.41,1.58,-1.19),(-10.51,1.93,-1.16)],.54,RUST,RED)
    with at((2.8,.2,0),ry=20,rx=-6,rz=-5):
        oval((0,0,0),3.05,'ffca35',20,12)
        # Dark leather strap and a brass bridge between the two lenses.
        form((0,0,0),[(.23,3.09),(.8,2.99)],WOOD,24)
        rod((-.52,.52,3.08),(.52,.52,3.08),.19,BRASS,n=8)
        for s in SIDES:
            path=[(s*.97,2.62,.05),(s*1.24,3.73,.03),(s*1.86,4.29,.05)]
            for a,b in zip(path,path[1:]):rod(a,b,.118,INK,n=7)
            oval(path[-1],.39,INK,9,5)
            with at(ry=s*23):
                hoop((0,.51,2.93),.96,.245,WOOD,20,.48)
                hoop((0,.51,3.19),.894,.21,'ff9c22',20,.16)
                hoop((0,.51,3.29),.9,.083,CREAM,20,.055)
                oval((0,.51,3.23),(.923,.923,.27),lambda k,j: ['128db2','186799','263967',INK,'25366c','47679d'][j],16,6)
                oval((-.28,.84,3.485),(.241,.245,.058),SNOW,9,4)
                oval((.27,.35,3.501),(.109,.11,.03),CYAN,7,4)
            with at(ry=s*35,rx=20):
                oval((0,0,3.01),(.43,.226,.133),CORAL,10,4)
        mouth=[(x,-1.085+1.21*x*x,2.91) for x in (-.47,-.22,0,.22,.47)]
        for a,b in zip(mouth,mouth[1:]): rod(a,b,.09,INK,n=6)
        for q in (mouth[0],mouth[-1]):oval(q,.092,INK,6,3)
    for i in range(14):jewel((-6.76-i*.72,1.34*sin(i*.63),0),.2+i%4*.11,LIGHT)

def honey():
    for i in range(-2,3):
        for j in range(2 if i%2 else 3):
            x,y=3.22*i,3.73*(j-(.5 if i%2 else 1))
            is_full=(i+j)%3==0
            hoop((x,y,0),1.79,.33,GOLD,6,1.26)
            if is_full:
                rod((x,y,-.39),(x,y,.3),1.8,BRASS,n=6)
                jewel((x,y,.39),1,LIGHT)
            if j==0:
                pole((x,y-5.58,0),4.21,.23,GOLD,.54,6)
                oval((x,y-5.45,0),.5,GOLD,7)
    for i in range(3):
        with at((5*i-4,4.85-i%2*2,1.31),s=.75):
            for j in range(7):
                oval((1.63*cos(j*TAU/7),1.63*sin(j*TAU/7),0),1,W,6,3)
            oval((0,0,.64),1.36,GOLD,8)

def bolt(x,y,s=1):
    with at((x,y,0),s=s):
        nodes=[(0,0),(2.1,0),(-.2,-4.2),(2.4,-3.9),(-2.7,-11),(-.35,-5.7),(-3,-6.14)]
        for a,b,c in [(0,1,2),(0,2,6),(6,2,5),(5,2,3),(5,3,4)]:
            tile([(nodes[i][0],nodes[i][1],0) for i in [a,b,c]],LIGHT)

def storm():
    for x,y,s in [(-6,3,.73),(5,3,.87),(0,4.3,1.14)]:
        puff((x,y,0),s*2.07,'7653b9')
        bolt(x,y-1,s)
    for i in range(23):
        x,y=rng.uniform(-9,9),rng.uniform(-6,1)
        ribbon([(x,y,1),(x-.51,y-1.41,1)],.102,CYAN)

def tower():
    island(4.9,MOSS)
    pole((0,0,0),6.3,2.6,NAVY,1.88,8)
    for i in range(3):
        pole((0,1.44+i*1.83,0),.25,2.69-.21*i,LILAC,n=8)
    pole((0,6.3,0),2.35,1.84,CYAN,n=8)
    pole((0,8.65,0),2.11,2.7,VIOLET,.19,8)
    pole((0,10,0),3,.24,GOLD)
    oval((0,12.39,0),.82,LIGHT)
    for s in SIDES:
        ribbon([(0,12.5,0),(s*2,13.6,.1),(s*3.7,13.12,.1),(s*7,15.2,.1)],.21,CYAN)
        for j in range(4):
            x=s*(2+j*.84)
            pole((x,0,2*sin(j*3)),1.4+j*.66,.91,VIOLET,0,5,CYAN)

def pagoda():
    island(5.5)
    for i in range(4):
        w=3.8-i*.66
        y=2.42*i
        box((0,y+1,0),(1.43*w,2.21,1.43*w),RED)
        for j in [-1,0,1]:
            box((j*w*.43,y+1,.72*w),(.27*w,1.52,.2),LIGHT)
        for sign in SIDES:
            box((sign*.79*w,y+1,1.44),(.23,2.1,.23),WOOD)
        form((0,y,0),[(2,0),(2,1.67*w),(2.28,1.75*w),(2.72,.97*w),(3.34,.7*w),(3.34,0)],
             lambda a,b: [WOOD,GOLD,INK,NAVY,WOOD][b],4,1,pi/4)
        for sign in SIDES:
            with at((sign*w*1.29,y+2.52,0),rz=28*sign):
                box((0,0,0),(.98,.27,.87),GOLD)
    pole((0,10,0),3,.31,GOLD,.015)
    for side in SIDES:
        tree((side*3.85,0,2),1.48,PINK)
        bunting((side*5,4.45,2.5),(0,3.65,3.65),6,1.4)

def lamps():
    for i in range(11):
        x=rng.uniform(-6,6)
        with at((x,rng.uniform(-5,6),rng.uniform(-4,3)),s=rng.uniform(.48,1.29)):
            form((0,0,0),[(-1.89,.62),(-1.53,.78),(-1.22,1.17),(1.15,1.23),(1.3,1),(1.36,0)],
                lambda a,b:[GOLD,RED,(CORAL,LIGHT),GOLD,BRASS][b],8)
            jewel((0,-.13,1.23),.62,W)
            ribbon([(0,-1.79,0),(0,-3.43,.12)],.094,GOLD)
            oval((0,-3.4,0),.26,LIGHT,6,3)

def jelly(c=AQUA):
    form((0,0,0),[(.04,0),(.06,5),(.78,5.2),(2.14,4.88),(3.44,4.13),(4.4,2.66),(4.92,0)],
        lambda i,j:[VIOLET,c,(W,c),(c,TEAL if c==AQUA else VIOLET),(TEAL if c==AQUA else VIOLET,c),W][j],16)
    for i in range(12):
        a=TAU*i/12
        x,z=cos(a)*4.44,sin(a)*4.44
        oval((x,0,z),(.88,.78,.82),c,7,3)
        u=rng.uniform(.59,1.02)
        pts=[(x+sin(j*.69+i)*1.46*j/11,-.84*j*u,z+.2*cos(j)) for j in range(13)]
        ribbon(pts,.32 if i%2 else .16,c,W if i%2 else PINK)
        jewel(pts[-1],.46,LIGHT)
    for s in SIDES:eyes((s*1.64,2.14,4.52),.45)
    jewel((0,3.42,4.28),.58,W)

def comet():
    for i in range(13):
        with at((rng.uniform(-4,4),rng.uniform(-3,3),rng.uniform(-3,3)),rz=-rng.uniform(28,66)):
            r=rng.uniform(.68,2.31)
            pole((0,-r*.6,0),r*1.4,r,[VIOLET,BLUE,PINK][i%3],r*.89,5)
            pole((0,r*.8,0),r*2.41,r*.89,[LILAC,CYAN,PINK][i%3],0,5,W)
            pole((0,-r*2.35,0),r*1.75,.01,INK,r,5)
    for j in range(18):
        jewel((rng.uniform(-7,8),rng.uniform(-6,7),rng.uniform(-2,4)),rng.uniform(.21,.68),W if j%2 else GOLD)

def rocket():
    form((0,0,0),[(-4,0),(-4,1.6),(-3.12,2.06),(-2.33,2.31),(2.85,2.5),(4.56,2.24),(6.66,1.07),(7.54,0)],
        lambda i,j:[INK,INK,RED,W,CREAM,RED,CORAL][j],14)
    hoop((0,1.6,2.46),1.01,.26,GOLD,16,.39)
    rod((0,1.6,1.98),(0,1.6,2.62),1.04,BLUE,n=16)
    jewel((-.26,1.86,2.68),.58,CYAN)
    for s in SIDES:
        fin([(2*s,.5,0),(3.96*s,-1.7,0),(4.5*s,-5,0),(1.66*s,-3.41,0)],(s*2.5,-1.43,1.19),RED,CORAL)
    pole((0,-9,0),5,.02,CORAL,1.42,11,LIGHT)
    for i in range(7):
        jewel((rng.uniform(-2,2),rng.uniform(-11,-6),1.22),.46,LIGHT)

def gate():
    for i in range(2):
        hoop((0,0,-i*1.76),7,.97,lambda j: [W,NAVY,INK,NAVY][j%4],32,1.18)
        hoop((0,0,.58-i*1.76),6.67,.35,CYAN,32)
    for i in range(8):
        with at(rz=45*i):
            box((0,7.69,-.76),(1.28,2.23,4.08),GOLD)
            box((0,7.69,1.32),(.72,1.58,.26),W)
            jewel((0,6.41,1.44),.61,CYAN)
    with at(ry=28,rz=-24,s=.47):
        rocket()

def panel(w,h):
    box((0,0,0),(w+.29,h+.29,.26),GOLD)
    box((0,0,.12),(w,h,.14),NAVY)
    for i in range(5):
        for j in range(3):
            x=(i-2)*w/5;y=(j-1)*h/3
            a=w/10-.05;b=h/6-.05
            tile([(x-a,y-b,.22),(x+a,y-b,.22),(x+a,y+b,.22),(x-a,y+b,.22)],
                 INK if j==0 else BLUE,BLUE if j==0 else SKY if j==1 else VIOLET)

def satellite():
    box((0,0,0),(4,3.5,3.8),W)
    box((0,0,2.02),(3.43,2.8,.36),INK)
    for s in SIDES:
        oval((s*.74,.12,2.32),(.32,.64,.26),CYAN,8)
        rod((2*s,0,0),(4*s,0,0),.32,CREAM)
        with at((6.69*s,0,0),ry=-s*14):
            panel(7.54,4.33)
        pole((1.51*s,1.44,0),2.65,.08,GOLD)
        oval((1.51*s,4.09,0),.35,RED,7)
    with at((0,-2,0),rx=43):
        form((0,0,0),[(0,.41),(-1,2.58),(-1.22,2.66),(-.56,0)],
             lambda i,j:[COAL,GOLD,CREAM][j],14)
        pole((0,-2.5,0),2,.11,INK)
        oval((0,-2.5,0),.42,GOLD)

def sunwheel():
    for j in range(12):
        with at(rz=30*j):
            box((0,5.36,0),(.26,6.73,.34),GOLD)
            with at((0,6.47,0),ry=36):
                panel(2.28,5.16)
    hoop((0,0,0),2.47,.34,W)
    hoop((0,0,0),4.21,.21,PEACH,n=36)
    oval((0,0,0),2.26,GOLD,12,7)
    jewel((0,0,2.33),1.66,W,8)

def station():
    hoop((0,0,0),6.87,1.77,lambda j:[W,CREAM,NAVY,CYAN][j%4],32,2.5)
    hoop((0,0,1.38),6.98,.29,CYAN,32)
    hoop((0,0,1.39),8.38,.22,GOLD,32)
    for i in range(8):
        with at(rz=45*i):
            box((0,4.4,0),(.73,6.56,1.45),W)
            box((0,7.7,.12),(1.93,2.71,3.1),INK)
            box((0,7.7,1.7),(1.44,1.82,.12),TEAL)
            box((0,7.7,1.79),(1.58,.34,.12),CYAN)
            if i%2:
                with at((0,10,0)):panel(5.5,2.21)
    rod((0,0,-3.76),(0,0,2.42),2.47,W,n=16)
    hoop((0,0,2.51),1.94,.43,GOLD,n=16)
    rod((0,0,2.31),(0,0,2.61),1.99,NAVY,n=16)
    jewel((0,0,2.65),1.66,LIGHT,5)

def glints(c=LIGHT):
    for i in range(23):
        p=(rng.uniform(-7.5,7.5),rng.uniform(-6,6),rng.uniform(-3,3))
        jewel(p,rng.uniform(.23,.98),c if i%2 else W)

def birds():
    for i in range(5):
        with at((3*i,1.24*abs(i-2),2*sin(i)),rz=rng.uniform(-16,16)):
            oval((0,0,0),(1,.48,.48),W,7,3)
            for s in SIDES:
                fin([(0,0,0),(-.78,1,1.6*s),(-1.92,1.24,2.76*s),(-.8,.42,1.47*s)],(-.54,.61,1.2*s),W,CREAM)
            rod((.75,0,0),(1.63,-.15,0),.25,GOLD,0,5)
            oval((.47,.14,.36),.102,INK,5,3)

def flotilla():
    for x,y,c in [(-5,1,TEAL),(0,-4,RED),(5,5,GOLD)]:
        with at((x,y,x*.51),s=.52):
            # Use a smaller envelope for the distant flight.
            form((0,0,0),[(-3.6,0),(-3.6,.96),(-.21,3.87),(2.6,4.13),(4.88,3.16),(6.27,0)],lambda i,j:c if i%2 else W,12)
            for sign in SIDES:rod((sign*.82,-5.3,0),(sign*.87,-3.58,0),.062,WOOD,n=4)
            box((0,-5.8,0),(2.1,1.54,1.79),BROWN)

def fittings(part):
    # Small features grouped with their parent, so a whole ship is one draw.
    if part=='Hero' and region==2:
        for i in range(3):
            x=2.3-i*5.8
            for dx in (-1.7,1.7):
                for a,_ in circle(8):
                    ribbon([(x+dx,-1.35,1.78),(x+dx+.76*cos(a),-1.35+.76*sin(a),1.78)],.122,GOLD)
            if i:
                for dx in [-1.55,0,1.55]:
                    box((x+dx,.95,1.46),(.96,.1,.1),CREAM)
                box((x,-.094,1.41),(5,.11,.12),GOLD)
                for j in SIDES:
                    lamp((x+j*2.38,.52,1.43),.45)
        for j in range(8):
            x=5.43+.41*(1-abs(j-3.5)/3.5)
            rod((5,-.53,(j-3.5)*.32),(x,-1.81,(j-3.5)*.45),.106,RED,n=5)
        for i in range(3):
            pole((2.21+i*.61,1.23,0),.64,.23,GOLD)
        for s in SIDES:
            rod((.68,.51,s*1.39),(4.84,.51,s*1.39),.084,CREAM)
        jewel((.25,-.34,1.48),.41,GOLD,5)
    if part=='Companion' and region==3:
        for j in range(3):
            with at((4*j-4,2.3*sin(j*3-1),-2*j),rz=26+j*9,s=.89+j*.078):
                jewel((0,0,.92),.88,LIGHT,5)
                for s in SIDES:
                    ribbon([(0,2.5,0),(s*2,0,.36),(0,-3,0)],.109,BRASS)
                    ribbon([(s*2,0,.35),(s*2.45,-1,.27),(s*2.25,-2.36,.18)],.21,ROSE if s>0 else GOLD)
    if part=='Hero' and region==4:
        for x,h,w in [(-4,5.44,2.2),(.55,8.07,3),(5,4.24,1.56)]:
            for s in SIDES:
                cable((x+w*s,h-1.53,0),(x+4*s,-1.46,.34),.48,.044,CREAM,6)
                path=[]
                for k in range(7):
                    t=k/6
                    path.append((x+s*(w-t*.29)+.53*sin(pi*t),h-1.58-t*(h-1.5),.26+sin(pi*t)*1.35))
                ribbon(path,.114,GOLD)
                foot=(x+s*.65,-1.25,1.95)
                rod(foot,(foot[0],-.65,1.95),.076,WOOD)
        for i in range(7):
            x=(i-3)*1.76
            z=2.79*sqrt(1-(i-3)**2*.0576)
            hoop((x,-2.64,z+.34),.28,.13,GOLD,10,.19)
            oval((x,-2.64,z+.37),(.26,.26,.15),CYAN,7,4)
        for j in range(17):
            a=j*pi/16;b=(j+1)*pi/16
            q=(7.83*cos(a),-1.39,2.98*sin(a))
            pole(q,.85,.086,BRASS,n=4)
            rod((q[0],-.54,q[2]),(7.83*cos(b),-.54,2.98*sin(b)),.109,WOOD,n=4)
        for s in SIDES:
            lamp((6*s,.31,1.99),.78)
            ribbon([(0,7,0),(s*1.55,7.42,.05),(s*3.72,6.92,.06)],.21,RED)
        rod((6,-1,0),(10,1.41,0),.146,WOOD,.1)
        cable((10,1.41,0),(6,-3,0),1.21,.1,GOLD)
    if region==7 and part!='Detail':
        with at(rz=-6):
            for s in SIDES:
                for x in [1.21,1.82]:
                    rod((x,-1,s*1),(x,2.66,s*5.24),.041,CREAM,n=4)
                rod((1.3,-2.14,s*2.18),(1.3,-2.14,s*2.29),.39,GOLD,n=12)
                for j in range(5):
                    box((1.41,2.8,s*(1+j*.89)),(2.65,.06,.085),BRASS)
            for j in range(6):
                box((2.15+j*.34,.18,1.53),(.14,.56,.19),INK)
            with at((1.52,1.71,0),s=.71):bear_small()
    if region==8 and part=='Hero':
        for j in range(7):
            a=TAU*j/7
            x,z=cos(a)*2,sin(a)*2
            pole((x,6.3,z),2.45,.117,CREAM,n=6)
            lamp((x*1.25,5.6,z*1.25),.61)
        for j in range(4):
            with at((0,11.48+j*.59,0),rx=90):
                hoop((0,0,0),1.32-j*.18,.21,CREAM,14)
        for i in range(3):
            box((0,1.25+i*1.88,2.57-i*.24),(.78,.95,.28),GOLD)
            box((0,1.25+i*1.88,2.69-i*.24),(.51,.82,.16),CYAN)
    if region==9 and part=='Hero':
        for j in range(4):
            w=3.8-j*.66
            h=j*2.42
            for i in range(-4,5):
                x=w*i*.21
                box((x,h+.45,w*.79),(.087,.71,.088),BRASS)
                if i%2==0:
                    box((x*.86,h+1.12,w*.79),(.1,1.72,.11),WOOD)
            for s in SIDES:
                lamp((s*w*1.12,h+1.53,w*1.19),.54-j*.041)
            box((0,h+.81,w*.784),(w*1.91,.12,.13),GOLD)
        for i in range(5):
            box((0,i*.16,4.48-i*.26),(3.51-i*.18,.23,.47),CREAM)
    if region==10 and part!='Detail':
        for i in range(12):
            a=i*TAU/12
            r=4.61
            for j in range(5):
                y=.41+.86*j
                q=[5.22,5.2,4.95,4.61,3.77][j]
                oval((cos(a)*q,y,sin(a)*q),.142 if j%2==0 else .078,W if j%2 else CYAN,5,3)
        for j in range(5):
            with at((0,4.76,0),ry=j*72):
                fin([(-.47,0,0),(0,1.35,1.46),(.47,0,0)],(0,.56,.83),PINK,W)
        for s in SIDES:
            oval((s*2.66,1.44,4.36),(.49,.21,.17),ROSE,8,4)
        ribbon([(-.52,1.79,4.99),(0,1.43,5.22),(.52,1.79,4.99)],.112,NAVY)
    if region==11 and part=='Hero':
        for j in range(4):
            with at((j*2-4,0,-.74*j),rz=24):
                for k in range(4):
                    x=k*.28
                    tail=[(x,.11*k,0),(x+5,1,0),(x+10,1.57+sin(k),0),(x+19,1.61*k,0)]
                    ribbon(tail,.22 if k==1 else .071,[W,PINK,CYAN,SKY][k])
        with at((0,0,0),rx=70,rz=24):hoop((0,0,0),8,.23,GOLD,42,.19)
    if (region in [11,14] and part=='Companion') or (region==12 and part=='Hero'):
        with at(ry=28 if region==12 else 0,rz=-24 if region==12 else 0,s=.47 if region==12 else 1):
            studs((0,1.6,2.69),1.15,1.15,W)
            for j in range(3):
                pole((0,-3.87-j*.37,0),.16,1.69-.12*j,GOLD,n=14)
            for s in SIDES:
                for j in range(3):
                    x=s*(.27+.47*j)
                    box((x,-1.26,2.33-.12*j),(.19,.75,.24),TEAL)
                with at((s*2.77,-2.76,.05)):
                    form((0,0,0),[(-2,0),(-2,.77),(-1.57,.96),(.96,.96),(1.64,.81),(2.7,0)],
                         lambda i,j:[INK,GOLD,W,RED,CORAL][j],12)
                    pole((0,-5.58,0),3.65,.01,RED,.69,9,LIGHT)
            pole((0,7.16,0),1.44,.097,GOLD,n=8)
            oval((0,8.63,0),.29,CYAN)
    if region in [12,13,14] and part=='Hero':
        for j in range(24):
            with at(rz=j*15):
                if region==14:
                    box((0,7.86,1.42),(.94,.79,.26),NAVY)
                    for s in SIDES:box((s*.21,7.86,1.63),(.284,.48,.15),CYAN if j%3 else LIGHT)
                    if j%3==0:
                        rod((0,3.44,1.55),(0,6.89,1.55),.128,GOLD)
                        for s in SIDES:
                            rod((0,4.08,0),(s*1.63,7.1,0),.13,COAL)
                            box((s*1.28,9.15,.51),(.55,1.94,1.63),W)
                        pole((0,8.2,0),3.27,.081,GOLD,n=5)
                        oval((0,11.5,0),.23,RED,7,4)
                elif region==12:
                    box((0,7.52,1.04),(.94,.48,.26),GOLD if j%3 else W)
                    box((0,7.52,1.19),(.67,.26,.12),LIGHT)
                    if j%3==0:
                        pole((0,8,0),3.77,.23,NAVY,.056)
                        oval((0,11.74,0),.33,CYAN,7,4)
                elif j%2==0:
                    box((0,3.54,.24),(1.56,.67,.77),GOLD)
                    jewel((0,3.54,.68),.36,W)
                    pole((0,8.79,0),2.36,.16,PEACH,.026)
                    oval((0,11,0),.27,LIGHT,7,4)
        if region==14:
            studs((0,0,2.76),2.18,2.18,CREAM,16)
            hoop((0,0,-1.4),5.92,.17,TEAL,40)
            for j in range(4):
                with at(rz=j*90+21):
                    pole((0,7.6,0),1.84,.42,INK)
                    with at((0,10.45,0),ry=25):
                        panel(4.2,2.05)
    if (region in [12,13] and part=='Companion') or (region==14 and part=='Detail'):
        for j in range(4):
            box((0,-1.41+j*.24,2.08),(3.69,.083,.22),GOLD)
        for s in SIDES:
            lamp((s*1.92,-1.81,.26),.56)
            rod((s*1.94,-.63,0),(s*3.22,-2.2,0),.086,CREAM)
    if region==8 and part=='Companion':
        for i in range(3):
            with at(((i-1)*5.69,3.37,1.3),s=.79):
                for j in range(5):
                    oval((cos(j*TAU/5)*2.31,sin(j*TAU/5)*1.26,0),(2.86,2.44,1.78),'8368d4',9,5)

def bear_small():
    oval((0,.94,0),(.86,.84,.74),'df904b')
    for s in SIDES:
        oval((s*.66,1.51,0),.36,BROWN,7,4)
        oval((s*.36,.97,.66),.13,INK,6,4)
    oval((0,.67,.66),(.39,.28,.13),CREAM)
    oval((0,.76,.81),.12,INK,6,3)

def run():
    # Export one mesh per actor. Pivoted windmill sails stay independent.
    def actor(role,title,fn,*args,**kwargs):
        fn(*args)
        fittings(role)
        finish(title,role,**kwargs)
    A='Hero'; B='Companion'; C='Detail'
    if region==0:
        actor(A,'Festival',balloon,RED)
        actor(B,'Brookside',village)
        actor(C,'Swallows',birds)
    elif region==1:
        actor(A,'Flour Mill',village,True)
        actor('Rotor','Sails',sails,center=(0,6.9,2.05))
        actor(B,'Balloons',flotilla)
        actor(C,'Swallows',birds)
    elif region==2:
        actor(A,'Cloudline',train)
        actor(B,'Airmail',balloon,BLUE,GOLD)
        actor(C,'Swallows',birds)
    elif region==3:
        actor(A,'Koi',carp)
        actor(B,'Silk Diamonds',kites)
        actor(C,'Kite School',carp,False,TEAL)
    elif region==4:
        actor(A,'Dawn Sailor',ship)
        actor(B,'Buoys',flotilla)
        actor(C,'Rigging',kites)
    elif region==5:
        actor(A,'Gentle Giant',carp,True,SKY)
        actor(B,'Isle of Mist',village)
        actor(C,'Gulls',birds)
    elif region==6:
        actor(A,'Pollen Pilot',bee)
        actor(B,'Daisy Hive',honey)
        actor(C,'Dust',glints)
    elif region==7:
        actor(A,'Barnstormer',plane)
        actor(B,'Wingman',plane,TEAL)
        actor(C,'Squadron',birds)
    elif region==8:
        actor(A,'Tesla Light',tower)
        actor(B,'Nimbus',storm)
        actor(C,'Sparks',glints,CYAN)
    elif region==9:
        actor(A,'Last Light',pagoda)
        actor(B,'Wishing Lights',lamps)
        actor(C,'Fireflies',glints)
    elif region==10:
        actor(A,'Moon Jellies',jelly)
        actor(B,'Little Sister',jelly,PINK)
        actor(C,'Polar Dust',glints,CYAN)
    elif region==11:
        actor(A,'Crystal Choir',comet)
        actor(B,'Meteor Chaser',rocket)
        actor(C,'Dust',glints)
    elif region==12:
        actor(A,'Stargate',gate)
        actor(B,'Probe',satellite)
        actor(C,'Orbital Dust',glints,CYAN)
    elif region==13:
        actor(A,'Heliotrope',sunwheel)
        actor(B,'Relay',satellite)
        actor(C,'The Flare',glints)
    else:
        actor(A,'Starport',station)
        actor(B,'Homebound',rocket)
        actor(C,'Beacon',satellite)

def export(c,n):
    bpy.ops.object.select_all(action='DESELECT')
    for ob in c.objects:ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/f'wonders_{n:02}.glb'),export_format='GLB',
        use_selection=True,export_normals=False,export_texcoords=False,export_materials='NONE',
        export_vertex_color='ACTIVE',export_active_vertex_color_when_no_material=True,
        export_cameras=False,export_animations=False,export_skins=False,export_morph=False)
    print('Baked',n,[(o.name,len(o.data.loop_triangles)) for o in c.objects],flush=True)

def gallery_offset(n,role):
    x,y=52*(n%3-1),39*(n//3)
    offset={'Hero':-9,'Rotor':-9,'Companion':11,'Detail':0}[role]
    return V((x+offset,y+(12 if role=='Detail' else 0),0))

# Open the editable file and run with -- rebake to include hand edits.
if __name__=='__main__' and 'rebake' in sys.argv:
    for region,name in enumerate(NAMES):
        collection=bpy.data.collections[f'{region+1:02} {name}']
        for ob in collection.objects:
            ob.location-=gallery_offset(region,ob['art_role'])
        try:export(collection,region)
        finally:
            for ob in collection.objects:
                ob.location+=gallery_offset(region,ob['art_role'])
elif __name__=='__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.view_settings.view_transform='Standard'
    scene.unit_settings.system='METRIC'
    palette=bpy.data.materials.new('Pigment • painted skylight')
    palette.use_nodes=True
    nodes=palette.node_tree.nodes
    links=palette.node_tree.links
    ink=nodes.new('ShaderNodeVertexColor')
    ink.layer_name='Pigment'
    ink.location=(-440,90)
    emit=nodes.new('ShaderNodeEmission')
    emit.location=(-40,90)
    links.new(ink.outputs[0],emit.inputs[0])
    links.new(emit.outputs[0],nodes.get('Material Output').inputs[0])
    nodes.remove(nodes.get('Principled BSDF'))
    begin()
    for region,name in enumerate(NAMES):
        rng=Random(region+72)
        collection=bpy.data.collections.new(f'{region+1:02} {name}')
        scene.collection.children.link(collection)
        run()
        export(collection,region)
        for ob in collection.objects:
            ob.location+=gallery_offset(region,ob['art_role'])
    bpy.ops.object.select_all(action='DESELECT')
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                vp=area.spaces.active
                vp.shading.color_type='VERTEX'
                vp.shading.light='FLAT'
                vp.overlay.show_overlays=False
                vp.region_3d.view_distance=42
                vp.region_3d.view_location=(-52,1,0)
                vp.region_3d.view_rotation=Matrix.Rotation(radians(73),3,'X').to_quaternion()
    bpy.context.preferences.filepaths.save_version=0
    bpy.context.preferences.filepaths.file_preview_type='NONE'
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT.parent/'Sky Gallery.blend'),compress=True)
