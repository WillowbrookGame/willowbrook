"""Blender 5.3. The conservatory side of the lobby doors, in Godot metres."""
import sys
from pathlib import Path
from math import pi, cos, sin
from mathutils import Vector as V

sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).parent))
import build_museum as art
from build_museum import (X,Y,Z,arc,band,star,DEEP,INK,SEA,OIL,JADE,GOLD,BRASS,
                          LEMON,ROSE,APRICOT,IRIS,ICE,WINE,MINT,SKY)


def gate():
    art.begin()
    art.butterfly()
    stone,light,glass=art.stone,art.lamp,art.glass
    # The four-metre bay sits between two existing planters.
    stone.box((0,1.57,-.079),(3.61,3.18,.15),DEEP)
    for s in (-1,1):
        for x,w,c in [(1.68,.33,OIL),(1.81,.042,GOLD),(1.73,.047,JADE),(1.62,.029,BRASS)]:
            stone.box((s*x,1.586,.033),(w,3.13,.123),c)
        for j in range(8):
            q=V((s*1.673,.343+j*.35,.118))
            star(light,q,X*.048,Y*.105,LEMON)
        for y,w,h,c in [(.12,.62,.242,BRASS),(.315,.57,.163,SEA),(.452,.59,.088,GOLD),
                        (2.962,.55,.114,BRASS),(3.096,.642,.154,OIL),(3.21,.692,.073,GOLD)]:
            stone.box((s*1.526,y,.08),(w,h,.36),c)
    art.entry(V((0,0,.145)),X,Z,1.2,2.81,WINE)
    # Gold tendrils climb the two panels, with a different colored bud on each.
    for s in (-1,1):
        for j in range(2):
            root=V((s*.554,.183+j*1.911,.243))
            tip=root+Y*.47
            stone.line([root,root+V((s*.055,.258,0)),tip],.013,GOLD,5)
            for flip in (-1,1):
                v=X*.205*flip
                stone.leaf(root+Y*.124,root+Y*.29+v,.069,JADE,Z)
                stone.leaf(root+Y*.259,root+Y*.41+v*.69,.054,GOLD,Z)
            light.gem(tip,.061,.103,ROSE if j else ICE)
    # Oversized radial fanlight. The hinged butterfly sits in front of the sun.
    p=V((0,3.257,.01))
    outer=arc(p,X*1.888,Y*2.22,n=28)
    for j,(a,b) in enumerate(zip(outer,outer[1:])):
        glass.face([p,a,b],[OIL,SEA,SKY,IRIS,WINE,ROSE,APRICOT][j%7])
        if j%2==0:stone.rod(p+Z*.024,a+Z*.024,.024,GOLD,n=5)
    for r,w,c in [(1.,.124,INK),(1.041,.038,GOLD),(.95,.044,JADE),(.829,.02,GOLD)]:
        stone.line(arc(p+Z*.064,X*1.888*r,Y*2.22*r,n=36),w,c,7)
    for j in range(1,16):
        t=pi*j/16
        star(light,p+X*1.676*cos(t)+Y*1.974*sin(t)+Z*.116,X*.036,Y*.067,LEMON)
    centre=Y*4.455+Z*.229
    stone.rod(centre-Z*.13,centre,.868,INK,n=36)
    band(stone,centre+Z*.013,X*.865,Y*.865,.038,GOLD,36)
    band(stone,centre+Z*.028,X*.73,Y*.73,.016,JADE,28)
    for s in [-1,1]:
        v=V((s*1.58,3.58,.104))
        stone.line([v,v+V((s*.112,.311,.173)),v+V((s*.11,.261,.317))],.033,BRASS,6)
        art.pendant(v+V((s*.11,-.29,.317)),.635,.56)
        for j in range(5):
            t=.27+.173*j
            q=p+X*1.859*s*cos(t)+Y*2.176*sin(t)+Z*.145
            stone.leaf(q,q+V((s*.285,.171,.016)),.091,JADE,Z)
            stone.leaf(q,q+V((s*.089,.198,.031)),.069,MINT,Z)
            if j%2==0:light.gem(q+Z*.051,.053,.078,APRICOT)
    # Two inlaid nameplates receive fitted text in Godot for any player name.
    for y,w,h in [(3.452,1.401,.65),(2.899,1.39,.493)]:
        for depth,extra,c in [(.323,.062,BRASS),(.352,.031,GOLD),(.388,0,INK)]:
            stone.box((0,y,depth),(w*2+extra,h+extra,.055),c)
        for s in [-1,1]:star(light,V((s*(w-.112),y,.429)),X*.046,Y*.1,LEMON)
    for i in range(4):
        z=.12+i*.326
        stone.box((0,.036,z),(2.831,.045,.33),OIL if i%2 else SEA)
        for s in [-1,1]:
            stone.box((s*1.388,.067,z),(.053,.026,.33),GOLD)
        star(light,V((0,.076,z)),X*.174,Z*.154,LEMON)
    art.export("garden_gate")


if __name__=="__main__":
    gate()
