"""Original Willow Library exterior. Run: blender -b -P build_willow_library.py."""
import bpy, math, random, sys
from pathlib import Path
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
out=Path(__file__).resolve().parent
walk = '--walk-in' in sys.argv
random.seed(48)
def mat(name,c,r=.84):
    m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=r
    return m
brick=mat('Pomegranate brick',(.57,.224,.152));brick_hi=mat('Warm clay accents',(.67,.303,.209))
brick_dark=mat('Shadowed clinker accents',(.46,.160,.116));stone=mat('Cream limestone',(.84,.71,.53))
stone_shadow=mat('Carved limestone shadow',(.63,.49,.35));plinth=mat('Slate foundation',(.32,.31,.27))
blue=mat('Painted bookcloth blue',(.060,.16,.23));night=mat('Deep navy ink',(.035,.082,.122))
brass=mat('Soft brass',(.78,.50,.195),.65); glass=mat('Reading room glass',(.112,.28,.365),.47)
window_pale=mat('Sky in the clerestory',(.30,.49,.57),.43); warm=mat('Reading lamp glow',(.62,.38,.20))
clover=mat('Clover foliage',(.30,.46,.143)); rosemary=mat('Rosemary foliage',(.12,.31,.18))
petal=mat('Cream petals',(.94,.77,.53)); soil=mat('Dark garden soil',(.21,.14,.077))
parts=[]
def mesh(n,vs,fs,m):
    me=bpy.data.meshes.new(n);me.from_pydata(vs,[],fs);me.update()
    ob=bpy.data.objects.new(n,me);bpy.context.collection.objects.link(ob)
    ob.data.materials.append(m);parts.append(ob);return ob
def box(n,x,y,z,dx,dy,dz,m):
    a,b,c=dx/2,dy/2,dz/2
    vs=[(x+i*a,y+j*b,z+k*c) for i,j,k in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]]
    return mesh(n,vs,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],m)
def rod(n,a,b,r,m,sides=8,tip=None):
    a,b=Vector(a),Vector(b);ax=(b-a).normalized(); u=ax.cross(Vector((0,1,0)))
    if u.length<.01:u=ax.cross(Vector((1,0,0)))
    u.normalize(); v=ax.cross(u)
    verts=[]
    for p,rad in [(a,r),(b,tip if tip is not None else r)]:
        verts.extend([tuple(p+rad*(u*math.cos(k*math.tau/sides)+v*math.sin(k*math.tau/sides))) for k in range(sides)])
    return mesh(n,verts,[tuple(reversed(range(sides))),tuple(range(sides,2*sides))]+[(i,(i+1)%sides,(i+1)%sides+sides,i+sides) for i in range(sides)],m)

# +Z Godot is -Y in Blender. Preserve the Town entry at local X=-1.33.
def face(n,x,z,w,h,m,y=-2.674,d=.072):return box(n,x,y,z,w,d,h,m)
def side(n,y,z,w,h,m,x,d=.073):return box(n,x,y,z,d,w,h,m)
def xz_strip(n,left,right,base,rise,y,t,m,segments=14):
    # An elliptical arch with a real stone reveal, extruded from the wall.
    cx=(left+right)*.5;r=(right-left)*.5
    outside=[(cx+r*math.cos(i*math.pi/segments),base+rise*math.sin(i*math.pi/segments)) for i in range(segments+1)]
    inside=[(cx+(r-t)*math.cos(i*math.pi/segments),base+(rise-t)*math.sin(i*math.pi/segments)) for i in range(segments+1)]
    for i in range(segments):
        a,b=outside[i],outside[i+1];c,d=inside[i+1],inside[i]
        v=[(x,y,z) for x,z in [a,b,c,d]]+[(x,y+.09,z) for x,z in [a,b,c,d]]
        mesh(n,v,[(0,1,2,3),(7,6,5,4),(1,0,4,5),(2,1,5,6),(3,2,6,7),(0,3,7,4)],m)
def window_arch(x,w,z0,base,rise):
    y=-2.705
    # Window comes forward from the masonry; concentric layers remain opaque for tablet rendering.
    face('Tall brick reveal',x,(z0+base)/2,w+.32,base-z0,brick_dark,y)
    xz_strip('Brick arch ring',x-w*.5-.18,x+w*.5+.18,base,rise+.18,y-.045,.18,brick_hi)
    face('Stone arch legs left',x-w*.5+.025,(z0+base)/2,.15,base-z0,stone,y-.086)
    face('Stone arch legs right',x+w*.5-.025,(z0+base)/2,.15,base-z0,stone,y-.086)
    xz_strip('Limestone inner arch',x-w*.5,x+w*.5,base,rise,y-.14,.118,stone)
    r=w*.50-.10
    v=[(x+r*math.cos(i*math.pi/16),y-.108,base+(rise-.106)*math.sin(i*math.pi/16)) for i in range(17)]
    v.extend([(x-r,y-.108,z0+.07),(x+r,y-.108,z0+.07)])
    mesh('Inset tall window',v,[tuple(range(len(v)))],glass)
    face('Reflected sky',x-.17*w,z0+(base-z0)*.70,.31*w,(base-z0)*.31,window_pale,y-.128,d=.02)
    face('Amber bookshelf silhouettes',x,z0+.21,w-.26,.28,warm,y-.13,d=.02)
    for offset in [-.22,.22]:
        face('Vertical sash',x+offset*w,(z0+base+.30)/2,.050,base+.30-z0,blue,y-.155,d=.038)
    face('Arch spring transom',x,base-.065,w-.18,.055,blue,y-.162)
    face('Window belt sash',x,z0+1.0,w-.18,.05,blue,y-.162)
    face('Stone sill',x,z0-.037,w+.32,.105,stone,y-.14,d=.23)
# Main mass and flat roof, with limestone framing around the clay brick.
if walk:
    # Hollow walls behind the original front entrance. Leave an open reveal.
    for name,z,w,d,h,m in [('brick',2.84,10.,5.94,5.68,brick),
                         ('base',.24,10.09,6.03,.48,plinth),
                         ('skirt',.52,10.15,6.05,.13,stone_shadow),
                         ('sill',1.20,10.15,6.02,.12,stone)]:
        for x in [-w/2+.045,w/2-.045]:
            box(name,x,.36,z,.09,d,h,m)
        box(name,0,.36+d/2-.046,z,w,.092,h,m)
        for l,r in [(-w/2,-2.12),(-.54,w/2)]:
            box(name,(l+r)/2,.36-d/2+.053,z,r-l,.106,h,m)
    box('Header',-1.33,-2.55,4.18,1.59,.126,3.,brick)
else:
    box('Library brick core',0,.36,2.84,10.0,5.94,5.68,brick)
    box('Slate base',0,.36,.24,10.09,6.03,.48,plinth)
    box('Limestone lower skirt',0,.36,.52,10.15,6.05,.13,stone_shadow)
    box('Reading room sill belt',0,.36,1.20,10.15,6.02,.12,stone)
box('Cornice shadow',0,.36,5.16,10.20,6.12,.11,brick_dark)
box('Limestone cornice',0,.36,5.30,10.36,6.18,.20,stone)
box('Blue roof membrane',0,.36,5.625,10.22,6.10,.21,blue)
box('Light slate gravel',0,.36,5.733,9.82,5.70,.014,plinth)
for y in [-2.585,3.305]:
    box('Library parapet',0,y,5.95,10.25,.18,.48,brick)
    box('Limestone coping',0,y,6.202,10.35,.24,.102,stone)
for x in [-5.045,5.045]:
    box('Side parapet',x,.36,5.95,.17,5.89,.48,brick)
    box('Side coping',x,.36,6.202,.24,6.0,.102,stone)
for k in range(10):
    z=.75+k*.456
    for x in [-4.76,4.76]:
        face('Limestone corner quoin',x,z,.44 if k%2==0 else .31,.18,stone_shadow,y=-2.643,d=.045)
    # Selective accent bricks make the walls read without drawing every brick.
    for x in [-4.27,-2.72,2.92,4.44]:
        xp=x+(.13 if k%2 else -.10)
        face('Individual clay brick',xp,z+.019,.21,.105,brick_hi if (k+int(x))%4<2 else brick_dark,y=-2.622,d=.025)
# Entry pavilion and book relief, centered on the existing, slightly off-axis door.
entry=-1.33
if walk:
    for x in [entry-.986,entry+.986]:
        face('Reveal',x,1.35,.39,2.7,stone,y=-2.54,d=.53)
    face('Keystone',entry,4.045,2.37,2.78,stone,y=-2.59,d=.38)
else: face('Entry limestone pavilion',entry,2.73,2.37,5.41,stone,y=-2.652,d=.26)
leaf_start=len(parts)
face('Midnight double door',entry,1.35,1.56,2.64,blue,y=-2.835,d=.102)
for x in [entry-.385,entry+.385]:
    face('Door clear glass',x,1.62,.58,1.45,glass,y=-2.91,d=.045)
    face('Door glass reflection',x-.13,1.91,.15,.53,window_pale,y=-2.94,d=.023)
    face('Door kick panel',x,.39,.62,.50,night,y=-2.905)
    for z in [1.26,1.85]:face('Entry sash',x,z,.64,.041,blue,y=-2.94)
for x in [entry-.105,entry+.105]:face('Brass pull handle',x,1.18,.062,.34,brass,y=-2.96,d=.11)
if walk:
    leaves=parts[leaf_start:]
    del parts[leaf_start:]
    for sign in (-1,1):
        box('Inner oak panel',entry+sign*.385,-2.772,1.34,.74,.03,2.55,night)
        box('Inner glass',entry+sign*.385,-2.748,1.62,.58,.027,1.45,glass)
        box('Inner pull',entry+sign*.105,-2.70,1.18,.062,.09,.34,brass)
    leaves.extend(parts[leaf_start:])
    del parts[leaf_start:]
    bpy.ops.object.select_all(action='DESELECT')
    for item in leaves:item.select_set(True)
    bpy.context.view_layer.objects.active=leaves[0]
    bpy.ops.object.join()
    leaf=bpy.context.object
    leaf.name='DoorLeaf'
face('Entry lintel',entry,2.803,2.07,.17,stone_shadow,y=-2.85,d=.24)
face('Threshold',entry,.07,1.73,.14,stone_shadow,y=-2.85,d=.29)
for x in [entry-.98,entry+.98]:
    face('Entry limestone pilaster',x,1.55,.24,2.89,stone_shadow,y=-2.816,d=.222)
    face('Pilaster cap',x,2.96,.40,.16,stone,y=-2.859,d=.26)
    face('Brass entry sconce',x,2.52,.15,.29,brass,y=-2.956,d=.15)
    face('Sconce glass',x,2.50,.095,.17,warm,y=-3.045,d=.04)
face('Library stone name plate',entry,3.35,3.62,.58,night,y=-2.875,d=.20)
for h in [3.078,3.628]:face('Brass name plate rule',entry,h,3.55,.025,brass,y=-2.985,d=.021)
face('Pediment plinth',entry,5.13,3.47,.18,stone,y=-2.757,d=.42)
face('Pediment second tier',entry,5.66,3.06,1.0,stone,y=-2.757,d=.36)
face('Pediment third tier',entry,6.30,2.15,.53,stone,y=-2.747,d=.34)
face('Pediment coping',entry,6.61,2.29,.13,stone_shadow,y=-2.77,d=.36)
# Two shallow carved pages, seating the book emblem in the upper masonry.
for sd in [-1,1]:
    p=[(entry,-2.965,4.25),(entry+sd*.53,-2.969,4.36),(entry+sd*.53,-2.969,4.78),(entry,-2.965,4.65)]
    mesh('Open book emblem',p+[(x,y+.05,z) for x,y,z in p],[(0,1,2,3),(7,6,5,4),(1,0,4,5),(2,1,5,6),(3,2,6,7),(0,3,7,4)],brass)
    for i in range(3):
        z=4.37+i*.09
        rod('Book page engravings',(entry+sd*.09,-2.98,z),(entry+sd*.42,-2.98,z+.066),.012,night,5)
for x,w in [(-3.63,1.50),(.77,1.24),(2.46,1.24),(4.12,1.24)]:
    window_arch(x,w,1.29,3.71,.72)
for sx in [-1,1]:
    for y in [-1.11,.68,2.36]:
        side('Side tall stone frame',y,2.59,1.14,2.65,stone,sx*5.039)
        side('Side glass',y,2.59,.94,2.44,glass,sx*5.089)
        side('Side sash',y,2.59,.051,2.42,blue,sx*5.138)
        side('Side reflected sky',y-.20,3.08,.28,.58,window_pale,sx*5.138,.016)
        side('Stone sill',y,1.23,1.25,.095,stone_shadow,sx*5.109,.23)
for x in [-3.70,-1.22,1.22,3.69]:
    box('Rear limestone frame',x,3.36,2.99,1.31,.12,2.56,stone)
    box('Rear glass',x,3.435,2.99,1.12,.077,2.36,glass)
    box('Rear mullion',x,3.482,2.99,.045,.04,2.40,blue)
# Distinct raised reading-room skylight; leaves a broad unobstructed landing strip.
box('Clerestory base',1.75,1.31,5.91,4.85,2.19,.348,stone_shadow)
box('Clerestory brick monitor',1.75,1.31,6.32,4.68,2.02,.74,brick)
box('Clerestory seam roof',1.75,1.31,6.78,4.92,2.23,.23,blue)
for i in range(10):
    box('Clerestory ribs',-.55+i*.51,1.31,6.915,.039,2.2,.047,night)
for x in [-.12,1.09,2.33,3.55]:
    box('Roof monitor casement',x,.283,6.37,.91,.087,.59,stone)
    box('Roof monitor glass',x,.231,6.37,.79,.069,.45,window_pale)
    box('Roof monitor upright',x,.18,6.36,.048,.037,.50,blue)
# Reading garden / book return are facades only; keep the delivery handoff outside clear.
box('Book drop foot',4.21,-3.52,.09,.74,.60,.18,plinth)
box('Book drop painted box',4.21,-3.52,.69,.67,.55,1.08,blue)
box('Book drop rain cap',4.21,-3.52,1.26,.75,.60,.12,blue)
box('Book slot',4.21,-3.824,.94,.44,.067,.071,night)
box('Book slot brass hood',4.21,-3.843,1.013,.46,.098,.042,brass)
for x in [-4.61,2.29]:
    box('Window garden stone trough',x,-2.905,.31,.65,.49,.60,stone_shadow)
    box('Trough limestone top',x,-2.905,.57,.73,.57,.099,stone)
    box('Planter soil inset',x,-2.905,.628,.61,.44,.024,soil)
    for i in range(11):
        px=x+random.uniform(-.27,.27);py=-2.905+random.uniform(-.19,.19);h=random.uniform(.15,.32)
        rod('Rosemary leaves',(px,py,.636),(px+random.uniform(-.09,.09),py,.635+h),.057,rosemary if i%2 else clover,5,.009)
        if i%4==0:rod('Cream flower',(px,py,.68+h),(px,py,.72+h),.045,petal,6,.018)
if walk:
    # Stretch only the wings and the back. Door, lettering and book drop
    # stay at their authored Town locations.
    for item in parts:
        if item.name.startswith(('Book drop','Book slot','Window garden','Trough','Planter','Rosemary','Cream flower')):continue
        for v in item.data.vertices:
            x,y,z=v.co
            if x < -2.85:v.co.x=-2.85+(x+2.85)*5.68/2.15
            if x > .22:v.co.x=.22+(x-.22)*5.65/4.78
            if y > -2.35:v.co.y=-2.35+(y+2.35)*10.85/5.68
if '--save-blend' in sys.argv:
    src=out.parent.parent.parent/'art-source'
    src.mkdir(exist_ok=True);(src/'.gdignore').touch()
    bpy.ops.wm.save_as_mainfile(filepath=str(src/'Willow-Library.blend'))
bpy.ops.object.select_all(action='DESELECT')
for item in parts:item.select_set(True)
bpy.context.view_layer.objects.active=parts[0]
bpy.ops.object.join()
model=bpy.context.object;model.name='WillowLibrary_Original'
model.data.calc_loop_triangles()
print('WILLOW_LIBRARY_TRIANGLES',len(model.data.loop_triangles),'MATERIALS',len(model.data.materials))
if walk:leaf.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(out/('walk-in-library.glb' if walk else 'willow-library.glb')),export_format='GLB',use_selection=True)
