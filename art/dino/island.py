"""Original Willowbrook expedition kit. Use art/rapids/build.py -- --dino."""
from math import pi, sin, cos
from random import Random
from mathutils import Vector

def build(end,face,box,bevel,globe,cone,ring,star,leaf):
    rng=Random(4117)
    sun,orange,red,mint='ffcc38','ff8129','ed4431','76fadb'
    cream,white,navy,ink,iron='fff2bd','fffaf2','18345b','202239','526689'
    tree,wood,palm,lime='077558','8c4331','0ba668','acd446'
    def ball(x,y,z,r,c,n=7):
        globe(x,y,z,r,r,r,c,n,5)
    def rod(p,q,r,c,b=None,n=8):
        p,q=Vector(p),Vector(q)
        w=(q-p).normalized()
        u=w.cross(Vector((1,0,0)) if abs(w.x)<.8 else Vector((0,1,0))).normalized()
        v=w.cross(u)
        rim=[u*cos(i*2*pi/n)+v*sin(i*2*pi/n) for i in range(n)]
        a=[p+d*r for d in rim]
        t=[q+d*(r if b is None else b) for d in rim]
        for i in range(n):
            face([a[i-1],a[i],t[i],t[i-1]],c)
        face(a[::-1],c)
        if b!=0: face(t,c)
    # Portable rescue winch. Fairlead faces the stranded jeep along -Z.
    for s in (-1,1):
        bevel(s*1.23,.29,0,.66,.58,2.68,ink)
        for j in range(9):
            box(s*1.23,.31,j*.31-1.24,.78,.62,.13,iron)
        rod((s*.91,.47,.41),(s*.91,1.39,-.18),.23,orange)
        rod((s*.91,.46,-.77),(s*.91,1.39,-.18),.23,orange)
        rod((s*.86,1.36,-.19),(s*1.04,1.36,-.19),.62,navy,n=14)
        rod((s*1.04,1.36,-.19),(s*1.16,1.36,-.19),.36,orange)
        rod((s*1.13,.61,.86),(s*1.13,2.13,.86),.079,ink)
        ball(s*1.13,2.22,.86,.205,sun)
    bevel(0,.51,.03,2.3,.47,2.43,orange)
    bevel(0,.87,.93,1.79,.58,.55,navy)
    for j in range(15):
        x=j*.111-.78
        rod((x,1.36,-.19),(x+.084,1.36,-.19),.47,cream if j%2 else sun,n=16)
    for j in range(7):
        box(j*.225-.68,.92,1.22,.119,.36,.07,sun,.39)
    end('WinchRig')
    cone(0,0,0,.65,.58,.29,navy,10)
    cone(0,.27,0,.48,.44,.84,orange,10)
    cone(0,.61,0,.5,.5,.25,cream,10)
    cone(0,1.08,0,.57,.57,.15,ink,10)
    cone(0,1.23,0,.42,.38,.12,sun,10)
    end('Pulley')
    # A single travelling drum on a steel recovery rail.
    for s in [-1,1]:
        bevel(0,.33,.43*s,21.7,.35,.28,navy)
        box(0,.55,.43*s,21.7,.09,.21,iron)
        bevel(10.53*s,.56,0,.55,1.11,1.5,orange)
        for z in [-.45,.45]:
            cone(10.53*s,1.11,z,.123,.11,.113,cream,8)
        for j in range(5):
            box(s*(8.4+j*.397),.62,.43,.215,.07,.27,sun)
    for i in range(-16,17):
        box(.64*i,.178,0,.248,.19,1.12,iron)
    end('TowRail')
    bevel(0,.59,0,2.24,.34,1.46,ink)
    for s in [-1,1]:
        bevel(.83*s,.92,0,.42,.77,1.55,orange)
        rod((s*.8,.99,0),(s*1.09,.99,0),.36,navy,n=14)
        rod((s*.8,.99,0),(s*1.11,.99,0),.189,cream,n=10)
        ball(s*.83,1.39,.39,.148,sun)
        for z in [-.47,.47]:
            rod((s*.99,.46,z),(s*1.19,.46,z),.24,iron)
        rod((s*.42,.77,-.76),(s*.42,1.18,-.76),.102,cream)
    bevel(0,.67,-.76,1.22,.188,.24,orange)
    end('Carriage')
    for i in range(13):
        x=(i-6)*.094
        rod((x-.045,0,0),(x+.045,0,0),.398,sun if i%2 else cream,n=14)
    for j in range(3):
        a=j*2*pi/3
        rod((-.6,.395*cos(a),.395*sin(a)),(.6,.395*cos(a),.395*sin(a)),.039,orange)
    end('Reel')
    # Open-bed salvage sled and the two optional caches.
    bevel(0,.04,0,3.4,.18,2.24,navy)
    for i in range(10):
        box(0,.157,.215*i-.97,3.24,.052,.168,iron)
    for s in [-1,1]:
        bevel(1.6*s,.21,0,.16,.23,2.17,mint)
        for j in range(3):
            rod((s*.64,.21,j*.52-.79),(0,.21,j*.52-.46),.098,mint)
        for z in [-.94,.94]:
            cone(1.58*s,.24,z,.12,.124,.24,cream,8)
            ball(1.58*s,.54,z,.15,mint)
    end('Landing')
    bevel(0,.48,0,1.12,.91,1.01,'aa552a')
    for side in [-1,1]:
        for h in [.12,.86]:
            bevel(0,h,0,1.24,.135,1.12,orange)
        bevel(.442*side,.5,0,.15,.99,1.13,sun)
    bevel(0,1.,0,.48,.04,.56,cream)
    star(0,.51,.551,.284,sun)
    end('Salvage')
    # Bolt-on equipment for the stranded vehicle at each worksite.
    for i,c in enumerate([sun,lime,'cf8158','4398f4',white,red,'ac78ff']):
        bevel(0,2.58,.41,2.15,.135,1.65,navy)
        bevel(0,2.68,.41,2.08,.11,1.54,c)
        if i in [1,2,6]:
            for j in range(-1,2):
                rod((j*.53,2.91,-.27),(j*.53,2.91,1.04),.25,[mint,cream,sun][j],n=9)
            for z in [.02,.83]:box(0,3.162,z,1.7,.071,.12,wood)
        elif i==4:
            box(0,2.76,.4,.29,.045,1.1,red)
            box(0,2.76,.4,1.14,.05,.29,red)
        elif i==5:
            for s in [-1,1]:
                rod((s*.36,2.92,-.23),(s*.36,2.92,1.),.23,iron,n=10)
        for s in [-1,1]:
            bevel(.67*s,2.83,-.269,.54,.23,.24,white if i==5 else red)
        end('Rack%d'%i)
    # Broad wheel arches, enamel tailgate, spare tyre and recovery kit.
    for i,c in enumerate([orange,'00b49c','ef4267','8552d6']):
        bevel(0,.64,0,2.25,.55,3.68,ink,.15)
        bevel(0,.95,0,2.33,.62,3.52,c,.16)
        bevel(0,1.32,-1.31,2.19,.36,1.32,c,.13)
        bevel(0,1.09,.18,1.92,.43,2.29,navy)
        for side in [-1,1]:
            x=side*1.038
            for z in [-1.15,1.15]:
                bevel(x,1.04,z,.74,.21,1.3,iron)
                bevel(x,1.16,z,.71,.115,1.25,c)
            for z in [-.71,1.42]:
                rod((x,1.2,z),(x,2.37,z+.11),.067,ink)
            rod((x,2.37,-.62),(x,2.37,1.55),.068,ink)
            rod((x,1.32,1.53),(x,2.36,.75),.067,ink)
            bevel(x*.87,1.18,1.81,.45,.2,.12,ink)
            bevel(x*.87,1.2,1.9,.31,.113,.067,'ff5144')
            bevel(x*.88,.99,1.84,.22,.09,.075,sun)
            bevel(x,1.3,.28,.275,.28,1.95,c)
            box(x*1.13,1.31,.28,.024,.072,1.97,cream)
            bevel(x*.62,1.28,-1.95,.38,.27,.085,cream)
            for z in [.07,1.03]:
                bevel(x*.51,1.45,z+.25,.77,.69,.21,'934033',.08)
                bevel(x*.51,1.84,z+.25,.46,.22,.19,'c27648')
        for z in [-.59,1.55]:rod((-1.08,2.37,z),(1.08,2.37,z),.074,ink)
        for z in [-1.9,1.92]:
            bevel(0,.68,z,2.64,.23,.24,iron)
            for x in [-.84,.84]:bevel(x,.68,z,.28,.29,.34,navy)
        for x in [-.78,-.28,.28,.78]:
            bevel(x,2.44,-.65,.37,.28,.17,iron)
            bevel(x,2.45,-.75,.29,.19,.11,cream)
        for j in range(7):box(.148*(j-3),1.16,-1.994,.082,.342,.04,ink)
        bevel(0,1.29,1.69,2.23,.45,.22,c)
        box(0,1.32,1.81,2.12,.075,.04,cream)
        rod((-.28,1.25,1.76),(-.28,1.25,2.05),.51,ink,n=18)
        for j in range(18):
            a=pi*j/9
            box(-.28+.495*cos(a),1.25+.495*sin(a),1.92,.122,.136,.33,navy,a)
        rod((-.28,1.25,2.05),(-.28,1.25,2.09),.33,cream,n=16)
        ring(-.28,1.25,2.1,.3,.3,.041,navy)
        star(-.28,1.25,2.116,.242,c)
        bevel(.62,1.29,2.,.4,.52,.22,red)
        box(.62,1.29,2.12,.08,.34,.04,cream)
        box(.62,1.29,2.12,.27,.08,.04,cream)
        rod((-1,1.22,1.6),(-1.04,2.91,1.54),.025,ink)
        box(-1.34,2.82,1.54,.58,.29,.036,sun)
        box(-1.38,2.82,1.568,.09,.28,.04,c)
        end('Jeep%d'%i)
    rod((-.26,0,0),(.26,0,0),.489,ink,n=18)
    for j in range(16):
        a=j*pi/8
        rod((-.235,.468*cos(a),.468*sin(a)),(.23,.468*cos(a),.468*sin(a)),.084,navy,n=5)
    for side in [-1,1]:
        rod((side*.25,0,0),(side*.29,0,0),.29,iron,n=12)
        rod((side*.29,0,0),(side*.33,0,0),.21,cream,n=8)
        rod((side*.33,0,0),(side*.35,0,0),.108,orange)
    end('Wheel')
    # Separate animated body, neck, tail, feet and foldable wings.
    palettes=[
      ('16b198','036678','fdf191'),('81c83c','237657','ff9325'),
      ('ea6952','93334f','ffdb75'),('3589cf','173775','ffcd45'),
      ('eb9645','a0473a','fff8ab'),('38bca5','116a86','ff7868'),
      ('5076b9','202e7d','fe8351'),('ffc143','ac4528','23bbc9'),
      ('42bf65','126751','fff3a8'),('ff6732','761b42','ffdf3c'),
      ('dc3f45','592562','ffba24'),('b347c8','471b80','6ffdf8'),
      ('714be0','301e75','3beddc'),('1594c9','393672','ffbfee')]
    for i,(skin,deep,accent) in enumerate(palettes):
        fly=i in (7,10,13)
        rex=i in (2,6,8,9)
        globe(0,0,0,.77,.69,1.13,skin,11,7)
        globe(0,-.27,.08,.626,.48,.92,cream,9,5)
        for j in range(5):
            z=-.85+.36*j
            if i in (1,4,6,11,13):
                cone(0,.46,z,.22,.024,(.73 if i==6 else .46)*(1-abs(j-2)*.19),accent,6)
            for side in [-1,1]:
                globe(side*(.57-.093*abs(j-2)),.377,z,.135,.18,.146,deep,6,4)
                if i==4:rod((side*.64,.11,z),(side*.95,.28,z),.121,accent,.016,6)
        end('Body%d'%i)
        rod((0,0,0),(0,.09,-1.21),.41,skin,.23)
        rod((0,.09,-1.17),(0,.39,-2.28),.245,skin,.048)
        for z in range(3):
            ball(0,.338+.007*z,-.45-.5*z,.104,accent,6)
        if i in (4,12):globe(0,.38,-2.1,.283,.244,.395,deep)
        end('Tail%d'%i)
        globe(0,-.184,.0,.315,.468,.34,deep)
        rod((0,-.36,.025),(0,-.932,-.06),.241,skin,.203)
        globe(0,-.936,.06,.26,.194,.382,skin)
        for x in [-.14,0,.14]:globe(x,-.987,.32,.09,.096,.162,cream,6,4)
        end('Leg%d'%i)
        y=1.77 if i==0 else (.57 if rex else .27)
        z=.69 if i==0 else .4
        rod((0,-.08,-.25),(0,y,z),.43,skin,.28)
        rod((0,-.11,.08),(0,y-.05,z+.12),.28,cream,.22)
        if i in (3,12):
            globe(0,y+.17,z-.24,1.04,1.04,.24,deep,12,7)
            globe(0,y+.17,z-.12,.89,.89,.22,accent,12,6)
            for j in range(-3,4):
                a=.53*j
                ball(.99*sin(a),y+.17+.99*cos(a),z-.24,.123,skin)
        if i in (5,7,11):
            rod((0,y+.27,z),(0,y+1.03,z-.69),.23,accent,.09)
        globe(0,y+.13,z,.666,.653,.634,skin,12,8)
        if fly:
            rod((0,y,z+.34),(0,y-.16,z+1.36),.38,accent,.021)
        else:
            globe(0,y-.135,z+.48,.635,.376,.663,cream,10,6)
            globe(0,y-.079,z+.6,.622,.199,.59,deep,10,5)
            globe(0,y+.085,z+.58,.661,.285,.624,skin,10,6)
        for side in [-1,1]:
            if rex:
                for j in range(4):
                    cone(side*.448,y-.194,z+.5+.126*j,.016,.071,.19,white,5)
            if i in (3,9,12,13):
                rod((side*.365,y+.41,z+.237),(side*.49,y+1.,z+.73),.165,cream,.016)
            if i in (0,2,8):
                globe(side*.41,y+.55,z-.19,.16,.23,.18,deep)
            # Forward-canted eyes with iris rings, glints and brows.
            for a,b,d,r,c in [(.47,.32,.335,.24,deep),(.485,.33,.371,.219,white),(.512,.33,.451,.177,navy),(.516,.33,.49,.153,ink),(.526,.395,.62,.058,white),(.579,.279,.605,.025,mint)]:
                ball(side*a,y+b,z+d,r,c,9)
            if not fly:
                globe(side*.235,y+.18,z+1.103,.081,.056,.064,deep)
            globe(side*.598,y+.027,z+.209,.086,.067,.157,accent)
        if i in (3,12):rod((0,y+.26,z+.8),(0,y+.73,z+1.08),.159,cream,.018)
        end('Head%d'%i)
        if fly:
            for j in range(5):
                x=1.94-j*.225
                rod((.28,.15,.19), (x,.33-.09*j,.48-.41*j),.235,skin if j<3 else accent,.102)
                globe(x,.33-.09*j,.48-.41*j,.21,.16,.24,accent)
            end('Wing%d'%i)
    # Tall palms, giant cycads, flowering ferns, columnar basalt and lava vents.
    for t,greens in enumerate([(tree,palm,lime),('036775','08a97d','6fdb66'),('533a8f','9850b0','ff9682')]):
        for j in range(8):
            cone(sin(j*.23)*.4,j*.66,0,.38-.02*j,.31-.02*j,.7,wood if j%2 else 'b66239')
        for j in range(11):
            a=j*2.4
            def tip(u,v):
                d=u*(3.14 if j%2 else 2.57)
                return (.4+cos(a)*d+sin(a)*v,5.17+sin(2.9*u)*1.16+u*(.37 if j%2 else -.61)-abs(v)*.44,sin(a)*d-cos(a)*v)
            for k in range(5):
                u=k/5
                for side in [-1,1]:
                    face([tip(u,0),tip(u+.2,0),tip(u+.2,side*.59*sin((u+.2)*pi)),tip(u,side*.59*sin(u*pi))],greens[(j+(side==1))%3])
        for j in [-1,0,1]:ball(.4+.24*j,4.92,.22,.2,orange)
        end('Tree%d'%t)
        for j in range(13):
            a=j*2.4;r=.6+j%4*.19
            rod((0,0,0),(r*cos(a),.4+.4*(j%3),r*sin(a)),.29,greens[j%3],.023,5)
        for j in range(6):
            a=j*pi/3
            globe(.32*cos(a),1.17,.32*sin(a),.26,.19,.27,red if t==0 else 'ff779c',6,4)
        ball(0,1.33,0,.245,sun,6)
        end('Fern%d'%t)
    for i,pal in enumerate([['884734','b25a38','ffad61'],['433552','523961','766385'],['335e5d','4e7973','818977']]):
        for j in range(3):
            cone((j-1)*.81,-.34,-.34*j,1.11,.821,1.36+j*.44,pal,7,.18)
            cone((j-1)*.81,1.01+j*.44,-.34*j,.83,.681,.15,lime if i==2 else pal[2],7)
        end('Bluff%d'%i)
    for j in range(3):
        cone(0,j*1.8,0,6.1-j*1.52,4.5-j*1.52,1.9,['793b4d','553755','ae4939'],13,.31)
    cone(0,5.35,0,1.66,1.35,.43,orange)
    cone(0,5.7,0,1.32,1.1,.11,sun)
    for j in range(9):
        a=j*2*pi/9
        rod((cos(a)*1.61,5.44,sin(a)*1.61),(cos(a)*4.59,1.61,sin(a)*4.59),.17,orange,.081)
    end('Volcano')
    for j in range(8):
        a=j*pi/4
        cone(cos(a)*.53,.02,sin(a)*.53,.27,.074,.66+(j%3)*.44,'50ecd6' if j%2 else '87beff',5)
    end('Quartz')
    for j in range(3):
        globe(0,.41,0,.41,.56,.42,[cream,mint,'ffcfd5'][j],10,7)
        for k in range(11):
            a=k*2.4
            y=(k%3-1)*.29
            ball((.374-abs(y)*.238)*cos(a),.41+y,(.374-abs(y)*.238)*sin(a),.098,[orange,tree,'8f49da'][j])
        end('Egg%d'%j)
    for k in range(12):
        a=k*pi/6
        rod((.82*cos(a),.1,.82*sin(a)),(.85*cos(a+.82),.18,.85*sin(a+.82)),.146,wood if k%2 else orange)
    end('Nest')
    for side in [-1,1]:
        box(side*2.2,1.33,0,.24,2.66,.23,wood)
        cone(side*2.2,2.51,0,.34,.31,.31,sun)
        for j in range(4):box(side*2.2,.52+j*.48,0,.28,.14,.28,cream)
    for j in range(3):
        bevel(0,.56+j*.54,0,4.47,.31,.23,'bf5d2e')
        box(0,.56+j*.54,.13,4.32,.048,.019,sun)
    for side in [-1,1]:
        box(side*.97,1.12,.181,2.46,.18,.14,cream,side*.52)
    end('Gate')
    for i in [-1,0,1]:
        box(0,.341+i*.255,i*-.91,4.4,.164,.97,'bc5d30',0,-.28)
        for s in [-1,1]:
            rod((0,.506+i*.255,-.91*i-.24),(s*1.56,.325+i*.255,-.91*i+.25),.118,sun)
    end('Ramp')
    rod((-1.92,.54,0),(1.92,.54,0),.55,wood,n=11)
    rod((.62,.4,0),(.91,1.74,0),.216,wood,.129)
    for side in [-1,1]:
        rod((1.91*side,.54,0),(1.95*side,.54,0),.41,cream)
    for i in range(-3,4):box(.521*i,.6,.54,.18,.63,.115,orange if i%2 else cream,.41)
    end('Branch')
    for j in range(5):
        a=j*2.41
        globe(.86*cos(a),.71,.8*sin(a),.87,.67,.78,'94462d',7,4)
        ball(.9*cos(a),1.04,.83*sin(a),.41,orange)
    ball(0,1.27,0,.94,'633657')
    end('Meteor')
    for j in range(8):
        globe(.73*cos(j),.23,.81*sin(j),.69,.39,.71,'c88a44',7,4)
    rod((-.93,.53,.38),(.92,.7,-.18),.18,cream)
    for side in [-1,1]:
        for a in [-1,1]:ball(.88*side,.65+.12*side,-.27*side+a*.16,.226,cream)
    end('Dig')
    bevel(0,.78,0,1.45,1.32,1.39,red)
    box(0,.81,.72,.29,.91,.07,white)
    box(0,.81,.72,.91,.29,.07,white)
    end('Repair')
    # Museum pieces meet at fixed sockets on one life-size skeleton.
    for s in [-1,1]:
        for j in [0,1]:
            z=j*2-1
            rod((.48*s,1.92,z),(.57*s,.86,z-.32),.15,cream)
            rod((.57*s,.86,z-.32),(.54*s,.21,z+.04),.11,cream)
            for u in [-1,0,1]:rod((.54*s,.13,z),(.54*s+.17*u,.12,z+.46),.082,cream)
            ball(.57*s,.86,z-.32,.178,cream)
        end('Bone%d'%int(s>0))
    rod((0,2,-1.67),(0,2,1.45),.18,cream)
    for j in range(13):ball(0,2.041,j*.24-1.48,.216,white)
    end('Bone2')
    for s in [-1,1]:
        for j in range(7):
            z=-.89+j*.28
            pts=[(0,2.08,z),(.58*s,1.81,z),(.68*s,1.32,z),(.27*s,1.12,z)]
            for p,q in zip(pts,pts[1:]):rod(p,q,.079,cream)
    end('Bone3')
    rod((0,2,-1.4),(0,1.51,-3.8),.227,cream,.046)
    end('Bone4')
    rod((0,2,1.35),(0,3.81,2.),.25,cream,.18)
    for j in range(6):ball(0,2.24+.26*j,1.36+j*.098,.254,white)
    end('Bone5')
    globe(0,3.87,2.38,.469,.43,.69,cream)
    for s in [-1,1]:
        globe(.378*s,3.94,2.55,.124,.169,.19,ink)
        rod((s*.33,3.84,2.23),(s*.6,4.73,1.96),.118,cream,.025)
    end('Bone6')
    for i,c in enumerate([orange,tree]):
        bevel(0,1.22,0,5.88,2.51,3.66,'edaf64')
        for j in range(-4,5):box(j*.617,1.12,1.844,.056,2.34,.094,wood)
        for s in [-1,1]:
            box(s*1.89,1.45,1.94,1.29,1.33,.11,wood)
            box(s*1.89,1.45,2,1.064,1.14,.111,'74cee2')
            box(s*1.89,1.4,2.12,.079,1.13,.082,cream)
            box(s*1.89,1.4,2.12,1.12,.079,.082,cream)
            box(s*1.62,3.23,0,3.83,.27,4.76,c,-s*.437)
            box(s*1.62,3.23,2.4,3.9,.19,.22,cream,-s*.437)
            for k in range(7):
                box(s*1.62,3.35,k*.7-2.1,3.79,.12,.081,cream,-s*.437)
        bevel(0,1,1.93,1.51,2.12,.17,wood)
        star(0,1.54,2.08,.31,sun)
        end('Lodge%d'%i)
