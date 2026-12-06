"""Reproduce the two Island charters and the Reef launch in Blender 5.
Run: blender -b --python build_island_boats.py
Local game axes: x across the beam, y up from keel, z forward toward bow.
"""
from collections import defaultdict
from math import cos, sin, pi
from pathlib import Path

import bpy
from mathutils import Vector

OUT=Path(__file__).resolve().parent
COLORS={
    "gelcoat":(.84,.85,.76),"offwhite":(.70,.78,.67),"rubber":(.045,.072,.086),"teak":(.48,.27,.124),
    "teak seam":(.26,.122,.053),"warm nonskid":(.57,.47,.32),"pale nonskid":(.61,.704,.653),
    "sea green":(.066,.44,.403),"deep teal":(.034,.217,.229),"cream canvas":(.91,.762,.458),
    "harbor navy":(.065,.176,.314),"sky blue":(.117,.398,.64),"spar red":(.75,.142,.094),
    "rescue orange":(.96,.423,.083),"dive yellow":(.984,.695,.162),"nav green":(.108,.59,.23),
    "glass blue":(.103,.286,.359),"glass light":(.21,.48,.54),"marine gray":(.228,.322,.367),
    "steel":(.464,.560,.571),"safety white":(.955,.923,.80),"pipe dark":(.092,.145,.16),
    "awning shade":(.50,.424,.322),"foam":(.79,.82,.70),
}


class Boat:
    def __init__(self, name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.name=name
        self.parts=defaultdict(lambda: [[],[],[]])
        self.materials={}
        for key,color in COLORS.items():
            mat=bpy.data.materials.new(key)
            mat.diffuse_color=(*color,1)
            shader=mat.node_tree.nodes.get("Principled BSDF")
            shader.inputs["Base Color"].default_value=(*color,1)
            shader.inputs["Roughness"].default_value=.47 if "glass" in key else .79
            self.materials[key]=mat

    def mesh(self,g,pts,faces,mat):
        v,f,c=self.parts[g]
        n=len(v)
        v.extend((x,-z,y) for x,y,z in pts)
        f.extend(tuple(n+i for i in face) for face in faces)
        c.extend(mat for _ in faces)

    def box(self,g,xyz,size,mat):
        x,y,z=xyz
        a,b,d=(n*.5 for n in size)
        self.mesh(g,[(x+i*a,y+j*b,z+k*d) for k in (-1,1) for j in (-1,1) for i in (-1,1)],
                  [(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)],mat)

    def pipe(self,g,a,b,r,mat,sides=6,r2=None,caps=True):
        a,b=Vector(a),Vector(b)
        d=(b-a).normalized()
        side=d.cross(Vector((1,0,0)))
        if side.length<.1: side=d.cross(Vector((0,1,0)))
        side=side.normalized()
        up=d.cross(side)
        pts=[p+(side*cos(i*2*pi/sides)+up*sin(i*2*pi/sides))*rad
             for p,rad in ((a,r),(b,r if r2 is None else r2)) for i in range(sides)]
        f=[(i,(i+1)%sides,(i+1)%sides+sides,i+sides) for i in range(sides)]
        if caps: f += [tuple(reversed(range(sides))),tuple(range(sides,sides*2))]
        self.mesh(g,pts,f,mat)

    def tube_ring(self,g,center,r,thick,mat,plane="xy",segments=12):
        x,y,z=center
        pts=[(x+r*cos(2*pi*i/segments),y+r*sin(2*pi*i/segments),z) if plane=="xy"
             else (x,y+r*sin(2*pi*i/segments),z+r*cos(2*pi*i/segments)) for i in range(segments)]
        for a,b in zip(pts,pts[1:]+pts[:1]):
            self.pipe(g,a,b,thick,mat,5,caps=False)

    def hull(self,beam,length,color,deck_color):
        # Each section is a shaped closed ring; the stern is square and bow is flared.
        spec=[(-.48,.77,.02),(-.37,.95,0),(-.15,1,0),(.17,.98,.008),(.34,.79,.065),(.46,.40,.18),(.495,.048,.30)]
        rings=[]
        for z,wide,rise in spec:
            w=beam*.5*wide
            z*=length
            rings.append([(0,.026+rise*.52,z),(-w*.70,.245+rise*.40,z),(-w*.915,.315+rise*.85,z),
                (-w,.452+rise,z),(-w,.525+rise,z),(-w*.91,.549+rise,z),(-w*.829,.442+rise,z),
                (w*.829,.442+rise,z),(w*.91,.549+rise,z),(w,.525+rise,z),(w,.452+rise,z),
                (w*.915,.315+rise*.85,z),(w*.70,.245+rise*.40,z)])
        materials=[color,color,color,"gelcoat","rubber","offwhite",deck_color,"offwhite","rubber","gelcoat",color,color,color]
        for j in range(len(rings)-1):
            for i,m in enumerate(materials):
                n=(i+1)%13
                pts=[rings[j][i],rings[j][n],rings[j+1][n],rings[j+1][i]]
                self.mesh("HullDeck",pts,[(0,1,2,3)],m)
        for ring,reverse in ((rings[0],False),(rings[-1],True)):
            self.mesh("HullDeck",ring,[tuple(reversed(range(13))) if reverse else tuple(range(13))],"gelcoat")
        # Foredeck locker and brass cleats remain within the hull footprint.
        self.box("DeckHardware",(0,.574+spec[4][2],length*.303),(beam*.38,.051,length*.13),deck_color)
        self.box("DeckHardware",(0,.610+spec[4][2],length*.303),(beam*.24,.021,.04),"marine gray")
        for x,z,y in [(-beam*.32,-length*.39,.56),(beam*.32,-length*.39,.56),(-beam*.20,length*.36,.645),(beam*.20,length*.36,.645)]:
            self.box("DeckHardware",(x,y,z),(.17,.046,.056),"steel")
        return length*.48

    def cabin(self,beam,zmid,length,tall,top):
        x=beam*.50
        lo,hi=zmid-length*.5,zmid+length*.5
        roof=tall+.51
        self.box("Pilothouse",(0,.693,zmid),(beam,.47,length),"gelcoat")
        # Tapered pilothouse frame and coach roof with dark filled window panes.
        for s in (-1,1):
            for z in (lo,hi):
                lower=(s*x,.80,z)
                upper=(s*(x-.07),roof-.02,z-.10 if z==hi else z+.018)
                self.pipe("Pilothouse",lower,upper,.045,"offwhite",4)
            points=[(s*x,.857,lo+.04),(s*x,.857,hi-.05),(s*(x-.065),roof-.10,hi-.145),(s*(x-.065),roof-.10,lo+.09)]
            self.mesh("Pilothouse",points,[(0,1,2,3)],"glass blue")
            self.pipe("Pilothouse",(s*x,.85,zmid),(s*(x-.065),roof-.06,zmid),.030,"gelcoat",4)
        fz=hi-.06
        for s in (-1,1):
            pts=[(s*.034,.84,fz),(s*(x-.044),.84,fz),(s*(x-.105),roof-.10,hi-.13),(s*.034,roof-.10,hi-.13)]
            self.mesh("Pilothouse",pts,[(0,1,2,3)],"glass light" if s==-1 else "glass blue")
        self.pipe("Pilothouse",(0,.84,fz),(0,roof-.04,hi-.11),.036,"offwhite",4)
        self.box("Pilothouse",(0,roof,zmid-.04),(beam+.17,.116,length+.20),top)
        self.box("Pilothouse",(0,roof+.063,zmid-.05),(beam+.04,.055,length+.07),"offwhite")
        for x in (-.22,.22):
            self.box("CabinDetails",(x,roof+.111,zmid+.14),(.19,.064,.132),"marine gray")
        for x,mat in ((-.37,"spar red"),(.37,"nav green")):
            self.box("CabinDetails",(x,roof+.063,zmid+.39),(.085,.078,.089),mat)
        return roof

    def console(self,z):
        self.box("Console",(0,.76,z),(.55,.62,.476),"gelcoat")
        self.box("Console",(0,1.101,z+.01),(.58,.08,.53),"marine gray")
        self.mesh("Console",[(-.27,1.15,z+.19),(.27,1.15,z+.19),(.22,1.43,z+.11),(-.22,1.43,z+.11)],[(0,1,2,3)],"glass light")
        self.pipe("Console",(-.27,1.15,z+.18),(-.22,1.44,z+.11),.034,"steel")
        self.pipe("Console",(.27,1.15,z+.18),(.22,1.44,z+.11),.034,"steel")
        self.tube_ring("Console",(0,1.092,z-.276),.105,.015,"rubber")
        self.box("Console",(0,.561,z-.57),(.69,.216,.376),"gelcoat")
        self.box("Console",(0,.704,z-.57),(.69,.082,.366),"warm nonskid")

    def bimini(self,z,length,width,roof,color):
        for s in (-1,1):
            for z2 in (z-length*.39,z+length*.39):
                self.pipe("ShadeFrame",(s*width*.465,.53,z2),(s*width*.43,roof-.07,z2+.043),.031,"steel")
            self.pipe("ShadeFrame",(s*width*.5,roof-.07,z-length*.5),(s*width*.5,roof-.07,z+length*.5),.026,"steel")
        for i in range(8):
            a=-width*.5+width*i/8
            b=-width*.5+width*(i+1)/8
            ay=roof-.071*(abs(a)/(width*.5))**2
            by=roof-.071*(abs(b)/(width*.5))**2
            self.mesh("SunCanvas",[(a,ay,z-length*.5),(a,ay,z+length*.5),(b,by,z+length*.5),(b,by,z-length*.5)],
                      [(0,1,2,3)],color if 1<i<6 else "cream canvas")
            for z2 in (z-length*.5,z+length*.5):
                self.mesh("SunCanvas",[(a,ay,z2),(b,by,z2),(b,by-.085,z2),(a,ay-.085,z2)],[(0,1,2,3)],color)
        return roof

    def rods(self,x,z,side):
        for j in range(3):
            pos=(x,.58,z+j*.24)
            self.pipe("CharterGear",pos,(x,.728,z+j*.24),.033,"steel")
            elbow=(x+side*.16,1.29,z+j*.24-.09)
            tip=(x+side*.35,1.92+(.05*j),z+j*.24-.275)
            self.pipe("CharterGear",pos,elbow,.026,"teak seam",5,r2=.018)
            self.pipe("CharterGear",elbow,tip,.018,"harbor navy",5,r2=.009)
            self.pipe("CharterGear",(x+side*.04,.83,z+j*.24),(x+side*.11,.83,z+j*.24),.039,"steel")
            self.pipe("CharterGear",tip,(tip[0],tip[1]-.125,tip[2]),.0075,"safety white",4)

    def cooler(self,x,z,w):
        self.box("CharterGear",(x,.578,z),(w,.261,.39),"offwhite")
        self.box("CharterGear",(x,.719,z),(w+.04,.068,.43),"sky blue")
        self.box("CharterGear",(x,.621,z-.2),(w*.23,.068,.035),"marine gray")

    def outboards(self,transom,num=1):
        for x in ((0,) if num==1 else (-.31,.31)):
            z=-transom-.10
            self.box("Outboards",(x,.637,z),(.25,.32,.276),"marine gray")
            self.box("Outboards",(x,.802,z+.003),(.245,.092,.277),"rubber")
            self.box("Outboards",(x,.668,z-.141),(.165,.036,.012),"spar red")
            self.pipe("Outboards",(x,.592,z),(x,.14,z-.055),.066,"rubber",6,r2=.050)
            self.box("Outboards",(x,.215,z-.066),(.248,.033,.14),"pipe dark")

    def bowrail(self,beam,length):
        for side in (-1,1):
            posts=[(side*beam*.38,.84,length*.24),(side*beam*.29,.92,length*.36),(side*beam*.09,1.028,length*.46),(0,1.09,length*.489)]
            for a,b in zip(posts,posts[1:]):
                self.pipe("Railings",a,b,.021,"steel",5)
            for p in posts[:-1]:
                self.pipe("Railings",(p[0],p[1]-.25,p[2]),p,.022,"steel",5)

    def fender(self,x,z):
        self.pipe("DeckHardware",(x,.332,z),(x,.620,z),.063,"sea green",8,r2=.061)
        self.pipe("DeckHardware",(x,.619,z),(x*.947,.674,z+.045),.013,"teak seam",5)

    def tank(self,x,z):
        y=.49
        for a,b,r1,r2,material in [
            (0,.055,.102,.112,"rubber"),(.055,.53,.112,.112,"dive yellow"),
            (.53,.614,.112,.068,"dive yellow"),(.614,.661,.068,.04,"marine gray"),
            (.661,.711,.041,.040,"steel"),(.242,.282,.114,.114,"rubber")]:
            self.pipe("DiveTanks",(x,y+a,z),(x,y+b,z),r1,material,9,r2=r2)
        self.pipe("DiveTanks",(x-.021,y+.700,z),(x+.088,y+.771,z),.022,"rubber",6)

    def dive_ladder(self,transom):
        z=-transom-.19
        for x in (-.32,.02):
            self.pipe("DiveLadder",(x,.784,z+.13),(x,.781,z-.07),.029,"steel")
            self.pipe("DiveLadder",(x,.781,z-.07),(x,.081,z-.29),.029,"steel")
        for i in range(4):
            u=i/4
            y=.15+.55*u
            at=z-.28+.19*u
            self.pipe("DiveLadder",(-.32,y,at),(.02,y,at),.025,"steel")
            self.pipe("DiveLadder",(-.23,y,at),(-.05,y,at),.027,"rubber")
        self.box("DiveLadder",(.25,.453,z+.014),(.69,.098,.40),"pale nonskid")

    def diver_flag(self,x,z,y):
        self.pipe("DiverDownFlag",(x,y-.21,z),(x,y+.62,z),.021,"steel")
        # Red flag, white diagonal. Low-poly folds keep it readable at loading-view distance.
        row=[(0,.00),(.19,.027),(.38,-.012),(.56,.038)]
        def p(u,h):
            j=min(2,int(u*3))
            a,b=row[j],row[j+1]
            w=u*3-j
            return (x+a[0]+(b[0]-a[0])*w,y+h,z+a[1]+(b[1]-a[1])*w)
        for i in range(9):
            a,b=i/9,(i+1)/9
            t=lambda u:.596-u*.285
            self.mesh("DiverDownFlag",[p(a,.605),p(b,.605),p(b,t(b)),p(a,t(a))],[(0,1,2,3)],"spar red")
            self.mesh("DiverDownFlag",[p(a,t(a)),p(b,t(b)),p(b,t(b)-.083),p(a,t(a)-.083)],[(0,1,2,3)],"safety white")
            self.mesh("DiverDownFlag",[p(a,t(a)-.083),p(b,t(b)-.083),p(b,.273),p(a,.273)],[(0,1,2,3)],"spar red")

    def export(self):
        for name,(verts,polys,colors) in self.parts.items():
            mesh=bpy.data.meshes.new(name)
            mesh.from_pydata(verts,[],polys)
            mesh.update()
            if mesh.validate(verbose=True):
                raise ValueError(f"{self.name}: invalid authored mesh {name}")
            obj=bpy.data.objects.new(name,mesh)
            bpy.context.collection.objects.link(obj)
            slots={}
            for key in dict.fromkeys(colors):
                slots[key]=len(mesh.materials)
                mesh.materials.append(self.materials[key])
            for poly,key in zip(mesh.polygons,colors):
                poly.material_index=slots[key]
        bpy.ops.export_scene.gltf(filepath=str(OUT/f"{self.name}.glb"),export_format="GLB")


def inshore():
    b=Boat("island-inshore-charter")
    aft=b.hull(1.86,3.82,"sea green","warm nonskid")
    b.console(.16)
    b.bimini(.04,1.68,1.58,1.79,"deep teal")
    b.rods(.63,-1.25,1)
    b.cooler(-.31,-1.03,.41)
    b.outboards(aft)
    b.bowrail(1.86,3.82)
    b.fender(-.938,-.45)
    b.fender(.917,.63)
    b.export()


def offshore():
    b=Boat("island-offshore-charter")
    aft=b.hull(2.38,4.86,"harbor navy","pale nonskid")
    roof=b.cabin(1.48,.34,1.45,1.28,"spar red")
    b.rods(-.88,-1.65,-1)
    b.rods(.85,-1.64,1)
    b.cooler(.41,-1.50,.52)
    b.cooler(-.39,-1.53,.45)
    b.outboards(aft,2)
    b.bowrail(2.38,4.86)
    b.fender(1.192,-.75)
    b.fender(-1.194,.87)
    b.pipe("CabinDetails",(.33,roof+.07,.46),(.37,roof+.57,.46),.021,"steel")
    b.box("CabinDetails",(0,roof+.147,.19),(.36,.10,.18),"gelcoat")
    b.export()


def reef():
    b=Boat("island-reef-dive-boat")
    aft=b.hull(2.76,5.81,"deep teal","pale nonskid")
    roof=b.cabin(1.63,.83,1.67,1.32,"rescue orange")
    b.bowrail(2.76,5.81)
    # Twin benches flank an open center aisle to the dedicated rear entry.
    for s in (-1,1):
        x=s*1.025
        for z in (-2.355,-1.39,-.35):
            b.pipe("TankRack",(x,.478,z),(x,1.08,z),.032,"steel")
        b.pipe("TankRack",(x,1.08,-2.355),(x,1.08,-.35),.043,"steel")
        b.pipe("TankRack",(x,.779,-2.355),(x,.779,-.35),.038,"steel")
        b.box("TankRack",(x,.670,-1.347),(.325,.085,2.00),"rescue orange")
        for z in (-2.16,-1.76,-1.36,-.96,-.56):
            b.tank(s*.832,z)
    b.dive_ladder(aft)
    b.diver_flag(-.655,.72,roof+.08)
    b.tube_ring("SafetyRing",(1.098,1.10,-.32),.23,.052,"rescue orange","yz",16)
    b.tube_ring("SafetyRing",(-1.104,1.04,-.45),.21,.047,"dive yellow","yz",12)
    b.box("DiveSafety",(.46,.645,1.87),(.46,.26,.59),"dive yellow")
    b.box("DiveSafety",(.46,.794,1.87),(.47,.065,.61),"gelcoat")
    b.box("DiveSafety",(.46,.704,1.566),(.14,.053,.029),"steel")
    b.fender(1.36,-.53)
    b.fender(-1.38,1.07)
    b.export()


inshore()
offshore()
reef()
