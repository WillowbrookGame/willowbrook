"""Blender 5.3 --background --factory-startup --python game/firefly/build_wildlife.py

Wildlight's original cast. Share Willowbrook's geometry tools, palette texture
and skin export. All dimensions below are millimetres, facing negative Y.
"""
from math import cos, pi, sin, tau
from pathlib import Path
import sys

import bpy
from mathutils import Euler

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE.parent / "pets/source"))
import build_pets as pets

# Replace unused walker swatches in this generator only.
for original, new, shade in [("skin","iris","7254b5"), ("ear","lilac","bb9afa"),
                              ("freckle","pearl","e8daff"), ("cheek","aqua","96ffeb")]:
    del pets.COLORS[original]
    pets.COLORS[new] = shade

# Fur, shadow, accent, ruff.
CAST = {
    "elk": ("caramel","chestnut","gold","linen"),
    "unicorn": ("pearl","iris","pink","snow"),
    "ram": ("cloud","dusk","sky","snow"),
    "pegasus": ("sky","denim","gold","snow"),
    "redpanda": ("fur","bark","russet","linen"),
    "lynx": ("wheat","cocoa","caramel","snow"),
    "raccoon": ("mist","coal","slate","snow"),
    "bear": ("hazel","chestnut","honey","wheat"),
    "owl": ("iris","plum","lilac","pearl"),
    "phoenix": ("tomato","brick","mango","lemon"),
    "peacock": ("denim","pine","sea","sky"),
    "dragon": ("mint","lagoon","aqua","butter"),
}


def plume(p, start, tip, width, color):
    a = [x*.46 + y*.54 for x,y in zip(start,tip)]
    p.stem(start,a,width*.35,color,width,8)
    p.stem(a,tip,width,color,3,8)


def wings(p, height, width, coat, accent, light):
    for s, side in pets.SIDES:
        p.bone("wing-"+side,(s*118,-32,height))
        p.ball((s*183,7,height+23),(95,112,68),coat)
        for i in range(6):
            x = s*(width-41*i)
            tip = height + 214 - 77*i
            start = (s*166,9+i*9,height+24-i*10)
            plume(p,start,(x,118,tip),62-i*3,light if i%2 else accent)
            plume(p,(s*145,-42,height+23),(x*.75,-14,tip*.82+height*.18),51-i*3,coat)
        for i in range(3):
            p.ball((s*(191+36*i),-62,height-12+i*30),(19,18,19),light,7)


def tail(p, height, coat, dark, accent, light):
    k = p.kind
    p.bone("tail",(0,169,height))
    if k == "peacock":
        # Fan with individual turquoise / gold / sapphire ocelli.
        for i in range(-6,7):
            t = i*.245
            x, z = 587*sin(t), 671*cos(t)
            base = (0,192,height-40)
            plume(p,base,(x*1.17,307,height+z*1.12),105,dark)
            plume(p,base,(x*1.13,260,height+z*1.09),89,accent if i%2 else "leaf")
            for j, (col,w) in enumerate([("mint",70),("gold",52),("denim",40),("ink",24)]):
                p.ball((x*.93,210-j*13,height+z*.92-j*3),(w,21,w+6),col,10)
        return
    if k in ("lynx","bear","elk","ram","owl"):
        p.ball((0,262,height+60),(64,83,66),dark if k == "lynx" else light)
        return
    if k in ("unicorn","pegasus","phoenix"):
        for i,col in enumerate([dark,coat,accent,light]):
            plume(p,(0,187,height+54),((i-1)*69,560+i*21,height-239+104*i),85-i*6,col)
        return
    for i in range(7):
        if i == 3:
            p.bone("tip",(114,417,height+60),"tail")
        def point(t):
            return (t*38, 177+t*80, height + t*t*6.7)
        w = (79-i*8) if k == "dragon" else 87+min(i,4)*9
        col = coat if i%2 == 0 else light if k=="redpanda" else dark
        p.stem(point(i),point(i+1),w,col,w+3 if i<6 else 15,10)
    if k == "dragon":
        for s,_ in pets.SIDES:
            plume(p,point(6),(266+s*105,840,height+380),51,light)


def hooves(p, coat, dark, accent, light):
    k = p.kind
    p.ball((0,9,424),(152,281,152),coat,12)
    p.stem((0,-149,380),(0,-228,667),152,coat,100)
    p.ball((0,-216,498),(114,100,131),light)
    for s, side in pets.SIDES:
        for i in range(4):
            p.ball((s*(147-i*3),i*39,447+i%2*30),(13,17,18),light,7)
        if k=="ram":
            for i in range(5):
                p.ball((s*102,180-i*94,517),(88,84,98),light)
        if k=="elk":
            for i in range(3):
                plume(p,(s*89,-218,584-i*43),(s*(158-i*24),-267,437-i*60),60,"russet")
        for pair,y in [("front",-137),("back",158)]:
            p.leg(side,pair,89*s,y,381,48,coat,dark,True)
    tail(p,420,coat,dark,accent,light)
    if k=="pegasus":
        wings(p,502,541,light,"cloud",accent)
    p.bone("head",(0,-219,615))
    p.ball((0,-238,706),(179,151,155),coat,12)
    p.ball((0,-363,649),(112,93,82),light)
    for s,side in pets.SIDES:
        p.ball((s*48,-452,658),(13,8,9),dark)
        p.ball((s*115,-340,669),(24,11,12),"blush")
        p.bone("ear-"+side,(s*107,-232,794),"head")
        p.ball((s*155,-227,849),(45,46,87),coat,9,s*.71)
        p.ball((s*162,-265,854),(24,13,55),"pink",8,s*.71)
        p.joint = "head"
        if k=="elk":
            path = [(78,819),(157,945),(276,971),(335,1077),(324,1156)]
            for i,((x,z),(u,v)) in enumerate(zip(path,path[1:])):
                a,b = (s*x,-188,z),(s*u,-188,v)
                p.stem(a,b,33-i*6,accent,26-i*6)
                p.ball(b,(27-i*4,)*3,"lemon" if i==3 else accent)
                if i in (1,2):
                    plume(p,a,(s*(x-39),-172,z+132),23,accent)
                    p.ball((s*(x-39),-172,z+129),(22,)*3,"lemon")
            plume(p,(s*248,-192,962),(s*419,-196,1021),22,accent)
        if k=="ram":
            for i in range(15):
                t=i*.354
                r=146-i*5
                p.ball((s*(191+r*.68*sin(t)),-181-i*14,775+r*cos(t)),
                       (60-i*2,61-i*2,63-i*2),dark if i%3 else "slate")
    if k in ("unicorn","pegasus"):
        for i,col in enumerate([dark,"lilac",accent,light]):
            p.ball((-68+i*40,-286,838-i*4),(56,85,61),col,9,.57)
            p.ball((0,-83+i*24,775-i*63),(83,80,91),col)
        if k=="unicorn":
            for i in range(6):
                p.stem((0,-303-i*6,853+i*37),(0,-309-i*6,890+i*37),
                       41-6*i,"lemon" if i%2 else "honey",34-6*i)
    else:
        for i in range(-1,2):
            p.ball((50*i,-296,835-abs(i)*19),(55,71,44),light if k=="ram" else dark,9,.5)
    p.eyes(-372,726,81,24,False,.37)
    p.smile(-457,629)



def paws(p, coat, dark, accent, light):
    k = p.kind
    bear, dragon = k=="bear", k=="dragon"
    h = 368 if k=="lynx" else 301
    p.ball((0,4,h),(199 if bear else 162,271,193 if bear else 147),coat,12)
    p.ball((0,-159,h+23),(142,138,154),light)
    for s,side in pets.SIDES:
        for pair,y in [("front",-151),("back",147)]:
            p.leg(side,pair,97*s,y,h-34,69 if bear else 56,coat if dragon or bear else dark,
                  light if k=="lynx" or dragon else dark)
        if k=="lynx":
            for i in range(5):
                p.ball((s*151,38*i,h+i%2*44),(16,16,21),dark)
    tail(p,h,coat,dark,accent,light)
    if dragon:
        wings(p,h+72,498,dark,accent,light)
    z = h+203
    p.bone("head",(0,-197,z-94))
    p.ball((0,-225,z),(227,172,175),coat,12)
    for s,side in pets.SIDES:
        if k in ("raccoon","redpanda"):
            p.ball((s*108,-356,z+9),(100,46,69),dark,10,-s*.42)
            p.ball((s*113,-342,z+79),(74,43,28),light,10,-s*.58)
        if k in ("lynx","redpanda","raccoon"):
            for j in range(2):
                plume(p,(s*114,-294,z-35-j*22),(s*(274-49*j),-262,z-57-j*89),60,light)
        if k=="lynx":
            for i in range(3):
                p.ball((s*148,-354,z-41+i*12),(8,9,6),dark)
            plume(p,(s*54,-335,z+134),(s*35,-397,z+56),24,accent)
        if dragon:
            p.stem((s*109,-179,z+118),(s*182,-96,z+268),44,"gold",4)
            for i in range(3):
                plume(p,(s*169,-199,z+70-i*47),(s*(302-i*8),-92,z+142-i*88),52,
                      accent if i%2 else dark)
        p.bone("ear-"+side,(s*141,-193,z+105),"head")
        if k=="lynx" or dragon:
            p.ball((s*164,-195,z+159),(62,52,94),coat,9,s*.39)
            p.ball((s*166,-241,z+163),(35,18,61),"pink",8,s*.39)
            plume(p,(s*184,-202,z+211),(s*233,-185,z+317),23,dark)
        else:
            p.ball((s*166,-202,z+135),(78,61,79),light if k=="redpanda" else coat)
            p.ball((s*167,-238,z+137),(54,38,54),dark)
        p.joint = "head"
    if bear:
        for i in range(-1,2):
            p.ball((i*40,-301,z+127-abs(i)*14),(40,59,44),accent,8,.52)
        for angle in range(6):
            p.ball((164+38*cos(angle*pi/3),-299,z+126+38*sin(angle*pi/3)),(23,16,23),"gold")
        p.ball((164,-309,z+126),(24,18,24),dark)
    if dragon:
        for i in range(3):
            plume(p,(0,-271+72*i,z+102),(0,-187+72*i,z+218),54,dark)
    p.ball((0,-376,z-54),(94,72,68),light)
    p.ball((0,-441,z-27),(37,23,21),dark if dragon else "ink")
    p.eyes(-404 if k in ("raccoon","redpanda") else -383,z+14,97,
           30,False,.12 if k in ("raccoon","redpanda") else .31)
    p.smile(-449,z-65,29)


def birds(p, coat, dark, accent, light):
    k = p.kind
    owl = k=="owl"
    z = 538 if owl else 634
    p.ball((0,0,285),(198,200,219),coat,12)
    p.ball((0,-117,266),(144,95,153),light,12)
    p.stem((0,-61,314),(0,-121,z),145,coat,92)
    for s,side in pets.SIDES:
        p.leg(side,"front",s*76,-28,154,39,"mango","gold")
        for i in range(3):
            p.ball((s*(29+i*28),-203,199+i%2*43),(13,12,17),accent,8,s*.6)
    tail(p,279,coat,dark,accent,light)
    wings(p,334,459 if owl else 532,coat,accent,light)
    p.bone("head",(0,-104,z-110))
    p.ball((0,-112,z),(224 if owl else 182,167,171),coat,12)
    for s,_ in pets.SIDES:
        p.ball((s*87,-241,z+4),(108 if owl else 84,53,105 if owl else 77),light,12)
        if owl:
            plume(p,(s*112,-148,z+109),(s*241,-79,z+234),59,accent)
            plume(p,(s*48,-258,z+69),(s*201,-216,z+142),28,"lilac")
        else:
            plume(p,(s*137,-146,z+14),(s*269,-77,z+74),36,accent)
    if not owl:
        p.bone("crest",(0,-67,z+116),"head")
        for i in range(-1,2):
            tip = (97*i,69,z+286-abs(i)*42)
            plume(p,(0,-87,z+115),tip,14 if k=="peacock" else 51,accent if i else light)
            if k=="peacock":
                p.ball(tip,(34,35,43),"gold")
                p.ball((tip[0],41,tip[2]),(23,13,31),"sea")
        p.joint = "head"
    p.stem((0,-250,z-32),(0,-364,z-70),53,"mango",7)
    p.eyes(-297,z+9,91,41 if owl else 30,False,.05)


def animate(p, rig, clip, length):
    action = bpy.data.actions.new(clip)
    action.use_fake_user = True
    rig.animation_data.action = action
    for bone in rig.pose.bones:
        bone.matrix_basis.identity()
    peek, dash, hello = [int(clip == label) for label in ("peek","dash","hello")]
    bird = p.kind in ("owl","phoenix","peacock")
    for frame in range(0,length+1,2):
        def pose(name, x=0, y=0, z=0):
            bone = rig.pose.bones.get(name)
            if bone:
                bone.rotation_quaternion = Euler((x,y,z)).to_quaternion()
                bone.keyframe_insert("rotation_quaternion", frame=frame, group=name)

        t = tau*frame/length
        jump = hello * max(0,sin(t))**2
        lean = peek*.16 + hello*.23*max(0,-sin(t))
        gait = dash*sin(t)
        lift = .007*sin(t)+jump*(.163 if bird else .128)+abs(gait)*.051
        body = rig.pose.bones["body"]
        body.location = (0,0,lift)
        body.keyframe_insert("location",frame=frame)
        pose("body",lean-jump*.32+.085*gait,hello*.081*sin(t*2),.05*gait)
        pose("head",-.12*peek-jump*.18+.05*cos(t),(.06+.27*peek+.18*hello)*sin(t),
             (.22+.33*peek)*sin(t)+(hello*.3)*sin(2*t))
        blink = rig.pose.bones["blink"]
        blink.scale.z = 1-.94*max(0,cos(t+1.4))**54
        blink.keyframe_insert("scale",frame=frame)
        fan = p.kind=="peacock"
        pose("tail",.12*sin(t),(.08+.18*hello)*sin(t),(.07 if fan else .43)*sin(2*t))
        pose("tip",.24*sin(t),0,.42*sin(2*t-.5))
        pose("crest",.22*sin(2*t))
        for s,side in pets.SIDES:
            pose("ear-"+side,.37*max(0,sin(2*t+s))**6,s*.18*jump)
            pose("wing-"+side,0,s*(.45+.13*sin(t)-.42*hello+(.24*hello+.61*dash)*cos(2*t)),s*-.14)
        for name,_ in p.legs:
            front = 1 if name.startswith("front") else -1
            stride = gait*front*(1 if name.endswith("left") else -1)
            pose(name,.64*stride-.74*jump*max(0,front)-lean)
            pose("knee-"+name,.61*abs(stride)+.91*jump*front)
            pose("paw-"+name,-.34*abs(stride)-.4*jump*front)


for index,(kind,palette) in enumerate(CAST.items()):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    pet = pets.Pet(kind)
    builder = hooves if index<4 else paws if index<8 or kind=="dragon" else birds
    builder(pet,*palette)
    arm = pet.build_rig()
    arm.animation_data_create()
    mesh = pet.finish(arm,pets.make_material())
    for clip,frames in [("peek",82+index*2),("dash",18+index%4*2),("hello",42+index*2)]:
        animate(pet,arm,clip,frames)
    arm.animation_data.action = bpy.data.actions["peek"]
    bpy.context.scene.frame_set(0)
    pets.export(HERE / ("wild_" + kind + ".glb"), [arm,mesh], True)
