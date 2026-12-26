"""Wildwater's twelve tiny landscapes. Run build.py with -- --sanctuary."""
from math import pi, sin, cos
from random import Random


def build(end, face, box, bevel, ball, cone, ring, star, leaf):
    rng = Random(2827)
    gold, cream, mint, sea = 'ffb927', 'fff2bb', '68ffda', '098eb1'
    pine, fern, lime, bark, wood = '176451', '18ad73', '9cde48', '702e46', 'b85a3d'
    pink, lilac, plum, ice = 'ff729e', 'ac86ff', '492478', 'b4faff'
    sun, coral, navy, water = 'ffe765', 'ff5639', '193452', '21d7ee'
    themes = [
        (pine, '84cf54', gold), (plum, '704cc9', pink), ('336caf', '7fc7e8', ice),
        ('738de0', 'bcdeff', pink), ('087459', '67c544', coral), ('283587', '7152bb', mint),
        ('097d88', '52d5b1', gold), ('ba6424', 'ffc556', cream), ('312454', '7b56ac', lilac),
        ('a02c47', 'ff8e4d', sun), ('047a8b', '19cdaf', pink), ('136fa5', '3ce5d3', ice)
    ]

    def bloom(x, y, z, r, c):
        for j in range(5):
            a = j*2*pi/5
            face([(x,y,z), (x+r*cos(a-.4),y+r*.34,z+r*sin(a-.4)),
                  (x+1.25*r*cos(a),y+r*.43,z+1.25*r*sin(a)),
                  (x+r*cos(a+.4),y+r*.34,z+r*sin(a+.4))], c)
        cone(x,y+.012,z,r*.38,r*.32,r*.52,gold,6)

    def rock(x,y,z,s,c):
        cone(x,y,z,s,s*.81,s*.76,c,7)
        cone(x,y+s*.76,z,s*.81,s*.46,s*.27,c,7)

    def crystal(x,y,z,r,h,c):
        cone(x,y,z,r,r*.8,h*.72,c,5)
        cone(x,y+.72*h,z,r*.8,0,h*.28,cream if c==gold else ice,5)

    def lantern(x,y,z,r):
        cone(x,y-r,z,r*.64,r*.64,2*r,cream,8)
        for k in [-1,1]:
            cone(x,y+r*k,z,r*.87,r*.77,.04,gold,8)
        cone(x,y+r,z,r,.12*r,r*.66,coral,8)

    def arch(x,y,z,r,c):
        ring(x,y,z,r,r,r*.24,c,20,0,pi)
        for k in [-1,1]:
            box(x+k*.88*r,y*.5,z,.24*r,y,.15,c)

    def tree(x,y,z,h,c,trail=False):
        cone(x,y,z,.15*h,.063*h,h,wood,8)
        for j in range(5):
            a = j*2*pi/5
            u,v=x+cos(a)*h*.31,z+sin(a)*h*.26
            ball(u,y+h,v,h*.35,h*.24,h*.32,c if j%2 else fern,7,4)
            if trail:
                for k in [-1,1]:
                    l = (.33+rng.random()*.45)*h
                    cone(u+k*h*.16,y+h-l,v,.012,h*.095,l,c if k==1 else lime,5)
        ball(x,y+h*1.21,z,h*.42,h*.34,h*.4,c,7,4)

    def cabin(x,y,z,c):
        cone(x,y,z,.66,.67,.83,wood,10)
        for j in range(2):
            cone(x,y+.76+j*.32,z,.92-.34*j,.37-.26*j,.45,c if j==0 else gold,12,.063)
        arch(x,y+.32,z+.67,.29,cream)
        bevel(x,y+.30,z+.688,.4,.49,.045,navy,.11)
        star(x,y+.95,z+.78,.156,cream)

    # Each clearing has a distinctive silhouette even before the rescue.
    for i,(rim,grass,accent) in enumerate(themes):
        cone(0,-.04,0,2.56,2.49,.165,rim,24)
        cone(0,.12,0,2.49,2.36,.10,grass,24)
        for j in range(25):
            a = .6+j*(2*pi-1.2)/24
            x,z = 2.26*sin(a),2.26*cos(a)
            if j%4==0:
                ball(x,.22,z,.24,.14,.21,accent if j%8 else rim,6,3)
            else:
                leaf(x,.22,z,a+.37,.42,fern if j%2 else lime)
                leaf(x,.22,z,a-.6,.38,pine if j%2 else fern)
                bloom(x,.26,z,.13 if j%3 else .22,accent if j%3 else cream)
        # A raised, dry landing in the water and sky habitats.
        pad = '89db64' if i in [6,11] else ('ffe2ad' if i==7 else grass)
        cone(0,.205,.39,1.24,1.16,.082,pad,18)
        if i==0:  # sunrise shrine
            for x in [-1.5,1.5]:
                tree(x,.14,-1.07,1.67,gold)
            for j in range(11):
                a = j*pi/10
                box(cos(a)*1.49,1.05+sin(a)*1.49,-1.7,.17,.49,.13,sun,a-pi/2)
            arch(0,1.05,-1.75,1.31,gold)
            arch(0,1.05,-1.67,1.04,cream)
        elif i==1:  # crescent over the night garden
            for x in [-1.76,1.76]:
                for k in range(3):
                    crystal(x-k*.21 if x>0 else x+k*.21,.22,-.64-k*.32,.26,1+k*.47,lilac)
            for j in range(28):
                def crescent(k,inner):
                    a=pi*(.20+1.60*k/28)
                    r=1.18-(.55*sin(pi*k/28) if inner else 0)
                    return (.3+cos(a)*r,1.72+sin(a)*r,-1.72+.10*inner)
                face([crescent(j,0),crescent(j+1,0),crescent(j+1,1),crescent(j,1)],cream)
            for x,y in [(.73,2.12),(1.02,1.7),(-1.13,2.64)]:
                star(x,y,-1.69,.194,gold)
        elif i==2:
            for x,h in [(-1.28,2.05),(-.23,2.85),(.97,2.37),(1.73,1.49)]:
                cone(x,.2,-1.45,.91,.37,h*.68,'577ec9',6)
                cone(x,.2+h*.68,-1.45,.43,0,h*.32,cream,6,.15)
            for j in range(5):
                crystal((1 if j%2 else -1)*(1.27+.15*j),.19,-.43+j*.195,.218,.59+j*.16,ice)
        elif i==3:
            for j,c in enumerate([coral,gold,lime,water,lilac]):
                ring(0,.56,-1.6,1.98-.136*j,2.35-.136*j,.14,c,24,0,pi)
            for s in [-1,1]:
                for j in range(4):
                    ball(s*(1.7+.33*cos(j*1.6)),.83+.23*sin(j*1.6),-.98,.47,.46,.51,ice if j==2 else cream)
        elif i==4:  # bamboo platforms and a rope ladder
            for x,h in [(-1.66,1.23),(1.54,1.65)]:
                tree(x,.14,-.82,1.96,lime)
                for j in range(5):
                    box(x,h,-.67+j*.16,1.21,.106,.153,wood if j%2 else 'ed975a')
                for s in [-1,1]:
                    box(x+.31*s,h*.51,.10,.055,h,.07,bark)
                for j in range(4):
                    box(x,h*(.36+.15*j),.13,.71,.06,.096,gold)
            for j in range(9):
                x=(j-4)*.25
                box(x,1.24+.023*(j-3)**2,-.95,.239,.086,.51,'ffba70')
        elif i==5:
            for s in [-1,1]:
                for j in range(4):
                    crystal(s*(1.67-j*.31),.2,-.56-.37*j,.341,1.34+j*.44,lilac if j%2 else mint)
            ring(0,1.58,-1.63,1.25,1.25,.084,gold,24)
            star(0,2.71,-1.4,.423,sun)
        elif i==6:
            # A fishing jetty and a little water wheel.
            for j in range(11):
                box((j-5)*.36,.349,-1.23,.34,.15,1.07,wood if j%2 else 'ecac66')
            for x in [-1.68,1.68]:
                for z in [-1.63,-.83]:
                    cone(x,0,z,.11,.11,1.15,wood,8)
                    cone(x,.92,z,.12,.12,.112,cream,8)
            cabin(-.92,.42,-1.24,sea)
            for j in range(7):
                leaf(1.86,.19,.73,j*.88,.75,pine)
        elif i==7:
            tree(-1.29,.19,-1.08,2.04,'b7dc39')
            for j in range(5):
                cone(.97,.24+j*.31,-1.18,.84-.11*j,.82-.11*j,.29,gold,12)
            ball(.97,.72,-.402,.247,.28,.082,bark)
            for j in range(6):
                bloom(-1.63+.28*cos(j),.52+.21*j,-.55,.205,cream)
        elif i==8:
            for x in [-1.56,1.56]:
                tree(x,.14,-.89,1.94,'8873df',True)
            ring(0,1.76,-1.67,.94,.94,.15,gold,24)
            for j in range(5):
                x=(j-2)*.51
                box(x,2.5,-1.51,.028,.56+.11*j,.036,bark)
                lantern(x,2.22-.06*j,-1.51,.125)
        elif i==9:
            for j in range(13):
                a = j*pi/12
                x,z = 1.83*cos(a),-1.83*sin(a)
                rock(x,.14,z,.47,'7e3554')
                for k in range(2):
                    cone(x,.42,z,.323-.134*k,0,(.99+sin(a)*1.33)*(1-.32*k),coral if k==0 else gold,5)
            ring(0,1.19,-1.31,1.26,1.26,.115,gold)
        elif i==10:
            for j in range(11):
                a=(j-5)*.231
                x=2.04*sin(a)
                y=.63+2.23*cos(a)
                z=-1.83+.16*abs(j-5)
                box(x*.75,y*.52,z,.16,y*.84,.065,fern,-a*.55)
                for k,c in enumerate([pine,mint,gold,navy]):
                    ball(x,y,z+.058*k,.45-.086*k,.63-.124*k,.096,c,8,4)
        else:  # tiered waterfall with moving ribbons added in Godot
            for j in range(7):
                x=(j-3)*.56
                h=2.42-.17*abs(j-3)
                cone(x,.125,-1.66,.66,.52,h,'31699b',7)
                cone(x,h+.09,-1.66,.56,.53,.15,fern,7)
                leaf(x,h+.22,-1.66,j,.81,lime)
            for s in [-1,1]:
                for j in range(3):
                    rock(s*(1.14+.32*j),.16,-.88+j*.237,.39,'4a8dad')
                    crystal(s*(1.14+.32*j),.52,-.88+j*.237,.175,.5+j*.33,ice)
            for j in range(4):
                x=(j-1.5)*.48
                box(x,1.4,-.998,.49,2.23,.14,water if j%2 else sea)
                ball(x,2.53,-1.13,.264,.16,.31,mint)
                ball(x,.39,-.82,.4,.27,.32,ice)
        end('Glen%d'%i)

    for i,c in enumerate([pink,gold,mint]):
        # Tiny snack trays materialize after a first feeding.
        cone(0,0,0,.24,.32,.2,wood)
        cone(0,.16,0,.346,.34,.067,c)
        for j in range(5):
            a=j*1.257
            ball(.17*cos(a),.23,.17*sin(a),.098,.104,.098,c,6,4)
        end('Tray%d'%i)
        # Blooming planters and toy pinwheels.
        for j in range(7):
            a=j*2.4
            leaf(0,.04,0,a,.54,pine if j%2 else fern)
            bloom(cos(a)*.27,.13+.033*j,sin(a)*.27,.18,c if j%2 else cream)
        end('Planter%d'%i)
        for j in range(6):
            a=j*pi/3
            box(.28*cos(a),.28*sin(a),0,.56,.2,.09,c if j%2 else cream,a)
        ball(0,0,.053,.125,.125,.137,gold)
        end('Spinner%d'%i)
    for x in [-.42,.42]:
        cone(x,0,0,.075,.064,1.12,wood,7)
        cone(x,1.07,0,.106,.094,.1,gold,8)
    # Floating rescue crest.
    ring(0,1.12,0,.483,.483,.07,gold,16)
    star(0,1.12,.06,.36,sun)
    end('Crest')
    for j in range(9):
        box(0,0,0,.11,1.5,.205,wood,j*pi/9.)
    ring(0,0,.13,.76,.76,.107,gold,20)
    ball(0,0,.22,.18,.18,.1,cream)
    end('Wheel')
    # Tools for the animal visits.
    for i,c in enumerate([pink,gold,lime]):
        if i==0:
            for j in range(5):
                ball(.127*cos(j*1.257),.04,.127*sin(j*1.257),.138,.142,.138,c)
        elif i==1:
            ball(0,0,0,.264,.245,.251,c)
        else:
            for j in range(8):
                leaf(0,-.09,0,j*.78,.32,c if j%2 else fern)
        leaf(0,.17,0,.44,.3,fern)
        end('Treat%d'%i)
    bevel(0,0,0,.5,.227,.17,coral,.06)
    for j in range(6):
        box(j*.073-.18,-.136,0,.055,.139,.141,cream)
    bevel(.31,.039,0,.322,.09,.11,gold)
    end('Brush')
    ball(0,0,0,.238,.238,.238,pink,12,8)
    cone(0,-.058,0,.24,.24,.116,cream,12)
    star(0,.0,.262,.081,gold)
    end('Ball')
    tree(0,-.38,0,3.59,'61d590',True)
    end('Willow')
    for k in range(18):
        a=k*2.4
        u,v=cos(a)*.76,sin(a)*.42
        leaf(u,0,v,a,.4,fern)
        bloom(u,.115,v,.097+.055*(k%3),pink if k%2 else cream)
    end('Border')
    for x in [-1,1]:
        cone(1.66*x,0,0,.123,.111,2.9,wood)
        for y in [.31,2.32,2.76]:
            cone(x*1.66,y,0,.16,.153,.112,gold)
    ring(0,2.37,0,1.84,1.17,.29,fern,20,0,pi)
    for j in range(11):
        a=j*pi/10
        x,y=1.72*cos(a),2.37+sin(a)
        ball(x,y,.03,.31,.31,.327,fern if j%2 else lime,7,4)
        bloom(x,y,.35,.23,pink if j%3 else gold)
        if j in [2,8]:lantern(x,y-.54,.035,.183)
    star(0,3.47,.362,.373,sun)
    end('Bower')
