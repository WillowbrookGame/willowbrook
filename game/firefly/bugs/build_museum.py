"""Blender 5.3. Build the two public faces of Moonwater in Godot metres.
The street and lobby load independently. Geometry is grouped by motion and
finish. Glass is opaque and painted so it works on the Compatibility renderer.
"""
from pathlib import Path
import sys
from math import pi, tau, sin, cos, sqrt
from random import Random
import bpy
from mathutils import Vector as V

OUT=Path(__file__).parent
sys.dont_write_bytecode=True
sys.path.insert(0,str(OUT))
from build_bugs import angles
from glasshouse_mesh import Batch,ring
import build_borders as nursery

X,Y,Z=V((1,0,0)),V((0,1,0)),V((0,0,1))
DEEP,INK,OIL,SEA,JADE="0d293f","14354a","125565","1d8789","46baac"
COPPER,GOLD,BRASS,LEMON,CREAM="a75537","ffce70","d58b47","fff7b1","ffe5b5"
WINE,ROSE,PINK,APRICOT="682e56","eb5275","ff94a1","ff9862"
SKY,ICE,MINT,IRIS,VIOLET="51cde7","a1f5ff","72f9d1","7874dd","463983"
BARK,WOOD,SAND="703637","ae5941","eeb78b"
rng=Random(3817)


def begin():
    global stone,glass,lamp,florals,groups
    bpy.ops.wm.read_factory_settings(use_empty=True)
    groups=[]
    stone=mesh("Masonry")
    glass=mesh("Enamel")
    lamp=mesh("Gilding")
    florals=mesh("Petalwork")


def mesh(name):
    p=Batch(name)
    groups.append(p)
    return p


def export(name):
    for obj in groups:
        if obj.faces:obj.finish()
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+".glb")),export_format="GLB",
                              export_yup=True,export_vertex_color="ACTIVE",
                              export_normals=False,export_animations=False)


def arc(p,u,v,a=0,b=pi,n=24):
    return [p+u*cos(a+(b-a)*i/n)+v*sin(a+(b-a)*i/n) for i in range(n+1)]


def band(m,p,u,v,thickness,color,n=32):
    m.line(arc(p,u,v,0,tau,n),thickness,color,5)


def star(m,p,u,v,color):
    points=[p+(u*cos(t)+v*sin(t))*(.41 if j%2 else 1.) for j,t in enumerate(angles(8))]
    for j,a in enumerate(points):
        m.face([a,points[j-1],p+u.cross(v).normalized()*.026],color)


def upright(m,p,r,h,c,cap=None,n=10):
    m.rod(p,p+Y*h,r,c,cap,n)


def mount(p,r,h):
    for a,b,c,d in [(0,.11,1.,BRASS),(.11,.24,.84,INK),(.24,.28,.92,GOLD),
                    (.28,.87,.74,SEA),(.87,.93,.94,BRASS),(.93,1.,1.03,GOLD)]:
        upright(stone,p+Y*a*h,c*r,(b-a)*h,d)


def pillar(p,r,h):
    mount(p,r*1.59,h*.16)
    upright(stone,p+Y*h*.16,r,.722*h,OIL,r*.78,12)
    for t in angles(8):
        a=ring(t)
        stone.rod(p+Y*h*.18+a*r,p+Y*h*.891+a*r*.78,r*.061,GOLD,n=4)
    for y,w,shade in [(.17,1.19,GOLD),(.81,.96,BRASS),(.86,1.19,GOLD),(.9,1.39,JADE),(.96,1.66,GOLD)]:
        upright(stone,p+Y*y*h,w*r,h*.048,shade)
    for t in angles(6):
        v=ring(t)
        stone.leaf(p+v*r*.86+Y*h*.83,p+v*r*1.77+Y*h*.977,r*.461,GOLD,v)


def pendant(p,size,chain=0):
    if chain>0:stone.rod(p+Y*.48*size,p+Y*chain,.019*size,BRASS,n=5)
    for s in (-1,1):
        a=p+Y*.28*size*s
        stone.rod(a,a+Y*.177*size*s,.28*size,INK,.089*size,8)
        stone.rod(a,a+Y*.037*size*s,.29*size,GOLD,n=8)
        lamp.gem(p+Y*.49*s*size,.064*size,.137*size,LEMON)
    lamp.oval(p,(size*.236,size*.388,size*.236),"ffdf84",8,5)
    for t in angles(4):
        v=ring(t,.218*size)
        stone.rod(p+v-Y*.28*size,p+v+Y*.28*size,.017*size,COPPER,n=4)


def butterfly():
    # Each large pane is a fan of cut glass with a dark leading edge.
    middle=mesh("Brooch")
    middle.oval((0,0,.065),(.076,.381,.085),INK)
    for i in range(6):middle.oval((0,-.26+i*.095,.119),(.066,.047,.049),BRASS if i%2 else GOLD)
    middle.oval((0,.261,.097),(.103,.103,.084),GOLD)
    for s in (-1,1):
        middle.line([V((s*.034,.26,.082)),V((s*.069,.406,.075)),V((s*.18,.493,.041))],.013,INK,5)
        middle.gem((s*.18,.493,.041),.026,.038,LEMON)
        wing=mesh("WingL" if s<0 else "WingR")
        def pt(x,y,z=0):return V((x*s,y,z))
        for border,centre,colors in [
            ([(.018,.073),(.163,.366),(.398,.637),(.716,.788),(.974,.812),(1.031,.59),(.947,.323),(.732,.135),(.361,.016)],
             (.49,.34),[LEMON,APRICOT,ROSE,PINK,IRIS,SKY,MINT,JADE,ICE]),
            ([(.028,.031),(.459,.083),(.787,.118),(.885,-.043),(.792,-.235),(.586,-.345),(.399,-.571),(.268,-.426),(.132,-.182)],
             (.47,-.135),[APRICOT,GOLD,PINK,ROSE,IRIS,VIOLET,SKY,MINT,CREAM])]:
            outline=[pt(x,y,.031*x+.06*abs(y)) for x,y in border]
            hub=pt(*centre,.118)
            rim=[q.lerp(hub,.096) for q in outline]
            wing.strip(outline,rim,INK)
            for j,q in enumerate(rim):
                wing.face([q,rim[j-1],hub],colors[j])
                wing.rod(hub,q,.011,DEEP,.007,4)
                if j in [2,3,4,5,6]:
                    wing.gem(q.lerp(hub,.19)+Z*.019,.027,.035,LEMON,5)
            wing.line(outline+[outline[0]],.013,GOLD,5)
            for r,z,c in [(.118,.007,INK),(.089,.019,GOLD),(.061,.032,OIL),(.034,.043,ICE)]:
                wing.oval(hub+Z*z,(r,r,.018),c,10,4)


def window(p,u,d,w,h,tint=0):
    # Dark bronzed frame, dawn panes, layered hills and a scalloped fanlight.
    def at(x,y,z=0):return p+u*x+Y*y+d*z
    for j,c in enumerate(["175564","217e8d","47aec1","73cde0","89dae1","ffd5a0"] if tint==0 else
                         ["273763","424f88","786bb3","b786cd","ff90aa","ffd2a4"]):
        a,b=h*j/6,h*(j+1)/6
        glass.face([at(-w,a),at(w,a),at(w,b),at(-w,b)],c)
    for layer,col in enumerate([OIL if not tint else VIOLET,INK]):
        for j in range(16):
            x0,x1=-1+j/8,-1+(j+1)/8
            def peak(x):return h*(.38+.12*sin(4.*x+layer*3.1+tint)-.13*layer+.056*cos(14*x))
            z=.012*(1+layer)
            glass.face([at(w*x0,0,z),at(w*x1,0,z),at(w*x1,peak(x1),z),at(w*x0,peak(x0),z)],col)
    radius=w*.85
    fan=arc(at(0,h),u*w,Y*radius,n=12)
    for j in range(12):
        glass.face([at(0,h),fan[j],fan[j+1]],[MINT,ICE,SKY,IRIS,PINK,LEMON][min(j,11-j)])
        if j%2==0:stone.rod(at(0,h,.042),fan[j]+d*.042,w*.019,GOLD,n=4)
    for off,r,c in [(.036,.066,INK),(.067,.024,GOLD)]:
        stone.line([at(w,0,off)]+[q+d*off for q in fan]+[at(-w,0,off)],r*w,c,5)
    for i in [-.51,0,.51]:
        stone.rod(at(i*w,0,.038),at(i*w,h,.038),.021*w,INK,n=4)
    for y in [0.,h*.25,h*.86,h]:
        stone.rod(at(-w,y,.051),at(w,y,.051),.027*w,BRASS,n=5)
    for s in [-1,1]:
        lamp.leaf(at(.51*s*w,h*.51,.084),at(.51*s*w,h*.74,.084),.067*w,LEMON,d)
    star(lamp,at(0,h,.084),u*.17*w,Y*.318*w,LEMON)


def entry(p,u,d,w,h,tone,inside=False):
    def at(x,y,z=0):return p+u*x+Y*y+d*z
    def rect(x1,x2,y1,y2,z,color):
        stone.face([at(x1,y1,z),at(x2,y1,z),at(x2,y2,z),at(x1,y2,z)],color)
    rect(-w,w,0,h,.015,INK)
    for s in (-1,1):
        rect(.026*s,(w-.046)*s,.049,h-.04,.029,tone)
        for j in range(5):
            x=(.05+.213*j)*w*s
            stone.rod(at(x,.083,.038),at(x,h,.038),.011,INK,n=4)
        for offset in [.14,.8]:
            x=offset*w*s
            stone.rod(at(x,.11,.057),at(x,h-.101,.057),.018,GOLD,n=4)
        for y in [.11,h*.28,h-.11]:
            stone.rod(at(s*w*.14,y,.057),at(s*w*.8,y,.057),.018,GOLD,n=4)
        centre=at(.465*w*s,h*.59,.085)
        stone.oval(centre,(w*.226 if u.x else .05,h*.198,.05 if u.x else w*.226),INK,12,7)
        band(stone,centre+d*.042,.23*w*u,Y*h*.198,.022,GOLD,14)
        star(lamp,centre+d*.083,u*.181*w,Y*.12*h,LEMON)
        stone.oval(at(.115*s,h*.427,.11),(.079,.084,.084),GOLD)
        pillar(at(w*1.19*s,0,.045),w*.114,h+.07)
    fan=arc(at(0,h),u*w,Y*w,n=18)
    for j in range(18):
        glass.face([at(0,h),fan[j],fan[j+1]],[ICE,JADE,SKY,OIL,GOLD,ROSE][j%6])
        if j%2:stone.rod(at(0,h,.048),fan[j]+d*.048,.014,GOLD,n=4)
    for ratio,thick,c in [(1.18,.149,INK),(1.272,.036,GOLD),(1.055,.056,BRASS),(1.,.029,GOLD)]:
        stone.line(arc(at(0,h,.077),u*w*ratio,Y*w*ratio,n=24),thick,c,7)
    stone.rod(at(-w*1.35,h,.085),at(w*1.35,h,.085),.067,GOLD)
    star(lamp,at(0,h+.18,.108),u*.204,Y*.34,LEMON)
    if inside:
        for y,width,c in [(h+.49,1.78,BRASS),(h+.494,1.71,INK)]:
            v=at(0,y,.274 if c==BRASS else .309)
            stone.box(v,(width*2,.764 if c==BRASS else .669,.1) if u.x else (.1,.764 if c==BRASS else .669,width*2),c)
        for s in [-1,1]:lamp.gem(at(1.54*s,h+.486,.371),.055,.118,LEMON)


def roof(p,rx,rz,rise,panels=24):
    def at(t,a,w=1.):
        return p+V((rx*cos(t)*cos(a)*w,rise*sin(a),rz*sin(t)*cos(a)*w))
    for j,t in enumerate(angles(panels)):
        delta=tau/panels
        for k in range(7):
            a,b=k*pi/14,(k+1)*pi/14
            tone=[OIL,SEA,"2a9fa2","45b8bd","5ad3cc","7fe1d1",MINT][k]
            if j%4==2 and k in [2,3,4]:tone=SKY
            glass.face([at(t,a),at(t+delta,a),at(t+delta,b),at(t,b)],tone)
        stone.line([at(t,k*pi/14,1.009) for k in range(8)],.032,BRASS if j%2 else GOLD,5)
    for a in [0,.37,.97]:
        band(stone,at(0,a,0),X*rx*cos(a),Z*rz*cos(a),.043,GOLD if a else INK,panels)
    finial=p+Y*rise
    upright(stone,finial,.186,.24,BRASS,.094)
    lamp.gem(finial+Y*.335,.116,.224,LEMON)

def spray(p,size,yaw=0):
    # Use the same foliage library as the private rooms, in compact urns.
    m=Batch("Spray")
    nursery.urn(m)
    for row,c in zip(m.faces,m.paint):
        vs=[]
        for i in row:
            x,z,y=m.verts[i]
            vs.append(p+V((cos(yaw)*x-sin(yaw)*z,y,-sin(yaw)*x-cos(yaw)*z))*size)
        florals.face(vs,c)


def front():
    begin()
    butterfly()
    stone.box((0,1.9,0),(8.,3.83,4.26),SAND)
    for y,w,h,c in [(.17,8.29,.332,DEEP),(.36,8.19,.08,GOLD),(.55,8.1,.29,OIL),
                    (.713,8.19,.066,BRASS),(3.57,8.14,.25,INK),(3.72,8.4,.08,GOLD),
                    (3.86,8.48,.21,SEA),(4.01,8.62,.114,BRASS)]:
        stone.box((0,y,0),(w,h,w-3.72),c)
    for s in [-1,1]:
        for t in [-1,1]:
            pillar(V((3.945*s,0,2.13*t)),.145,3.64)
        for a in [-1,1]:
            window(V((s*4.087,.737,a*.95)),Z,X*s,.85,1.89,1 if a==s else 0)
        for d in [-1,1]:
            window(V((s*2.661,.753,d*2.197)),X,Z*d,1.09,1.782,int(s==1))
        roof(V((s*2.77,4.03,0)),1.36,1.98,1.24,16)
        for i in range(5):
            x=(1.63+i*.541)*s
            stone.leaf((x,3.84,2.491),(x+.215*s,3.85,2.499),.064,GOLD)
        spray(V((s*1.897,0,2.62)),.684)
        spray(V((s*3.387,0,2.59)),.79)
        for j in range(6):
            p=V((s*(1.532+.474*j),.66,2.33))
            nursery.trail(florals,p,.53,.122,nursery.JADE)
        for t in [-1,1]:
            for j in range(4):
                q=V((s*(3.69-.41*j),3.71,2.421*t))
                nursery.trail(florals,q,.46+(.28 if j==0 else 0),.197,nursery.IVY)
        stone.line([V((s*1.783,2.69,2.139)),V((s*1.783,2.882,2.91)),V((s*1.783,2.782,3.051))],.048,INK)
        pendant(V((s*1.783,2.23,3.051)),.724,.617)
    window(V((0,.74,-2.196)),X,-Z,1.15,1.83)
    entry(V((0,0,2.194)),X,Z,1.048,2.22,OIL)
    # Broad gilded lintel above the visitor's head. Lettering is done at game resolution.
    for z,h,w,c in [(2.41,.752,4.724,BRASS),(2.456,.653,4.638,DEEP)]:
        stone.box((0,3.288,z),(w,h,.138),c)
    for s in [-1,1]:star(lamp,V((s*2.085,3.286,2.554)),X*.114,Y*.207,LEMON)
    for y,r,c in [(3.812,2.072,INK),(4.068,2.014,GOLD),(4.219,1.963,SEA),(4.389,2.082,BRASS)]:
        upright(stone,V((0,y,0)),r,.205,c,n=24)
    roof(V((0,4.58,0)),2.106,2.106,1.925)
    centre=V((0,4.15,2.291))
    for r,c in [(1.29,INK),(1.2,GOLD),(1.135,OIL)]:
        stone.rod(centre-Z*.28,centre,r,c,n=32)
        centre+=Z*.049
    for t in angles(24):
        lamp.gem(centre+V((cos(t),sin(t),0))*1.185,.039,.047,LEMON)
    for s in [-1,1]:
        stone.line([V((s*1.22,4.29,2.3)),V((s*1.754,4.09,2.29)),V((s*2.04,3.68,2.284))],.071,GOLD)
    stone.box((0,.038,3.12),(2.907,.1,1.953),INK)
    for i in range(7):
        for j in range(5):
            stone.box(((i-3)*.401,.097,2.38+.373*j),(.39,.022,.364),SEA if (i+j)%2 else OIL)
    for s in [-1,1]:stone.box((s*1.349,.116,3.12),(.042,.014,1.93),GOLD)
    for j in range(3):star(stone,V((0,.119,2.58+j*.604)),X*.25,Z*.225,LEMON)
    export("moonwater")


def carpet():
    # Curved marble inlay underneath the lily pool, with four radial paths.
    stone.box((0,-.177,0),(30,.299,26),DEEP)
    for x in range(-15,15):
        for z in range(-13,13):
            path=abs(x+.5)<2. or abs(z+.5)<2.
            c=rng.choice(["ffce94","f9c495","ebad85"]) if path else rng.choice(["448789","397980","4a9690"])
            stone.face([(x+.011,-.019,z+.011),(x+.989,-.019,z+.011),(x+.989,-.019,z+.989),(x+.011,-.019,z+.989)],c)
    for s in [-1,1]:
        for a in [X,Z]:
            length=12.9 if a.x else 14.9
            cross=Z if a.x else X
            for q,r,c in [(1.96,.089,INK),(1.943,.023,GOLD),(2.26,.048,GOLD)]:
                p=a*s*q
                stone.face([p+a*r+cross*length,p-a*r+cross*length,p-a*r-cross*length,p+a*r-cross*length],c)
            for j in range(8,13):
                star(stone,a*j*s+Y*.016,a*.249,cross*.182,WOOD)
    for j,(radius,c) in enumerate([(8.45,INK),(8.294,BRASS),(8.218,LEMON),(8.13,OIL),
            (7.45,GOLD),(7.4,SAND),(7.26,"fac697"),(5.86,GOLD),(5.77,INK),
            (5.626,JADE),(5.36,CREAM),(5.25,SEA),(4.49,INK),(4.36,GOLD),(4.22,DEEP)]):
        stone.disk(Y*(.008+.0025*j),radius,radius,c,80)
    for j,t in enumerate(angles(64)):
        point=ring(t,7.788)+Y*.045
        star(stone,point,ring(t,.218),ring(t+pi/2,.274),GOLD if j%2 else MINT)
        if not j%2:
            p=ring(t,4.61)+Y*.041
            stone.leaf(p,p+ring(t,.53),.221,JADE if j%4 else LEMON,Y)


def nave():
    for d,u,width,depth in [(Z,X,15,13),(-Z,X,15,13),(X,Z,13,15),(-X,Z,13,15)]:
        p=d*depth
        def block(x,y,z,w,h,v,c):
            stone.box(p+u*x+Y*y-d*z,(w,h,v) if u.x else (v,h,w),c)
        block(0,4.,0,width*2,8.1,.22,DEEP)
        for h,thick,protrude,color in [(.41,.85,.16,OIL),(.83,.081,.234,GOLD),(.99,.22,.197,COPPER),
                                      (6.67,.34,.3,OIL),(6.86,.068,.37,GOLD),(7.45,.19,.52,SEA),(7.65,.18,.6,GOLD),(7.9,.32,.67,INK)]:
            block(0,h,0,width*2,thick,protrude*2,color)
        for j in range(-3,4):
            bay=width*2/7
            x=j*bay
            door=(j==0 or (abs(j)==2 and d==-Z))
            if door:
                block(x,3.446,.197,bay-.424,6.391,.232,OIL)
                at=p+u*x-d*.36
                tone=WOOD if d==Z else (WINE if d==-Z and j==0 else (SEA if j else VIOLET))
                entry(at,u,-d,1.12,2.658,tone,True)
                # Fanlight over the arch.
                centre=at+Y*4.896
                stone.rod(centre,centre-d*.107,.917,INK,n=24)
                band(stone,centre-d*.129,u*.902,Y*.902,.054,GOLD,24)
                for i,t in enumerate(angles(12)):
                    v=u*cos(t)+Y*sin(t)
                    glass.leaf(centre-d*.156,centre-d*.161+v*.856,.152,[ROSE,GOLD,MINT,ICE][i%4],-d)
                lamp.gem(centre-d*.24,.204,.237,LEMON)
            else:
                window(p+u*x-d*.221+Y*1.078,u,-d,bay*.398,3.86,(j+int(d.x))%2)
            for t in [-1,1]:
                if t==1 and j!=3: continue
                col=p+u*(x+t*bay*.5)-d*.44
                pillar(col,.268,7.427)
                pendant(col+Y*3.416-d*.57,.82,1.22)
                stone.rod(col+Y*4.615,col+Y*4.615-d*.63,.066,GOLD)
                stone.line([col+Y*5.29,col+Y*6.7-d*.82,col+Y*7.84-d*2.263],.132,BRASS)
            for s in [-1,1]:
                o=p+Y*7.147+u*x-d*.392
                stone.leaf(o,o+u*s*bay*.445,.145,JADE,-d)
        if d in [X,-X,Z]:
            for s in [-1,1]:
                spray(p+u*4.19*s-d*1.297,1.45,pi if d==Z else -d.x*pi*.5)
        for j in range(21):
            q=p+Y*7.64+u*(j-10)*width/10.5-d*.7
            nursery.trail(florals,q,rng.uniform(.51,1.597),rng.uniform(.09,.37),nursery.MINT)
    # Vault with a central lantern and radiating stained petals.
    zenith=Y*14.67
    def dome(t,r):
        return V((15.37*r*cos(t),7.882+6.8*sqrt(max(0.,1.-r*r)),13.39*r*sin(t)))
    for j,t in enumerate(angles(32)):
        dt=tau/32
        for i in range(9):
            a,b=i/9,(i+1)/9
            c=[LEMON,GOLD,ROSE,IRIS,VIOLET,"364482","283d72","263964","1a3753"][i]
            if j%2: c=[CREAM,APRICOT,PINK,"af7bdd","526dc4","26558b","214d74","1e4865","123653"][i]
            glass.face([dome(t,a),dome(t,b),dome(t+dt,b),dome(t+dt,a)],c)
        stone.line([dome(t,j/12)-Y*.044 for j in range(13)],.069 if j%2 else .137,BRASS if j%2 else GOLD,5)
    for r in [.29,.576,.863,1.]:
        stone.line([dome(t,r)-Y*.068 for t in angles(48)+[tau]],.077,GOLD)
    for j,t in enumerate(angles(24)):
        a,b=dome(t,1.),dome(t+tau/24,1.)
        stone.face([a,b,b*1.65-Y*5.,a*1.65-Y*5.],INK)
        q=dome(t,.695)
        drop=3.13+1.48*cos(3*t)
        pendant(q-Y*drop,.91+.33*(j%2),drop)

def trees():
    # A pair of trained flowering trees in the corners of each wing.
    for i,(x,z) in enumerate([(-10.81,7.25),(10.81,7.25),(-11.75,-7.),(11.75,-7.)]):
        p=V((x,0,z))
        mount(p,1.596,.69)
        upright(stone,p+Y*.651,1.49,.073,BARK)
        trunk=[p+V((.35*sin(k*1.68),k*.89,-.31*sin(.971*k))) for k in range(6)]
        for j in range(5):
            florals.rod(trunk[j],trunk[j+1],.384-.046*j,BARK,.34-.046*j,9)
        for j,t in enumerate(angles(9)):
            q=p+ring(t,rng.uniform(.84,1.88))+Y*rng.uniform(3.647,5.483)
            c=trunk[2+(j%3)]
            mid=c.lerp(q,.59)-Y*.273
            florals.rod(c,mid,.176,BARK,.139,7)
            florals.rod(mid,q,.139,WOOD,.063,7)
            for k in range(7):
                v=ring(k*tau/7,.62)
                florals.oval(q+v+Y*rng.uniform(-.24,.39),(.81,.62,.751),
                    rng.choice([WINE,ROSE,PINK,"ffad94","ce4167"] if i<2 else [OIL,SEA,JADE,"76d685"]),7,4)
                if k%2: continue
                a=q+v*1.57
                for l in range(4):
                    b=a+V((.128*cos(k+l),-.301,.099*sin(k-l)))
                    florals.leaf(a,b,.164,PINK if i<2 else JADE,(0,0,1))
                    a=b
                if k==0:lamp.gem(a,.091,.194,LEMON)
            base=p+ring(t,1.197)+Y*.661
            nursery.rosette(florals,base,1.49)
            nursery.blossom(florals,base+Y*.573,ring(t,.4)+Y*.8,.253,nursery.MOON if j%2 else nursery.ORCHID)
            nursery.trail(florals,base+ring(t,.482),.577,.172,nursery.JADE)


def pond():
    water=mesh("Spring")
    # One continuous turned basin. Keep the entire moving sheet (.572 to
    # .620 m) inside the wall, with its cut edge buried under the gold lip.
    floor,level,inner,edge=.496,.596,3.326,3.404
    rim=.666
    assert floor < level-.024 < level+.024 < rim
    assert inner < edge < 3.552
    def course(radius,height):
        return [ring(t,radius)+Y*height for t in angles(48)]
    prev=course(3.612,0.)
    for r,h,c in [(3.612,.12,DEEP),(3.55,.12,DEEP),(3.55,.25,GOLD),
                  (3.452,.25,GOLD),(3.452,.375,OIL),(3.508,.375,BRASS),
                  (3.508,.445,BRASS),(3.552,.479,GOLD),(3.552,.618,GOLD),
                  (3.516,rim,LEMON),(3.366,rim,GOLD),(inner,.64,BRASS),
                  (inner,floor,OIL)]:
        row=course(r,h)
        stone.strip(prev,row,c)
        prev=row
    stone.disk(Y*floor,inner,inner,DEEP,48)
    water.disk(Y*level,edge,edge,SKY,48)
    mount(Y*.532,.892,1.168)
    for j,t in enumerate(angles(16)):
        d=ring(t)
        if j%2==0:
            # Falling ribbons of water between the gilt petals.
            def point(u):return d*(.385+u*1.97)+Y*(1.593-u+.884*4*u*(1.-u)-.074*u**8)
            for l in range(9):
                a,b=point(l/9),point((l+1)/9)
                water.rod(a,b,.067,ICE,.076,5)
            for v in range(3):
                lamp.gem(d*(2.355+v*.184-.229)+Y*(level+.081),.053,.125,ICE)
        petal=d*.06+Y*1.29
        florals.leaf(petal,d*1.32+Y*2.053,.34,PINK if j%2 else APRICOT,Y)
        florals.leaf(petal,d*.698+Y*2.349,.252,ROSE if j%2 else LEMON,d)
        p=d*rng.uniform(2.47,inner-.382)+Y*.624
        florals.disk(p,.344,.289,JADE if j%3==0 else OIL,9)
        if j%3==1:nursery.blossom(florals,p+Y*.041,Y,.213,nursery.ORCHID)
    lamp.oval(Y*2.14,(.426,.41,.429),LEMON)
    # The armillary and its orbiting specimens turn on separate axes.
    orbit=mesh("Orrery")
    for i in range(3):
        v=ring(i*pi/3)
        u=ring(i*pi/3+pi*.5)*.54+Y*.842
        r=2.71+.188*i
        band(orbit,V(),v*r,u*r,.033 if i!=2 else .048,GOLD,64)
        for j,t in enumerate(angles(12)):
            a=(v*cos(t)+u*sin(t))*r
            orbit.gem(a,.054,.104,LEMON)
            if j%4==0:orbit.oval(a,(.188,)*3,[ROSE,MINT,SKY][i])
    for i in range(2):
        band(stone,Y*(8.775+.391*i),X*(3.03+.6*i),Z*(3.03+.6*i),.084,GOLD,48)
    for t in angles(12):
        p=ring(t,3.033)
        stone.rod(p+Y*8.766,p+Y*13.89,.021,BRASS)
        pendant(p+Y*(7.893+.427*sin(3*t)),.823,1.25)
    # Raised viewing lectern below the mobile.
    p=Z*4.324
    mount(p,.619,1.022)
    stone.box(p+Y*1.08,(1.86,.187,1.17),BARK)
    for s in [-1,1]:
        for i in range(5):
            q=p+X*s*.408+Y*(1.21+i*.031)
            stone.box(q,(.798,.038,1.032),CREAM if i else GOLD)
        for i in range(4):
            stone.box(p+Y*1.357+Z*(.131*i-.123)+X*s*.434,(.45,.02,.032),BRASS)
        star(stone,p+Y*1.363+X*s*.42-Z*.315,X*.168,Z*.112,ROSE if s<0 else SEA)
    stone.box(p+Y*1.361,(.044,.033,1.04),BRASS)
    stone.box(p+Y*.903+Z*.637,(1.932,.492,.085),GOLD)
    stone.box(p+Y*.909+Z*.686,(1.847,.431,.044),INK)
    stone.rod(p+V((.682,1.4,-.342)),p+V((.961,2.217,-.391)),.023,GOLD)
    for i in range(8):
        q=p+V((.699+i*.029,1.544+i*.079,-.38))
        for s in [-1,1]:stone.leaf(q,q+V((s*.102,.243-.013*i,0)),.056,MINT if s==1 else JADE)
    # Six stepped-on flower mosaics, each with a different petal count.
    for j,t in enumerate(angles(6)):
        p=ring(t,6.562)+Y*.057
        stone.disk(p,.529,.529,INK,16)
        stone.disk(p+Y*.008,.487,.487,GOLD,16)
        stone.disk(p+Y*.017,.442,.442,OIL,16)
        for v in angles(j+5):
            stone.leaf(p+Y*.03,p+ring(v,.408)+Y*.029,.096,[ROSE,SKY,APRICOT,IRIS,PINK,MINT][j],Y)
        lamp.oval(p+Y*.072,(.112,.039,.112),LEMON)


def lobby():
    begin()
    butterfly()
    carpet()
    nave()
    trees()
    pond()
    export("atrium")


if __name__=="__main__":
    front()
    lobby()
