"""Rebuild the Community Garden GLB with Blender; -- --blend PATH saves editable source."""
import argparse, math, os, random, sys
from collections import defaultdict
import bpy
from mathutils import Vector

args = argparse.ArgumentParser()
args.add_argument("--blend")
args.add_argument("--render")
options = args.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
out = os.path.dirname(os.path.abspath(__file__))
rng = random.Random(808)
sin, cos, pi = math.sin, math.cos, math.pi
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
palette = {
    "Mulch":"87654a","Path fines":"baa581","Stone biscuit":"decaaa","Stone honey":"c3af8e","Stone grey":"ada68e",
    "Cedar":"935a36","Cedar sun":"b1784e","Cedar end":"75492f","Iron":"4d5550",
    "Loam":"50382e","Ridge":"654938","Compost":"79604a","Sage paint":"37685b","Cream":"ffdf9a",
    "Leaf shadow":"287447","Leaf light":"5f9f4d","Leaf lime":"8ab851","Leaf cool":"4d8c60",
    "Leaf purple":"874564","Leaf wine":"a7556d","Vein":"a7bb63","Stem":"48754a",
    "Tomato":"e64335","Tomato blush":"f77442","Stem fruit":"2a5736","Carrot":"ed872f","Carrot gold":"ffb54a",
    "Melon green":"477746","Melon stripe":"8abc4e","Melon dark":"38683e","Cantaloupe":"d5ab73",
    "Melon rib":"efd29b","Basket":"b68b5a","Can enamel":"579990","Can glint":"8ec6b0"
}
materials = {}
def linear(x):
    return x/12.92 if x <= .04045 else ((x+.055)/1.055)**2.4
for name, rgb in palette.items():
    m = bpy.data.materials.new(name)
    c = tuple(linear(int(rgb[i:i+2],16)/255) for i in (0,2,4))+(1,)
    m.diffuse_color = c
    m.use_nodes = True
    shader = m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = c
    shader.inputs["Roughness"].default_value = .85
    materials[name] = m

group = ""
parts = defaultdict(lambda: ([], [], []))
def geo(vertices, faces, mats):
    vs, fs, ms = parts[group]
    first = len(vs)
    vs.extend((x,-z,h) for x,z,h in vertices)
    fs.extend(tuple(first+i for i in f) for f in faces)
    ms.extend([mats]*len(faces) if isinstance(mats,str) else mats)

def slab(x,z,h,w,d,t,m,angle=0,bevel=.03):
    b = min(bevel,w*.2,d*.2)
    corners = [(-w/2+b,-d/2),(w/2-b,-d/2),(w/2,-d/2+b),(w/2,d/2-b),(w/2-b,d/2),(-w/2+b,d/2),(-w/2,d/2-b),(-w/2,-d/2+b)]
    layers = [(h-t*.5,.97),(h+t*.38,1),(h+t*.5,.92)]
    vs = [(x+s*(a*cos(angle)-c*sin(angle)),z+s*(a*sin(angle)+c*cos(angle)),y) for y,s in layers for a,c in corners]
    faces = [tuple(range(8)),tuple(reversed(range(16,24)))]
    for k in (0,8):
        for i in range(8):
            j=(i+1)%8
            faces.append((k+j,k+i,k+i+8,k+j+8))
    geo(vs,faces,m)

def rod(a,b,r,m,n=6,tip=None):
    va,vb = Vector(a),Vector(b)
    axis = (vb-va).normalized()
    u = axis.cross(Vector((0,0,1)) if abs(axis.z)<.95 else Vector((1,0,0))).normalized()
    v = axis.cross(u)
    vs = [tuple(o + (cos(2*pi*i/n)*u + sin(2*pi*i/n)*v)*rad) for o,rad in ((va,r),(vb,r if tip is None else tip)) for i in range(n)]
    fs = [tuple(range(n)),tuple(reversed(range(n,n*2)))] + [(i,n+i,n+(i+1)%n,(i+1)%n) for i in range(n)]
    geo(vs,fs,m)

def fruit(x,z,h,rx,rz,ry,m,alt=None,typ="plain"):
    n,rings=(24,8) if typ in ("melon","cantaloupe") else (10,6)
    vs=[(x,z,h+ry)]
    for j in range(1,rings):
        th=pi*j/rings
        for i in range(n):
            a=2*pi*i/n
            wobble=1+(.033 if typ=="cantaloupe" else .012)*cos(8*a)
            vs.append((x+rx*sin(th)*cos(a)*wobble,z+rz*sin(th)*sin(a)*wobble,h+ry*cos(th)))
    bot=len(vs)
    vs.append((x,z,h-ry))
    fs=[]; ms=[]
    for i in range(n):
        j=(i+1)%n
        stripe=((i+(1 if typ=="melon" else 0))%4<2) if typ=="melon" else (i%3==0)
        color=alt if alt and stripe else m
        fs.append((0,1+j,1+i)); ms.append(color)
        for k in range(rings-2):
            u=1+k*n
            fs.append((u+i,u+j,u+j+n,u+i+n)); ms.append(color)
        u=1+(rings-2)*n
        fs.append((u+i,u+j,bot)); ms.append(color)
    geo(vs,fs,ms)

def leaf(x,z,h,a,length,width,rise,pair=("Leaf light","Leaf shadow"),lobed=False):
    # Folded midrib and ruffled profile give the plants readable silhouettes.
    section=[(0,0),(.19,.52),(.39,.91),(.57,.74 if lobed else 1),(.74,.86),(.91,.40),(1,0)]
    vs=[]
    for t,w in section:
        mid=h+rise*t+length*.20*sin(pi*t)
        for j in (-1,0,1):
            off=j*width*w
            vs.append((x+cos(a)*t*length-sin(a)*off,z+sin(a)*t*length+cos(a)*off,mid-abs(j)*w*width*.49+sin(t*22)*w*width*.14*abs(j)))
    fs=[]; ms=[]
    for i in range(6):
        k=i*3
        fs.extend([(k,k+3,k+4,k+1),(k+1,k+4,k+5,k+2)])
        ms.extend(pair)
    geo(vs,fs,ms)
    if lobed:
        for t in (.32,.57):
            c=(x+cos(a)*t*length,z+sin(a)*t*length,h+rise*t+length*.20*sin(pi*t)+.004)
            rod(c,(c[0]+cos(a)*length*.19,c[1]+sin(a)*length*.19,c[2]+rise*.19),.007,"Vein",4,tip=.003)

group="Pavers and paths"
slab(0,0,.022,10.9,8.96,.032,"Mulch",bevel=.29)
slab(0,-4.74,.028,2.46,5.72,.045,"Path fines",bevel=.38)
for j in range(15):
    z=-7.25+j*.75
    for i in (-1,0,1):
        if z>2.8 and i!=0: continue
        x=.76*i+rng.uniform(-.055,.055)
        slab(x,z,.05,rng.uniform(.64,.72),rng.uniform(.62,.70),.075,rng.choice(("Stone biscuit","Stone honey","Stone grey")),rng.uniform(-.055,.055),rng.uniform(.08,.16))
for side in (-1,1):
    for i in range(30):
        x=side*rng.uniform(1.21,4.95)
        z=rng.choice((rng.uniform(-3.9,-3.0),rng.uniform(3.0,4.2)))
        slab(x,z,.05,rng.uniform(.05,.17),rng.uniform(.06,.17),.045,rng.choice(("Path fines","Stone honey","Mulch")),rng.random()*pi)

# Low cobbles frame the mulch without closing off either end of the walking aisle.
for side in (-1,1):
    for k in range(17):
        slab(side*(5.34+rng.uniform(-.035,.03)),-4.20+k*.52,.063,.30,rng.uniform(.40,.52),.13,rng.choice(("Stone honey","Stone grey","Path fines")),rng.uniform(-.14,.14),.085)
    for k in range(8):
        slab(side*(1.55+k*.52),4.34+rng.uniform(-.035,.03),.064,rng.uniform(.40,.51),.30,.13,rng.choice(("Stone honey","Stone grey","Path fines")),rng.uniform(-.14,.14),.085)

def frame(x):
    slab(x,0,.24,2.02,5.02,.26,"Loam")
    for side in (-1,1):
        for h in (.10,.27):
            slab(x+1.015*side,0,h,.16,5.19,.15,"Cedar" if h<.2 else "Cedar sun",bevel=.023)
            slab(x,2.51*side,h,2.10,.17,.15,"Cedar",bevel=.024)
        for z in (-2.49,0,2.49):
            slab(x+side*.98,z,.187,.23,.22,.374,"Cedar end",bevel=.025)
            for h in (.13,.29):
                for dz in (-.049,.049):
                    rod((x+side*1.09,z+dz,h),(x+side*1.097,z+dz,h),.022,"Iron",6)
    for off in (-.57,0,.57):
        points=[]
        for i in range(18):
            z=-2.32+i*4.64/17
            points.append((x+off+sin(z*2.8)*.04,z,.375))
        for a,b in zip(points,points[1:]):
            rod(a,b,.065,"Ridge",5)
    for i in range(38):
        slab(x+rng.uniform(-.85,.85),rng.uniform(-2.4,2.4),.373,.09,.066,.035,rng.choice(("Loam","Ridge","Compost")),rng.random()*pi)

group="Cedar vegetable beds"
frame(-3)
frame(3)

group="Tomatoes on stakes"
for z in (-1.85,-.98,-.10):
    x=-3.35
    rod((x-.12,z,.36),(x-.15,z+.06,1.66),.033,"Cedar sun")
    points=[(x,z,.37),(x+.11,z-.06,.76),(x-.08,z+.05,1.17),(x-.04,z+.07,1.43)]
    for a,b in zip(points,points[1:]):
        rod(a,b,.027,"Stem",tip=.016)
    for j in range(8):
        h=.64+j*.092
        a=j*2.39 + z
        leaf(x,z,h,a,.35,.083,.04,lobed=True)
        leaf(x+cos(a)*.19,z+sin(a)*.19,h+.045,a+.62,.20,.065,.03)
    for j in range(6):
        a=j*2.39
        tx=x+cos(a)*rng.uniform(.16,.36); tz=z+sin(a)*rng.uniform(.12,.25)
        h=.68+.09*j
        rod((x,z,h+.10),(tx,tz,h+.10),.013,"Stem",5)
        fruit(tx,tz,h,.115,.106,.105,"Tomato", "Tomato blush" if j%3==0 else None)
        for k in range(5):
            leaf(tx,tz,h+.103,k*2*pi/5,.082,.021,-.028,("Stem fruit","Leaf shadow"))

group="Leafy greens and carrot tops"
for i,z in enumerate((-1.87,-1.23,-.59,.05,.75,1.5,2.12)):
    x=-2.46 if i<4 else -3.48
    for j in range(13):
        a=j*2.399+z
        pair=("Leaf wine","Leaf purple") if i%3==1 else ("Leaf light","Leaf shadow")
        leaf(x,z,.406,a,.19+.22*(j/13),.07+.043*(j/13),.11-.035*(j/13),pair)
for z in (.67,1.20,1.70,2.20):
    for x in (-2.85,-2.43):
        fruit(x,z,.429,.067,.067,.089,"Carrot","Carrot gold")
        for i in range(5):
            a=i*2.4
            leaf(x,z,.49,a,.17,.031,.13,("Leaf lime","Leaf cool"),True)

group="Watermelon vines"
for row,z0 in enumerate((-1.81,-.73,.37)):
    x0=3.13+row*.08
    nodes=[(x0+sin(i*.61+row)*.63,z0+cos(i*.54+row)*.35,.42+sin(i*.53)**2*.06) for i in range(12)]
    for a,b in zip(nodes,nodes[1:]):
        rod(a,b,.021,"Stem",tip=.018)
    for i,(x,z,h) in enumerate(nodes):
        a=2.4*i+row
        leaf(x,z,h,a,.23+rng.random()*.22,.083+rng.random()*.077,.035,("Leaf cool","Leaf shadow"),True)
    fruit(2.66+row*.12,z0+.12,.61,.32,.39,.25,"Melon green","Melon stripe","melon")
    fruit(3.48,z0-.12,.55,.22,.25,.186,"Melon dark","Melon stripe","melon")
for i,(x,z) in enumerate(((2.45,1.35),(3.42,1.39),(2.84,2.08),(3.54,2.13))):
    fruit(x,z,.55,.215,.24,.20,"Cantaloupe","Melon rib","cantaloupe")
    for j in range(4):
        leaf(x+.10,z+.15,.45,i+j*1.9,.34,.13,.055,("Leaf light","Leaf shadow"),True)

group="Garden sign and trail details"
# Reserving the sign title for Godot's existing Label3D keeps the world font consistent.
for x in (-4.35,-1.25):
    slab(x,-4.31,.885,.15,.17,1.77,"Cedar end")
    slab(x,-4.31,1.82,.24,.24,.12,"Cedar sun")
slab(-2.8,-4.35,1.63,3.96,.19,.68,"Cedar sun",bevel=.16)
slab(-2.8,-4.46,1.63,3.72,.055,.51,"Sage paint",bevel=.14)
for x in (-4.48,-1.12):
    rod((x,-4.498,1.63),(x,-4.525,1.63),.048,"Cream",8)
for x,z,angle in ((-3.11,-2.37,.03),(3.18,-2.37,-.05)):
    rod((x,z,.39),(x,z-.05,.88),.037,"Cedar end",5)
    slab(x,z-.065,.88,.44,.10,.25,"Sage paint",angle,bevel=.045)
    if x<0:
        fruit(x,z-.126,.88,.103,.035,.079,"Tomato","Tomato blush")
    else:
        fruit(x,z-.126,.88,.129,.039,.082,"Melon green","Melon stripe","melon")
# Enamel watering can with rolled rim, spout and an open loop handle, tucked in a bed.
cx,cz=-3.56,-2.08
rod((cx,cz,.403),(cx,cz,.67),.151,"Can enamel",14,tip=.123)
rod((cx,cz,.66),(cx,cz,.69),.127,"Can glint",14)
rod((cx,cz,.687),(cx,cz,.697),.091,"Iron",12)
rod((cx+.10,cz,.49),(cx+.40,cz-.07,.74),.052,"Can enamel",10,tip=.034)
rod((cx+.38,cz-.067,.725),(cx+.44,cz-.08,.77),.073,"Can glint",12)
handle=[(cx-.115-.166*sin(j*pi/8),cz,.54-.12*cos(j*pi/8)) for j in range(9)]
for a,b in zip(handle,handle[1:]):
    rod(a,b,.021,"Can glint",7)
# A slatted harvest box tucked within the western bed, outside the aisle.
x,z=-3.42,2.03
slab(x,z,.41,.58,.58,.08,"Cedar end")
for side in (-1,1):
    for h in (.48,.59):
        slab(x+side*.26,z,h,.07,.57,.084,"Basket")
        slab(x,z+side*.26,h,.56,.07,.084,"Cedar sun")
for dx,dz in ((-.12,-.1),(.1,.08),(.12,-.12),(-.09,.12)):
    fruit(x+dx,z+dz,.57,.10,.10,.10,"Tomato","Tomato blush")

import bmesh
for name,(vertices,faces,colors) in parts.items():
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(vertices,[],faces)
    mesh.update()
    names=list(dict.fromkeys(colors))
    for n in names: mesh.materials.append(materials[n])
    lookup={n:i for i,n in enumerate(names)}
    for poly,c in zip(mesh.polygons,colors): poly.material_index=lookup[c]
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(out,"community-garden.glb"),export_format="GLB",use_selection=True,export_cameras=False,export_lights=False)
if options.blend:
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(options.blend))
if options.render:
    scene=bpy.context.scene
    bpy.ops.object.camera_add(location=(7.9,11.5,9.5))
    camera=bpy.context.object
    camera.rotation_euler=(Vector((0,1.15,.25))-camera.location).to_track_quat("-Z","Y").to_euler()
    camera.data.type="ORTHO"
    camera.data.ortho_scale=14.4
    scene.camera=camera
    scene.render.engine="BLENDER_WORKBENCH"
    scene.display.shading.light="STUDIO"
    scene.display.shading.studiolight_rotate_z=.4
    scene.display.shading.color_type="MATERIAL"
    scene.display.shading.show_cavity=True
    scene.display.shading.cavity_type="BOTH"
    scene.display.shading.show_shadows=True
    scene.render.resolution_x=1200
    scene.render.resolution_y=900
    scene.render.resolution_percentage=100
    scene.render.filepath=os.path.abspath(options.render)
    bpy.ops.render.render(write_still=True)
