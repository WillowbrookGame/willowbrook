"""Build the Town cast from the same faces, clothing and animation rig as players.

Blender 5 --background --factory-startup --python game/avatars/trail/source/build_neighbors.py
Pass -- followed by role names to rebuild just those models.
"""
from math import sin, cos, tau
from pathlib import Path
import json
import subprocess
import sys

import bpy

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import build_players as players
import build_wardrobe as kit
import build_walker as w

Part = w.Part
OUT = HERE.parents[1] / "neighbors"
SKIN, HAIR = json.loads(subprocess.check_output([
    "node", "--input-type=module", "-e",
    "import {skin,hair} from './preview/kit.mjs'; console.log(JSON.stringify([skin,hair]))"
], cwd=HERE))
HAIR += [["674f4c","ac9283","fce0c3","866961"], ["4d465a","9093a8","d4d7e3","686177"]]

# Face, complexion, haircut, hair color, shirt, trim, trousers, shoe style.
CAST = {
    "gardener":     (0,1,5,0,"honey","lemon","forest",2),
    "mayor":        (5,3,1,7,"teal","pine","navy",0),
    "host":         (1,4,4,1,"grape","plum","ink",1),
    "dealer":       (1,2,1,3,"lake","ice","navy",2),
    "sam":          (0,3,3,1,"navy","ocean","ink",2),
    "riley":        (0,1,0,4,"tomato","ink","slate",1),
    "angler":       (1,4,2,6,"gold","amber","navy",2),
    "marina":       (4,1,6,3,"ice","tomato","teal",0),
    "teller":       (3,4,9,1,"ice","lagoon","navy",0),
    "barista":      (1,0,3,3,"ivory","biscuit","coffee",2),
    "librarian":    (5,2,1,0,"moss","forest","coffee",0),
    "stylist":      (3,1,10,5,"petal","berry","plum",3),
    "dive-master":  (1,4,3,1,"deep","aqua","deep",1),
    "shopkeeper":   (4,0,9,2,"leaf","pine","denim",0),
    "vet":          (2,3,2,1,"ice","lagoon","teal",0),
    "salon-client": (4,3,1,3,"mist","lilac","denim",3),
    "saver":        (5,1,11,3,"sky","mint","denim",1),
    "regular":      (4,4,8,1,"rose","blush","navy",3),
    "commuter":     (2,2,5,0,"lagoon","mint","navy",1),
    "reader":       (3,1,10,3,"honey","lemon","forest",2),
    "dog-walker":   (3,3,6,1,"lagoon","mint","denim",1),
    "hiker":        (0,1,5,3,"amber","gold","forest",2),
    "dog-lover":    (5,0,9,4,"grape","mist","plum",3),
    "pip":          (4,4,8,1,"rose","blush","navy",1),
    "scout":        (1,1,4,0,"lime","pear","ink",1),
    "sunny":        (5,2,6,4,"honey","lemon","navy",1),
}


def band(p, x, y, z, rx, rz, color, width=5, n=14):
    for k in range(n):
        a,b = tau*k/n, tau*(k+1)/n
        p.panel([(x+(rx-d)*cos(t), z+(rz-d)*sin(t))
                 for t,d in [(a,0),(b,0),(b,width),(a,width)]], y, 5, color)


def flower(p, x, y, z, size, color):
    for k in range(5):
        a = k*tau/5
        p.oval((x+size*sin(a),y,z+size*cos(a)),(.67*size,6,.67*size),color,7)
    p.oval((x,y-6,z),(.7*size,6,.7*size),"honey",8)


def star(p, x, y, z, size, color):
    p.panel([(x+size*r*sin(k*tau/10),z+size*r*cos(k*tau/10))
             for k,r in enumerate([1,.48]*5)],y,5,color)


def badge(p, x, y, z, color):
    p.panel([(x-16,z+12),(x,z+17),(x+16,z+12),(x+13,z-8),(x,z-18),(x-13,z-8)],y,13,color)
    star(p,x,y-2,z,11,"lemon")


def whiskers(p, beard=False):
    for s in (-1,1):
        p.panel([(s*x,z) for x,z in [(0,424),(14,428),(33,421),(49,423),
                                      (39,413),(21,412),(0,418)]],-144,16,"chestnut")
    if beard:
        # Curve the beard along the jaw with a lower edge under the smile.
        rows = []
        for rx,ry,z,lift in [(49,72,342,4),(105,118,364,8),(136,143,390,54),(121,124,391,54)]:
            rows.append([(rx*w.signed_power(sin(a),.68),-6-ry*w.signed_power(cos(a),.68),
                          z+lift*sin(a)**4) for a in (i*tau/20 for i in range(20))])
        p.loft(rows,["cocoa","chestnut","chestnut"],caps=(True,False))
        p.panel([(-18,386),(4,387),(-2,362)],-148,28,"lock")


def goggles(p, color):
    p.rings([(522,162,168),(546,162,169)],"ink",16,.79)
    p.panel([(-99,550),(99,550),(99,526),(-99,526)],-177,47,"ink")
    for s in (-1,1):
        x = s*55
        p.oval((x,-161,538),(55,27,38),color,10)
        p.spot((x,-190,538),46,30,"ink",12)
        p.spot((x,-192,539),40,24,"lake",12)
        p.panel([(x-30,531),(x-12,559),(x+1,559),(x-19,526)],-194,4,"sky")
        p.spot((x+22,-194,550),6,4,"ice")


def head(role):
    face,_,cut,*_ = CAST[role]
    f = kit.face(face)
    hair, crown = kit.hair(cut)
    # Keep the eyebrows readable in overhead gameplay views.
    for v in hair.verts:
        if v.y < -.121 and .47 < v.z < .538:
            v.z += .009
    if role == "gardener":
        crown = kit.recolor(w.hat(),{"tomato":"forest","linen":"gold","ivory":"honey"})
        flower(crown,-48,-169,560,20,"linen")
        flower(crown,-84,-146,574,13,"rose")
    elif role in ("mayor","librarian"):
        x = 48 if role=="librarian" else -35
        crown.rings([(565,54,53,x,69),(604,77,69,x,69),(639,65,60,x,69),
                     (657,43,38,x,69),(663,18,18,x,69)],"chestnut",12)
        crown.oval((x,62,578),(77,69,18),"gold",12)
        if role=="librarian":
            for s in (-1,1):
                band(f,s*52,-151,444,38,33,"coffee",6)
                f.rings([(-152,4,4,88,446),(-75,4,4,134,446),(0,4,4,141,446)],"coffee",6,
                        transform=lambda x,z,y: (s*x,y,z))
            f.panel([(-17,450),(17,450),(17,443),(-17,443)],-150,7,"coffee")
            crown.panel([(-88,563),(-13,641),(-7,635),(-78,559)],-57,12,"honey")
            crown.oval((-10,-58,640),(7,7,8),"rose")
        else:
            for s in (-1,1):
                f.oval((s*147,-17,400),(9,9,11),"linen")
            hair.oval((100,-122,504),(17,12,10),"gold",8)
    elif role=="host":
        # Over-ear stage headset with a curved boom.
        for s in (-1,1):
            hair.oval((s*156,0,445),(22,47,50),"ink",10)
            hair.oval((s*172,0,445),(13,33,37),"gold",10)
            hair.oval((s*177,0,445),(10,22,26),"grape",10)
        hair.oval((151,-83,430),(6,86,6),"ink")
        hair.panel([(157,433),(154,425),(76,398),(76,405)],-163,10,"ink")
        hair.oval((71,-160,401),(17,13,12),"slate")
        hair.oval((63,-161,401),(6,13,11),"gold")
    elif role=="dealer":
        whiskers(f)
        for s in (-1,1):
            hair.oval((s*126,-92,480),(9,25,28),"pebble",7,s*.25)
            hair.oval((s*51,-151,532),(47,12,24),"ocean",10)
            hair.spot((s*51,-165,532),42,20,"ink",10)
            hair.panel([(s*51-23,522),(s*51-6,548),(s*51+4,548),(s*51-12,522)],-167,5,"smoke")
        hair.panel([(-14,539),(14,539),(14,532),(-14,532)],-159,15,"ocean")
    elif role=="sam":
        crown = Part("SecurityCap","head")
        crown.rings([(512,163,167),(524,165,171),(536,166,172),(575,182,184),
                     (600,162,163),(610,99,110)],["ink","gold","navy","ocean","navy"],14,.79)
        crown.rings([(509,122,79,0,-150),(520,125,82,0,-152)],"ink",14,.76)
        badge(crown,0,-187,555,"amber")
        for s in (-1,1):
            crown.oval((s*126,-125,528),(10,10,10),"gold")
    elif role in ("riley","hiker"):
        crown = kit.recolor(kit.hats()[2],dict(zip(("plum","lilac","mist","grape"),
            ("ink","teal","mint","pine") if role=="riley" else ("coffee","tomato","coral","brick"))))
    elif role=="angler":
        whiskers(f,True)
        crown = Part("Sou'wester","head")
        crown.rings([(487,202,206),(501,204,211),(536,159,166),
                     (553,157,162),(602,141,143),(615,120,124)],
                    ["amber","honey","navy","gold","honey"],14,.87,
                    transform=lambda x,y,z:(x,y,z-max(0,547-z)*y/280))
        crown.oval((0,-164,565),(33,12,31),"navy")
        crown.oval((-4,-177,565),(17,3,9),"ice")
        crown.panel([(9,565),(19,575),(19,555)],-180,3,"ice")
        crown.spot((-10,-181,567),3,3,"navy")
    elif role=="marina":
        # An open-top striped ice cream counter visor.
        hair.rings([(513,157,163),(524,161,167),(549,158,164)],["rose","linen"],14,.81)
        hair.rings([(509,133,79,0,-149),(519,134,83,0,-149)],"tomato",12,.76)
        hair.panel([(-10,539),(12,539),(0,518)],-174,12,"straw")
        hair.oval((0,-171,546),(16,10,13),"petal")
        hair.oval((0,-172,559),(6,6,6),"tomato")
    elif role=="barista":
        whiskers(f,True)
        crown = Part("Baker","head")
        crown.rings([(509,157,163),(522,162,166),(558,164,168)],["coffee","linen"],14,.76)
        for i in range(9):
            a = tau*i/9
            crown.oval((104*sin(a),110*cos(a),591+5*sin(3*a)),(74,76,59),"canvas",9)
        crown.oval((0,0,619),(117,113,56),"linen",10)
    elif role=="stylist":
        kit.recolor(hair,{"lock":"rose","gold":"mint"})
        for s in (-1,1):
            hair.oval((s*24+83,-148,540),(24,18,19),"rose",8,s*.42)
        hair.oval((83,-163,538),(11,9,13),"gold")
    elif role=="dive-master":
        goggles(hair,"aqua")
        hair.oval((163,-42,534),(13,13,80),"aqua",9,-.1)
        hair.oval((155,-42,615),(14,14,13),"coral")
    elif role in ("pip","scout","sunny"):
        goggles(hair,CAST[role][4])
    elif role=="shopkeeper":
        hair.rings([(510,160,164),(526,161,166),(541,158,165)],["lemon","tomato"],16,.8)
        flower(hair,90,-151,527,14,"linen")
    elif role=="vet":
        # Silver exam reflector.
        hair.rings([(515,163,168),(534,164,170)],"teal",16,.82)
        hair.oval((0,-169,532),(38,12,38),"pebble",12)
        hair.spot((0,-182,532),30,30,"ice",12)
        hair.spot((0,-183,532),10,10,"slate")
    return f,hair,crown

def paw(p,x,y,z,color):
    p.oval((x,y,z-6),(13,4,10),color,7)
    for i in (-1,0,1):
        p.oval((x+13*i,y,z+11-4*abs(i)),(5,4,6),color,7)


def bow(p, color):
    for s in (-1,1):
        p.oval((s*19,-75,304),(19,9,13),color,7,s*.22)
    p.oval((0,-83,304),(10,9,10),"gold",7)


def vest(p, color, trim):
    for s in (-1,1):
        p.panel([(s*x,z) for x,z in [(0,226),(48,317),(75,301),(80,189),(9,189)]],-78,46,color)
        p.panel([(s*x,z) for x,z in [(0,226),(44,320),(58,309),(23,262),(35,262)]],-81,12,trim)
    for z in (205,226):
        p.spot((0,-84,z),6,6,"gold")


def uniform(role, rig, main, trim, pants, shoes, hands=True):
    p = Part("Uniform","torso")
    p.rings([(174,104,79,0,12),(192,113,84,0,12),(202,116,87,0,12),
             (282,106,77,0,13),(314,95,70,0,14),(331,73,58,0,12)],
            [main,trim,main,main,main],12,.73)
    p.rings([(319,48,46),(369,46,43)],"skin",8,caps=(False,False))
    p.rings([(316,72,62,0,11),(330,80,67,0,11),(338,53,47,0,10)],[trim,main],10)
    belt = kit.recolor(w.shorts(),{"denim":pants})
    for s,side in [(1,"left"),(-1,"right")]:
        hip,knee = "leg-"+side,"knee-"+side
        p.rings([(38,40,42,s*84,28),(67,48,46,s*83,27),(94,49,48,s*82,26),
                 (133,55,60,s*72,22),(157,58,65,s*68,22),(180,49,56,s*65,23)],
                [pants,pants,pants,pants,pants],8,.75,[knee,knee,{knee:.67,hip:.33},hip,hip,hip])
    boots = kit.footwear(shoes)
    if role in ("sam","dealer","mayor","teller","librarian"):
        kit.recolor(boots, {c:"ink" for c in ("clay","biscuit","boot","canvas","blue","sand","tomato")})
    if role in ("pip","scout","sunny","riley","commuter","dog-walker"):
        kit.recolor(boots, {"ocean":main,"mint":trim,"lagoon":trim,"navy":"ink"})
    arms = w.arms(rig)
    if not hands:
        arms = extract(arms,"Sleeves",lambda color,x: color!="skin")
    kit.recolor(arms,{"tomato":main,"coral":trim,"cuff":trim})
    if role in ("gardener","barista","stylist","shopkeeper","marina"):
        apron, piping = {
            "gardener":("forest","moss"), "barista":("coffee","clay"), "stylist":("plum","rose"),
            "shopkeeper":("denim","sky"), "marina":("tomato","ivory")
        }[role]
        p.rings([(153,126,96,0,12),(165,127,96,0,12),(207,119,91,0,12)],
                [piping,apron],12,.76)
        p.panel([(-63,180),(-54,280),(54,280),(63,180)],-83,33,apron)
        for s in (-1,1):
            p.panel([(s*30,268),(s*48,325),(s*69,319),(s*49,268)],-73,54,piping)
            p.spot((s*43,-85,272),5,5,"gold")
        p.panel([(-40,208),(40,208),(38,182),(0,177),(-38,182)],-86,5,piping)
        if role=="gardener":
            flower(p,0,-87,245,16,"linen")
            p.panel([(9,210),(6,245),(16,226)],-91,5,"lime")
            p.oval((25,-89,220),(6,5,14),"lime",6,.62)
        elif role=="barista":
            p.panel([(-19,253),(17,253),(13,230),(-13,230)],-87,6,"linen")
            band(p,16,-89,244,11,8,"linen",4,10)
            p.panel([(-26,228),(26,228),(22,223),(-22,223)],-87,6,"linen")
            for x in (-8,6):
                p.oval((x,-87,265),(3,3,8),"linen",6,.33)
        elif role=="stylist":
            for i in range(5):
                p.panel([(7+i*6,203),(10+i*6,203),(10+i*6,230),(7+i*6,230)],-84,3,"mint")
            for s in (-1,1):
                band(p,12*s,-88,265,10,10,"gold",4,9)
                p.panel([(s*12,217),(-s*13,256),(-s*7,258)],-88,5,"ice")
        elif role=="marina":
            for x in (-42,-21,0,21,42):
                p.panel([(x,278),(x+6,278),(x+6,211),(x,211)],-84,5,"linen")
            bow(p,"teal")
        else:
            p.oval((0,-88,241),(19,7,17),"tomato")
            p.oval((7,-89,261),(10,5,5),"lime",7,.72)
    elif role in ("mayor","host","dealer","teller"):
        p.panel([(-50,321),(50,321),(0,217)],-75,35,"linen")
        suit,edge = {"mayor":("pine","teal"),"host":("grape","mist"),
                     "dealer":("ocean","navy"),"teller":("navy","ocean")}[role]
        vest(p,suit,edge)
        if role=="mayor":
            p.panel([(-90,298),(-63,323),(90,198),(62,181)],-88,30,"gold")
            p.panel([(-85,303),(-70,318),(85,193),(70,185)],-89,8,"berry")
            p.oval((-42,-95,286),(20,8,20),"amber",10)
            star(p,-42,-104,286,17,"lemon")
        elif role=="host":
            bow(p,"rose")
            star(p,53,-87,269,16,"gold")
            star(p,-57,-87,247,11,"petal")
        else:
            p.panel([(32,267),(74,267),(74,251),(32,251)],-85,10,"gold")
            p.panel([(39,262),(67,262),(67,257),(39,257)],-86,3,"coffee")
            if role=="dealer":
                p.panel([(0,246),(-13,261),(-6,294),(-15,310),(15,310),(6,294),(13,261)],-83,15,"tomato")
                for k in range(3):
                    for j in range(2):
                        p.panel([(-76+14*k,226+11*j),(-62+14*k,226+11*j),(-62+14*k,237+11*j),
                                 (-76+14*k,237+11*j)],-84,7,"ink" if (k+j)%2 else "ice")
            else:
                bow(p,"lagoon")
    elif role=="sam":
        p.rings([(184,118,90,0,12),(211,119,90,0,12)],"ink",12,.75)
        p.panel([(-16,209),(16,209),(16,186),(-16,186)],-82,8,"gold")
        for s in (-1,1):
            p.panel([(s*26,260),(s*74,260),(s*73,230),(s*49,222),(s*26,230)],-76,22,"ocean")
            p.spot((s*50,-78,251),5,5,"gold")
        for z in (218,244,270,296):
            p.spot((0,-76,z),4,4,"gold")
    elif role=="librarian":
        p.panel([(-56,318),(56,318),(0,235)],-74,36,"linen")
        bow(p,"berry")
        for z in (194,212,230):
            p.spot((0,-79,z),6,6,"honey")
        for s in (-1,1):
            p.panel([(s*32+47,248),(47,240),(47,217),(s*32+47,225)],-81,27,"coffee")
            p.panel([(s*27+47,244),(47,237),(47,221),(s*27+47,228)],-84,5,"linen")
    elif role=="vet":
        p.panel([(-48,316),(48,316),(0,234)],-74,26,"teal")
        p.panel([(-14,202),(48,202),(48,190),(-14,190)],-77,9,"ice")
        for s in (-1,1):
            p.panel([(s*55,323),(s*50,321),(s*40,275),(s*14,252),(0,252),
                     (0,246),(s*17,246),(s*46,273)],-79,25,"ink")
        p.panel([(-4,250),(4,250),(5,214),(-4,214)],-79,6,"ink")
        p.oval((0,-81,215),(14,6,14),"slate")
        p.spot((0,-89,215),9,9,"pebble")
        paw(p,63,-77,237,"teal")
    elif role=="angler":
        vest(p,"navy","ocean")
        for s in (-1,1):
            p.panel([(s*27,268),(s*77,268),(s*75,230),(s*27,230)],-84,13,"slate")
            p.spot((s*52,-86,261),6,6,"gold")
        p.oval((55,-91,231),(9,6,12),"tomato")
        p.oval((55,-91,218),(9,6,9),"ice")
    elif role in ("pip","scout","sunny","riley"):
        for z in (220,232):
            p.rings([(z,116,88,0,12),(z+6,116,88,0,12)],"ink",12,.73)
        if role=="riley":
            p.panel([(-25,258),(1,306),(18,306),(4,283),(28,283),(-14,242),(0,258)],-78,20,"gold")
            p.rings([(307,83,66,0,14),(327,110,94,0,14),(344,85,71,0,17)],["ink","slate"],10)
        else:
            # Team jersey numbers built from seven segments.
            for i in {"pip":[1,2],"scout":[0,1,6,4,3],"sunny":[0,1,2,3,6]}[role]:
                x,z = [(0,302),(15,291),(15,264),(0,251),(-15,264),(-15,291),(0,277)][i]
                dx,dz = (16,5) if i in (0,3,6) else (5,14)
                p.panel([(x-dx,z-dz),(x+dx,z-dz),(x+dx,z+dz),(x-dx,z+dz)],-76,20,"ink")
    elif role in ("dog-walker","hiker","dog-lover"):
        p.rings([(311,92,76,0,12),(330,108,87,0,14),(347,80,64,0,15)],[trim,main],10)
        paw(p,0,-78,267,"ice")
        p.panel([(-55,209),(-37,239),(37,239),(55,209)],-79,21,trim)
        if role=="hiker":
            p = kit.combine("Hiking jacket",p,kit.backpack(1))
    elif role=="saver":
        p.oval((0,-76,262),(28,6,28),"amber",12)
        star(p,0,-83,262,22,"lemon")
    elif role=="commuter":
        for z in (230,251,272):
            p.rings([(z,115,86,0,12),(z+9,115,86,0,12)],"linen",12,.73)
        p = kit.combine("Commuter",p,kit.backpack(2))
    elif role=="regular":
        flower(p,0,-76,260,18,"linen")
        p.rings([(144,138,106,0,13),(159,138,106,0,13),(202,119,91,0,12)],[trim,main],12,.75)
    elif role in ("reader","salon-client"):
        bow(p,trim)
        for z in (217,240,263):
            p.spot((0,-79,z),5,5,"linen")
    return kit.combine("Clothes",p,arms,belt,boots)


def extract(source, name, keep):
    part = Part(name,None)
    remap = {}
    for poly,color in zip(source.faces,source.colors):
        if not keep(color,source.verts[poly[0]].x):
            continue
        for idx in poly:
            if idx not in remap:
                remap[idx] = len(part.verts)
                part.verts.append(source.verts[idx])
                part.weights.append(source.weights[idx])
        part.faces.append(tuple(remap[i] for i in poly))
        part.colors.append(color)
    return part


def guard(rig, material, face, hair, cap):
    ins = Part("SecurityInsignia","torso")
    badge(ins,49,-77,285,"amber")
    ins.panel([(-68,282),(-21,282),(-21,268),(-68,268)],-79,18,"gold")
    ins.panel([(-97,221),(-68,221),(-68,177),(-97,177)],-73,26,"ink")
    ins.panel([(-96,248),(-91,248),(-91,218),(-96,218)],-70,9,"slate")
    ins.spot((-82,-75,211),4,4,"lime")
    pocket = Part("CasualPocket","torso")
    pocket.panel([(-50,208),(-32,246),(32,246),(50,208)],-79,17,"brick")
    parts = {
        "BaseBody": uniform("base",rig,"canvas","pebble","slate",0,False),
        "BaseHead": kit.combine("Face",face,hair),
        "BaseHairCrown": kit.hair(3)[1],
        "SecurityHead": kit.combine("Face",face,hair),
        "SecurityCap": cap,
        "SecurityInsignia": ins,
        "SecurityUniform": uniform("sam",rig,*CAST["sam"][4:],hands=False),
        "CasualOutfit": uniform("casual",rig,"tomato","coral","denim",0,False),
        "CasualPocket": pocket
    }
    for side,s in [("Left",1),("Right",-1)]:
        parts["BaseHand"+side] = extract(w.arms(rig),"Hand",lambda c,x: c=="skin" and x*s>0)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    for name,part in parts.items():
        obj = part.finish(rig,material)
        obj.name = obj.data.name = name
        obj.select_set(True)
    out = HERE.parents[1] / "outfits/town-guard.glb"
    result = bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", use_selection=True,
        export_animations=True, export_animation_mode="ACTIONS", export_rest_position_armature=True,
        export_force_sampling=False, export_optimize_animation_size=True, export_yup=True)
    assert "FINISHED" in result


def build(role):
    _,skin,_,hair,*clothes = CAST[role]
    rig = w.load_rig()
    # The exported palette is packed in linear space and sampled again as sRGB
    # in Godot. Lift midtones so faces stay readable in shadow under awnings.
    def midtones(color):
        return bytes(round(255*(v/255)**.67) for v in bytes.fromhex(color)).hex()
    w.COLORS.update(zip(("skin","ear","cheek","freckle"),map(midtones,SKIN[skin])))
    w.COLORS.update(zip(("brow","chestnut","lock","cocoa"),map(midtones,HAIR[hair])))
    w.COLORS["smile"] = "48202b" if skin>=3 else "783526"
    material = w.make_material()
    # Ship just the actions used by the actor. The Town crowd doesn't need
    # copies of every sport, vehicle and emote clip in the player library.
    clips = {"idle"}
    if role in ("gardener","mayor","host","dealer"):
        clips.add("interact-right")
    if role in ("regular","commuter","reader","dog-walker","hiker","dog-lover","sam"):
        clips.add("walk")
    if role in ("pip","scout","sunny"):
        clips.update(("walk","sprint","holding-right"))
    if role=="angler":
        clips.add("holding-right")
    if role=="salon-client":
        clips.add("sit")
    for action in list(bpy.data.actions):
        if action.name not in clips:
            bpy.data.actions.remove(action)
    assert set(bpy.data.actions.keys())==clips
    w.animate(rig)
    if role=="sam":
        guard(rig,material,*head(role))
        return
    body = players.wetsuit(rig) if role=="dive-master" else uniform(role,rig,*clothes)
    parts = [p.finish(rig,material) for p in (*head(role),body)]
    OUT.mkdir(exist_ok=True)
    w.export(OUT / (role+".glb"),[rig,*parts],True)


if __name__ == "__main__":
    for role in (sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else CAST):
        print("Building",role,flush=True)
        build(role)
