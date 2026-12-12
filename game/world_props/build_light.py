"""Blender source for Gannet Point. All geometry shares one surface."""
from math import cos, sin, tau
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from prop import Prop

p = Prop()

from random import Random

rng = Random(1243)
cream, fog, poppy, ink, gold = "FFF3CF", "B4CECD", "DD4A3D", "254860", "FFCA4B"
rock = ["647985", "70848F", "778A95", "8C9AA0", "91A0AC"]
grass = ["78A56A", "96B964", "85AD5D"]
# Irregular granite headland. The pale undercut gives a small surf line even at pier distance.
def crag(x,z,w,d,h,land=False):
    n = rng.randrange(6,10)
    a = rng.random()
    rim = [(w*cos(i*tau/n+a)*rng.uniform(.83,1.12),
            -d*sin(i*tau/n+a)*rng.uniform(.81,1.14)) for i in range(n)]
    def ring(y, scale, dx=0, dz=0):
        return [(x+u*scale+dx,y,z+v*scale+dz) for u,v in rim]
    p.face(ring(.05,1.11),"B8E6D9")
    bed = ring(-.45,1.04)
    seam = [(cx,rng.uniform(.17,.28)*h,cz) for cx,_,cz in ring(0,1.0)]
    brow = [(cx,rng.uniform(.74,.92)*h,cz) for cx,_,cz in ring(0,.8,w*.06)]
    cap = ring(h,.63 if land else .32,w*.05,d*.1)
    for i in range(n):
        p.face([bed[i-1],bed[i],seam[i],seam[i-1]], "49677A")
        p.face([seam[i-1],seam[i],brow[i]], rng.choice(rock))
        p.face([seam[i-1],brow[i],brow[i-1]], rng.choice(rock))
        p.face([brow[i-1],brow[i],cap[i],cap[i-1]], rng.choice(grass if land else rock))
    p.face(cap,rng.choice(grass if land else rock))


crag(-2,0,15,8,4.65,True)
crag(8,-1,9,7,3.42,True)
crag(-14,-2,6.8,5,3.6,True)
for x,z,w,h in [(-29,1,1.75,1.05),(-25,-1,3.2,2.25),(-20,1,2.35,1.41),(-16,3,4.1,2.5),
                (-11,5,3.3,2.9),(-8,7,2.03,1.3),(-4,5,3.52,2.8),(-1,7,2,1.2),(3,6,4,2.4),
                (8,5,2.4,1.62),(12,4,3.33,2.4),(16,1,3,1.71),(20,2,1.4,.8),(27,-3,3,1.62)]:
    crag(x,z,w,w*.82,h)


def spruce(x,y,z,h):
    p.taper(x,y-.8,z,h*.044,h*.029,h*.57,"5C5448",5)
    for rel,r,color in [(.16,.236,"275963"),(.37,.19,"317462"),(.57,.142,"529364")]:
        p.taper(x,y+h*rel,z,h*r,h*.006,h*.46,color,7,1,x)


for coords in [(-16,3.3,-2,3.9),(-13.8,3.5,-3,5.3),(-11.7,3.24,-.6,3.7),
               (-9,4.35,-1.7,4.48),(2,4.6,-1.9,4.2),(11.2,3.3,-2.4,5.24),
               (13.3,2.97,-1,3.51),(14.8,2.62,-2.8,2.92)]:
    spruce(*coords)

# Lighthouse with a keeper's gallery, glazed lantern and copper weather vane.
X = -3.8
def course(y,h,r1,r2,color,n=12):
    p.taper(X,y,0,r1,r2,h,color,n,1,tau/(2*n))


course(4,1.16,3.1,2.95,ink)
course(5.16,3.9,2.7,2.35,cream)
course(9.06,3.22,2.35,2.06,poppy)
course(12.28,4.05,2.06,1.70,cream)
for y,r in [(6.04,2.55),(10.65,2.18),(14.29,1.88)]:
    p.box(X,y,r*.96,.72,1.25,.21,ink)
    p.box(X,y,r*.96+.125,.42,.91,.08,gold)
    p.box(X,y-.67,r*.96+.03,.93,.14,.32,fog)
course(16.33,.74,1.73,2.60,ink)
course(17.07,.19,2.7,2.7,poppy)
course(17.26,.5,1.66,1.66,ink)
course(17.76,2.16,1.53,1.53,"FFE878",8)
# Open rail, not a solid disk through the lantern.
for i in range(12):
    a,b = i*tau/12+tau/24,(i+1)*tau/12+tau/24
    p.box(X+2.5*cos(a),17.73,-2.5*sin(a),.11,1.01,.11,ink)
    p.face([(X+2.5*cos(t),y,-2.5*sin(t)) for t,y in
            [(a,18.13),(b,18.13),(b,18.25),(a,18.25)]],ink)
for i in range(8):
    a=i*tau/8+tau/16
    p.box(X+1.52*cos(a),18.83,-1.52*sin(a),.18,2.36,.18,ink)
course(19.88,.23,1.98,1.98,ink)
course(20.11,1.63,2.11,.24,poppy)
course(21.74,.36,.29,.29,gold,8)
course(22.1,1.74,.076,.06,ink,6)
p.face([(X,22.72,0),(X+2.36,23.1,0),(X,23.72,0)],poppy)

# Modest gabled keeper's house. Red roof echoes the tower stripe.
p.box(6,4.46,-.37,6.22,3.08,3.69,cream)
p.box(6,3.38,-.37,6.47,.7,4,ink)
p.shell([(x,y,-2.46) for x,y in [(2.22,5.82),(9.78,5.82),(6,8.26)]],
        [(x,y,1.72) for x,y in [(2.22,5.82),(9.78,5.82),(6,8.26)]],poppy)
p.box(7.8,7.37,-.86,.76,2.46,.81,ink)
p.box(7.8,8.61,-.86,.98,.28,1.03,poppy)
for x in [4.39,7.65]:
    p.box(x,4.95,1.5,.91,1.27,.14,ink)
    p.box(x,4.95,1.59,.66,.91,.06,"F9CF67")
p.box(6,4.55,1.49,1.08,2.08,.22,"28615D")
p.save("GannetPoint", HERE / "gannet-point.glb", 3000)
