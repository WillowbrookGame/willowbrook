"""Original Willowbrook companions. Build with Blender 5.3 (see ../README.md)."""
from math import acos, atan2, cos, hypot, pi, sin, tau
from pathlib import Path
import sys

import bpy
from mathutils import Euler, Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE.parents[1] / "avatars/trail/source"))
from build_walker import Part, COLORS, make_material, export

# Share the walkers' lofts, graphic faces and nearest-filtered 64-swatch palette.
COLORS.update(ink="322637", coal="43384a", slate="7582a0", mist="a3b5c9",
              snow="fffcf1", blush="ff9a8a", pink="ffadad", rose="ea6972",
              apricot="ffb65b", fur="ed8241", russet="bd5024", mane="9e3c25",
              bark="723b2e", hazel="b8754d", caramel="de9559", wheat="ffd58b",
              butter="ffdf66", mint="61ceb3", grass="9fce43", lime="d1ed69",
              lagoon="168c92", sea="26b7be", sky="74dafa", cherry="dc4043",
              plum="81415f", dusk="53668a", mango="ff9f19", cloud="ceeefa")
assert len(COLORS) <= 64

# Coat, ear/markings, muzzle, socks, neckwear.
COATS = {
    "dog": ("caramel", "bark", "snow", "snow", "sea"),
    "cat": ("apricot", "russet", "snow", "snow", "pine"),
    "fox": ("fur", "bark", "snow", "bark", "lagoon"),
    "bunny": ("linen", "pink", "snow", "snow", "rose"),
    "tiger": ("fur", "ink", "snow", "snow", "lagoon"),
    "lion": ("apricot", "mane", "ivory", "wheat", "sea"),
    "polar": ("snow", "mist", "linen", "snow", "tomato"),
    "panda": ("snow", "coal", "snow", "coal", "leaf"),
    "koala": ("mist", "slate", "snow", "slate", "tomato"),
    "monkey": ("hazel", "bark", "ivory", "sand", "cherry"),
    "beaver": ("hazel", "bark", "sand", "bark", "blue"),
    "cow": ("snow", "coal", "pink", "coal", "cherry"),
    "giraffe": ("apricot", "hazel", "wheat", "bark", "lagoon"),
    "deer": ("caramel", "bark", "linen", "bark", "cherry"),
    "pig": ("pink", "rose", "rose", "plum", "sea"),
    "hog": ("hazel", "bark", "sand", "bark", "leaf"),
    "elephant": ("mist", "dusk", "mist", "cloud", "cherry"),
}
BIRDS = ("parrot", "penguin", "chick")
KINDS = [*COATS, *BIRDS, "bee", "crab", "caterpillar"]
SIDES = ((-1, "left"), (1, "right"))


class Pet(Part):
    """Millimetres, Z up, facing -Y. Bone origins use the same model coordinates."""
    def __init__(self, kind):
        super().__init__(kind, "body")
        self.kind = kind
        self.joints = {}
        self.legs = []
        self.bone("body", (0, 0, 300), None)

    def bone(self, name, at, parent="body"):
        self.joints[name] = (Vector(at) * .001, parent)
        self.joint = name

    def ball(self, at, size, color, n=10, tilt=0, p=.83):
        x, y, z = at
        w, d, h = size
        self.rings([(z+i*h, f*w, f*d, x+i*h*tilt, y) for i, f in
                    [(-.98,.32),(-.7,.78),(0,1),(.7,.78),(.98,.32)]], color, n, p)

    def stem(self, a, b, w, color, end=None, n=7):
        a, b = Vector(a), Vector(b)
        rot = (b-a).to_track_quat("Z", "Y")
        end = end if end is not None else w
        self.rings([(0,w,w), ((b-a).length,end,end)], color, n,
                   transform=lambda x,y,z: a + rot @ Vector((x,y,z)))

    def marking(self, surface, s, y, z, width, height, color):
        # Project the patch onto the faceted flank, including the centre ridge.
        self.joint = "body"
        def point(i, radius):
            a = s*i*tau/10
            at = (.4*s, (y+radius*width*cos(a))*.001, (z+radius*height*sin(a))*.001)
            hit = surface.ray_cast(at,(-s,0,0))[0]
            return hit*1000 + Vector((s*5,0,0))
        self.loft([[point(i,r) for i in range(10)] for r in (1,.70,.40,.16)],
                  color, caps=(False,True))

    def eyes(self, y, z, apart, size=22, cheeks=True, slope=.16, patch=False):
        self.bone("blink", (0,y,z), "head")
        for s, _ in SIDES:
            x = s*apart
            depth = y+13 if patch and s==1 else y
            self.rings([(-12,size,size*1.39),(0,size,size*1.39),(19,size*.88,size*1.23)],
                       "eye",14,transform=lambda a,b,c: (x+a,depth+c+s*slope*a,z-b))
            self.spot((x-size*.23,depth-14,z+size*.53),size*.34,size*.37,"light",9,s*slope)
            self.spot((x+size*.39,depth-14,z-size*.45),size*.15,size*.15,"ivory",6,s*slope)
        self.joint = "head"
        if cheeks:
            for s, _ in SIDES:
                self.oval((s*(apart+26),y+14,z-39),(21,9,11),"blush")

    def smile(self, y, z, w=21):
        self.panel([(-w,z+5),(-6,z),(6,z),(w,z+5),(w-3,z-3),
                    (6,z-8),(-6,z-8),(3-w,z-3)], y, 7, "smile")

    def scarf(self, y, z, width, color):
        self.rings([(z-29,width*.95,126,0,y),(z-15,width+3,146,0,y),
                    (z+25,width,142,0,y),(z+30,width-8,132,0,y)],color,12)
        self.panel([(-74,z-5),(0,z-81),(74,z-5)],y-144,45,color)
        self.oval((0,y-151,z-32),(22,8,22),"amber",10)
        self.oval((0,y-157,z-30),(18,6,18),"gold",10)

    def leg(self, side, pair, x, y, z, w, coat, paw, hoof=False):
        name = pair + "-" + side
        knee, ankle = "knee-" + name, "paw-" + name
        h = 42 if hoof else 37
        mid = (z+h)*.5
        self.legs.append((name, (z-h)*.0005))
        self.bone(name,(x,y,z))
        self.bone(knee,(x,y,mid),name)
        self.bone(ankle,(x,y,h),knee)
        mix = {knee:.5, name:.5}
        self.rings([(h*.6,w*.78,w*.77,x,y), (mid-30,w*.77,w*.82,x,y),
                    (mid,w*.85,w*.88,x,y), (mid+34,w,w,x,y),
                    (z,w*1.14,w*1.18,x,y), (z+w,w*.72,w*.9,x,y)],
                   coat, 8, .83, [knee,knee,mix,name,name,name])
        toe = w*(1.04 if hoof else 1.22)
        self.rings([(0,w*.82,toe*.88,x,y-13),(10,w*.96,toe,x,y-13),
                    (h,w,toe,x,y-14),(h+22,w*.79,w*.81,x,y-3)],
                   paw, 9, .74)

    def build_rig(self):
        data = bpy.data.armatures.new("Companion")
        arm = bpy.data.objects.new("Companion", data)
        bpy.context.collection.objects.link(arm)
        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.mode_set(mode="EDIT")
        for name, (at, parent) in self.joints.items():
            bone = data.edit_bones.new(name)
            bone.head, bone.tail = at, at + Vector((0,.04,0))
            if parent:
                bone.parent = data.edit_bones[parent]
        bpy.ops.object.mode_set(mode="OBJECT")
        return arm


def ears(p, y, z, coat, mark):
    k = p.kind
    for s, side in SIDES:
        p.bone("ear-"+side, (s*123,y,z+87), "head")
        if k == "bunny":
            p.ball((s*112,y,z+206),(54,45,155),coat,10,s*.23)
            p.ball((s*114,y-34,z+211),(31,16,118),"pink",8,s*.23)
        elif k == "dog":
            p.rings([(z-72,29,44,s*220,y-15),(z-45,53,74,s*222,y-17),
                     (z+75,57,81,s*202,y),(z+135,53,65,s*168,y),
                     (z+148,31,46,s*147,y)],mark,9)
        elif k in ("fox","cat","pig","hog"):
            h = 246 if k=="fox" else 213
            p.rings([(z+57,89,66,s*110,y),(z+125,72,51,s*125,y),
                     (z+h-29,31,26,s*151,y+4),(z+h,10,12,s*162,y+6)],
                    [coat,coat,mark if k=="fox" else coat],8)
            p.panel([(s*75,z+110),(s*156,z+h-26),(s*166,z+106)],y-49,45,
                    "pink" if k!="hog" else "bark")
        elif k == "elephant":
            p.ball((s*210,y+23,z+4),(107,68,149),coat)
            p.ball((s*223,y-32,z+3),(74,21,110),"pink")
        elif k in ("deer","cow","giraffe"):
            p.ball((s*195,y,z+97),(61,51,62),mark if k=="cow" else coat,8,s*.81)
            p.oval((s*205,y-44,z+101),(37,13,31),"pink",8,s*.92)
            p.joint = "head"
            x = s*94
            if k=="deer":
                p.stem((x,y,z+129),(s*119,y,z+249),21,"bark",14)
                p.stem((s*103,y,z+191),(s*166,y,z+222),17,"bark",11)
            elif k=="cow":
                p.stem((x,y,z+114),(s*124,y,z+193),34,"wheat",9)
            else:
                p.stem((x,y,z+103),(x,y,z+214),17,coat)
                p.oval((x,y,z+212),(32,31,27),mark)
        else:
            size = {"koala":93,"monkey":80,"panda":68}.get(k,51)
            x, h = (187,19) if k=="monkey" else (149,108)
            rim = mark if k in ("panda","monkey","tiger") else coat
            p.ball((s*x,y,z+h),(size,51,size),rim)
            p.oval((s*x,y-45,z+h),(size*.64,14,size*.62),
                   "slate" if k=="panda" else "pink",10)


def face(p, y, z, coat, mark, muzzle):
    k = p.kind
    p.bone("head",(0,y+45,z-49),"neck" if k=="giraffe" else "body")
    if k=="lion":
        for i in range(12):
            a = i*tau/12
            p.ball((182*sin(a),y+42,z+171*cos(a)),(89,108,88),
                   "mane" if i%3 else "russet",8)
    p.rings([(z-156,91,83,0,y),(z-135,156,134,0,y),(z-72,190,157,0,y),
             (z+22,190,159,0,y),(z+106,164,143,0,y),(z+145,108,99,0,y),
             (z+157,59,50,0,y)],coat,16,.69)
    ears(p,y,z,coat,mark)
    p.joint = "head"
    front = y-158
    for s, _ in SIDES:
        if k in ("dog","cow","panda") and (s==-1 or k=="panda"):
            p.ball((s*85,front+13,z+21),(69,24,81),mark,12,-s*.18)
        if k=="monkey":
            p.ball((s*63,front+21,z+11),(101,32,95),"sand",12)
        if k in ("fox","cat","tiger","lion"):
            p.ball((s*106,front+24,z-77),(78,32,49),muzzle,9,s*.38)
        if k in ("cat","tiger"):
            for i in range(2):
                p.oval((s*179,y-69,z-36+i*51),(15,52,12),mark,7)
        if k in ("dog","fox","deer","hog","tiger","lion"):
            p.oval((s*74,front+1,z+68),(25,9,11),muzzle,9,-s*.3)
    if k in ("cat","tiger"):
        for i in (-1,0,1):
            p.panel([(i*43-16,z+128),(i*43,z+49+21*abs(i)),(i*43+16,z+128)],
                    front+5,77,mark)
    if k=="hog":
        for i in range(5):
            p.oval((0,y+i*58-95,z+148-10*(i-2)**2),(32,45,49),mark,7)
    if k in ("dog","cow","deer","fox"):
        p.ball((0,front+8,z+52),(24,14,80),muzzle if k!="cow" else coat,8)
    eye_y = front-14 if k in ("panda","monkey","cow","dog") else front
    if k=="panda":
        for s,_ in SIDES:
            p.oval((s*79,eye_y+2,z+14),(30,7,38),"ivory",12,-s*.1)
        eye_y -= 6
    p.eyes(eye_y+7,z+13,79,22,k not in ("panda","fox","tiger","cat","lion","cow","dog"),
           patch=k in ("cow","dog"))
    if k=="elephant":
        p.bone("trunk",(0,front,z-25),"head")
        p.bone("tip",(0,front-49,z-149),"trunk")
        p.rings([(z-218,32,39,0,front-91),(z-205,44,45,0,front-85),
                 (z-156,41,44,0,front-46),(z-68,47,59,0,front-15),
                 (z-11,54,51,0,front+12)],["slate",coat,coat,coat],10,
                weights=["tip","tip",{"tip":.5,"trunk":.5},"trunk","trunk"])
    elif k in ("pig","hog","cow","giraffe"):
        p.ball((0,front-9,z-64),(119 if k=="cow" else 94,54,62),muzzle,12)
        for s,_ in SIDES:
            p.oval((s*35,front-60,z-57),(12,6,17),"plum" if k in ("cow","pig") else "bark")
            if k=="hog":
                p.stem((s*96,front-16,z-109),(s*127,front-39,z-40),24,"ivory",5)
        if k in ("cow","giraffe"):
            p.smile(front-63,z-88)
    else:
        p.ball((0,front-4,z-63),(92,48,62),muzzle,12)
        nose = "rose" if k in ("bunny","cat") else "ink"
        if k=="koala":
            p.ball((0,front-48,z-27),(48,31,65),"ink")
        else:
            p.oval((0,front-53,z-38),(34,19,22),nose,10)
            p.oval((-8,front-71,z-30),(10,3,4),"blush" if nose=="rose" else "slate")
        if k=="beaver":
            for s,_ in SIDES:
                p.panel([(0,z-75),(s*23,z-75),(s*21,z-125),(s*3,z-125)],front-55,26,"snow")
        else:
            p.smile(front-55,z-81)
        if k in ("dog","bunny","lion"):
            p.oval((0,front-53,z-94),(15,7,16),"rose",9)


def tail(p, y, z, coat, mark):
    k = p.kind
    if k=="koala":
        return
    p.bone("tail",(0,y,z))
    if k in ("bunny","polar","panda","deer"):
        p.ball((0,y+27,z+25),(67,58,61),"snow")
    elif k=="beaver":
        p.stem((0,y,z),(0,y+73,z-72),32,mark)
        p.ball((0,y+151,z-83),(93,138,36),mark)
    elif k=="pig":
        for i in range(7):
            def curl(a):
                return 36*sin(a), y+43+9*a, z+32-36*cos(a)
            p.stem(curl(i),curl(i+1),13,mark)
    elif k in ("fox","dog"):
        p.bone("tail-tip",(0,y+118,z+73),"tail")
        w = 94 if k=="fox" else 52
        p.rings([(z-43,26,32,0,y-10),(z,w*.67,62,0,y+50),
                 (z+86,w,w*.94,0,y+125),(z+140,w*.95,w*.86,0,y+150),
                 (z+214,w*.44,w*.53,0,y+156),(z+233,9,12,0,y+154)],
                [coat,coat,coat,"snow","snow"],10,weights=[
                    "tail","tail",{"tail":.5,"tail-tip":.5},"tail-tip","tail-tip","tail-tip"])
    else:
        up = k in ("cat","monkey","tiger","lion")
        tip = 1 if up else -1
        r = 31 if up else 14
        points = [(0,y-20,z),(0,y+70,z+tip*42),(0,y+92,z+tip*131),
                  (0,y+84,z+tip*201),(0,y+45,z+tip*235)]
        if k=="monkey":
            points.extend([(0,y-4,z+200),(0,y+17,z+161)])
        for i,(a,b) in enumerate(zip(points,points[1:])):
            if i==2:
                p.bone("tail-tip",a,"tail")
            color = mark if (i%2 and k in ("tiger","cat")) else coat
            p.stem(a,b,r,color)
            p.oval(b,(r,r,r),color)
        tuft = 42 if k=="lion" else r+8
        p.ball(points[-1],(tuft,tuft,tuft*1.24),mark if k!="cat" else "snow",8)


def mammal(p):
    k = p.kind
    coat, mark, muzzle, sock, band = COATS[k]
    long = k in ("giraffe","deer")
    hoof = long or k in ("cow","pig","hog")
    z = 364 if long else {"bunny":236, "beaver":249, "pig":253, "hog":261, "koala":250,
                          "panda":262, "cat":276, "elephant":321}.get(k,302)
    p.ball((0,31,z),(182,248,155),coat,14,p=.74)
    surface = BVHTree.FromPolygons(p.verts,p.faces)
    p.ball((0,-143,z-13),(135,91,126),"linen" if k!="panda" else "snow",10)
    for s,side in SIDES:
        if k in ("cow","giraffe","deer","dog"):
            for i,(y,h) in enumerate([(108,49),(-24,13),(58,-41)]):
                if k=="dog" and i!=0:
                    continue
                r = 21 if k=="deer" else (59 if k=="cow" else 46)
                p.marking(surface,s,y,z+h,r,r*.96,"snow" if k=="deer" else mark)
        elif k in ("tiger","cat"):
            for i in range(3):
                p.marking(surface,s,-57+i*91,z+34,16,74,mark)
        for pair,y in (("front",-133),("back",163)):
            thick = 66 if k in ("elephant","panda","polar") else (42 if long else 54)
            p.leg(side,pair,s*107,y,z-30,thick,mark if k=="panda" else coat,sock,hoof)
    tail(p,249,z+29,coat,mark)
    p.joint = "body"
    if k=="giraffe":
        p.bone("neck",(0,-123,z))
        p.stem((0,-123,z),(0,-190,z+302),100,coat,79,10)
        for s,_ in SIDES:
            for i in range(2):
                p.oval((s*(87-i*6),-148-i*22,z+97+i*95),(11,38,36),mark)
    y = -200
    h = z + (332 if k=="giraffe" else 167)
    p.scarf(y+39,h-162,114 if k=="giraffe" else 151,band)
    face(p,y,h,coat,mark,muzzle)


def bird(p):
    k = p.kind
    parrot, penguin = k=="parrot", k=="penguin"
    coat, wing = {"parrot":("cherry","denim"), "penguin":("ink","dusk"),
                  "chick":("butter","mango")}[k]
    p.ball((0,0,253),(191,175,170),coat,14)
    p.ball((0,-75,236),(161,126,141),"snow" if penguin else "lemon",12)
    p.bone("tail",(0,133,206))
    for i in range(-1,2):
        p.stem((i*35,118,219),(i*62,370 if parrot else 218,133 if parrot else 238),
               49,wing if i else coat,19)
    for s,side in SIDES:
        p.leg(side,"front",s*83,-33,185,53,"mango","amber")
        p.bone("wing-"+side,(s*148,0,321))
        p.ball((s*184,8,244),(51,93,113),wing,9,-s*.26)
        if parrot:
            p.oval((s*211,19,273),(32,82,65),"honey")
            p.oval((s*212,19,301),(27,69,43),"leaf")
    p.bone("head",(0,-18,347))
    p.ball((0,-31,431),(196,173,167),coat,16,p=.73)
    for s,_ in SIDES:
        if k!="chick":
            p.ball((s*73,-158,424),(97,58,106),"snow",12,s*.1)
    if not penguin:
        for i in (-1,0,1):
            p.oval((i*35,0,589),(26,41,51-abs(i)*13),coat,8,i*.47)
    p.eyes(-218 if k!="chick" else -202,438,83,23)
    p.oval((0,-218,388),(55,53,32),"mango",10)
    p.oval((0,-224,369),(41,41,30),"ink" if parrot else "fur")
    if penguin:
        p.joint = "body"
        p.rings([(299,201,203),(337,204,206),(349,189,190)],["tomato","coral"],14)
        p.oval((105,-180,264),(36,21,95),"tomato",8,-.26)


def feelers(p, y, z, color):
    for s,side in SIDES:
        p.bone("antenna-"+side,(s*65,y,z),"head")
        tip = (s*112,y-31,z+103)
        p.stem((s*65,y,z),tip,10,"ink")
        p.oval(tip,(24,24,24),color)


def bee(p):
    p.rings([(-120,91,78),(-12,168,151),(43,176,158),(102,174,153),
             (158,159,142),(207,132,114),(244,93,78),(266,51,43)],
            ["butter","ink","ink","butter","ink","butter","butter"],14,
            transform=lambda x,y,z: (x,z,-y))
    p.stem((0,241,0),(0,314,-14),57,"ink",4)
    for s,side in SIDES:
        p.bone("wing-"+side,(s*85,66,91))
        p.ball((s*189,85,140),(144,88,31),"cloud",10)
        p.ball((s*156,171,129),(88,62,24),"sky")
        p.joint = "body"
        for i in range(3):
            p.oval((s*93,-43+91*i,-115),(29,30,57),"ink",8,-s*.24)
    p.bone("head",(0,-115,22))
    p.ball((0,-153,22),(182,154,166),"butter",16,p=.74)
    p.eyes(-304,24,73)
    p.smile(-308,-12,27)
    feelers(p,-143,146,"ink")


def caterpillar(p):
    for i in range(5):
        y = 129*i-105
        r = 126-10*i
        p.bone(f"segment-{i}",(0,y,r+32))
        p.ball((0,y,r+32),(r,106,r),"grass" if i%2 else "lime")
        for s,_ in SIDES:
            p.oval((s*r*.62,y,39),(41,48,41),"pine")
            p.oval((s*r*.98,y,r+41),(8,31,29),"butter")
    p.bone("head",(0,-177,209))
    p.ball((0,-213,277),(178,157,160),"mint",16,p=.72)
    p.eyes(-366,282,72)
    p.smile(-373,247,28)
    feelers(p,-204,399,"honey")


def crab(p):
    p.ball((0,0,171),(237,167,119),"tomato",16,p=.72)
    p.ball((0,-81,154),(189,104,83),"apricot",12)
    p.bone("head",(0,-63,244))
    for s,side in SIDES:
        p.oval((s*96,-68,289),(64,62,71),"coral",10)
        p.oval((s*96,-88,299),(50,51,55),"snow",10)
    p.eyes(-141,303,96,23,False,0)
    p.joint = "body"
    p.smile(-189,171,25)
    for s,side in SIDES:
        for i in range(3):
            y = -65+83*i
            name = f"leg-{i}-{side}"
            p.bone(name,(s*145,y,147))
            p.stem((s*145,y,147),(s*266,y,114),28,"cherry")
            p.bone("knee-"+name,(s*266,y,114),name)
            p.stem((s*266,y,131),(s*302,y,5),31,"coral",11)
        p.bone("arm-"+side,(s*166,-79,158))
        p.stem((s*166,-79,158),(s*274,-154,223),34,"cherry")
        p.ball((s*283,-160,243),(82,77,77),"coral")
        p.oval((s*332,-160,313),(35,51,73),"tomato",9,-s*.15)
        p.bone("pincer-"+side,(s*247,-160,253),"arm-"+side)
        p.oval((s*237,-160,298),(31,51,69),"tomato",9,-s*.24)


def animate(p, rig, clip, frames):
    """Plant paws over a straight contact stroke, fold the knees on return."""
    k = p.kind
    run = clip=="run"
    moving = run or clip=="walk"
    hop = k=="bunny" and moving
    stride = .96 if run else .45
    contact = .28 if run else .5
    rig.animation_data_create()
    action = bpy.data.actions.new(clip)
    action.use_fake_user = True
    rig.animation_data.action = action
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()

    def pose(name, x=0, y=0, z=0, offset=None):
        bone = rig.pose.bones.get(name)
        if not bone:
            return
        bone.rotation_quaternion = Euler((x,y,z)).to_quaternion()
        bone.keyframe_insert("rotation_quaternion", frame=frame, group=name)
        if offset is not None:
            bone.location = offset
            bone.keyframe_insert("location", frame=frame, group=name)

    for frame in range(frames+1):
        t = frame/frames
        a = tau*t
        stride_wave = sin(a)
        idle = clip=="idle"
        breath = sin(2*a)
        nod = .046*breath
        tilt = .10*sin(a) if idle else 0
        look = .23*sin(a)**3 if idle else 0
        lift = .005*breath
        wag = .27*sin(a*4)
        if moving:
            lift = (-.034 if run else -.027) - .012*cos((a-pi*contact)*2)
            if hop:
                lift = -.055 + .15*max(0,sin(pi*(t-contact)/(1-contact)))
            nod = (.10 if run else .055)*breath
            wag = .34*stride_wave
        if clip=="gesture-positive":
            nod, wag, lift = .17*breath, .64*sin(5*a), .035*abs(breath)
        if clip=="gesture-negative":
            look, tilt = .36*breath, -.16*sin(a/2)
        if clip=="offer-paw":
            lift, tilt, nod = 0, .14, .08
        blink = rig.pose.bones["blink"]
        blink.scale.z = max(.07,min(1, abs(frame-33)*.5)) if idle else 1
        blink.keyframe_insert("scale", frame=frame, group="blink")
        if k=="bee":
            lift = .51+.042*breath
        elif k in ("crab","caterpillar"):
            lift = .003*breath
        elif k in BIRDS and moving:
            lift *= .62
        pose("body",offset=(0,0,lift))
        pose("head",nod,tilt,look)
        pose("tail",.13*sin(2*a),0,wag)
        pose("tail-tip",.12*sin(a-.7),0,.26*sin((a if moving else 4*a)-.9))
        pose("neck",.043*breath,0,look*.4)
        pose("trunk",.16*stride_wave,.13*breath)
        pose("tip",.22*sin(a-.6),.1*stride_wave)
        for s,side in SIDES:
            ear = .17*breath if moving else .17*max(0,sin(a+s))**12
            pose("ear-"+side,ear,s*(.08*stride_wave+ear))
            pose("antenna-"+side,.16*breath,s*.12*stride_wave)
            if k=="bee":
                flap = sin(a*(24 if idle else 3))
                pose("wing-"+side,0,-s*(.46+.64*flap))
            elif k in BIRDS:
                spread = (.85 if k=="parrot" else .32) if moving else .06
                pose("wing-"+side,s*.18*stride_wave,-s*spread*(1.1+breath))
            elif k=="crab":
                pose("arm-"+side,0,-s*.18*stride_wave)
                pose("pincer-"+side,0,s*(.28+.28*breath))
                for i in range(3):
                    name = f"leg-{i}-{side}"
                    step = s*(-1)**i if moving else 0
                    pose(name,0,-s*.28*max(0,step*breath),s*step*.48*cos(2*a))
                    pose("knee-"+name,0,s*.35*max(0,step*breath))
        if k=="caterpillar":
            for i in range(5):
                wave = a*(2 if moving else 1)-i*1.12
                h = .056 if moving else .015
                pose(f"segment-{i}",.14*cos(wave),offset=(0,h*.7*cos(wave),h*max(0,sin(wave))))
        for name, half in p.legs:
            x, bend, roll = 0,0,0
            if moving:
                back = name.startswith("back")
                phase = (t+.09*back) % 1 if hop else (t + .5*(back != name.endswith("left"))) % 1
                swing = max(0,(phase-contact)/(1-contact))
                span = min(stride*contact,half*2.12)
                travel = span*(phase/contact-.5) if phase<contact else span*.5*cos(pi*swing)
                height = 2*half + min(lift,0) - half*.62*sin(pi*swing)
                bend = 2*acos(min(1,hypot(travel,height)/(2*half))) * (1 if back else -1)
                x = atan2(travel,height) - bend/2
                roll = .42*sin(pi*swing)
            if clip=="offer-paw" and name=="front-left":
                x, bend, roll = -.64,-.83,-.67
            pose(name,x)
            pose("knee-"+name,bend)
            pose("paw-"+name,roll-x-bend)


def build(kind):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    p = Pet(kind)
    if kind in COATS:
        mammal(p)
    elif kind in BIRDS:
        bird(p)
    else:
        {"bee":bee, "caterpillar":caterpillar, "crab":crab}[kind](p)
    rig = p.build_rig()
    mesh = p.finish(rig,make_material())
    clips = {"idle":120, "walk":15, "run":9}
    if kind=="dog":
        clips.update({"gesture-positive":24,"gesture-negative":24,"offer-paw":6})
    for name, frames in clips.items():
        animate(p,rig,name,frames)
    rig.animation_data.action = bpy.data.actions["idle"]
    bpy.context.scene.frame_set(0)
    out = HERE.parent / "models"
    out.mkdir(exist_ok=True)
    export(out / (kind+".glb"),[rig,mesh],True)


if __name__ == "__main__":
    for species in KINDS:
        build(species)
