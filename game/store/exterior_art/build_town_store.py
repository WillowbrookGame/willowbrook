"""Original Town Store exterior. Run: blender -b -t 4 -P build_town_store.py."""
import bpy, math, random, sys
from mathutils import Vector
from pathlib import Path
bpy.ops.wm.read_factory_settings(use_empty=True)
out=Path(__file__).resolve().parent
rng=random.Random(81)
def mat(name,c,rough=.84):
    m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1)
    p.inputs['Roughness'].default_value=rough
    return m
green=mat('Evergreen clapboard',(.105,.30,.22)); dark=mat('Forest green',(.052,.16,.123))
trim=mat('Warm ivory casing',(.91,.77,.53)); wood=mat('Honey oak porch',(.51,.30,.135))
brick=mat('Salmon brick',(.54,.21,.13)); mortar=mat('Old mortar',(.72,.43,.28))
roof=mat('Charcoal standing seam',(.14,.21,.19)); raised=mat('Roof edge and ribs',(.19,.27,.23))
glass=mat('Warm dark glass',(.098,.18,.167),.48); pane=mat('Sky reflection',(.29,.44,.42),.45)
kraft=mat('Brown parcel paper',(.67,.44,.235)); tape=mat('Paper labels',(.91,.71,.40))
yellow=mat('Harvest yellow enamel',(.94,.56,.09)); basalt=mat('Weathered freight stone',(.40,.39,.31))
apple=mat('Orchard red',(.68,.145,.05)); leaf=mat('Orchard green',(.29,.43,.13))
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

def front(n,x,z,w,h,m,y=3.442,d=.045):return box(n,x,y,z,w,d,h,m)
def side(n,y,z,w,h,m,x=3.229,d=.070):return box(n,x,y,z,d,w,h,m)
def roof_part(n,x0,x1,y0,y1,z0,z1,depth,m):
    return mesh(n,[(x0,y0,z0),(x1,y0,z1),(x1,y1,z1),(x0,y1,z0),(x0,y0,z0-depth),(x1,y0,z1-depth),(x1,y1,z1-depth),(x0,y1,z0-depth)],[(0,1,2,3),(7,6,5,4),(1,0,4,5),(2,1,5,6),(3,2,6,7),(0,3,7,4)],m)
# Blender +Y faces the existing door. No gameplay endpoints are authored in the mesh.
box('Store shell',0,0,2.79,6.40,6.78,5.58,green)
box('Red brick plinth',0,0,.31,6.45,6.81,.61,brick)
box('Limestone sill course',0,0,.63,6.49,6.84,.11,trim)
for k in range(15):
    z=.845+k*.31
    for sy in [-1,1]:box('Front and rear clapboard lip',0,sy*3.399,z,6.42,.046,.044,dark)
    for sx in [-1,1]:box('Flank clapboard lip',sx*3.207,0,z,.043,6.76,.046,dark)
for x in [-3.15,3.15]:
    for y in [-3.36,3.36]:box('Ivory quoin trim',x,y,3.13,.235,.235,4.99,trim)
for y in [-3.395,3.395]:
    mesh('Gable infill',[(-3.20,y,5.53),(3.20,y,5.53),(0,y,7.69)],[(2,1,0)] if y>0 else [(0,1,2)],green)
    for row in range(6):
        z=5.78+row*.25
        box('Gable lap line',0,y*1.002,z,max(.20,6.3*(7.69-z)/2.16),.035,.034,dark)
for x0,x1,z0,z1 in [(-3.42,0,5.61,7.79),(0,3.42,7.79,5.61)]:
    roof_part('Standing seam roof',x0,x1,-3.64,3.68,z0,z1,.16,roof)
    for i in range(1,8):
        y=-3.62+.90*i
        roof_part('Raised standing seam',x0,x1,y,y+.045,z0+.035,z1+.035,.042,raised)
    for y in [-3.66,3.655]:
        roof_part('Cream gable rake',x0,x1,y,y+.045,z0+.015,z1+.015,.183,trim)
rod('Ridge cap',(0,-3.64,7.785),(0,3.68,7.785),.115,raised,7)
box('Brick chimney',1.32,-1.85,7.78,.64,.78,1.85,brick)
for z in [7.42,7.66,7.9,8.14,8.38,8.62]:
    box('Chimney course',1.32,-1.85,z,.654,.794,.024,mortar)
box('Chimney crown',1.32,-1.85,8.75,.81,.94,.14,basalt)
box('Dark clay flue',1.32,-1.85,8.829,.42,.56,.02,dark)
# Warm window boxes and an intact, centered store entrance.
def win(x,h,w,z,shop=False):
    front('Ivory window casing',x,z,w+.19,h+.18,trim)
    front('Green inset',x,z,w,h,dark,y=3.496)
    front('Window glass',x,z,w-.15,h-.15,glass,y=3.527)
    front('Upper sky reflection',x-.17*w,z+.21*h,.37*w,.31*h,pane,y=3.553,d=.018)
    front('Oak display shelf',x,z-.33*h,w-.18,.22 if shop else .06,wood,y=3.556,d=.019)
    for a in [-.24,.24]:front('Window upright',x+a*w,z,.046,h-.08,trim,y=3.564,d=.03)
    front('Window transom',x,z+.25*h,w-.11,.048,trim,y=3.569,d=.031)
    front('Sill',x,z-h/2-.065,w+.26,.085,trim,y=3.525,d=.20)
for x in [-1.84,1.84]:win(x,1.95,1.65,1.80,True)
for x in [-1.70,1.70]:win(x,1.33,1.19,4.61)
win(0,1.04,1.04,6.46)
for y in [-1.90,0,2.0]:
    for z in [1.82,4.50]:
        side('Side ivory surround',y,z,1.36,1.56,trim)
        side('Side glass',y,z,1.16,1.34,glass,x=3.277)
        side('Side reflected sky',y+.20,z+.20,.33,.43,pane,x=3.32,d=.017)
        side('Side center bar',y,z,.05,1.39,trim,x=3.346,d=.034)
        side('Side sill',y,z-.76,1.43,.084,trim,x=3.28,d=.22)
for x in [-1.79,1.77]:
    box('Rear warehouse window frame',x,-3.43,4.55,1.10,.13,1.37,trim)
    box('Rear window glass',x,-3.505,4.55,.91,.06,1.16,glass)
    box('Rear sash',x,-3.543,4.55,.06,.035,1.17,trim)
front('Ivory doorway',0,1.39,1.47,2.79,trim)
front('Store door',0,1.32,1.26,2.57,dark,y=3.495,d=.10)
front('Glazed entry',0,1.63,.97,1.30,glass,y=3.554)
front('Near entry reflection',-.19,1.81,.29,.58,pane,y=3.579,d=.015)
front('Door kick',0,.49,1.00,.68,green,y=3.554)
front('Door handle',.43,1.19,.073,.29,yellow,y=3.608,d=.092)
front('Door threshold',0,.075,1.51,.15,wood,y=3.58,d=.39)
front('Town Store letter board',0,3.585,5.78,.67,dark,y=3.46,d=.15)
for z in [3.279,3.891]:front('Enamel sign border',0,z,5.72,.030,yellow,y=3.546,d=.018)
# Front entry canopy. The clear middle stays open and usable.
def awning(n,x0,x1,y0,y1,z0,z1,depth,m):
    return mesh(n,[(x0,y0,z0),(x1,y0,z0),(x1,y1,z1),(x0,y1,z1),(x0,y0,z0-depth),(x1,y0,z0-depth),(x1,y1,z1-depth),(x0,y1,z1-depth)],[(0,1,2,3),(7,6,5,4),(1,0,4,5),(2,1,5,6),(3,2,6,7),(0,3,7,4)],m)
awning('Copper-green front porch canopy',-3.25,3.25,3.38,4.78,3.21,2.89,.14,raised)
for x in [i*.42 for i in range(-7,8)]:
    awning('Porch roof rib',x,x+.032,3.39,4.76,3.242,2.922,.040,roof)
front('Front porch fascia',0,2.845,6.53,.18,trim,y=4.77,d=.13)
for x in [-3.03,3.03]:
    box('Square porch support',x,4.68,1.36,.16,.16,2.72,dark)
    box('Porch support foot',x,4.68,.20,.26,.27,.39,basalt)
    box('Porch support cap',x,4.68,2.72,.25,.25,.16,trim)
# Parcel bay on the west flank. The sign directs players to the same door.
box('Freight brick side wall',-6.16,.25,1.43,.25,4.56,2.86,brick)
box('Freight timber rear screen',-4.63,-1.95,1.45,3.15,.20,2.90,green)
box('Freight stone slab',-4.67,1.31,.038,3.08,6.02,.076,basalt)
for x in [-5.98,-3.30]:box('Freight slab edge',x,1.34,.076,.052,6.01,.013,trim)
box('Freight roof',-4.72,1.41,3.29,3.25,5.93,.25,roof)
box('Freight roof front cornice',-4.72,4.39,3.27,3.28,.17,.29,trim)
box('Freight rear cornice',-4.72,-1.55,3.27,3.28,.15,.29,trim)
for i in range(7):
    box('Freight roof rib',-6.23+i*.50,1.41,3.43,.046,5.86,.042,raised)
for x in [-6.18,-3.22]:
    box('Freight front post',x,4.235,1.64,.185,.185,3.17,dark)
    box('Freight post stone foot',x,4.235,.236,.26,.26,.32,basalt)
    box('Post head collar',x,4.235,3.02,.27,.27,.17,trim)
box('Freight sign backing',-4.70,4.38,2.965,2.74,.095,.46,dark)
for z in [2.754,3.176]:
    box('Freight enamel border',-4.70,4.433,z,2.66,.02,.025,yellow)
# Taper the freight apron into the existing public sidewalk, without touching the road.
mesh('Tapered loading apron',[(-6.10,4.30,.083),(-3.18,4.30,.083),(-3.56,5.99,.035),(-5.78,5.99,.035)],[(0,1,2,3)],basalt)
for i in range(1,5):
    f=i/5
    box('Loading apron paving joint',-4.65,4.30+1.69*f,.085-.048*f,2.92-.73*f,.018,.010,wood)
# Open-faced exterior parcel rack (display only); functional pickup remains indoors.
for x in [-5.74,-5.12,-4.50]:
    for y in [1.44,2.06]:
        box('Parcel rack frame',x,y,.76,.085,.085,1.40,dark)
for h in [.30,.77,1.23]:
    box('Parcel shelf plank',-5.12,1.75,h,1.30,.68,.075,wood)
    box('Parcel shelf rail',-5.12,2.09,h,1.34,.041,.085,dark)
for x,y,z,w,d,h in [(-5.40,1.75,.35,.43,.41,.28),(-4.86,1.79,.35,.38,.37,.29),(-5.42,1.72,.82,.36,.33,.30),(-4.89,1.71,.82,.41,.40,.23),(-5.37,1.72,1.28,.47,.38,.25),(-4.86,1.72,1.28,.30,.34,.30),(-5.63,3.12,.085,.56,.56,.43),(-5.55,3.13,.52,.41,.42,.29)]:
    box('Kraft parcel',x,y,z+h*.5,w,d,h,kraft)
    box('Paper parcel tape',x,y,z+h+.009,w*.16,d+.022,.022,tape)
    box('Address label',x-w*.12,y+d/2+.008,z+h*.66,w*.45,.016,h*.23,trim)
# Produce box below the opposite display window, to distinguish it from a workshop.
box('Apple crate base',2.47,4.04,.113,.88,.55,.19,wood)
for dx in [-.43,.43]:box('Apple crate side',2.47+dx,4.04,.24,.057,.59,.24,wood)
for dy in [-.27,.27]:
    for z in [.21,.34]:box('Apple crate slat',2.47,4.04+dy,z,.90,.057,.106,wood)
for x in [2.18,2.44,2.70]:
    for y in [3.90,4.13]:
        z=.31+rng.uniform(-.018,.029)
        rod('Red apple',(x,y,z),(x,y,z+.15),.103,apple,8,.087)
        rod('Apple leaf',(x,y,z+.14),(x+.059,y,z+.183),.017,leaf,6,.010)
# Delivery dock bumpers and side light.
for x in [-5.96,-3.49]:box('Wooden parking bumper',x,4.45,.12,.27,.23,.18,wood)
for x in [-2.72,2.73]:
    rod('Lantern arm',(x,3.47,2.71),(x,3.68,2.71),.025,dark,6)
    box('Lantern glass',x,3.69,2.56,.117,.116,.226,yellow)
    box('Lantern cap',x,3.69,2.68,.150,.155,.053,dark)
    box('Lantern base',x,3.69,2.44,.143,.142,.050,dark)
blend_dir=out.parent.parent.parent/'art-source'
if '--save-blend' in sys.argv:
    blend_dir.mkdir(exist_ok=True)
    (blend_dir/'.gdignore').touch()
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_dir/'Town-Store.blend'))
bpy.ops.object.select_all(action='DESELECT')
for m in parts:m.select_set(True)
bpy.context.view_layer.objects.active=parts[0]
bpy.ops.object.join()
model=bpy.context.object
model.name='TownStore_Original'
me=model.data
me.calc_loop_triangles()
print('TOWN_STORE_TRIANGLES',len(me.loop_triangles),'MATERIALS',len(me.materials))
bpy.ops.export_scene.gltf(filepath=str(out/'town-store.glb'),export_format='GLB',use_selection=True)
