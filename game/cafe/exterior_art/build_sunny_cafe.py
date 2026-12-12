"""Build the original Sunny Cafe model with Blender 5.x: blender -b -t 4 -P build_sunny_cafe.py."""
import bpy, math, random, sys
from mathutils import Vector
from pathlib import Path
bpy.ops.wm.read_factory_settings(use_empty=True)
out=Path(__file__).resolve().parent
rng=random.Random(24)
def mat(name,c,rough=.85,metal=0):
    m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1)
    p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    return m
cream=mat('Vanilla limestone',(.82,.66,.43)); light=mat('Ivory trim',(.92,.80,.56))
base=mat('Honey stone',(.53,.34,.19)); joint=mat('Brick joint',(.63,.47,.28))
brick=[mat('Cream brick '+str(i),c) for i,c in enumerate([(.77,.59,.375),(.88,.72,.50),(.72,.53,.33)])]
teal=mat('Juniper painted wood',(.041,.18,.16)); frame=mat('Deep spruce',(.023,.078,.073))
gold=mat('Marigold canvas',(.95,.49,.045)); linen=mat('Cream canvas',(.98,.85,.60))
brass=mat('Warm brass',(.78,.43,.09),.56,.24); rust=mat('Terracotta',(.48,.19,.10))
roof=mat('Moss slate',(.12,.17,.16)); gravel=mat('Roof gravel',(.25,.28,.22))
glass=mat('Smoky blue window',(.105,.24,.27),.41); pane=mat('Window reflected sky',(.23,.43,.44),.45)
amber=mat('Warm cafe interior',(.53,.28,.12)); dark=mat('Interior shadow',(.055,.095,.088))
wood=mat('Oak patio furniture',(.50,.26,.115)); pavers=mat('Patio sand',(.59,.47,.34))
seam=mat('Paver seam',(.44,.34,.24)); leaf=mat('Herb green',(.22,.37,.08))
leaf2=mat('Herb light',(.37,.48,.13)); white=mat('Petal cream',(.98,.76,.42))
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
def front(n,x,z,w,h,m,y=3.265,d=.055):
    return box(n,x,y,z,w,d,h,m)
def side(n,y,z,w,h,m,x=3.249,d=.06):
    return box(n,x,y,z,d,w,h,m)
# Main masonry box: Blender +Y faces the original door at Godot local Z=-3.22.
box('Masonry shell',0,0,3.60,6.42,6.40,7.20,cream)
box('Stone footing',0,0,.17,6.48,6.44,.34,base)
box('Sill string course',0,0,3.95,6.5,6.48,.13,light)
box('Rusticated sill course',0,0,.49,6.47,6.45,.09,light)
box('Cornice shadow',0,0,7.05,6.54,6.52,.13,base)
box('Cornice stone',0,0,7.16,6.63,6.56,.17,light)
box('Walkable roof membrane',0,0,7.23,6.50,6.50,.26,roof)
box('Roof inset',0,0,7.367,6.06,5.98,.013,gravel)
for sy in [-1,1]:
    box('Roof parapet',0,sy*3.15,7.57,6.49,.18,.46,cream)
    box('Roof coping',0,sy*3.15,7.815,6.54,.23,.075,light)
for sx in [-1,1]:
    box('Roof parapet',sx*3.15,0,7.57,.18,6.2,.46,cream)
    box('Roof coping',sx*3.15,0,7.815,.23,6.23,.075,light)
# Rear upper step with small vent and shallow secondary roof.
box('Rear bakehouse monitor',.37,-1.35,8.13,3.96,2.80,1.56,cream)
box('Monitor eave',.37,-1.35,8.88,4.18,2.98,.13,base)
box('Monitor usable flat roof',.37,-1.35,8.995,4.30,3.04,.20,roof)
for x in [-.91,.37,1.65]:
    front('Clerestory frame',x,8.17,.93,.73,teal,y=.075)
    front('Bakehouse glass',x,8.17,.76,.54,glass,y=.116,d=.035)
    front('Clerestory mullion',x,8.17,.048,.54,light,y=.14,d=.035)
box('Brick chimney',-1.06,-2.16,9.56,.63,.61,1.00,rust)
for z in [9.22,9.43,9.66]:
    box('Chimney grout',-1.06,-2.16,z,.648,.628,.027,base)
box('Chimney lip',-1.06,-2.16,10.10,.78,.76,.15,base)
for x in [-1.22,-.9]:
    box('Dark chimney throat',x,-2.16,10.184,.208,.43,.02,dark)
# Brick accents are grouped at the edges rather than adding geometry to every wall.
for zrow in range(20):
    z=.70+zrow*.31
    for x in [-3.06,3.06]:
        w=.26 if zrow%2 else .38
        front('Corner quoin',x,z,w,.255,brick[(zrow+int(x>0))%3],y=3.213,d=.034)
    for y in [-2.98,2.98]:
        side('Return quoin',y,z,.24 if zrow%2 else .34,.255,brick[zrow%3],x=3.224,d=.035)
# Warm, opaque shadowbox windows avoid alpha overdraw and show a suggestion of the interior.
def window_front(x,z,w,h,shop=False):
    front('Window sandstone surround',x,z,w+.18,h+.18,light)
    front('Painted reveal',x,z,w,h,teal,y=3.313,d=.06)
    front('Recessed glazing',x,z,w-.17,h-.17,glass if not shop else dark,y=3.352,d=.037)
    front('Glazing sky reflection',x-.21*w,z+.19*h,.31*w,.30*h,pane,y=3.375,d=.012)
    if shop:
        front('Warm display glow',x,z-.28*h,w-.22,.28*h,amber,y=3.375,d=.014)
        for off in [-.27,.12,.27]:
            front('Counter silhouettes',x+off*w,z-.24*h,.072*w,.12*h,brass,y=3.39,d=.014)
    front('Window centre mullion',x,z,.055,h-.08,teal,y=3.39,d=.059)
    front('Window transom',x,z+.28*h,w-.04,.052,teal,y=3.39,d=.064)
    front('Projecting stone sill',x,z-h/2-.06,w+.27,.104,light,y=3.37,d=.25)
for x in [-2.26,-.06,2.04]:
    window_front(x,5.55,1.26,1.79)
window_front(-2.30,1.72,1.13,1.85,True)
window_front(1.66,1.67,2.42,1.98,True)
def window_side(y,z,w,h,shop=False):
    side('Side surround',y,z,w+.17,h+.15,light)
    side('Side frame',y,z,w,h,teal,x=3.295)
    side('Side window inset',y,z,w-.16,h-.16,glass if not shop else dark,x=3.335,d=.037)
    side('Side glazing sky',y+.17*w,z+.2*h,.38*w,.28*h,pane,x=3.361,d=.013)
    if shop:side('Side window amber',y,z-.28*h,w-.22,.25*h,amber,x=3.358,d=.018)
    side('Side mullion',y,z,.057,h-.07,teal,x=3.372)
    side('Side stone sill',y,z-h/2-.054,w+.24,.105,light,x=3.36,d=.23)
for y in [-1.95,.05,2.02]:window_side(y,5.57,1.26,1.77)
window_side(1.77,1.69,2.15,1.99,True)
window_side(-1.07,1.69,1.15,1.80)
# The real entry is x=-.9315; keep a clear 2.8 m wide approach.
front('Door limestone surround',-.9315,1.34,1.34,2.68,light)
front('Glazed front door',-.9315,1.287,1.15,2.46,teal,y=3.322,d=.10)
front('Door upper glass',-.9315,1.55,.86,1.43,glass,y=3.385)
front('Door top reflection',-1.09,1.87,.29,.62,pane,y=3.415,d=.021)
front('Oak kick',-.9315,.41,.91,.58,frame,y=3.387)
front('Brass handle',-.55,1.18,.065,.29,brass,y=3.448,d=.09)
front('Door threshold',-.9315,.10,1.44,.13,base,y=3.43,d=.34)
front('Carved fascia',-.12,3.54,5.89,.66,frame,y=3.315,d=.22)
front('Fascia top brass inlay',-.12,3.837,5.72,.028,brass,y=3.432,d=.022)
front('Fascia lower brass inlay',-.12,3.245,5.72,.028,brass,y=3.432,d=.022)
# Cream-and-mustard, folded fabric awning with a scalloped hem.
xs=-2.97
for i in range(15):
    x=xs+i*.38
    m=gold if i%2==0 else linen
    strip=[(x,3.34,3.18),(x+.38,3.34,3.18),(x+.38,4.26,2.79),(x,4.26,2.79)]
    mesh('Canvas stripe',strip+[(a,b,c-.027) for a,b,c in strip],[(0,1,2,3),(7,6,5,4),(1,0,4,5),(2,1,5,6),(3,2,6,7),(0,3,7,4)],m)
    hem=[(x+.38*j/6,4.26,2.675-.066*math.sin(math.pi*j/6)) for j in range(7)]
    mesh('Scallop',[(x,4.26,2.79)]+hem+[(x+.38,4.26,2.79)], [tuple(reversed(range(9)))],m)
rod('Awning bar',(xs,4.245,2.78),(xs+5.70,4.245,2.78),.024,teal)
for x in [-2.92,2.68]:
    rod('Awning brace',(x,3.21,2.48),(x,4.23,2.78),.022,teal,6)
# Decorative sun medallions on the facade and side, no external textures.
for x in [-2.47,2.21]:
    rod('Sun medallion',(x,3.431,3.54),(x,3.462,3.54),.117,gold,14)
    for k in range(8):
        a=k*math.tau/8;dx,dz=math.cos(a),math.sin(a)
        rod('Sun ray',(x+.135*dx,3.461,3.54+.135*dz),(x+.181*dx,3.461,3.54+.181*dz),.012,brass,5)
# Side bistro apron; nothing crosses the front entry lane.
box('Bistro patio',2.55,4.065,.034,1.83,1.57,.068,pavers)
for i in range(1,6):
    box('Patio cross joint',2.55,3.28+i*.261,.069,1.80,.016,.007,seam)
for i in range(3):
    for j in range(6):
        box('Patio stagger',2.00+i*.54+(j%2)*.14,3.411+j*.261,.069,.014,.247,.007,seam)
rod('Oak bistro top',(2.56,4.12,.76),(2.56,4.12,.82),.33,wood,16)
rod('Table pedestal',(2.56,4.12,.075),(2.56,4.12,.76),.045,teal)
rod('Pedestal foot',(2.56,4.12,.075),(2.56,4.12,.115),.19,teal,12)
rod('Ceramic espresso cup',(2.60,4.12,.82),(2.60,4.12,.91),.054,light,9,.066)
rod('Espresso surface',(2.60,4.12,.909),(2.60,4.12,.915),.043,base,9)
for x,sgn in [(1.91,-1),(3.20,1)]:
    box('Bistro seat',x,4.13,.43,.30,.34,.07,wood)
    for dx in [-.11,.11]:
        for dy in [-.13,.13]:
            rod('Chair leg',(x+dx,4.13+dy,.069),(x+dx,4.13+dy,.405),.025,teal,5)
    for dy in [-.13,.13]:
        rod('Chair back support',(x+sgn*.13,4.13+dy,.43),(x+sgn*.166,4.13+dy,.82),.024,teal,5)
    for h in [.66,.78]:
        box('Chair back slat',x+sgn*.158,4.13,h,.055,.314,.054,wood)
def plant(x,y,z,size):
    rod('Terracotta planter',(x,y,z),(x,y,z+.34*size),.17*size,rust,10,.24*size)
    rod('Planter rim',(x,y,z+.29*size),(x,y,z+.37*size),.25*size,rust,10)
    rod('Soil',(x,y,z+.366*size),(x,y,z+.374*size),.208*size,base,10)
    for i in range(12):
        a=rng.random()*math.tau; d=rng.uniform(.10,.25)*size; h=rng.uniform(.17,.34)*size
        bx=x+.074*size*math.cos(a);by=y+.074*size*math.sin(a)
        zz=z+.36*size; tip=(bx+d*math.cos(a),by+d*math.sin(a),zz+h)
        rod('Oregano leaf',(bx,by,zz),tip,.028*size,leaf if i%2 else leaf2,5,.007*size)
        if i%4==0:rod('Cream flower',tip,(tip[0],tip[1],tip[2]+.035*size),.048*size,white,6,.016*size)
plant(3.22,3.53,.071,1.0);plant(-2.94,3.58,.008,1.08)
# Small rear service door and two teal louvres so the block reads from a flyover.
box('Rear service door',-1.87,-3.217,1.14,1.10,.09,2.14,teal)
box('Service door shade',-1.87,-3.257,2.25,1.35,.30,.13,base)
for x in [.63,2.12]:
    box('Rear louvre surround',x,-3.253,4.78,.90,.12,.84,light)
    box('Louvre face',x,-3.326,4.78,.75,.06,.64,dark)
    for i in range(4):
        box('Louvre slat',x,-3.366,4.57+i*.135,.74,.068,.049,teal)
# Keep the editable .blend as separate named parts with the original palette.
blend_dir=out.parent.parent.parent/'art-source'
if '--save-blend' in sys.argv:
    blend_dir.mkdir(exist_ok=True)
    (blend_dir/'.gdignore').touch()
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_dir/'Sunny-Cafe.blend'))
# Bake solid colors to a vertex palette and collapse the runtime material slots.
# Opaque masonry/paint, satin glazing, and brass each get one draw surface.
bpy.ops.object.select_all(action='DESELECT')
for item in parts:item.select_set(True)
bpy.context.view_layer.objects.active=parts[0]
bpy.ops.object.join()
model=bpy.context.object;model.name='SunnyCafe_Original'
me=model.data
old=list(me.materials)
colors=me.color_attributes.new(name='CafePalette',type='FLOAT_COLOR',domain='CORNER')
me.color_attributes.active_color=colors
groups=[]
for poly in me.polygons:
    original=old[poly.material_index]
    groups.append(1 if original in (glass,pane) else 2 if original==brass else 0)
    for corner in poly.loop_indices:
        colors.data[corner].color=original.diffuse_color
me.materials.clear()
for name,rough,metal in [('Cafe opaque palette',.85,0),('Cafe glass palette',.43,0),('Cafe metal palette',.56,.24)]:
    slot=mat(name,(1,1,1),rough,metal)
    vertex=slot.node_tree.nodes.new('ShaderNodeVertexColor');vertex.layer_name=colors.name
    p=slot.node_tree.nodes.get('Principled BSDF')
    slot.node_tree.links.new(vertex.outputs['Color'],p.inputs['Base Color'])
    me.materials.append(slot)
for poly,group in zip(me.polygons,groups):poly.material_index=group
me.calc_loop_triangles()
print('SUNNY_CAFE_TRIANGLES',len(me.loop_triangles),'MATERIALS',len(me.materials))
bpy.ops.export_scene.gltf(filepath=str(out/'sunny-cafe.glb'),export_format='GLB',use_selection=True)
