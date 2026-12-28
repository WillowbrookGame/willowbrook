"""Author Willowbrook's three original, paintable home exteriors (Blender 5).
Run: blender -b --python build_house_exteriors.py
Game axes: X across, Y up, +Z street frontage. Keep collision and plots in Godot.
"""
from collections import defaultdict
from math import cos, sin, pi
from pathlib import Path
import sys

import bpy
from mathutils import Vector

OUT=Path(__file__).resolve().parent
DOORS_ONLY="--" in sys.argv and "--interior-doors-only" in sys.argv[sys.argv.index("--")+1:]

COLORS={
    "House Siding":(.66,.68,.61),
    "bone fascia":(.81,.76,.60), "linen trim":(.925,.885,.735), "shadow trim":(.237,.255,.230),
    "cedar":(.41,.202,.092), "stair oak":(.415,.295,.169), "wood edge":(.287,.165,.086),
    "stone":(.398,.413,.379), "stone pale":(.508,.504,.431), "stone deep":(.311,.347,.343),
    "mortar":(.500,.466,.402), "bronze":(.72,.465,.158), "iron":(.140,.185,.188),
    "window glass":(.094,.254,.316), "window slate":(.060,.163,.205), "window glint":(.297,.561,.617),
    "pine door":(.147,.330,.244), "cottage door":(.147,.282,.466), "family door":(.39,.144,.103),
    "green shutters":(.136,.268,.240), "blue shutters":(.162,.277,.412), "black shutters":(.123,.176,.192),
    "pine roof":(.162,.229,.224), "pine ridge":(.184,.263,.254), "pine roof mid":(.184,.239,.234),
    "slate roof":(.147,.193,.280), "slate ridge":(.179,.243,.342), "slate roof mid":(.159,.207,.297),
    "cedar roof":(.222,.180,.156), "cedar ridge":(.284,.203,.157), "cedar roof mid":(.244,.193,.163),
    "red masonry":(.405,.223,.161), "warm brick":(.470,.259,.176),
}

class House:
    def __init__(self,name,w,h,d,roof,door,shutter):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.name, self.w, self.h, self.d=name,w,h,d
        self.roof_style,self.door_style,self.shutters=roof,door,shutter
        self.parts=defaultdict(lambda:[[],[],[]])
        self.mats={}
        for name,rgb in COLORS.items():
            mat=bpy.data.materials.new(name)
            mat.diffuse_color=(*rgb,1)
            mat.use_backface_culling=False
            shader=mat.node_tree.nodes.get("Principled BSDF")
            shader.inputs["Base Color"].default_value=(*rgb,1)
            shader.inputs["Roughness"].default_value=.89 if "window" not in name else .43
            self.mats[name]=mat

    def mesh(self,g,pts,faces,mat):
        vs, fs, ms=self.parts[g]
        n=len(vs)
        vs.extend((x,-z,y) for x,y,z in pts)
        fs.extend(tuple(n+i for i in face) for face in faces)
        ms.extend(mat for _ in faces)

    def box(self,g,xyz,size,mat):
        x,y,z=xyz
        a,b,c=(n*.5 for n in size)
        self.mesh(g,[(x+i*a,y+j*b,z+k*c) for k in (-1,1) for j in (-1,1) for i in (-1,1)],
                  [(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)],mat)

    def beam(self,g,a,b,w,mat,depth=None):
        a,b=Vector(a),Vector(b)
        d=(b-a).normalized()
        side=d.cross(Vector((0,1,0)))
        if side.length<.01: side=d.cross(Vector((0,0,1)))
        side=side.normalized()
        up=d.cross(side)
        w2=w*.5
        h2=(depth if depth is not None else w)*.5
        pts=[p+i*side*w2+j*up*h2 for p in (a,b) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
        self.mesh(g,pts,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],mat)

    def round(self,g,xyz,radius,height,mat,sides=8):
        x,y,z=xyz
        pts=[(x+radius*cos(2*pi*i/sides), y+j*height*.5, z+radius*sin(2*pi*i/sides))
             for j in (-1,1) for i in range(sides)]
        fs=[(i,(i+1)%sides,(i+1)%sides+sides,i+sides) for i in range(sides)]
        self.mesh(g,pts,fs+[tuple(range(sides)),tuple(reversed(range(sides,sides*2)))],mat)

    @staticmethod
    def coord(direction,fixed,u,y,depth=0.0):
        if direction=="front": return (u,y,fixed+depth)
        if direction=="back": return (u,y,fixed-depth)
        if direction=="right": return (fixed+depth,y,u)
        return (fixed-depth,y,u)

    def wallbox(self,g,direction,fixed,u,y,w,h,thick,mat,depth=0.0):
        xyz=self.coord(direction,fixed,u,y,depth)
        size=(w,h,thick) if direction in ("front","back") else (thick,h,w)
        self.box(g,xyz,size,mat)

    def siding(self,direction,fixed,lo,hi,base,top,openings=(),clap=.247):
        # Short sloped laps: repeated geometry remains one paint material.
        count=max(1,round((top-base)/clap))
        ylimits={base+i*(top-base)/count for i in range(count+1)}
        for x,y,w,h in openings:
            ylimits|={y-h*.5,y+h*.5}
        levels=sorted(y for y in ylimits if base-1e-4<=y<=top+1e-4)
        for ya,yb in zip(levels,levels[1:]):
            ym=(ya+yb)*.5
            strip=[(lo,hi)]
            for u,y,w,h in openings:
                if y-h*.5<ym<y+h*.5:
                    a,b=u-w*.5,u+w*.5
                    strip=[(left,right) for x0,x1 in strip for left,right in ((x0,min(x1,a)),(max(x0,b),x1)) if right-left>.005]
            for a,b in strip:
                pos=lambda u,y,depth:self.coord(direction,fixed,u,y,depth)
                p=[pos(a,ya,.055),pos(b,ya,.055),pos(b,yb,.015),pos(a,yb,.015),
                   pos(a,ya,.004),pos(b,ya,.004)]
                self.mesh("HousePaint",p,[(0,1,2,3),(4,5,1,0)],"House Siding")

    def gable_face(self,direction,fixed,center,width,plate,peak):
        # Siding on the triangular rake stays tintable.
        count=max(1,round((peak-plate)/.22))
        for i in range(count):
            lo=i/count
            hi=(i+1)/count
            yl=plate+(peak-plate)*lo
            yh=plate+(peak-plate)*hi
            a=width*.5*(1-lo)
            b=max(.002,width*.5*(1-hi))
            verts=[self.coord(direction,fixed,center-a,yl,.05),self.coord(direction,fixed,center+a,yl,.05),
                   self.coord(direction,fixed,center+b,yh,.015),self.coord(direction,fixed,center-b,yh,.015)]
            self.mesh("HousePaint",verts,[(0,1,2,3)],"House Siding")

    def windows(self,direction,fixed,params):
        for p in params:
            x,y,w,h,*other=p
            shutters=other[0] if other else False
            grid=other[1] if len(other)>1 else True
            box=lambda g,u,v,sx,sy,t,m,f=.056:self.wallbox(g,direction,fixed,u,v,sx,sy,t,m,f)
            box("Glazing",x,y,w*.99,h*.99,.056,"window slate",.022)
            box("Glazing",x,y,w-.165,h-.153,.017,"window glass",.058)
            if grid:
                box("Glazing",x,y,.044,h-.16,.024,"linen trim",.076)
                box("Glazing",x,y,w-.15,.046,.024,"linen trim",.076)
            if w>.55:
                # Thin cool highlight, no transparent draw cost.
                p=[self.coord(direction,fixed,x+u,y+v,.069) for u,v in [
                    (-w*.345,h*.33),(-w*.30,h*.33),(-w*.197,-h*.03),(-w*.233,-h*.03)]]
                self.mesh("Glazing",p,[(0,1,2,3)],"window glint")
            for s in (-1,1):
                box("FacadeTrim",x+s*w*.5,y,.092,h+.13,.106,"linen trim",.074)
            box("FacadeTrim",x,y+h*.5,w+.18,.11,.112,"linen trim",.071)
            box("FacadeTrim",x,y-h*.50,w+.25,.095,.166,"bone fascia",.077)
            if shutters:
                for s in (-1,1):
                    u=x+s*(w*.5+.26)
                    box("FixedShutters",u,y,.34,h,.084,self.shutters,.076)
                    for j in range(7):
                        box("FixedShutters",u,y-h*.39+j*h*.13,.29,.028,.022,"shadow trim",.129)
                    for dy in (-h*.36,h*.36):
                        box("FixedShutters",u,y+dy,.361,.051,.036,self.shutters,.141)

    def entrance(self,z,width=1.04,top=2.58):
        if DOORS_ONLY:
            # Export only the same door and frame. Porch lights stay outside.
            self.parts.clear()
            z=0
        base=.29
        h=top-base
        box=lambda g,u,y,w,h,t,m,depth=.085:self.wallbox(g,"front",z,u,y,w,h,t,m,depth)
        box("FrontDoor",0,base+h*.5,width,h,.116,self.door_style,.066)
        for s in (-1,1):
            box("FacadeTrim",s*(width*.5+.07),base+h*.5,.136,h+.12,.192,"linen trim",.065)
        box("FacadeTrim",0,top+.025,width+.29,.15,.189,"linen trim",.080)
        box("FacadeTrim",0,base+.012,width+.07,.075,.203,"bone fascia",.12)
        # Keep the moving leaf together. The other windows and the two
        # porch lanterns stay in the fixed Glazing and DoorHardware meshes.
        glass = "Glazing" if DOORS_ONLY else "FrontDoor"
        knob = "DoorHardware" if DOORS_ONLY else "FrontDoor"
        for x in (-width*.23,width*.23):
            box("FrontDoor",x,.755,width*.36,.66,.024,"shadow trim",.139)
            box("FrontDoor",x,.765,width*.30,.60,.025,self.door_style,.157)
            box(glass,x,1.81,width*.352,.719,.025,"window slate",.141)
            box(glass,x,1.811,width*.277,.604,.02,"window glass",.157)
            box(glass,x,1.83,width*.30,.038,.02,"linen trim",.176)
        box(knob,width*.305,1.23,.108,.21,.028,"iron",.155)
        self.round(knob,(width*.305,1.256,z+.187),.048,.042,"bronze",8)
        box(knob,width*.305,1.246,.077,.047,.079,"bronze",.213)
        if DOORS_ONLY: return True
        for s in (-1,1):
            x=s*(width*.5+.38)
            box("DoorHardware",x,1.784,.11,.19,.131,"iron",.094)
            box("DoorHardware",x,1.831,.11,.092,.11,"bronze",.183)
            box("DoorHardware",x,1.882,.15,.057,.14,"iron",.188)

    def foundation(self,xlo,xhi,zlo,zhi):
        self.box("Foundation",((xlo+xhi)*.5,.193,(zlo+zhi)*.5),(xhi-xlo+.02,.386,zhi-zlo+.02),"stone deep")
        # Staggered ashlar accents, subtle enough at normal walking distance.
        for direction,fixed,lo,hi in [("front",zhi,xlo,xhi),("back",zlo,xlo,xhi),("left",xlo,zlo,zhi),("right",xhi,zlo,zhi)]:
            cells=max(2,round((hi-lo)/.65))
            for j in range(2):
                step=(hi-lo)/cells
                for i in range(cells+1):
                    a=max(lo,lo+(i-j*.48)*step+.012)
                    b=min(hi,lo+(i+1-j*.48)*step-.012)
                    if b-a>.05:
                        tone=("stone","stone pale","stone deep","stone")[(i*3+j*2)%4]
                        self.wallbox("Foundation",direction,fixed,(a+b)*.5,.103+j*.19,b-a,.169,.039,tone,.019)

    def story(self,bl,wins,height,bottom=.36):
        xlo,xhi,zlo,zhi=bl
        for side,fixed,lo,hi in [("front",zhi,xlo,xhi),("back",zlo,xlo,xhi),("right",xhi,zlo,zhi),("left",xlo,zlo,zhi)]:
            data=wins.get(side,[])
            openings=[p[:4] for p in data]
            if side=="front" and bottom<.4: openings.append((0,1.35,1.09,2.16))
            self.siding(side,fixed,lo,hi,bottom,height,openings)
            self.windows(side,fixed,data)
        for x in (xlo,xhi):
            for z in (zlo,zhi):
                self.box("FacadeTrim",(x,(height+bottom)*.5,z),(.153,height-bottom,.153),"bone fascia")

    def roof(self,axis,center,span,length,plate,peak,bands=8,color=None):
        # Front gables run along z; side-gables run along x. Tile courses run
        # perpendicular to the slope, with enough variation to read at tablet distance.
        roof=color or self.roof_style
        near,far=length
        def pos(u,y,v):
            if axis=="z": return (center+u,y,v)
            return (v,y,center+u)
        for side in (-1,1):
            # One continuous solid underlay closes the tiny sculpted tile-lap seams.
            end=side*(span*.5-.012)
            pts=[pos(0,peak-.046,near+.013),pos(end,plate-.046,near+.013),
                 pos(end,plate-.046,far-.013),pos(0,peak-.046,far-.013)]
            self.mesh("Roof",pts,[(0,1,2,3)],f"{roof} roof")
            for i in range(bands):
                a=i/bands
                b=(i+1)/bands
                # Stepped taper adds a tiny cut line between courses.
                u1=side*span*.5*a
                u2=side*span*.5*b
                y1=peak+(plate-peak)*a-.016
                y2=peak+(plate-peak)*b
                for j in range(5):
                    c=near+(far-near)*j/5
                    d=near+(far-near)*(j+1)/5
                    pts=[pos(u1,y1,c),pos(u2,y2,c),pos(u2,y2,d),pos(u1,y1,d)]
                    m=f"{roof} roof mid" if (i*5+j*3+side)%7 in (2,5) else f"{roof} roof"
                    self.mesh("Roof",pts,[(0,1,2,3)],m)
            y=plate+.025
            self.beam("RoofFixedTrim",pos(side*(span*.5-.065),y,near+.048),pos(side*(span*.5-.065),y,far-.048),.095,"bone fascia")
            for ending in (near+.052,far-.052):
                self.beam("RoofFixedTrim",pos(side*(span*.5-.066),plate+.015,ending),pos(0,peak-.057,ending),.107,"linen trim")
        self.beam("Roof",pos(0,peak-.045,near+.075),pos(0,peak-.045,far-.075),.09,f"{roof} ridge")
        for side in (-1,1):
            self.beam("RoofFixedTrim",pos(side*(span*.5-.035),plate-.061,near+.03),
                      pos(side*(span*.5-.035),plate-.061,far-.03),.062,"shadow trim")

    def porch(self,z,w,ledge,roof_y=None,rail=False):
        # The small stoop ends within the house footprint; no driveways or poles in the approach.
        y=.22
        self.box("DoorStoop",(0,y*.5,(z+.019+ledge)*.5),(w,y,ledge-z-.019),"stone pale")
        self.box("DoorStoop",(0,y-.019,ledge-.073),(w+.09,.053,.178),"bone fascia")
        if roof_y is not None:
            for s in (-1,1):
                px=s*(w*.5-.16)
                pz=ledge-.14
                self.box("PorchFixedTrim",(px,(roof_y+y)*.5,pz),(.166,roof_y-y,.17),"linen trim")
                for yy in (y+.15,roof_y-.19):
                    self.box("PorchFixedTrim",(px,yy,pz),(.218,.114,.216),"stone pale" if yy<1 else "bone fascia")
                if rail:
                    self.beam("PorchFixedTrim",(px,1.07,z+.118),(px,1.07,pz-.06),.05,"bone fascia")

    def canopy(self,z,w,ledge,roof_y,peak=None):
        x=w*.53
        if peak is None:
            for z0,y0,z1,y1 in [(z-.10,roof_y+.36,ledge,roof_y)]:
                self.mesh("Roof",[(-x,y0,z0),(x,y0,z0),(x,y1,z1),(-x,y1,z1)],[(0,1,2,3)],f"{self.roof_style} roof")
            self.beam("RoofFixedTrim",(-x+.05,roof_y-.01,ledge-.04),(x-.05,roof_y-.01,ledge-.04),.076,"bone fascia")
        else:
            self.roof("z",0,w*1.10,(z-.22,ledge),roof_y,peak,4)

    def chimney(self,x,z,base,top,w=.62):
        self.box("Chimney",(x,(base+top-.12)*.5,z),(w,top-.12-base,w),"mortar")
        count=round((top-.12-base)/.17)
        for i in range(count):
            y=base+(i+.5)*(top-.12-base)/count
            h=(top-.12-base)/count-.014
            for axis in ("x","z"):
                for s in (-1,1):
                    for j in range(2):
                        a=(-.25 if (i+j)%2 else .25)*w
                        size=(w*.474,h,.033) if axis=="z" else (.033,h,w*.474)
                        point=(x+a,y,z+s*w*.5) if axis=="z" else (x+s*w*.5,y,z+a)
                        self.box("Chimney",point,size,"warm brick" if (i+j+s)%3 else "red masonry")
        self.box("Chimney",(x,top-.077,z),(w+.124,.154,w+.124),"stone deep")

    def export(self,prefix="house"):
        for name,(verts,faces,colors) in self.parts.items():
            datablock=bpy.data.meshes.new(name)
            datablock.from_pydata(verts,[],faces)
            datablock.update()
            if datablock.validate(verbose=True):
                raise RuntimeError(f"{self.name}: mesh failed validation: {name}")
            obj=bpy.data.objects.new(name,datablock)
            bpy.context.collection.objects.link(obj)
            slots={}
            for material in dict.fromkeys(colors):
                slots[material]=len(datablock.materials)
                datablock.materials.append(self.mats[material])
            for poly,mat in zip(datablock.polygons,colors):
                poly.material_index=slots[mat]
        bpy.ops.export_scene.gltf(filepath=str(OUT/f"{prefix}-{self.name}.glb"),export_format="GLB")


def starter():
    house=House("starter",7,6,7,"pine","pine door","green shutters")
    x,z=3.06,2.73
    shell=(-x,x,-z,z)
    house.foundation(*shell)
    house.story(shell,{
        "front":[(-1.77,1.67,1.11,1.29,True),(1.77,1.67,1.11,1.29,True)],
        "back":[(-1.65,1.62,1.25,1.24),(1.65,1.62,1.25,1.24)],
        "left":[(-.95,1.74,1.07,1.16),(.94,1.74,.87,1.16)],
        "right":[(-.88,1.69,1.22,1.18),(.91,1.69,1.12,1.18)],
    },3.27)
    for d,v in [("front",z),("back",-z)]:
        house.gable_face(d,v,0,x*2,3.27,5.62)
    house.windows("front",z,[(0,4.32,.68,.78,False)])
    if house.entrance(z):
        house.export("entry-door")
        return
    house.roof("z",0,7,(-3.50,3.50),3.30,6.00)
    house.porch(z,1.64,3.36)
    # Exposed A-frame portico above the centered door.
    house.canopy(z,1.74,3.434,2.73,3.23)
    for s in (-1,1):
        house.beam("PorchFixedTrim",(s*.71,2.35,z+.100),(s*.80,2.74,3.29),.067,"cedar")
    house.export()


def cottage():
    house=House("cottage",9,7,8,"slate","cottage door","blue shutters")
    x,z=4.045,3.23
    shell=(-x,x,-z,z)
    house.foundation(*shell)
    house.story(shell,{
        "front":[(-2.42,1.75,1.31,1.47,True),(2.32,1.74,1.64,1.43,False)],
        "back":[(-2.08,1.72,1.39,1.31),(2.10,1.71,1.32,1.28)],
        "left":[(-1.67,1.71,1.19,1.29),(.78,1.71,1.11,1.29)],
        "right":[(-1.61,1.80,1.38,1.36),(.91,1.8,1.38,1.36)],
    },3.62)
    for d,v in [("left",-x),("right",x)]:
        house.gable_face(d,v,0,z*2,3.62,6.18)
        house.windows(d,v,[(.10,4.75,.68,.69,False)])
    house.roof("x",0,8,(-4.50,4.50),3.64,6.52)
    # Roomier cottage is easy to spot: broad reverse gable, a high dormer window,
    # longer portico and stone chimney.
    mid=-1.49
    house.gable_face("front",z-.10,mid,3.26,3.57,5.61)
    house.roof("z",mid,3.55,(.22,3.92),3.63,5.87)
    house.windows("front",z-.055,[(mid,4.51,1.10,.86,False)])
    if house.entrance(z,1.11):
        house.export("entry-door")
        return
    house.porch(z,2.53,3.86,2.75,True)
    house.canopy(z,2.62,3.96,2.73)
    house.chimney(2.61,-1.42,3.80,7.00,.66)
    house.export()


def family():
    house=House("family",11,8,10,"cedar","family door","black shutters")
    x,z=5.05,4.23
    shell=(-x,x,-z,z)
    house.foundation(*shell)
    house.story(shell,{
        "front":[(-3.36,1.72,1.41,1.48,True),(-1.66,1.72,.80,1.29),(1.75,1.72,1.14,1.42),(3.55,1.72,1.53,1.52,True)],
        "back":[(-3.15,1.69,1.61,1.31),(0,1.69,1.32,1.31),(3.15,1.69,1.61,1.31)],
        "left":[(-2.58,1.69,1.48,1.32),(1.37,1.68,1.49,1.28)],
        "right":[(-2.48,1.79,1.36,1.48),(1.33,1.7,1.43,1.26)],
    },3.05)
    house.story(shell,{
        "front":[(-3.34,4.20,1.37,1.44,True),(0,4.28,1.61,1.50,False),(3.34,4.20,1.37,1.44,True)],
        "back":[(-3.18,4.22,1.38,1.37),(0,4.22,1.25,1.37),(3.18,4.22,1.38,1.37)],
        "left":[(-2.53,4.24,1.23,1.34),(1.31,4.24,1.23,1.34)],
        "right":[(-2.43,4.28,1.34,1.40),(1.45,4.28,1.34,1.4)],
    },5.52,3.05)
    for direction,fixed,lo,hi in [("front",z,-x,x),("back",-z,-x,x),("left",-x,-z,z),("right",x,-z,z)]:
        house.wallbox("FacadeTrim",direction,fixed,(lo+hi)*.5,3.053,hi-lo,.14,.112,"bone fascia",.063)
    for d,v in [("left",-x),("right",x)]:
        house.gable_face(d,v,0,z*2,5.52,7.59)
        house.windows(d,v,[(0,6.25,.70,.71,False)])
    house.roof("x",0,10,(-5.50,5.50),5.54,7.88)
    # A center cross-gable with a small attic window, plus a wide straight
    # verandah and thick fixed columns below it.
    house.gable_face("front",z,0,4.08,5.35,7.19)
    house.roof("z",0,4.38,(2.16,4.86),5.53,7.29)
    house.windows("front",z,[(0,6.18,.73,.77,False)])
    if house.entrance(z,1.12,2.56):
        house.export("entry-door")
        return
    house.porch(z,6.10,4.88,2.76,True)
    house.canopy(z,6.24,4.965,2.75)
    for s in (-1,1):
        px=s*1.19
        house.box("PorchFixedTrim",(px,1.475,4.767),(.145,2.51,.144),"linen trim")
        house.box("PorchFixedTrim",(px,.348,4.767),(.217,.133,.222),"stone pale")
        for xcol in [1.50,1.78,2.06,2.34,2.62,2.84]:
            house.box("PorchFixedTrim",(s*xcol,.606,4.75),(.037,.543,.037),"linen trim")
        house.beam("PorchFixedTrim",(s*1.20,.886,4.75),(s*2.89,.886,4.75),.07,"bone fascia")
    house.chimney(3.54,-2.02,5.47,8.00,.82)
    house.export()


starter()
cottage()
family()
