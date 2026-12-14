"""Blender planting library for Moonwater's window borders.
Each module faces +Z with its roots at the origin. The game batches identical
modules so the entire border needs only one draw per botanical design.
"""
from math import sin, cos, tau, pi
from random import Random
from mathutils import Vector as V

rng = Random(88019)
rand, pick = rng.uniform, rng.choice
X, Y, Z = V((1,0,0)), V((0,1,0)), V((0,0,1))
IRON, COPPER, GOLD = "193743", "a56348", "efb66d"
# Shaded face, blade, illuminated face, feathering, midrib.
JADE = ("104946","156956","29875d","67b467","afdb79")
LIME = ("345d37","578442","86ab48","bada60","f3ee96")
SEA = ("124059","186164","21827a","58b593","a8dfb2")
MINT = ("19484a","257261","48a879","88d4a0","ccedbf")
PLUM = ("412c56","693b63","914369","d76d7b","f1ab95")
CREAM = ("424c34","71823b","95b954","e3dc90","fff3c0")
IVY = ("264f3a","387343","4e9346","96c95d","cfec86")
ORCHID=("873158","e35581","ff96ac","ffcea5")
SUNSET=("ac4533","ed7137","ffb742","fff0a1")
IRIS=("4b398c","8760cf","b99bf4","ebe0ff")
MOON=("4b919b","8cd8ce","d8f8d3","fff7c4")


def stem(m,a,b,w,c="427c42"):
    m.rod(a,b,w,c,w*.84,n=5)


def leaflet(m, a, b, w, col, normal=Z, heart=False):
    # Raised centre line, shoulders at the stem and a small downward tip.
    d=b-a
    axis=d.cross(normal).normalized()*w
    ridge=a+d*.39+normal*w*.41
    for s in (-1,1):
        l=a+axis*s*.58-d*.048 if heart else a+axis*s*.61+d*.18
        r=a+d*(.22 if heart else .4)+axis*s
        q=a+d*.67+axis*s*.6
        m.face([a,l,r,ridge],col[1 if s<0 else 2])
        m.face([ridge,r,q,b],col[2 if s<0 else 3])
    m.face([a,ridge,b],col[2])


def leaf(m,p,d,w,col,bow,pattern=0):
    # A curving surface with side veins built into the blade. No floating decals.
    cross=d.cross(Z).normalized()
    normal=cross.cross(d).normalized()
    if normal.z<0: normal=-normal
    phase=rand(0,tau)
    def rib(t):
        return p+t*d+bow*sin(pi*t)+Z*.029*sin(t*tau+phase)*sin(t*pi)
    for s in (-1,1):
        edge=[]
        for k in range(11):
            t=k*.1
            radius=sin(pi*t)**.63*(1.23-.41*t) if k not in (0,10) else 0.
            if pattern==2 and k in (4,6,8): radius*=.34 if s>0 else .47
            v=rib(t)+w*radius*(s*cross+normal*(.05*sin(t*8+phase)-.28))
            edge.append(v)
        for k in range(10):
            t=k*.1
            u=(k+1)*.1
            a=rib(t**1.45)
            b=rib(u**1.45)
            inside=w*.044*s*cross
            c=a+inside*sin(t*pi)
            e=b+inside*sin(u*pi)
            tint=col[(1 if k<6 else 2)+(1 if s>0 else 0)]
            if not k: tint=col[0]
            m.face([a,c,e,b],col[4])
            v,j=edge[k],edge[k+1]
            if pattern==1 and k in (2,4,6,8):
                m.face([c,v,v.lerp(j,.39),e],tint)
                m.face([e,v.lerp(j,.39),j],col[3 if s<0 else 4])
            else:
                m.face([c,v,j,e],tint)


def fern(m,p,span,amount=5):
    for j in range(amount):
        d=V((rand(-1,1),0,rand(.14,.62))).normalized()
        size=span*rand(.69,1.08)
        offset=rand(.27,.86)
        def at(t):
            return p+(d*t+Y*(t*offset+.47*sin(t*pi)))*size
        for k in range(7):
            t=.12+k*.108
            a=at(t)
            b=at(t+.108)
            stem(m,a,b,size*.009)
            for s in (-1,1):
                end=b+V((d.z,0,-d.x))*s*(.224-.135*t)*size+Y*.079*size
                m.leaf(a,end,(.054-.029*t)*size,IVY[1+(k+j)%3],(0,1,.4))
        stem(m,p,at(.12),size*.014)
        m.leaf(at(.83),at(1.08),.044*size,LIME[3],(0,1,0))


def blossom(m,p,d,r,colors,n=6):
    d=d.normalized()
    a=d.cross(X).normalized()
    b=d.cross(a).normalized()
    for j in range(n):
        t=tau*j/n
        v=(a*cos(t)+b*sin(t))*r
        w=(b*cos(t)-a*sin(t))*r*.39
        throat=p+v*.43+d*.38*r
        point=p+v+d*.32*r
        crest=p+v*.83+d*.52*r
        m.face([p,throat-w*.64,throat+w*.64],colors[0])
        m.face([throat-w*.64,crest-w,point-w*.42,point,throat],colors[1])
        m.face([throat,point,point+w*.42,crest+w,throat+w*.64],colors[2])
        m.face([p,throat,point],colors[3])
    m.gem(p+d*r*.46,r*.235,r*.22,"ffdf79",6)


def spike(m,p,h,colors,s):
    # Foxglove raceme with bent head, bells, and closed buds.
    def tip(t):
        return p+V((s*.28*t*t+sin(t*pi)*s*.098,t,.08*t+.16*t**4))*h
    for j in range(8):
        stem(m,tip(j/8),tip((j+1)/8),.022*h,"7d9c4b")
    for j in range(8):
        u=j/8
        t=.41+u*.56
        r=(.092-.043*u)*h
        a=tip(t)
        side=1 if j%2 else -1
        d=V((side*.71,-.63+u*.9,.9)).normalized()
        b=a+d*(1.8*r)+Y*.52*r
        stem(m,a,b,r*.29)
        m.rod(b-d*r*.8,b+d*r*.25,r*.48,colors[1],r*.92,7)
        blossom(m,b+d*r*.11,d,r,colors,5)
    for i in range(3):
        m.oval(tip(1)+V((i*.048*s,i*.054,0)),(.064,.099,.061),colors[2 if i<2 else 3],6,3)


def trail(m,root,h,wave,col):
    prev=root
    count=max(5,int(h/.145))
    for j in range(1,count+1):
        t=j/count
        p=root+V((sin(t*5.)*wave,-t*h,.049*sin(t*tau)))
        stem(m,prev,p,.017,IVY[1])
        s=1 if j%2 else -1
        q=p+V((s*.062,.019,.044))
        stem(m,p,q,.009)
        size=rand(.75,1.09)*(1-.53*t*t)
        leaflet(m,q,q+V((s*.216,-.24,.046))*size,.159*size,col if j%3 else MINT,Z,True)
        prev=p


def rosette(m,p,size):
    for j in range(9):
        a=2.4*j
        b=j/9
        d=V((cos(a)*(.55-.23*b),.14+.57*b,sin(a)*.34+.066))
        mid=p+.43*d*size+Y*.16*size
        m.leaf(p,mid,.13*size,pick((MINT,SEA,JADE))[1],(0,.7,.7))
        leaflet(m,mid,mid+d*size*.66,.112*size,pick((MINT,LIME,IVY)),V((0,.67,.74)))


def panel(m,index):
    # Six alternate 2 m wide botanical arrangements. Each has its own
    # silhouette at window height, middle layer and trailing floor plants.
    color=[ORCHID,MOON,SUNSET,IRIS,ORCHID,MOON][index]
    pair=[(JADE,SEA),(SEA,MINT),(JADE,CREAM),(PLUM,SEA),(MINT,JADE),(LIME,IVY)][index]
    side=1 if index%2 else -1
    p=V((side*.36,-.035,-.39))
    if index in (0,2,5):
        for j in range(8):
            a=j*2.4
            h=rand(1.13,1.86)+(.49 if index==2 else 0)
            dx=cos(a)*rand(.57,1.19)
            mid=p+V((dx*.39,h*.36,.13))
            stem(m,p,mid,.032)
            leaf(m,mid,V((dx*.64,h*(.56+.24*sin(a)),rand(-.24,.42))),
                 rand(.21,.39),pick(pair),Y*.32+Z*.09,2 if index==0 else 1 if index==5 else 0)
    else:
        # A broad sloping fan with light on the ridges.
        for j in range(7):
            a=(j-3)*.34
            b=p+V((sin(a)*.71,1.28*cos(a),.08*abs(j-3)))
            stem(m,p,b,.026)
            leaf(m,b,V((sin(a)*.81,cos(a)*rand(.56,1.21),rand(-.11,.46))),
                 .26,pick(pair),Y*.29+Z*.12,1 if j%3==0 else 0)
    q=V((-side*.49,-.02,-.07))
    for j in range(6):
        a=j*2.4
        leaf(m,q,V((.68*cos(a),rand(.63,1.16),.29+.31*sin(a))),
             rand(.14,.23),pick(pair),Y*.27,1 if j%2 else 0)
    if index in [0,3,5]:
        for j in range(2 if index!=5 else 1):
            spike(m,V((side*(.16-j*.5),0,.06)),(1.56+.43*j)*rand(.94,1.06),color,side)
    else:
        for j in range(5):
            root=V((-side*.28,0,.23))
            d=V((rand(-.64,.64),rand(.86,1.62),rand(-.17,.23)))
            mid=root+d*.6-Y*.07
            stem(m,root,mid,.023)
            stem(m,mid,root+d,.018)
            blossom(m,root+d,V((d.x,.49,.91)),rand(.154,.265),color,6 if index==1 else 5)
    # Stitch the bay edges together with leaves that drape past the rim.
    fern(m,V((side*.6,.025,.22)),.74)
    for j in range(4):
        a=V((-.78+j*.52,.016,.49))
        rosette(m,a,rand(.58,.89))
        if (j+index)%2==0:
            top=a+Y*.14+Z*.44
            stem(m,a,top,.018)
            trail(m,top,rand(.27,.54),.07,pick([MINT,IVY]))
        if j==2 or j==index%4:
            for sign in (-1,1):
                t=a+V((sign*.14,rand(.34,.59),rand(.11,.24)))
                stem(m,a,t,.012)
                blossom(m,t,V((sign*.32,.63,.79)),.102,pick([MOON,SUNSET]),5)


def climber(m):
    # Vine follows the mullion. Wisteria droops into the light at its crown.
    p=V((0.,-.16,0.))
    for j in range(1,19):
        t=j/18
        q=V((.142*sin(t*12),3.98*t,.07*cos(12*t)))
        stem(m,p,q,.034,"775641")
        for s in [-1,1]:
            v=q+V((s*rand(.18,.34),rand(.03,.31),.073))
            leaflet(m,q,v,rand(.122,.186),pick([MINT,JADE,IVY]),Z,True)
        p=q
    for s in [-1,1]:
        b=p+V((s*.61,.39,.08))
        stem(m,p,b,.037)
        trail(m,b,1.24,.11*s,IVY)
        trail(m,b.lerp(p,.38),.84,-.091*s,JADE)
        # Extend the lateral shoot along the arch. The drooping racemes
        # grow from individual spurs, with smaller blossoms at their tips.
        prev=b
        for j in range(7):
            q=b+V((s*j*.159,.14*sin(j*.64),.08))
            stem(m,prev,q,.023)
            leaflet(m,q,q+V((s*.22,.17 if j%2 else -.23,.09)),.135,JADE,Z,True)
            prev=q
        for j in range(5):
            a=b.lerp(p,j*.39) if j<3 else b+V((s*(j-2)*.412,.08,.079))
            count=[9,6,4,7,5][j]+s
            stem(m,a,a-Y*(.129*count),.014)
            for k in range(count):
                u=k/count
                q=a+V((sin(k*2.52)*.066,-k*.132,.033*cos(k*2.4)))
                size=.135-.086*u
                m.oval(q,(size,size*1.42,size),["8553ad","b175d3","e7a3ea","ffdcf0"][int(4*u)],5,3)


def pendant(m):
    # Punched brass lantern hanging from a shepherd's crook.
    hooks=[V((x,y,-.08)) for x,y in [(-.34,0),(-.34,2.24),(-.28,2.47),(-.1,2.57),(.16,2.55),(.29,2.41),(.29,2.31)]]
    m.line(hooks,.033,COPPER,6)
    for h in [.79,1.46,2.22]:
        p=V((-.34,h,-.08))
        m.rod(p,p+Y*.054,.068,GOLD,n=6)
    a=hooks[-1]-Y*.38
    stem(m,hooks[-1],a+Y*.29,.02,GOLD)
    m.rod(a-Y*.19,a+Y*.19,.169,"ffdc86",n=8)
    for s in [-1,1]:
        top=a+Y*.19*s
        m.rod(top,top+Y*.119*s,.24,IRON,.069,8)
        m.rod(top-Y*.023,top+Y*.023,.196,GOLD,n=8)
    for j in range(4):
        a1=a+V((sin(j*pi*.5),0,cos(j*pi*.5)))*.165
        stem(m,a1-Y*.19,a1+Y*.19,.012,COPPER)
    m.gem(a-Y*.37,.045,.092,GOLD)


def urn(m):
    # Wheel-thrown pot on each return, with an embossed leaf frieze.
    rings=[(-.035,.48),(.085,.48),(.13,.37),(.21,.39),(.5,.56),
           (.68,.55),(.73,.46),(.77,.47),(.8,.59),(.87,.59),(.89,.53)]
    colors=[IRON,GOLD,"426272","266568","30877d","26555d",GOLD,IRON,"c88150",GOLD]
    for (y,r),(v,w),c in zip(rings,rings[1:],colors):
        m.rod(Y*y,Y*v,r,c,w,16)
    m.rod(Y*.88,Y*.897,.483,"423032",n=16)
    for i in range(16):
        a=tau*i/16
        v=X*cos(a)+Z*sin(a)
        m.leaf(v*.432+Y*.246,v*.582+Y*.542,.064,"72b99a" if i%2 else GOLD,v)
        if not i%2:
            m.gem(v*.559+Y*.605,.042,.054,GOLD)
    p=Y*.887
    for s in [-1,1]:
        for j in range(6):
            direction=V((s*(.48+j*.13),1.38-j*.25,.39*sin(j*2.4)+.27))
            leaf(m,p,direction,.25,pick((MINT,IVY,SEA)),Y*.46,1)
        trail(m,p+V((s*.41,.15,.35)),.72,.1,IVY)
        spike(m,p+X*.15*s,1.18,ORCHID if s==1 else MOON,s)
    fern(m,p,.68,4)


def terrace(stone,axis,s,center,width,depth):
    # Section through the painted ceramic surround, local +Z toward the aisle.
    def box(off,y,z,w,h,d,c):
        a,b=off+center,(depth-z)*s
        stone.box((b,y,a) if axis else (a,y,b),(d,h,w) if axis else (w,h,d),c)
    box(0,.21,0,width,.46,1.87,IRON)
    box(0,.006,.99,width,.047,.202,"284647")
    box(0,.23,.942,width,.324,.025,"236360")
    box(0,.094,.96,width,.049,.095,COPPER)
    box(0,.104,.998,width,.022,.034,GOLD)
    box(0,.39,.918,width+.01,.099,.21,"bb7754")
    box(0,.413,1.024,width+.01,.032,.029,GOLD)
    box(0,.464,.899,width+.025,.056,.23,"eebd80")
    box(0,.449,0,width-.1,.028,1.59,"473d40")
    count=round(width/2)
    for i in range(count+1):
        x=width*(i/count-.5)
        box(x,.238,.963,.069,.27,.05,COPPER)
        box(x,.243,1.,.023,.238,.03,GOLD)
        if i<count:
            a=center+x+width/count*.5
            b=(depth-.997)*s
            stone.gem((b,.238,a) if axis else (a,.238,b),.059,.093,GOLD,4)
    for k in [-1,1]:
        box(k*(width/2-.05),.461,0,.16,.064,1.97,"efc389")


def build(batch,stone):
    for i in range(6):
        m=batch("Border"+str(i))
        panel(m,i)
        m.finish()
    for name,fn in [("Wisteria",climber),("Pendant",pendant),("Urn",urn)]:
        m=batch(name)
        fn(m)
        m.finish()
    for s in [-1,1]:
        terrace(stone,True,s,0,35.2,18.72)
        terrace(stone,False,1,s*8.,12,16.62)
        terrace(stone,False,-1,s*9.,8,16.62)
