"""Blender 5.3. A portable little greenhouse and a curved leaf for the walkers.
Coordinates are in Godot metres. Lid origin is the pin of the rear hinge.
"""
from pathlib import Path
import sys
from math import pi, sin, cos
from mathutils import Vector as V

sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).parent))
import build_museum as art
from build_museum import X,Y,Z,DEEP,OIL,SEA,JADE,GOLD,BRASS,LEMON,ROSE,ICE,MINT,IRIS


def case():
    art.begin()
    box=art.mesh("Case")
    lid=art.mesh("Lid")
    # Shallow tray, padded velvet lining, contrasting inner lip.
    box.box((0,.012,0),(.428,.024,.28),DEEP)
    box.box((0,.029,0),(.435,.012,.284),BRASS)
    box.box((0,.04,0),(.41,.018,.27),OIL)
    for s in [-1,1]:
        box.box((s*.205,.099,0),(.017,.144,.28),OIL)
        box.box((0,.099,s*.13),(.40,.144,.017),SEA)
        box.box((s*.209,.17,0),(.018,.012,.282),GOLD)
        box.box((0,.17,s*.134),(.43,.012,.015),GOLD)
        for side in [-1,1]:
            box.box((s*.194,.099,side*.139),(.03,.143,.009),BRASS)
            box.gem((s*.194,.096,side*.144),.009,.014,LEMON)
        box.rod((s*.166,.178,-.14),(s*.093,.178,-.14),.012,BRASS,n=8)
        for i in range(3):
            p=V((s*(.047+.042*i),.088,.14))
            box.leaf(p,p+X*s*.027+Y*.041,.013,MINT,Z)
            box.leaf(p,p+X*s*.021-Y*.024,.01,JADE,Z)
        for i in range(5):
            box.box((s*.214,.11,(i-2)*.04),(.003,.067,.012),DEEP)
    box.box((0,.118,.15),(.051,.067,.013),BRASS)
    box.gem((0,.119,.164),.017,.025,ICE)
    lid.box((0,.011,.14),(.436,.022,.29),DEEP)
    lid.box((0,.026,.14),(.419,.011,.27),SEA)
    for s in (-1,1):
        lid.box((s*.21,.018,.14),(.012,.022,.286),GOLD)
        lid.box((0,.018,.14+.136*s),(.411,.022,.014),GOLD)
    lid.box((0,-.01,.289),(.033,.052,.011),GOLD)
    for d in [-1,1]:
        # Clover inlay visible at rest and again when the case is open.
        p=V((0,.033 if d>0 else -.002,.14))
        for s in (-1,1):
            lid.leaf(p,p+X*.114*s+Z*.086,.048,IRIS,Y)
            lid.leaf(p,p+X*.095*s-Z*.059,.032,JADE,Y)
            lid.leaf(p+Y*d*.007,p+X*.087*s+Z*.061+Y*d*.007,.018,ICE,Y)
            lid.gem(p+X*s*.166,.013,.009,ROSE)
            for t in (-1,1):
                lid.gem(p+X*s*.142+Z*t*.046,.006,.007,GOLD)
        lid.rod(p-Z*.059+Y*d*.01,p+Z*.069+Y*d*.01,.012,GOLD,.006)
        lid.gem(p+Z*.071+Y*d*.01,.017,.014,LEMON)
    art.export("bug_case")


def leaf():
    art.begin()
    m=art.mesh("Leaf")
    def vein(i,s=0):
        a=i*pi/10.
        return V((s*.25*sin(a)**.74,.045*cos(a*2)+.045+.102*abs(s)*sin(a),.435*cos(a)))
    for s in (-1,1):
        for i in range(10):
            m.face([vein(i),vein(i+1),vein(i+1,s),vein(i,s)],(SEA,JADE)[(i+int(s>0))%2])
            m.rod(vein(i,s),vein(i+1,s),.009,MINT, n=4)
        for i in range(3,10,2):
            m.rod(vein(i)+Y*.01,vein(i-1,.87*s)+Y*.018,.008,LEMON,.003,n=4)
    m.line([vein(i)+Y*.01 for i in range(11)],.011,GOLD,5)
    m.rod(vein(10),vein(10)+V((0,.075,-.123)),.016,BRASS,.01)
    art.export("leaf_boat")


case()
leaf()
