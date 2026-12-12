"""Build the playable wardrobe with Blender --background --factory-startup
--python-exit-code 1 --python game/avatars/trail/source/export_parts.py.
Pass -- --portraits to also render the 18 new Family Desk thumbnails.
"""
from math import cos, sin, tau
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

book = json.loads((w.GAME / "network/browser/fashion.json").read_text())
colors = json.loads(subprocess.check_output(["node", "--input-type=module", "-e",
    "import {skin,hair} from './preview/kit.mjs'; console.log(JSON.stringify({skin,hair}))"], cwd=HERE))


def material(i):
    skin, dye, freckles = book["palette"][i]
    swatches = list(w.COLORS.values())
    swatches[:4], swatches[7:11] = colors["skin"][skin], colors["hair"][dye]
    if not freckles:
        swatches[3] = swatches[2]
    w.COLORS.update(zip(w.COLORS, swatches, strict=True))
    return w.make_material()


def star(p, x, y, z, radius, color):
    points = []
    for k in range(10):
        a, r = tau*k/10, radius*(.47 if k%2 else 1)
        points.append((x+r*sin(a), z+r*cos(a)))
    p.panel(points, y, 6 if y < 0 else -6, color)


def glasses(i):
    p = w.Part(f"Frames{i}", "head")
    color, power, width, rise = [
        ("ink",1,33,0), ("teal",.54,37,0), ("amber",.87,36,0),
        ("berry",.72,37,10), ("navy",.6,41,3)
    ][i-1]
    for s in (-1, 1):
        outline = []
        for k in range(16):
            a = tau*k/16
            x = w.signed_power(cos(a),power)
            z = 29*w.signed_power(sin(a),power)+rise*max(0,x)**3
            outline.append((s*(55+width*x),447+z))
        inner = [(s*55+(x-s*55)*.8,447+(z-447)*.8) for x,z in outline]
        for k in range(16):
            p.panel([outline[k-1],outline[k],inner[k],inner[k-1]], -155, 6, color)
        if i == 5:
            p.panel(inner,-152,4,"ink")
            p.panel([(s*x,z) for x,z in [(54,465),(67,465),(46,438),(35,438)]],-154,3,"slate")
        p.oval((s*(55+width),-155,452),(5,3,5),"gold" if i in (3,4) else "ice",6)
        # Temple arms slope back from the hinge towards the ears.
        p.loft([[(s*x,y,z) for x,z in [(a-3,444),(a+3,444),(a+3,451),(a-3,451)]]
                for a,y in [(52+width,-152),(135,-88),(142,-9)]],color)
    p.panel([(-25,453),(25,453),(25,446),(-25,446)],-153,6,color)
    return p


def haircut(i, diving=False):
    if i < 12:
        return kit.hair(i,diving)
    base = [1,3,10,6,5,11,1,3,7,9][i-12]
    p, top = kit.hair(base,diving)
    p.name, top.name = f"Hair{i}", f"Crown{i}"
    if i == 12:  # quiff
        for k in range(4):
            top.oval((k*37-61,-98,548+k*10),(44,60,58),"lock" if k==2 else "chestnut",8,.68)
    if i == 13:
        for k in range(11):
            a = tau*k/11
            x,y = 104*sin(a),-103*cos(a)
            top.oval((x,y,558),(36,39,55),"chestnut",7,.35)
            top.oval((x+24,y,600),(29,34,33),"lock" if k%3==1 else "chestnut",7)
            if y < -12:
                p.oval((x,-129+abs(x)*.21,502),(19,27,27),"chestnut",7,.32)
    if i in (14,18):
        for s in ([-1,1] if i == 14 else [0]):
            x = 118*s
            top.oval((x,26,586),(55,57,22),"lagoon",9)
            top.oval((x,29,617),(62,62,54),"chestnut",10)
            top.oval((x+8,18,639),(53,55,32),"lock",9)
    if i == 15:
        for k in range(15):
            a = tau*k/15
            top.oval((138*sin(a),-143*cos(a),547+7*sin(2*a)),(29,30,30),
                     "lock" if k%2 else "chestnut",7,.6)
        for s in (-1,1):
            star(p,s*105,-146,487,14,"honey")
    if i == 16:
        for k in range(3):
            top.rings([(516,64,87,k*45-60,-18),(576,58,74,k*40-55,-28),
                       (631-k*12,10,20,k*40+17,-33)],"chestnut" if k else "lock",8)
    if i == 17:
        for s in (-1,1):
            for dx in (-16,16):
                p.oval((s*150+dx,-21,463),(22,12,24),"rose",7,dx*.02)
            p.oval((s*150,-34,462),(10,8,11),"lemon")
    if i == 19:
        for k in range(10):
            a = tau*k/10
            top.oval((112*sin(a),-115*cos(a),556),(49,49,51),"chestnut",7)
            top.oval((68*sin(a),-70*cos(a),594+9*cos(3*a)),(48,46,43),
                     "lock" if k%4==0 else "chestnut",7)
    if i == 20:
        for s in (-1,1):
            for k in range(3):
                p.oval((s*(143+9*cos(k*3)),-45,444-k*37),(28,39,33),
                       "lock" if k==1 else "chestnut",7,s*.3)
        star(p,109,-147,482,16,"ice")
    if i == 21:
        for s in (-1,1):
            for k in range(5):
                p.oval((s*(141+4*k),-55,454-26*k),(21,25,22),
                       "lock" if k%2 else "chestnut",7,-s*.36)
            p.oval((s*158,-53,325),(16,21,15),"lagoon",6)
    return p, top


def hats():
    bucket = w.Part("Hat4","head")
    bucket.rings([(493,187,196),(504,189,197),(527,156,161),(549,156,161),
                  (590,142,148),(602,125,131)],["teal","lagoon","ice","lagoon","mint"],14,.82)
    star(bucket,0,-164,554,19,"honey")
    cat = w.Part("Hat5","head")
    cat.rings([(509,163,167),(535,165,169),(589,149,151),(615,111,119),(626,65,74)],
              ["berry","rose","rose","petal"],14)
    for s in (-1,1):
        cat.rings([(566,45,56,s*100,-21),(605,40,47,s*114,-24),(663,6,9,s*137,-39)],"rose",7)
        cat.panel([(s*91,597),(s*137,596),(s*132,640)],-72,34,"blush")
        cat.oval((s*35,-162,557),(7,5,10),"ink")
    cat.panel([(-9,552),(9,552),(0,543)],-166,6,"ivory")
    beret = w.Part("Hat6","head")
    beret.rings([(512,156,161),(529,159,166),(553,183,178,-12,2),
                 (586,169,152,-23,7),(611,122,103,-39,8),(623,42,38,-52,9)],
                ["navy","ocean","lake","lake","sky"],14)
    beret.oval((-54,7,627),(13,13,17),"navy")
    star(beret,66,-165,552,18,"lemon")
    return kit.hats()+[bucket,cat,beret]


def sleeves(rig,i,colors,skate=False):
    arms = w.arms(rig,skate=skate)
    arms.name = ("Skate" if skate else "Sleeves")+str(i)
    return kit.recolor(arms,dict(zip(("brick","cuff","tomato","coral"),colors)))


def pieces():
    rig = w.load_rig()
    people = range(len(book["names"]))
    mats = [material(i) for i in people]
    objects = [kit.face(i,frames=False).finish(rig,mats[i]) for i in people]
    parts = hats()+[players.wetsuit(rig)]
    outfits, shoes, _, bags, _, frames = map(len,book["items"])
    for i in range(outfits):
        outfit, palette = kit.outfits(i)
        parts += [outfit,sleeves(rig,i,palette),sleeves(rig,i,palette,True)]
    parts.extend(kit.footwear(i) for i in range(shoes))
    parts.extend(kit.backpack(i) for i in range(1,bags))
    parts.extend(glasses(i) for i in range(1,frames))
    for i in range(len(book["cuts"])):
        hair, crown = haircut(i)
        parts.extend([hair,crown])
        # Only ship alternate geometry for cuts that need clearance for the tank.
        if i in (6,7,15,20):
            tucked, _ = haircut(i,True)
            tucked.name = f"Dive{i}"
            parts.append(tucked)
    objects += [p.finish(rig,mats[0]) for p in parts]
    assert len(set(p.name for p in parts)) == len(parts)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in [rig,*objects]:
        obj.select_set(True)
    result = bpy.ops.export_scene.gltf(filepath=str(HERE.parent/"pieces.glb"),
        export_format="GLB",use_selection=True,export_animations=False,
        export_rest_position_armature=True,export_yup=True)
    assert "FINISHED" in result


def portrait(i):
    rig = w.load_rig()
    mat = material(i)
    outfit,shoe,hat,bag,cut,frames = map(int,book["defaults"][i])
    hair,crown = haircut(book["hair"][i][cut])
    clothes,palette = kit.outfits(outfit)
    parts = [kit.face(i,frames=False),hair,hats()[hat-1] if hat else crown,
             clothes,kit.footwear(shoe),sleeves(rig,outfit,palette)]
    if frames:
        parts.append(glasses(frames))
    if bag:
        parts.append(kit.backpack(bag))
    for part in parts:
        part.finish(rig,mat)
    w.animate(rig)
    players.portrait(rig,w.GAME.parent/"browser-preview/avatar-thumbs"/(book["characters"][i]+".webp"))


if __name__ == "__main__":
    pieces()
    if "--portraits" in sys.argv:
        for i in range(6,len(book["names"])):
            portrait(i)
