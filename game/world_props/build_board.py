"""Rebuild with: blender --background --factory-startup --python build_board.py"""
from math import cos, sin, tau
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from prop import Prop

p = Prop()

wood, honey, oak = "80442D", "D78B48", "AB6036"
pine, jade, mint, brass = "124B4A", "238580", "58B3A2", "FFCA58"

# Twin booted posts, tongue-and-groove cork frame, and folded copper cap.
for side in (-1, 1):
    x = .803 * side
    p.box(x,.92,0, .119,1.84,.141, oak)
    p.box(x,.12,0, .16,.24,.175, pine)
    p.box(x,.25,0, .164,.04,.18, brass)
    p.box(x,1.24,0, .133,1.05,.15, honey)
    p.box(x,1.738,0, .16,.079,.189, wood)

p.box(0,1.212,0, 1.52,1.01,.084, wood)
p.box(0,1.16,0, 1.46,.585,.09, "B66E40")
p.box(0,.782,0, 1.57,.185,.142, pine)
p.box(0,.664,0, 1.784,.051,.2, honey)
p.box(0,.621,0, 1.675,.037,.16, wood)
p.box(0,1.718,0, 1.86,.095,.21, wood)
p.box(0,1.782,0, 1.88,.045,.29, brass)
p.shell([(x,1.805,z) for x,z in [(-.94,.15),(.94,.15),(.94,-.15),(-.94,-.15)]],
        [(x,1.896,z) for x,z in [(-.81,.032),(.81,.032),(.81,-.032),(-.81,-.032)]], jade)
p.box(0,1.899,0, 1.66,.042,.074, pine)
for x in (-.69,-.345,0,.345,.69):
    for side in (-1,1):
        p.face([(side*(x+dx),y,side*z) for dx,y,z in
                [(-.013,1.805,.152),(.013,1.805,.152),
                 (.013,1.896,.034),(-.013,1.896,.034)]],mint)

# Both sides carry real Willowbrook job badges, not text baked into the model.
def card(x, y, angle, paper, ink, icon, side):
    def cutout(coords, layer, color):
        def point(u, v):
            return (side*(x+u*cos(angle)-v*sin(angle)), y+u*sin(angle)+v*cos(angle),
                    side*(.047+layer*.002))
        p.face([point(*uv) for uv in coords], color)

    def rect(cx, cy, w, h, layer, color):
        cutout([(cx+i*w/2,cy+j*h/2) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],layer,color)

    def dot(cx,cy,r,layer,color):
        cutout([(cx+r*cos(i*tau/8),cy+r*sin(i*tau/8)) for i in range(8)],layer,color)

    rect(.012,-.014,.3,.39,0,wood)
    rect(0,0,.3,.39,1,paper)
    cutout([(.09,-.195),(.15,-.195),(.15,-.135)],2,"DCB889")
    rect(0,-.098,.19,.015,2,ink)
    rect(-.03,-.135,.13,.012,2,ink)
    dot(0,.154,.025,2,wood)
    dot(0,.163,.023,3,"ED4939")
    dot(-.005,.168,.01,4,"FFD997")
    if icon == "vet":
        dot(0,-.002,.05,2,ink)
        for a,b in [(-.086,.048),(-.032,.09),(.032,.09),(.086,.048)]:
            dot(a,b,.026,2,ink)
    elif icon == "garden":
        rect(0,.013,.017,.123,2,ink)
        cutout([(0,.015),(.012,.084),(.108,.123),(.09,.05)][::-1],3,ink)
        cutout([(0,-.008),(-.082,.01),(-.107,.082),(-.03,.061)][::-1],3,ink)
    elif icon == "stage":
        for a,b in [(-.049,-.016),(.052,.006)]:
            dot(a,b,.036,2,ink)
            rect(a+.025,b+.054,.021,.108,3,ink)
        cutout([(-.035,.057),(.087,.081),(.087,.12),(-.035,.097)],4,ink)
    elif icon == "delivery":
        rect(0,.03,.202,.15,2,ink)
        rect(0,.065,.037,.08,3,paper)
        rect(-.048,-.01,.055,.017,3,paper)

for side in (-1,1):
    card(-.527,1.153,.092,"FFF2D3","39588E","vet",side)
    card(-.176,1.173,-.048,"FFF3B1","247656","garden",side)
    card(.18,1.14,.049,"FFE0CD","C35339","delivery",side)
    card(.53,1.18,-.08,"D8F6F1","475589","stage",side)
    for x,y in [(-.687,.78),(.687,.78),(-.803,1.57),(.803,1.57)]:
        p.face([(side*(x+.039*cos(i*tau/4)),y+.039*sin(i*tau/4),side*.08)
                    for i in range(4)],brass)

p.save("HiringKiosk", HERE / "hiring-kiosk.glb", 1000)
