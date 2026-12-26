"""Balloon Climb • floating stage machinery, made in Blender in metres.
Y is up in these modeling helpers. wonders.finish converts to Blender Z up.
"""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
sys.dont_write_bytecode=True
import wonders as art
from wonders import (bpy,V,Matrix,pi,TAU,cos,sin,Random,at,begin,finish,tint,box,rod,pole,
                     circle,oval,form,poly,tile,hoop,jewel,ribbon,lamp,bolt,eyes,
                     GOLD,BRASS,RED,CORAL,RUST,WOOD,BROWN,CREAM,W,SNOW,ROSE,PINK,
                     BLUE,NAVY,COAL,INK,TEAL,AQUA,SKY,CYAN,VIOLET,LILAC,LIGHT,
                     LEAF,MOSS,MINT,SIDES,NAMES,OUT,ROOT)
IRON='344360'
SILVER='a9c7dc'
MELON='ff7975'
DANGER='ff2147'
BLAZE='ff613d'
PALETTE=['0da8a1','7abb36','2399b4','ed455e','874236','30b9ed','f69d15','fa4a31',
         '5948b1','d72840','3fdda8','9361ff','d346ad','2769bb','44d5fb']

def trim(y,r,d,c,cap=.19):
    pts=[]
    for x,z in [(-1,1),(1,1),(1,-1),(-1,-1)]:
        a=(x*(r-cap),y,z*r)
        b=(x*r,y,z*(r-cap))
        pts.extend([b,a] if x*z<0 else [a,b])
    for j,p in enumerate(pts):
        q=pts[(j+1)%8]
        poly([q,p,(p[0],y-d,p[2]),(q[0],y-d,q[2])],c,fade=tint(c,INK,.31))
        poly([(0,y-d,0),(p[0],y-d,p[2]),(q[0],y-d,q[2])],c,(0,-1,0))

def rail(x,h,z,l,w,c):
    box((x,h,z),(l,w,w),c)

def band(y,r,w,c,n=12):
    with at((0,y,0),rx=90):
        hoop((0,0,0),r,w,c,n,.11)

def thread(points,c,w=.023):
    for u,v in zip(points,points[1:]):
        ribbon([u,v],w,c)

def low(p,r,c):
    oval(p,r,c,6,3)

def flare(x,y,z,r,c):
    # A glowing double cone with a short white centre.
    form((x,y,z),[(-r*2,0),(-r*.74,r*.77),(-r*.16,r),(0,0)],lambda i,j:[(c,SNOW),SNOW,c][j],7)

def prism(x,y,z,r,h,c):
    form((x,y,z),[(-h,0,r*.27),(-h*.41,r),(-h*.08,r*.87),(0,0)],
         lambda i,j: ([tint(c,CYAN,.44),W,c,BLUE,LILAC][i],c) if j==0 else c,5)

def petals(x,y,z,r):
    low((x,y,z),r*.55,GOLD)
    for j in range(5):
        a=j*TAU/5
        u,v=cos(a)*r,sin(a)*r
        tile([(x,y,z),(x+u-v*.6,y+v+u*.6,z),(x+1.55*u,y+1.55*v,z),(x+u+v*.6,y+v-u*.6,z)],SNOW,CREAM)

def envelope(z):
    tile([(-.44,-.74,z),(.44,-.74,z),(.44,-.18,z),(-.44,-.18,z)],CREAM,W)
    for s in SIDES:
        thread([(s*.44,-.73,z+.01),(0,-.37,z+.01)],BRASS)
    tile([(-.44,-.18,z+.02),(.44,-.18,z+.02),(0,-.54,z+.02)],SNOW)
    thread([(-.44,-.18,z+.03),(0,-.54,z+.03),(.44,-.18,z+.03)],BROWN)
    oval((0,-.5,z+.04),(.104,.104,.039),RED,7,3)

def keel(n):
    # The upper 11 cm and the entire landing plane are fitted in Godot.
    c=PALETTE[n]
    if n==0:
        trim(-.1,1.9,.63,BROWN)
        for j in range(4):
            rail(0,-.23-.137*j,1.924,3.64,.084,BRASS if j%2 else 'eca457')
        for j in range(11):
            box((j*.334-1.67,-.47,1.958),(.056,.49,.04),WOOD)
        for s in SIDES:
            box((s*1.46,-.45,1.984),(.19,.64,.09),TEAL)
            low((s*1.46,-.41,2.044),.082,GOLD)
            low((s*1.4,-.86,1.25),(.24,.33,.26),CREAM)
        rail(0,-.76,1.84,3.6,.107,GOLD)
        envelope(2.007)
        trim(-.78,1.76,.14,TEAL)
    elif n==1:
        # Grass sod, cliff faces and draping leaves.
        trim(-.1,1.96,.23,LEAF)
        trim(-.31,1.84,.37,'80513c')
        for j in range(8):
            x=-1.53+j*.44
            r=.34+rng.random()*.13
            form((x,-.38,1.54),[(-r*2,0,-x*.19,-.42),(-r,r*.96),(-.1,r),(.13,0)],
                 lambda i,k:[COAL,'896273',MOSS][k],5)
            low((x,-.28,1.89),(.34,.17,.18),MOSS if j%2 else '85c735')
            if j in [0,2,5,6]:
                for k in range(3):
                    u=x+(-1)**k*.076; v=-.35-k*.185
                    tile([(x,v+.13,2),(u+.129,v,2.01),(u,v-.23,2.01),(u-.146,v,2.02)],LEAF,MOSS)
            if j in [1,4,5]:petals(x,-.29,2.082,.105)
    elif n==2:
        trim(-.1,1.92,.36,NAVY)
        rail(0,-.43,1.92,3.56,.16,RED)
        rail(0,-.63,1.54,3.21,.29,COAL)
        for s in SIDES:
            x=s*1.1
            rod((x,-.64,1.5),(x,-.64,1.91),.491,INK,n=12)
            hoop((x,-.64,1.94),.33,.109,RED,12,.07)
            for a,_ in circle(6):
                ribbon([(x,-.64,1.991),(x+.34*cos(a),-.64+.34*sin(a),1.99)],.076,GOLD)
            low((x,-.63,2.014),.14,CREAM)
            box((s*1.56,-.26,1.975),(.36,.14,.081),LIGHT)
        rail(0,-.76,2,2.34,.095,SILVER)
        box((0,-.4,1.99),(.53,.36,.132),BRASS)
        jewel((0,-.4,2.073),.199,LIGHT,5)
    elif n==3:
        trim(-.1,1.95,.144,TEAL)
        for j in range(8):
            u=j*.46-1.84
            color=[CORAL,GOLD,TEAL,W][j%4]
            tile([(u,-.19,1.96),(u+.46,-.19,1.96),(u+.23,-.69,1.98)],color)
            tile([(u+.23,-.23,1.99),(u+.34,-.32,1.99),(u+.23,-.51,2),(u+.12,-.32,2)],CREAM)
        for s in SIDES:
            rod((-1.77,-.21,s*1.79),(1.77,-.21,-s*1.79),.061,BRASS,n=5)
            pts=[(s*(1.6+.15*sin(j)), -.16-.184*j,1.88-.084*j) for j in range(7)]
            thread(pts,GOLD,.091)
            for j in [2,5]:
                x,y,z=pts[j]
                for k in SIDES:tile([(x,y,z),(x+k*.27,y+.157,z+.01),(x+k*.28,y-.12,z)],RED)
    elif n==4:
        trim(-.1,1.92,.31,WOOD)
        trim(-.41,1.77,.31,NAVY)
        trim(-.72,1.59,.19,BROWN)
        rail(0,-.35,1.92,3.65,.094,GOLD)
        for j in range(5):
            x=(j-2)*.57
            rod((x,-.558,1.74),(x,-.558,1.94),.161,GOLD,n=9)
            rod((x,-.558,1.95),(x,-.558,1.977),.106,TEAL,n=8)
        for s in SIDES:
            thread([(s*(.14+1.57*j/8),-.19-.68*sin(j*pi/8),1.989) for j in range(9)],CREAM,.068)
            box((s*1.55,-.31,1.93),(.136,.53,.122),GOLD)
        jewel((0,-.44,2),.31,GOLD,4)
    elif n==5:
        trim(-.1,1.91,.25,TEAL)
        for j in range(5):
            x=(j-2)*.76
            h=[.34,.49,.71,.49,.34][j]
            oval((x,-.37,1.42),(.59,h,.58), 'cdfaff',8,4)
        oval((0,-.49,1.74),(.52,.48,.29),BLUE,9,4)
        for s in SIDES:
            for j in range(3):
                l=.87-.18*j
                u=s*.35; y=-.34-j*.15
                tile([(u,y,1.98),(u+s*l,y+.17,1.97),(u+l*s*.85,y+.04,1.98),(u,y-.09,1.99)],SNOW,CREAM)
        jewel((0,-.42,2.064),.37,LIGHT,5)
        trim(-.44,1.27,.19,BLUE)
    elif n==6:
        trim(-.1,1.93,.37,'d7680b')
        for j in range(7):
            x=(j-3)*.53
            y=-.351-(j%2)*.093
            hoop((x,y,1.85),.214,.082,GOLD,6,.34)
            rod((x,y,1.64),(x,y,1.964),.193,'ef750f',n=6)
            if j in (1,4,6):
                height=[.33,.45,.73,.36,.28,.44,.58][j]
                pole((x,y-height,1.82),height,.085,GOLD,.184,6)
                low((x,y-height,1.82),(.146,.194,.151),GOLD)
            else:jewel((x,y,2.025),.121,LIGHT)
        trim(-.45,1.45,.22,BRASS)
    elif n==7:
        trim(-.1,1.947,.22,CORAL)
        trim(-.32,1.52,.21,NAVY)
        for s in SIDES:
            x=s*1.23
            rod((x,-.54,1.02),(x,-.54,1.73),.48,RED,n=12)
            hoop((x,-.54,1.81),.34,.12,CREAM,12,.22)
            rod((x,-.54,1.58),(x,-.54,1.79),.33,INK,n=10)
            for a,_ in circle(7):
                tile([(x,-.54,1.9),(x+.33*sin(a),-.54+.33*cos(a),1.94),
                      (x+.3*sin(a+.54),-.54+.3*cos(a+.54),1.94)],CYAN,BLUE)
            low((x,-.54,1.95),.127,GOLD)
        for j in range(5):
            rail(0,-.3-.072*j,1.85,.98-j*.137,.047,SILVER)
    elif n==8:
        trim(-.1,1.87,.38,'49306c')
        for j in range(6):
            x=(j-2.5)*.603
            low((x,-.37,1.56),(.52,.368,.497),['8864c5','7065ac','6c4d9b'][j%3])
            if j%2:
                with at((x,-.31,2.066),s=.081):bolt(0,0)
        for s in SIDES:
            x=s*1.42
            pole((x,-.9,.7),.74,.151,INK,.36,7)
            for j in range(3):pole((x,-.79+.157*j,.7),.074,.273+j*.031,CYAN,n=7)
    elif n==9:
        trim(-.1,1.93,.27,'343265')
        for j in range(14):
            x=(j-6.5)*.273
            rod((x,-.23,1.76),(x,-.23,1.996),.138,'485888' if j%2 else NAVY,n=6)
        trim(-.38,1.67,.28,RUST)
        rail(0,-.372,1.88,3.68,.066,GOLD)
        for s in SIDES:
            with at((s*1.52,-.76,1.79),s=.338):lamp((0,0,0),1)
            box((s*.93,-.57,1.714),(.18,.31,.158),GOLD)
        for j in range(5):
            box(((j-2)*.266,-.537,1.73),(.174,.199,.08),LIGHT)
    elif n in (10,11):
        trim(-.1,1.93,.22,CYAN if n==10 else VIOLET)
        trim(-.36,1.49,.23,BLUE if n==10 else INK)
        for j in range(12):
            x=(j-5.5)*.315
            ice=[CYAN,AQUA,'4eaaef'] if n==10 else [VIOLET,PINK,'927eff']
            r=rng.uniform(.181,.288)
            prism(x,-.27,1.65,r,rng.uniform(.33,1.11),ice[j%3])
            if j%3==1:jewel((x,-.37,1.967),.137,W)
        for s in SIDES:
            for j in range(5):
                prism(s*1.68,-.24,.94-j*.56,.31,rng.uniform(.35,.88),ice[j%3])
    else:
        trim(-.1,1.951,.32,INK)
        trim(-.4,1.66,.18,SILVER if n!=13 else GOLD)
        for s in SIDES:
            x=s*1.33
            box((x,-.31,1.919),(.91,.33,.19),W if n!=13 else GOLD)
            box((x,-.303,2.021),(.68,.22,.035),NAVY)
            for k in range(3):
                box((x+(k-1)*.182,-.302,2.047),(.112,.138,.013),AQUA if n!=13 else LIGHT)
        if n==12:
            for j in range(3):
                band(-.6-.163*j,1.41-.27*j,.12,[VIOLET,PINK,CYAN][j],14)
            flare(0,-.5,0,.44,PINK)
        if n==13:
            for j in range(7):
                box(((j-3)*.36,-.67,1.64),(.334,.38,.16),GOLD)
                box(((j-3)*.36,-.67,1.74),(.27,.31,.08),BLUE)
                rail((j-3)*.36,-.67,1.791,.27,.031,CYAN)
            for s in SIDES:
                pole((s*1.18,-.83,0),.33,.39,GOLD,.44,8)
        if n==14:
            for s in SIDES:
                x=s*1.16
                pole((x,-.82,1.14),.4,.441,IRON,.34,8)
                pole((x,-.81,1.14),.061,.466,AQUA,n=8)
                flare(x,-.84,1.14,.337,CYAN)
            for j in range(7):
                box(((j-3)*.154,-.32,1.962),(.097,.21,.071),SILVER)

def furniture(n):
    # Matched pieces for the outside of a checkpoint. Local Y=0 is the deck.
    if n==0:
        box((0,.161,0),(.91,.38,.74),BROWN)
        box((0,.343,0),(.98,.114,.79),GOLD)
        box((0,.528,0),(.71,.32,.53),TEAL)
        for y,w,h,d in [(.164,.92,.36,.76),(.54,.72,.35,.56)]:
            for s in SIDES:box((s*w*.31,y,0),(.066,h+.026,d+.023),CREAM)
        with at((0,.51,.298),s=.51):envelope(0)
        hoop((0,.71,.03),.124,.043,WOOD,10,.07)
    elif n==1:
        box((0,.12,0),(.96,.34,.56),BROWN)
        box((0,.26,0),(1,.099,.6),CREAM)
        for j in range(5):
            t=(j-2)*.189
            low((t,.33,0),(.21,.24,.25),LEAF if j%2 else MOSS)
            pole((t,.35,0),.27,.027,MOSS,n=4)
            with at((t,.55+.23*sin(j*4),.169),rz=18*j):
                petals(0,0,0,.127)
    elif n==2:
        pole((0,0,0),.14,.38,IRON)
        pole((0,.05,0),.43,.28,BRASS,.19)
        rod((0,.71,-.31),(0,.71,.19),.363,NAVY,n=12)
        hoop((0,.71,.17),.262,.088,GOLD,12,.18)
        oval((0,.71,.23),(.27,.27,.19),LIGHT)
        jewel((0,.7,.439),.19,SNOW)
        box((0,1.095,0),(.54,.093,.44),RED)
    elif n==3:
        pole((0,0,0),1.07,.042,BRASS,n=6)
        low((0,.14,0),.19,RED)
        for j in range(4):
            with at((0,.85,.059),rz=j*90+17):
                tile([(0,0,.09),(.44,.14,0),(.46,-.31,.064)], [TEAL,RED,GOLD,BLUE][j],W)
                tile([(0,0,.09),(.44,.14,0),(.236,.35,.19)],W)
        low((0,.85,.18),.103,GOLD)
    elif n==4:
        pole((0,0,0),.19,.42,WOOD)
        pole((0,.19,0),.51,.23,IRON)
        for j in range(4):pole((0,.16+j*.081,0),.061,.32+j*.008,CREAM,n=12)
        pole((0,.57,0),.13,.36,BRASS)
        pole((0,.71,0),.096,.29,GOLD)
        rail(0,.562,0,1.12,.09,WOOD)
    elif n==5:
        box((0,.16,0),(.82,.33,.34),TEAL)
        hoop((0,.63,0),.291,.18,lambda j:W if (j+1)%4<2 else RED,16,.195)
        hoop((0,.63,0),.496,.026,GOLD,16,.041)
    elif n==6:
        form((0,0,0),[(0,.267),(.13,.39),(.56,.399),(.682,.27),(.769,.335),(.786,0)],
             lambda i,j:[WOOD,BRASS,BROWN,GOLD,GOLD][j],12)
        for j in range(3):
            x=(j-1)*.191
            pole((x,.51+.08*(j%2),.327),.19,.06,GOLD,.095,6)
            low((x,.51+.08*(j%2),.327),.064,GOLD)
        rod((0,.647,0),(.42,1.19,0),.041,WOOD,n=6)
        for j in range(4):low((.38+j*.041,1.07+j*.053,0),(.11,.069,.11),GOLD)
        jewel((0,.29,.409),.194,CREAM,6)
    elif n==7:
        pole((0,0,0),.186,.241,IRON)
        pole((0,.14,0),1.03,.037,CREAM)
        low((0,1.17,0),.094,RED)
        for j in range(5):
            rod((.21*j,1-.053*j,0),(.21*(j+1),.947-.053*j,0),.22-.028*j,
                RED if j%2==0 else W,.192-.028*j,9)
    elif n in [10,11]:
        for j in range(3):
            with at(((j-1)*.191,0,.04),rz=(1-j)*19,rx=180):
                prism(0,0,0,.183,.67 if j!=1 else 1.14,[CYAN,LILAC,AQUA][j] if n==10 else [PINK,VIOLET,LILAC][j])
        band(.075,.32,.111,INK,9)
        jewel((0,.55,.2),.126,SNOW)
    elif n==9:
        box((0,.175,0),(.57,.35,.56),WOOD)
        box((0,.299,0),(.69,.102,.621),GOLD)
        lamp((0,.701,0),.533)
        for j in range(3):box((0,.683+j*.068,.314),(.627,.019,.04),RED)
    elif n==8:
        pole((0,0,0),.19,.35,NAVY)
        pole((0,.126,0),.68,.152,VIOLET)
        for j in range(4):pole((0,.24+j*.166,0),.058,.283,CYAN if j%2 else GOLD)
        oval((0,.97,0),.213,LIGHT,9,4)
        with at((0,1.024,.159),s=.047):bolt(0,0)
    elif n==13:
        pole((0,0,0),.186,.347,NAVY)
        pole((0,.15,0),.63,.094,GOLD)
        with at((0,.826,0),rx=-21,rz=-19):
            box((0,0,0),(1.23,.731,.156),GOLD)
            for j in range(4):
                for k in SIDES:
                    box(((j-1.5)*.282,k*.16,.075),(.252,.29,.084),BLUE if j%2 else NAVY)
            jewel((.446,.16,.14),.121,W)
    else:
        pole((0,0,0),.171,.39,INK)
        pole((0,.14,0),.32,.27,PALETTE[n])
        box((0,.618,0),(.83,.65,.62),W)
        box((0,.62,.278),(.71,.46,.18),INK)
        for s in SIDES:
            oval((s*.153,.639,.376),(.066,.117,.035),CYAN,6,3)
            box((s*.456,.61,0),(.121,.37,.27),GOLD)
        pole((0,.911,0),.28,.046,INK)
        low((0,1.18,0),.105,PALETTE[n])

def gate(n):
    # The red core remains visible from every approach, even in profile.
    pole((0,.03,0),3.86,.298,DANGER,n=8)
    for y in [.03,3.59]:
        box((0,y+.128,0),(.783,.257,1.12),INK)
        box((0,y+.157,0),(.8,.09,1.142),RED)
    if n==4:
        for s in SIDES:
            pole((s*.303,.19,0),3.46,.089,WOOD,n=6)
        for j in range(7):
            pole((0,.35+j*.51,0),.121,.395,CREAM,n=8)
        for i in range(3):
            thread([(-.32,.62+i*1.13,.371),(.32,.97+i*1.13,.372)],GOLD,.119)
    elif n==6:
        for j in range(5):
            y=.656+j*.653
            hoop((0,y,.31),.241,.126,GOLD,6,.444)
            jewel((0,y,.533),.19,LIGHT if j%2 else SNOW)
    elif n==8:
        for j in range(8):pole((0,.38+j*.419,0),.184,.404,IRON if j%2 else BLAZE,n=8)
        for j in range(2):
            with at((0,3.48-1.61*j,.486),s=.136):bolt(0,0)
    elif n==10:
        for j in range(4):
            y=.42+j*.84
            form((0,y,0),[(0,.212),(.45,.474),(.84,.262)],
                 lambda i,k: DANGER if i%2 else (PINK,RED),6,1.14,pi/6)
    elif n==13:
        box((0,1.96,.34),(.81,3.27,.22),GOLD)
        for j in range(6):
            box((0,.65+j*.51,.463),(.714,.456,.121),DANGER)
            for s in SIDES:box((s*.251,.65+j*.51,.524),(.102,.391,.016),NAVY)
    else:
        for s in SIDES:
            box((s*.318,1.944,.036),(.17,3.48,.894),W if n==14 else VIOLET)
            box((s*.315,1.977,.508),(.148,2.67,.083),RED)
        for j in range(6):box((0,.58+.511*j,.375),(.39,.126,.31),BLAZE)
    for j in range(2):
        y=1.59+j*.88
        for s in SIDES:
            ribbon([(-.19,y+s*.19,.576),(.19,y-s*.19,.576)],.091,W)
    jewel((0,3.743,.586),.187,LIGHT,4)

def armature(n):
    # Frame origin is the pivot, 4.65 m above the target.
    c=PALETTE[n]
    rail(0,0,0,6.15,.233,INK)
    rail(0,.092,.069,6.16,.116,GOLD if n not in (10,14) else CYAN)
    for s in SIDES:
        x=s*2.85
        pole((x,-4.81,0),4.82,.117,c,n=8)
        pole((x,-4.93,0),.66,.29,INK,.18,8)
        rod((x,-1.24,0),(s*1.633,0,0),.099,CREAM,n=6)
        if n==10:
            for j in range(3):prism(x-s*(j*.3+.28),-.02,.133,.185,.76-j*.183,CYAN)
        elif n==8:
            for j in range(4):
                pole((x,-1.12+j*.25,0),.145,.27,GOLD if j%2 else BLUE,n=8)
            low((x,.21,0),.241,LIGHT)
        elif n==13:
            for j in range(3):
                box((s*(2.45-j*.53),.234,0),(.55,.64,.18),GOLD)
                box((s*(2.45-j*.53),.234,.069),(.465,.52,.18),BLUE)
        else:
            for j in [0,1,3]:
                box((x,-.42-j*.91,0),(.417,.63,.32),W)
                box((x,-.42-j*.91,.188),(.181,.41,.095),CYAN)
    rod((0,0,-.284),(0,0,.321),.363,INK,n=12)
    hoop((0,0,.342),.185,.123,c,12,.12)
    low((0,0,.417),.171,LIGHT)

def pendulum(n):
    c=PALETTE[n]
    rod((0,0,.01),(0,-3.6,0),.059,INK,n=7)
    for j in range(6):
        pole((0,-.63-j*.507,0),.102,.105,GOLD if n in [8,13] else CYAN,n=7)
    with at((0,-4,0)):
        if n==8:
            oval((0,0,0),.687,DANGER,12,6)
            for s in SIDES:
                pole((0,.391*s,0),.112,.56,INK,n=10)
            with at((0,.348,.697),s=.075):bolt(0,0)
            for j in range(7):
                a=j*TAU/7
                low((.585*cos(a),0,.585*sin(a)),.129,GOLD)
        elif n==10:
            form((0,0,0),[(-.738,0),(-.181,.688),(.31,.597),(.681,0)],
                 lambda i,k:[(DANGER,PINK),DANGER,(ROSE,DANGER),BLAZE][i%4],10)
            band(.2,.586,.074,CYAN)
            jewel((0,.04,.711),.289,W)
        elif n==13:
            oval((0,0,0),.637,DANGER,12,6)
            hoop((0,0,0),.621,.096,GOLD,12,.161)
            for j in range(8):
                with at(rz=j*45):box((0,.593,.25),(.173,.163,.18),NAVY)
            jewel((0,0,.67),.342,LIGHT,8)
        else:
            oval((0,0,0),.666,DANGER,16,8)
            with at(rz=26 if n==12 else -29):band(0,.64,.079,c if n==12 else CYAN)
            hoop((0,0,.58),.224,.127,INK,10,.126)
            jewel((0,0,.692),.199,SNOW,4)

def rotor(n):
    c=PALETTE[n]
    pole((0,0,0),.709,.344,INK,.28,10)
    pole((0,.66,0),.143,.41,GOLD)
    low((0,.83,0),.246,c)
    for j in range(2 if n==9 else 4):
        with at(ry=180*j if n==9 else 90*j):
            rod((0,.47,0),(2.292,.47,0),.103,DANGER,n=8)
            for h in [.54,1.94]:
                rod((h,.47,0),(h+.144,.47,0),.131,W,n=8)
            for k in range(3):
                x=.72+k*.37
                if n==9:
                    rod((x,.47,0),(x+.172,.47,0),.128,BRASS,n=6)
                elif n==13:
                    box((x,.47,0),(.297,.207,.25),GOLD)
                    box((x,.488,0),(.207,.207,.277),DANGER)
                else:
                    box((x,.473,0),(.076,.251,.249),c)
            if n==9:
                lamp((2.25,.445,0),.303)
            else:
                low((2.24,.47,0),.228,RED)
                pole((2.24,.623,0),.068,.148,CYAN if n==14 else LIGHT,n=7)

def sweep(n):
    c=PALETTE[n]
    rod((0,.41,-1.6),(0,.41,1.6),.119,DANGER,n=8)
    for s in SIDES:
        z=s*1.568
        pole((0,0,z),.584,.174,INK,n=8)
        for j in range(3):pole((0,.162+.172*j,z),.082,.199,RED,n=8)
        if n in (10,11):
            form((0,.58,z),[(0,.137),(.127,.22),(.397,0)],(lambda i,j:[CYAN,c,RED][i%3]),6)
        elif n==8:
            low((0,.722,z),.208,LIGHT)
            with at((0,.49,z+.194),s=.04):bolt(0,0)
        else:
            pole((0,.601,z),.149,.229,W,n=8)
            low((0,.806,z),.128,RED)
    for j in range(7):
        z=(j-3)*.377
        if n==8:
            rod((0,.48,z-.186),(.02,.595,z+.02),.034,LIGHT,n=4)
            rod((.02,.595,z+.02),(0,.48,z+.186),.04,LIGHT,n=4)
        elif n in (10,11):low((0,.411,z),(.161,.178,.164),RED if j%2 else PINK)
        else:rod((0,.41,z),(0,.41,z+.086),.147,c if j%2 else SNOW,n=6)

def fan(n):
    for j in range(5 if n==7 else 6):
        with at(rz=j*(72 if n==7 else 60)):
            tile([(-.091,0,0),(.13,.063,0),(.346,.88,-.164),(.06,1.04,.086)],TEAL,AQUA)
            tile([(.06,1.04,.086),(.348,.88,-.164),(.36,.973,-.144),(.089,1.081,.076)],W)
            tile([(-.091,0,0),(.06,1.04,.086),(-.12,.83,.112)],PALETTE[n],CYAN)
            if n==13:box((.044,.64,.157),(.13,.32,.061),GOLD)
    rod((0,0,-.136),(0,0,.171),.261,INK,n=12)
    oval((0,0,.179),(.217,.217,.166),GOLD if n!=14 else CYAN,10,4)
    jewel((0,0,.359),.132,W)

def casing(n):
    c=PALETTE[n]
    hoop((0,0,0),1.125,.155,lambda j:W if j%5==0 else c,20,.36)
    hoop((0,0,.211),1.14,.06,AQUA,20,.055)
    for i in range(4):
        with at(rz=i*90+45):
            rod((0,0,-.28),(0,1.14,-.28),.055,SILVER,n=4)
            box((0,1.23,0),(.192,.25,.366),GOLD)
    pole((0,-1.47,0),.38,.27,INK,.16,8)

def launch(n):
    # Segmented thrust ring with a luminous inner edge. Game aperture 2.85.
    c=PALETTE[n]
    hoop((0,0,0),2.78,.164,lambda j: [c,INK,GOLD,W][j//2%4],32,.19)
    hoop((0,0,.122),2.76,.059,CYAN if n!=13 else LIGHT,32,.065)
    for j in range(8):
        with at(rz=45*j):
            box((0,2.94,0),(.398,.31,.35),W if n==14 else GOLD)
            box((0,2.96,.186),(.243,.179,.065),c)
            jewel((0,2.936,.224),.139,W)

PARTS=[
    ('Keel',keel,range(15)), ('Corner',furniture,range(15)),
    ('Gate',gate,[4,6,8,10,12,13,14]),
    ('Frame',armature,[8,10,12,13,14]),
    ('Weight',pendulum,[8,10,12,13,14]),
    ('Rotor',rotor,[9,12,13,14]),
    ('Sweep',sweep,[8,10,11,12,13,14]),
    ('Fan',fan,[7,13,14]), ('Casing',casing,[7,13,14]),
    ('Tunnel',launch,[12,13,14])]
# Spaced out in the editable file for easy selection and painting.
OFFSETS={'Keel':(0,0,0),'Corner':(-2.38,-1.61,0),'Frame':(4.91,7,4.65),
         'Weight':(4.91,7,4.65),'Rotor':(5.79,0,0),'Gate':(-3.41,6,0),
         'Sweep':(-4.64,0,0),'Fan':(.14,6,1.58),'Casing':(.14,6,1.58),
         'Tunnel':(-9.24,6,2.99)}

def offset(i,title):
    return V((24*(i%3-1),16*(i//3),0))+V(OFFSETS[title])

def export(c,i):
    bpy.ops.object.select_all(action='DESELECT')
    group=[o for o in c.objects if 'art_role' in o]
    for ob in group:
        ob.location-=offset(i,ob['art_role'])
        ob.select_set(True)
    try:
        bpy.ops.export_scene.gltf(filepath=str(OUT/f'works_{i:02}.glb'),export_format='GLB',
            use_selection=True,export_normals=False,export_texcoords=False,export_materials='NONE',
            export_vertex_color='ACTIVE',export_active_vertex_color_when_no_material=True,
            export_cameras=False,export_animations=False,export_skins=False,export_morph=False)
    finally:
        for ob in group: ob.location+=offset(i,ob['art_role'])
    print('Parts',i,[(o['art_role'],len(o.data.loop_triangles)) for o in group],flush=True)

def swatch(c,n,mat):
    bpy.ops.mesh.primitive_plane_add(size=4,location=offset(n,'Keel'))
    o=bpy.context.object
    o.name=f'Landing surface {n+1:02} • preview'
    c.objects.link(o)
    bpy.context.scene.collection.objects.unlink(o)
    for slot in o.data.uv_layers.active.data:
        slot.uv.x=(n%4+.02+.96*slot.uv.x)*.25
        slot.uv.y=1-(n//4+.98-.96*slot.uv.y)*.25
    o.data.materials.append(mat)

def pigment(title,attr=False):
    m=bpy.data.materials.new(title)
    m.use_nodes=True
    nodes=m.node_tree.nodes
    source=nodes.new('ShaderNodeVertexColor' if attr else 'ShaderNodeTexImage')
    if attr:source.layer_name='Pigment'
    else:
        source.image=bpy.data.images.load(str(OUT/'treads.webp'))
        source.image.pack()
    nodes.remove(nodes.get('Principled BSDF'))
    emit=nodes.new('ShaderNodeEmission')
    m.node_tree.links.new(source.outputs[0],emit.inputs[0])
    m.node_tree.links.new(emit.outputs[0],nodes.get('Material Output').inputs[0])
    source.location=(-440,0)
    return m

if 'rebake' in sys.argv:
    for n,title in enumerate(NAMES):
        export(bpy.data.collections[f'{n+1:02} {title}'],n)
else:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.view_settings.view_transform='Standard'
    scene.unit_settings.system='METRIC'
    art.palette=pigment('Painted alloy, cloth and timber',True)
    tread=pigment('Surface proofs')
    begin()
    for n,title in enumerate(NAMES):
        rng=Random(n+823)
        art.region=n
        art.collection=c=bpy.data.collections.new(f'{n+1:02} {title}')
        scene.collection.children.link(c)
        for role,fn,ids in PARTS:
            if n not in ids:continue
            fn(n)
            finish(title,role)
            ob=c.objects[-1]
            if role=='Keel':
                for vert in ob.data.vertices:
                    vert.co.z=min(-.097,vert.co.z)
                ob.data.update()
            ob.location=offset(n,role)
        swatch(c,n,tread)
        export(c,n)
    bpy.ops.object.select_all(action='DESELECT')
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                vp=area.spaces.active
                vp.shading.color_type='TEXTURE'
                vp.shading.light='FLAT'
                vp.overlay.show_overlays=False
                vp.region_3d.view_distance=10.5
                vp.region_3d.view_location=(-24,32,.72)
                vp.region_3d.view_rotation=Matrix.Rotation(1.01,3,'X').to_quaternion()
    bpy.context.preferences.filepaths.save_version=0
    bpy.context.preferences.filepaths.file_preview_type='NONE'
    bpy.ops.wm.save_as_mainfile(filepath=str(ROOT.parent/'Flight Works.blend'),compress=True)
