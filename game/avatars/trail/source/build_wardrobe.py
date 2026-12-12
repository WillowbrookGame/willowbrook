"""Modular wardrobe. Run in Blender from the project root, like build_walker.py."""
from pathlib import Path
import sys
import json
from math import cos, sin, tau

import bpy

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import build_walker as w

Part = w.Part
w.COLORS.update({
    'teal':'198e8e', 'lagoon':'30bfb7', 'mint':'9ae5c6', 'ice':'ecffef',
    'navy':'283967', 'ocean':'24579a', 'lake':'3d98d7', 'sky':'87d6fc',
    'plum':'653364', 'grape':'8748a5', 'lilac':'b87cdb', 'mist':'e2bbf4',
    'berry':'bc3455', 'rose':'f15c7c', 'petal':'ff97a1', 'blush':'ffd2bd',
    'forest':'22574d', 'moss':'508548', 'lime':'9bcd64', 'pear':'daf29d',
    'coffee':'65352e', 'boot':'985133', 'clay':'ca7342', 'biscuit':'efab65',
    'ink':'232d44', 'slate':'465274', 'smoke':'697c9b', 'pebble':'abbcc3',
})
assert len(w.COLORS) <= 64


def recolor(part, mapping):
    part.colors = [mapping.get(c, c) for c in part.colors]
    return part


def combine(name, *parts):
    out = Part(name, None)
    for part in parts:
        base = len(out.verts)
        out.faces.extend(tuple(i+base for i in f) for f in part.faces)
        out.colors.extend(part.colors)
        out.verts.extend(part.verts)
        out.weights.extend(part.weights)
    return out


def face(i, frames=True):
    p, _ = w.head(split=True)
    p.name = f"Face{i}"
    # Different cheek shapes, eye spacing, expressions and eyebrow silhouettes.
    width, spacing, height, grin = [
        (1,1,1,1), (1.025,1.06,.97,1.2), (.99,.94,.91,.83),
        (.975,.98,1.09,1.08), (1.02,1.035,1.05,1.2), (.98,.95,1.13,.95),
        (1.01,.96,1.06,1.12), (.98,1.02,.94,1.15), (1.02,1,.97,.92),
        (1.01,.95,1.1,1.2), (.98,1.03,1.08,.87), (1.02,.96,1,.93),
        (.98,1.04,1.04,.87), (1.015,.96,.92,1.07), (.97,1.03,1.12,1.18),
        (.975,1,1.12,1.2), (1.01,.95,1.02,.91), (1,1.04,1.08,1.14),
        (1.025,1,1.1,.88), (1,.98,.93,1.22), (.98,1.05,.97,1.02),
        (1.02,.97,1.03,1.09), (.985,1.04,1.11,1), (.99,.96,1.06,1.18)
    ][i]
    for poly,c in zip(p.faces, p.colors):
        if c in ('eye','light','brow','smile'):
            for idx in poly:
                v = p.verts[idx]
                if c == 'smile':
                    v.x *= grin
                    v.z += .002 if i in (1,4) else 0
                else:
                    v.x += (.055 if v.x>0 else -.055) * (spacing-1)
                    v.z = .447 + (v.z-.447)*height
                    v.y -= .001
    for v in p.verts:
        v.x *= width
    if i in (6,8,9,13,15,19,23):
        p.panel([(-18,409),(0,405),(18,409),(10,400),(0,397),(-10,400)],-142,5,'smile')
        p.panel([(-12,408),(0,406),(12,408),(8,404),(-8,404)],-143,3,'light')
    if i%6 >= 3:
        for s in (-1,1):
            x = s*(55*spacing*width+10)
            p.panel([(x,455),(x+s*10,460),(x+s*6,452),(x-3*s,449)],-140,6,'eye')
            p.oval((145*s,-17,407),(5,6,6),['gold','ice','rose'][i%6-3],6)
    if i == 2 and frames:
        # Thin round frames.
        for s in (-1,1):
            for k in range(12):
                a,b = tau*k/12,tau*(k+1)/12
                p.panel([(s*51+32*f*cos(t),447+31*f*sin(t))
                         for t,f in [(a,1),(b,1),(b,.84),(a,.84)]],-148,6,'ink')
        p.panel([(-21,450),(21,450),(21,444),(-21,444)],-147,5,'ink')
    return p


def hair(i, diving=False):
    # Keep the lower hair and ornaments with a hat. Only the crown is exchanged.
    _, p = w.head(split=True)
    p.name = f"Hair{i}"
    crown = Part(f"Crown{i}", "head")
    crown.rings([(508,149,156,0,6),(543,151,157,0,6),(577,129,137,0,8),
                 (598,84,93,0,10),(605,43,49,0,10)],'chestnut',16,.78)
    if i != 0:
        # Remove the trail walker's bangs and side locks, retaining the nape.
        p = Part(f"Hair{i}", "head")
        edge = [512,510,494,455,441,410,395,386,382,386,395,410,441,455,494,510]
        if i in (3,6,8,10):
            edge = [514,516,506,485,464,440,416,406,403,406,416,440,464,485,506]
        rows = []
        for r, t in [(.8,0),(.971,0),(1.012,.55),(.91,1)]:
            rows.append([(r*149*w.signed_power(sin(tau*j/16),.78),
                          6-r*156*w.signed_power(cos(tau*j/16),.78),
                          z+(537-z)*t+(11 if r==.8 else 0)) for j,z in enumerate(edge)])
        p.loft(rows,['cocoa','chestnut','chestnut'],caps=(False,False))
    if i in (1,4,6,7,9):
        side = -1 if i in (6,7) else 1
        p.panel([(side*x,z) for x,z in [(-121,513),(-70,528),(90,523),(116,496),
                   (76,507),(40,507),(-46,489),(-99,488),(-67,500),(-112,493)]],-152,33,'chestnut')
        p.panel([(side*x,z) for x,z in [(-98,503),(50,522),(-36,502),(-69,498)]],-154,4,'lock')
        for s in (-1,1):
            p.oval((s*121,-91,479),(21,25,38),'chestnut',7,s*.25)
    if i in (2,8):
        for k in range(13):
            a = tau*k/13
            p.oval((126*sin(a),-131*cos(a),505+8*cos(3*a)),(38,36,26+4*sin(a*4)),
                   'lock' if k%4==1 else 'chestnut',7)
            crown.oval((111*sin(a),-114*cos(a),553+8*sin(5*a)),(56,54,46),
                       'chestnut' if k%3 else 'lock',7)
        crown.oval((0,3,591),(115,119,35),'chestnut',9)
    if i==3:
        p.panel([(-96,522),(103,522),(97,500),(33,509),(24,501),(-93,507)],-145,14,'lock')
        for s in (-1,1):
            p.oval((138*s,-43,477),(14,32,27),'cocoa',7)
    if i==4:
        for k in range(7):
            crown.rings([(505,39,64,32*k-94,-66),(563,40,58,31*k-94,-67),
                         (633-13*abs(k-3),3,6,30*k-66,-80)],'lock' if k%3==2 else 'chestnut',6)
    if i==5:
        for k in range(6):
            x = k*35-92
            p.oval((x,-132+abs(x)*.24,510+6*cos(k*3)),(32,29,22+k%3*6),
                   'chestnut' if k%2 else 'lock',6,.6)
            crown.oval((x,-82,567+11*sin(k*4)),(37,55,46),'chestnut',7,.66)
    if i==11 or (i==6 and not diving):
        for s in ([0] if i==6 else [-1,1]):
            x,y = (0,155) if s==0 else (137*s,40)
            p.oval((x,y,452),(51,35,37),'rose' if not s else 'lagoon',8)
            p.rings([(351,26,25,x+s*59,y+39),(366,40,40,x+s*56,y+51),
                     (432,53,48,x+s*46,y+54),(471,47,42,x+s*30,y+40),
                     (483,26,27,x+s*20,y+27)],['lock','chestnut','chestnut','lock'],9)
    if i==8:
        for s in (-1,1):
            p.oval((s*144,58,450),(39,57,36),'chestnut',8)
            p.oval((s*158,60,450),(20,54,36),'lemon',7)
            for k in range(7):
                a = tau*k/7
                p.oval((s*(196+31*sin(a)),68+38*cos(a),439+20*sin(2*a)),(41,45,41),
                       'chestnut' if k%3 else 'lock',7)
    if i==9:
        for s in (-1,1):
            for k in range(5):
                p.oval((s*(147+k*7),36-6*k,444-24*k),(27,34,23),
                       'lock' if k%2 else 'chestnut',7,s*.35)
            p.oval((180*s,9,329),(20,22,14),'gold',6)
            p.oval((185*s,8,312),(22,25,20),'chestnut',7,s*.2)
    if i in (7,10):
        bottom = 333 if i==7 else 383
        for s in (-1,1):
            p.rings([(bottom,25,47,s*137,-12),(bottom+15,33,68,s*134,-14),
                     (461,29,87,s*126,-11),(498,24,74,s*123,-17)],
                    ['lock','chestnut','chestnut'],8,.77)
            p.oval((s*104,87,435),(54,60,93 if i==7 else 61),'chestnut',8)
        p.rings([(bottom+12,98,31,0,119),(405,128,49,0,107),
                 (466,114,45,0,99)],['cocoa','chestnut'],10)
    if i in (10,11):
        p.panel([(-113,529),(113,529),(106,496),(74,494),(66,502),
                 (61,494),(-78,495),(-85,502),(-91,495),(-112,497)],-149,31,'chestnut')
        p.panel([(-89,507),(-53,511),(-35,506),(-87,504)],-151,4,'lock')
        if i==10:
            for x,z in [(108,491),(114,481)]:
                p.oval((x,-144,z),(16,6,5),'gold',6)
    # Tuck the roots of the fringe into the cap band while keeping the tips
    # below the brim. The same profile fits under the bare crown.
    for v in p.verts:
        if v.z < .490:
            continue
        radius = ((v.x/.151)**2 + (v.y/.155)**2)**.5
        if radius > 1:
            tuck = min(1, (v.z-.490)/.016)
            factor = 1-tuck+tuck/radius
            v.x *= factor
            v.y *= factor
    if diving:
        # Tuck the lower hair above the harness in the head-up swim pose.
        for v in p.verts:
            if v.y > .07 and v.z < .44 and abs(v.x) < .125:
                blend = min(1, (v.y-.06)/.05) * min(1, (.145-abs(v.x))/.052)
                v.z += (.44-v.z)*blend
                v.y -= .023*blend
    if i==6 and diving:
        # Tie the ponytail up above the valves when the swimmer looks ahead.
        p.oval((0,121,564),(54,34,36),'rose',10)
        p.rings([(545,33,27,0,153),(563,56,45,0,164),(604,63,51,0,155),
                 (636,43,37,0,142),(645,21,22,0,140)],
                ['cocoa','chestnut','lock','chestnut'],10)
    return p, crown

def hats():
    sun = w.hat()
    sun.name = "Hat1"
    cap = Part("Hat2","head")
    cap.rings([(511,161,166),(524,165,168),(573,151,154),(609,99,101),(619,41,46)],
              ['navy','lake','lake','ocean'],12,.85)
    cap.oval((0,0,620),(16,16,10),'gold')
    cap.rings([(510,121,78,0,-143),(522,127,85,0,-145)],'ocean',12,.69)
    cap.panel([(-25,551),(-8,552),(0,574),(9,553),(27,553),(12,540),(17,525),
               (0,533),(-18,526),(-12,540)],-166,22,'lemon')
    knit = Part("Hat3","head")
    knit.rings([(510,157,164),(515,173,177),(549,171,177),(554,157,166),
                (573,158,166),(610,135,139),(633,69,74),(639,28,30)],
               ['plum','lilac','mist','grape','grape','lilac','mist'],14)
    knit.oval((0,0,653),(37,37,38),'mist',10)
    knit.panel([(55,521),(84,521),(85,546),(55,546)],-161,22,'ivory')
    knit.spot((70,-162,534),7,7,'rose')
    return [sun,cap,knit]


def outfits(i):
    palette = [
        ('brick','cuff','tomato','coral','denim','blue'),
        ('navy','ocean','lagoon','mint','navy','ocean'),
        ('coffee','amber','honey','lemon','forest','moss'),
        ('berry','rose','petal','blush','rose','berry'),
        ('plum','grape','lilac','mist','navy','ocean'),
        ('pine','teal','mint','ice','teal','lagoon'),
        ('berry','tomato','honey','lemon','ocean','lake'),
        ('forest','teal','lime','pear','coffee','clay'),
        ('ink','grape','navy','lilac','plum','grape')
    ][i]
    dark, trim, body, edge, pants, seam = palette
    jacket = w.jacket()
    if i:
        jacket = Part("Top","torso")
        jacket.rings([(175,104,79,0,12),(192,113,84,0,12),(204,116,87,0,12),
                      (282,106,77,0,13),(314,95,70,0,14),(331,73,58,0,12)],
                     [trim,edge,body,body,edge],10,.73)
        jacket.rings([(319,48,46),(369,46,43)],'skin',8,caps=(False,False))
        jacket.rings([(316,72,62,0,11),(330,80,67,0,11),(338,53,47,0,10)],
                     [trim,edge],10)
        if i==1:
            for z in (230,248):
                jacket.rings([(z,118,88,0,12),(z+9,117,88,0,12)],'ice',10,.73)
            jacket.panel([(-28,302),(26,302),(26,290),(1,261),(-14,261),(9,291),(-28,291)],-72,14,'navy')
        if i==2:
            jacket.panel([(-58,189),(-54,267),(53,267),(58,189)],-79,34,'moss')
            for s in (-1,1):
                jacket.panel([(s*33,259),(s*50,314),(s*70,314),(s*50,251)],-72,54,'moss')
                jacket.spot((s*43,-81,258),6,6,'lemon')
            jacket.panel([(-32,244),(32,244),(31,218),(0,208),(-31,218)],-81,4,'forest')
            jacket.spot((0,-83,228),10,10,'honey')
        if i==3:
            jacket.rings([(136,144,109,0,13),(146,144,109,0,13),(196,124,94,0,13),
                          (208,122,93,0,13)],['blush','rose','berry'],12,.77)
            for k in range(5):
                a = k*tau/5
                jacket.oval((21*sin(a),-78,265+21*cos(a)),(12,5,12),'linen',7)
            jacket.spot((0,-86,265),13,13,'honey')
        if i==4:
            jacket.rings([(308,86,76,0,12),(332,105,89,0,14),(351,74,60,0,16)],
                         ['grape','mist'],10)
            jacket.panel([(-50,208),(-32,239),(32,239),(50,208)],-79,17,'grape')
            for s in (-1,1):
                jacket.panel([(s*21,329),(s*26,327),(s*21,275),(s*17,275)],-77,25,'mist')
                jacket.oval((s*19,-79,274),(6,5,8),'gold',6)
        if i==5:
            jacket.panel([(-58,316),(58,316),(0,251)],-71,42,'pine')
            jacket.panel([(-46,313),(46,313),(0,270)],-73,8,'ice')
            jacket.panel([(-34,298),(0,283),(34,298),(30,266),(0,279),(-30,266)],-75,10,'tomato')
            for z in (215,233,251):
                jacket.spot((0,-79,z),5,5,'teal')
        if i==6:
            jacket.spot((0,-75,261),35,35,'tomato',14)
            for k,c in enumerate(('berry','rose','lemon')):
                z = 218+k*12
                jacket.rings([(z,116,87,0,12),(z+11,116,87,0,12)],c,10,.73)
        if i==7:
            jacket.oval((0,-76,259),(48,8,28),'teal',10)
            for s in (-1,1):
                jacket.oval((s*26,-78,281),(18,8,19),'teal',8)
                jacket.spot((s*26,-88,281),11,12,'ice')
                jacket.spot((s*27,-89,281),6,7,'ink')
            jacket.panel([(-19,258),(0,251),(19,258),(12,250),(0,246),(-12,250)],-86,4,'ink')
        if i==8:
            jacket.panel([(-55,220),(-12,270),(0,254),(24,278),(66,220)],-77,20,'grape')
            jacket.panel([(-12,270),(0,254),(-10,257),(-24,256)],-79,5,'ice')
            jacket.spot((-34,-74,287),16,16,'gold',12)
            for x,z in [(13,297),(41,288),(3,281),(-55,263)]:
                jacket.spot((x,-76,z),4,4,'ice',5)
    legs, _ = w.legs(split=True)
    bottom = combine("Bottom",w.shorts(), legs)
    recolor(bottom,{'denim':pants,'blue':seam,'tomato':trim})
    if i in (2,4,8):
        for s,side in [(1,'left'),(-1,'right')]:
            hip,knee = 'leg-'+side, 'knee-'+side
            bottom.rings([(54,42,42,s*84,28),(67,47,46,s*83,27),(94,49,48,s*82,26),
                          (133,55,60,s*72,22),(152,52,57,s*68,22)],
                         [seam,pants,pants,pants],8,.75,[knee,knee,{knee:.67,hip:.33},hip,hip])
    return combine(f"Outfit{i}",jacket,bottom), palette


def footwear(i):
    _, shoes = w.legs(split=True)
    shoes.name = f"Shoes{i}"
    if not i:
        return shoes
    recolor(shoes, dict(zip(('gum','sole','canvas','blue','sand','tomato'),[
        ('ink','ice','ocean','navy','mint','lagoon'),
        ('coffee','boot','clay','coffee','biscuit','gum'),
        ('berry','ice','petal','rose','linen','rose'),
        ('navy','ice','tomato','brick','lemon','coral'),
        ('coffee','amber','honey','lemon','amber','gold'),
        ('teal','mint','lime','leaf','ice','pear')][i-1])))
    for s,side in [(1,'left'),(-1,'right')]:
        shoes.joint = "ankle-"+side
        if i==2:
            shoes.rings([(34,50,51,83*s,24),(65,48,47,83*s,28),(72,49,48,83*s,28)],
                        ['boot','biscuit'],8,.71)
        if i==1:
            for z in (25,35):
                shoes.panel([(83*s-28,z),(83*s+28,z),(83*s+25,z+5),(83*s-23,z+5)],-50,16,'ice')
        if i==3:
            for sign in (-1,1):
                shoes.oval((83*s+sign*12,-39,42),(14,9,9),'berry',6)
            shoes.oval((83*s,-44,42),(7,7,7),'lemon',6)
        if i in (4,5):
            height = 62 if i==4 else 85
            shoes.rings([(30,51,55,83*s,20),(height,46,46,83*s,28),(height+8,48,48,83*s,28)],
                        ['tomato','ice'] if i==4 else ['honey','amber'],8,.71)
            if i==4:
                for z in (34,44,54):
                    shoes.panel([(83*s-20,z),(83*s+20,z),(83*s+20,z+5),(83*s-20,z+5)],-43,26,'ice')
        if i==6:
            for dx in (-17,17):
                shoes.oval((83*s+dx,-46,43),(11,12,11),'ice',7)
                shoes.oval((83*s+dx,-56,44),(5,4,6),'ink',6)
    return shoes


def backpack(i):
    p = w.pack()
    p.name = f"Bag{i}"
    if i==1:
        return p
    recolor(p,dict(zip(('tan','leather','honey','amber','gold','lemon','leaf'),
        [('navy','ink','lake','ocean','sky','ice','gold'),
         ('berry','plum','rose','berry','petal','blush','grape'),
         ('navy','ink','ocean','navy','sky','gold','ice'),
         ('ink','plum','tomato','brick','coral','ice','berry'),
         ('teal','forest','lime','leaf','pear','mint','forest')][i-2])))
    if i==2:
        for s in (1,-1):
            p.oval((s*88,120,226),(21,27,46),'navy')
            p.oval((s*88,120,260),(15,17,23),'mint')
        p.oval((0,161,296),(34,12,32),'navy',10)
        p.panel([(-20,296),(0,315),(22,296),(0,278)],178,-8,'lemon')
    elif i==4:
        p.rings([(255,21,18,0,172),(296,27,21,0,170),(327,19,15,0,166),(350,4,4,0,165)],
                ['ice','ice','tomato'],8)
        p.oval((0,190,294),(12,5,12),'lake')
        for s in (-1,1):
            p.panel([(s*19,287),(s*39,251),(s*17,261)],183,-17,'tomato')
        p.panel([(-15,255),(0,217),(15,255)],195,-11,'gold')
    elif i==5:
        p.oval((0,173,265),(77,34,73),'ink',10)
        for s in (-1,1):
            p.oval((s*39,190,260),(42,22,61),'tomato',9)
            for x,z in [(31,287),(55,262),(30,236)]:
                p.oval((s*x,211,z),(10,5,10),'ink',7)
    elif i==6:
        for s in (-1,1):
            p.oval((s*46,148,328),(30,21,27),'lime',8)
            p.oval((s*46,166,330),(19,9,18),'ice')
            p.oval((s*46,175,331),(10,5,11),'ink')
            p.oval((s*52,162,285),(14,6,8),'rose')
        p.panel([(-39,290),(0,279),(39,290),(21,276),(0,271),(-21,276)],170,-10,'forest')
    else:
        for s in (1,-1):
            p.oval((s*59,123,333),(25,22,23),'berry',7)
            p.oval((s*59,139,334),(13,9,13),'petal',7)
            p.oval((s*32,162,296),(8,7,10),'eye')
        p.oval((0,165,282),(28,12,20),'blush')
        p.oval((0,176,290),(11,5,7),'plum')
    return p


def build(target=None):
    rig = w.load_rig()
    material = w.make_material()
    parts = [face(i) for i in range(6)]
    for i in range(12):
        parts.extend(hair(i))
    parts.extend(hats())
    parts.extend(footwear(i) for i in range(4))
    parts.extend(backpack(i) for i in range(1,4))
    palettes = []
    for i in range(6):
        outfit, colors = outfits(i)
        parts.append(outfit)
        palettes.append(colors)
    # Bind both sleeve lengths to the same ordered bone names. The runtime
    # takes the inverse bind poses from the destination rig (skate or land).
    for reach in ("Sleeves","Skate"):
        for i,colors in enumerate(palettes):
            arms = w.arms(rig, skate=reach == "Skate")
            arms.name = reach+str(i)
            parts.append(recolor(arms,dict(zip(('brick','cuff','tomato','coral'), colors))))
    objects = [p.finish(rig, material) for p in parts]
    assert len(set(p.name for p in parts)) == len(parts)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in [rig,*objects]:
        obj.select_set(True)
    result = bpy.ops.export_scene.gltf(filepath=str(target or HERE/"wardrobe.glb"),
        export_format="GLB",use_selection=True,export_animations=False,
        export_rest_position_armature=True,export_yup=True)
    assert "FINISHED" in result
    if target:
        return
    (HERE/"swatches.json").write_text(json.dumps(list(w.COLORS.values()), indent=2)+"\n")
    # Open with the original walker's outfit on the animated land rig.
    w.animate(rig)
    for obj in objects:
        obj.hide_set(obj.name not in {"Face0","Hair0","Hat1","Outfit0","Shoes0","Sleeves0","Bag1"})
        obj.hide_render = obj.hide_get()
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            space = area.spaces.active
            space.overlay.show_overlays = False
            space.shading.type = "SOLID"
            space.shading.color_type = "TEXTURE"
            space.region_3d.view_location = (0,0,.32)
            space.region_3d.view_distance = 1.18
            space.region_3d.view_rotation = w.Vector((.35,1,-.18)).to_track_quat("-Z","Y")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE/"wardrobe.blend"), compress=True)


if __name__ == "__main__":
    build()
