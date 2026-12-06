"""Original Village Green kit. Blender 5.x. Four lawn footprints stay unchanged."""
import bpy
from math import sin, cos, tau, pi
from pathlib import Path
from mathutils import Vector
import random, sys

OUT=Path(__file__).resolve().parent
rng=random.Random(42)
bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name,c,metal=0,rough=.72,glow=0):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*c,1)
    m.use_nodes=True
    n=m.node_tree.nodes.get('Principled BSDF')
    n.inputs['Base Color'].default_value=(*c,1)
    n.inputs['Metallic'].default_value=metal
    n.inputs['Roughness'].default_value=rough
    if glow:
        n.inputs['Emission Color'].default_value=(*c,1)
        n.inputs['Emission Strength'].default_value=glow
    return m

def mesh(name,v,f,m):
    data=bpy.data.meshes.new(name); data.from_pydata(v,[],f); data.update()
    o=bpy.data.objects.new(name,data); bpy.context.collection.objects.link(o)
    o.data.materials.append(m)
    return o

def box(name,at,dim,m,bevel=.012):
    bpy.ops.mesh.primitive_cube_add(size=1,location=at)
    o=bpy.context.object; o.name=name; o.dimensions=dim
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.data.materials.append(m)
    if bevel:
        mod=o.modifiers.new('Soft edges','BEVEL'); mod.width=bevel; mod.segments=2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return o

def lathe(name,profile,m,n=32,lobes=0):
    v=[(r*(1+lobes*cos(tau*j/4))*cos(tau*j/n),r*(1+lobes*cos(tau*j/4))*sin(tau*j/n),z)
       for r,z in profile for j in range(n)]
    f=[(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j)
       for i in range(len(profile)-1) for j in range(n)]
    return mesh(name,v,f,m)

def tube(name,points,radius,m,n=8,tail=None):
    pts=[Vector(p) for p in points]
    v=[]
    for i,p in enumerate(pts):
        axis=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
        base=Vector((1,0,0)) if abs(axis.x)<.85 else Vector((0,1,0))
        u=axis.cross(base).normalized(); w=axis.cross(u)
        r=radius+(tail-radius)*i/(len(pts)-1) if tail is not None else radius
        for j in range(n):
            a=j*tau/n; v.append(p+r*(u*cos(a)+w*sin(a)))
    f=[(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j)
       for i in range(len(pts)-1) for j in range(n)]
    return mesh(name,v,f,m)

def finish(name):
    parts=[ob for ob in bpy.context.scene.objects if not ob.hide_get()]
    bpy.ops.object.select_all(action='DESELECT')
    for obj in parts: obj.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]
    bpy.ops.object.join()
    ob=bpy.context.object; ob.name=name
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',use_selection=True)
    return ob

def next_kit():
    bpy.ops.object.select_all(action='DESELECT')
    for ob in bpy.context.scene.objects:
        ob.hide_set(True)

slate=mat('Deep blue-limestone trim',(.185,.24,.228))
stone=mat('Warm granite coping',(.52,.47,.36))
ivory=mat('Pale carved limestone',(.68,.63,.49))
aqua=mat('Glazed jade tile',(.092,.28,.243),.12,.42)
bronze=mat('Willow bronze',(.43,.23,.087),.43,.44)
verdigris=mat('Patina leaves',(.13,.34,.25),.32,.43)
gold=mat('New leaf tips',(.47,.49,.16),.30,.51)
water=mat('Falling water',(.28,.67,.76),.1,.21)
iron=mat('Deep green cast iron',(.10,.218,.183),.26,.58)
woods=[mat('Oiled oak %d'%i,c) for i,c in enumerate([(.46,.24,.10),(.55,.30,.13),(.39,.19,.07)])]
stones=[mat('Stone: %d'%i,c) for i,c in enumerate([(.29,.27,.23),(.36,.32,.27),(.41,.37,.30),(.32,.30,.26),(.44,.36,.28)])]

lathe('Chamfered stone foundation',[(0,.004),(1.47,.004),(1.54,.035),(1.54,.107),(1.46,.137),(0,.137)],slate)
lathe('Limestone basin',[(0,.102),(1.44,.102),(1.45,.37),(1.30,.44),(1.23,.39),(1.23,.11),(0,.11)],stone)
lathe('Jade frieze',[(1.451,.22),(1.464,.23),(1.464,.30),(1.451,.31)],aqua)
lathe('Rolled stone coping',[(1.24,.364),(1.22,.396),(1.22,.448),(1.26,.493),(1.46,.493),(1.51,.459),(1.51,.408),(1.47,.375),(1.24,.364)],ivory)
for i in range(12):
    a=i*tau/12
    b=box('Bronze frieze inset',(1.466*cos(a),1.466*sin(a),.267),(.018,.097,.044),bronze,.008)
    b.rotation_euler.z=a
lathe('Carved central pedestal',[(0,.10),(.47,.10),(.47,.34),(.40,.4),(.27,.47),(.18,.56),(.16,.78),(.22,.88),(.34,.925),(.34,.99),(0,.99)],stone)
lathe('Pedestal collars',[(.19,.52),(.205,.535),(.205,.563),(.182,.574)],aqua)
lathe('Fluted upper bowl',[(0,.94),(.25,.94),(.41,1.00),(.52,1.06),(.57,1.135),(.565,1.176),(.515,1.178),(.49,1.136),(.34,1.045),(0,1.045)],ivory,32,.048)
lathe('Upper water surface',[(0,1.113),(.49,1.113)],water)
for i in range(3):
    a=i*tau/3+.34; u=Vector((cos(a),sin(a),0)); v=Vector((-sin(a),cos(a),0))
    pts=[u*(.02+.27*t*t)+Vector((0,0,1.13+(1.04-.12*i)*t)) for t in [j/12 for j in range(13)]]
    tube('Tapered cast branch',pts,.034,bronze,8,.014)
    for j in range(5):
        t=.29+.14*j
        p=u*(.02+.27*t*t)+Vector((0,0,1.13+(1.04-.12*i)*t))
        side=(-1)**j
        direction=(.8*u+side*.9*v+Vector((0,0,.3))).normalized()
        end=p+direction*(.29-.018*j); mid=p.lerp(end,.46)
        blade=v*side*.054
        crest=mid+Vector((0,0,.045))
        mesh('Forged willow leaves',[p,mid+blade,end,mid-blade,crest],[(0,1,4),(1,2,4),(2,3,4),(3,0,4),(0,3,2,1)],verdigris if j%2==0 else gold)
    tube('Thin bowl spill',[u*(.54+.48*t)+Vector((0,0,1.157-.781*t*t)) for t in [j/16 for j in range(17)]],.020,water,7,.012)
finish('park-fountain')
next_kit()

# Bench is authored at real size: ~2.08m wide, front +Godot Z.
for side in(-1,1):
    x=side*.90
    box('Iron foot',(x,.21,.046),(.16,.24,.09),iron,.017)
    box('Iron rear foot',(x,-.23,.046),(.16,.25,.09),iron,.017)
    tube('Curved rear brace',[(x,-.23,.065),(x,-.19,.19),(x,-.14,.28),(x,-.08,.37),(x,-.024,.49)],.032,iron,9)
    tube('Swept leg and back bracket',[(x,.27,.09),(x,.20,.23),(x,.15,.40),(x,.12,.49),(x,-.23,.55),(x,-.31,.72),(x,-.36,1.01)],.034,iron,9)
    tube('Curved arm rest',[(x,-.25,.69),(x,-.12,.72),(x,.04,.71),(x,.22,.64),(x,.24,.54)],.034,iron,9)
    box('Arm rest pad',(x,.017,.704),(.10,.25,.041),woods[2],.018)
for i in range(5):
    box('Rounded seat slat',(0,-.258+.105*i,.50),(2.11,.095,.057),woods[i%3],.018)
for i in range(4):
    slat=box('Inclined back slat',(0,-.277-.031*i,.643+.101*i),(2.08,.048,.086),woods[(i+1)%3],.018)
    slat.rotation_euler.x=.22
for x in(-.896,.896):
    for z,y in((.66,-.271),(.87,-.338),(.955,-.367)):
        box('Bronze joinery button',(x,y+.027,z),(.030,.018,.030),bronze,.006)
finish('park-bench')
next_kit()

lathe('Lamp plinth',[(0,.001),(.31,.001),(.31,.08),(.25,.13),(.23,.29),(.13,.39),(.11,.54),(.076,.59)],iron,16)
lathe('Cast lantern post',[(.076,.59),(.074,2.61),(.13,2.68),(.13,2.76),(.08,2.83)],iron,16)
lathe('Lamp collar',[(.072,.64),(.091,.65),(.091,.69),(.072,.70)],bronze,16)
lathe('Lantern hardware',[(0,2.73),(.16,2.73),(.20,2.79),(.20,2.85),(.19,2.89),(.06,2.89)],iron,8)
glass=mat('Honey frosted panes',(.82,.59,.25),0,.38,.29)
lathe('Frosted lamp',[(.153,2.84),(.190,2.92),(.156,3.26)],glass,8)
for i in range(8):
    a=i*tau/8
    tube('Lantern muntin',[(.188*cos(a),.188*sin(a),2.87),(.176*cos(a),.176*sin(a),3.28)],.012,iron,6)
lathe('Scrolled cap and finial',[(.18,3.22),(.22,3.28),(.19,3.35),(.13,3.405),(.06,3.43),(.054,3.49),(0,3.55)],iron,16)
finish('park-lantern')
next_kit()

# Exact cross shape: +/-10m east-west, +/-6m north-south; no turf is covered.
# Indexed tile tops with tiny shadows at their seams, one mesh per surface.
cross=[(-10,10,-1.5,1.5),(-1.5,1.5,-6,-1.5),(-1.5,1.5,1.5,6)]
def slabs(name,style,rect):
    data={}
    def emit(x0,x1,y0,y1,z,material):
        v,f=data.setdefault(material,([],[])); i=len(v); g=.007
        x0+=g; x1-=g; y0+=g; y1-=g
        v.extend([(x0,y0,z),(x1,y0,z),(x1,y1,z),(x0,y1,z),(x0,y0,-.020),(x1,y0,-.020),(x1,y1,-.020),(x0,y1,-.020)])
        f.extend(tuple(i+a for a in face) for face in [(0,1,2,3),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)])
    for idx,(x0,x1,y0,y1) in enumerate(rect):
        hor=idx==0
        if not hor: x0,x1,y0,y1=y0,y1,x0,x1
        def tile(a,b,c,d,z,m):
            if hor: emit(a,b,c,d,z,m)
            else: emit(c,d,a,b,z,m)
        for c,d in [(y0,y0+.14),(y1-.14,y1)]:
            for j in range(int((x1-x0)/.50)):
                a=x0+j*.50; tile(a,min(a+.50,x1),c,d,.018,slate if j%4 else stone)
        inner0=y0+.14; inner1=y1-.14; rows=8
        for row in range(rows):
            w=(inner1-inner0)/rows
            y=inner0+w*row
            x=x0-(.34 if row%2 else 0)
            while x<x1-.01:
                a=max(x0,x); b=min(x1,x+.68)
                if b-a>.026:
                    tile(a,b,y,y+w,.012+(rng.random()-.5)*.004,rng.choice(stones))
                x+=.68
    for m,(v,f) in data.items(): mesh(name+' '+m.name,v,f,m)

for x0,x1,y0,y1 in cross:
    box('Mortar under stone',((x0+x1)/2,(y0+y1)/2,-.028),(x1-x0,y1-y0,.041),slate,0)
slabs('Hand-set pavers',stones,cross)
finish('park-paths')
next_kit()

# Low beds sit behind the benches, inside their existing non-mowable buffer.
soil=mat('Mulched garden soil',(.14,.076,.036),0,.91)
leaf_a=mat('Glossy deep leaves',(.08,.25,.085),0,.65)
leaf_b=mat('New stems',(.19,.37,.075),0,.64)
pink=mat('Rose petals',(.82,.225,.39),0,.68)
peach=mat('Apricot petals',(.89,.43,.20),0,.68)
cream=mat('Cream daisies',(.92,.81,.54),0,.69)
purple=mat('Lavender bells',(.44,.24,.71),0,.64)
center=mat('Orange pollen',(.95,.58,.08),0,.69)
box('Low stone border',(0,0,.033),(1.72,.31,.071),stone,.019)
box('Inset mulch',(0,0,.071),(1.65,.258,.026),soil,.011)

def daisy(p,r,material,tilt,phase):
    # Each petal cups upward; raised pollen and separated geometry read at game distance.
    n=7 if r>.052 else 5
    up=Vector((.34*tilt,-.62,.78)).normalized()
    u=Vector((1,0,0)).cross(up).normalized()
    w=up.cross(u)
    vv=[]; ff=[]
    for j in range(n):
        a=tau*j/n+phase
        direction=u*cos(a)+w*sin(a)
        across=up.cross(direction)
        petal=[p+direction*r*.14,p+direction*r*.55+across*r*.26,
               p+direction*r+across*r*.13+up*r*.13,p+direction*r-across*r*.13+up*r*.13,
               p+direction*r*.55-across*r*.26]
        i=len(vv);vv.extend(petal)
        ff.append(tuple(i+k for k in range(5)))
        ff.append(tuple(i+k for k in (4,3,2,1,0)))
    mesh('Cup-shaped petals',vv,ff,material)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=r*.24,location=p+up*r*.08)
    bpy.context.object.name='Raised daisy eye'
    bpy.context.object.data.materials.append(center)

for i in range(21):
    x=-.76+(i%11)*.145+rng.uniform(-.038,.038)
    y=(-.058 if i<11 else .061)+rng.uniform(-.025,.025)
    h=rng.uniform(.24,.44)
    start=Vector((x,y,.078))
    top=Vector((x+rng.uniform(-.034,.034),y+rng.uniform(-.036,.036),h))
    mid=start.lerp(top,.57)+Vector((.019,.015,0))
    tube('Tapered stalk',[start,mid,top],.010,leaf_b,6,.005)
    for j in range(2):
        base=start.lerp(top,.31+.23*j)
        dx=(-1)**(j+i)*rng.uniform(.057,.104)
        tip=base+Vector((dx,(-1)**j*.048,.036))
        m=base.lerp(tip,.56)
        mesh('Folded foliage',[base,m+Vector((0,.023,.015)),tip,m-Vector((0,.023,-.014)),m+Vector((0,0,.025))],
             [(0,1,4),(1,2,4),(2,3,4),(3,0,4),(4,1,0),(4,2,1),(4,3,2),(4,0,3)],leaf_a if (i+j)%2 else leaf_b)
    if i%5 in (0,3):
        for j in range(5):
            a=j*2.4+i
            p=top+Vector((cos(a)*.023,sin(a)*.023,-.012*j))
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=.028-.0016*j,location=p)
            o=bpy.context.object;o.name='Lavender bloom';o.scale.z=1.34;o.data.materials.append(purple)
    else:
        daisy(top,rng.uniform(.048,.069),[pink,cream,peach][i%3],1 if i%2 else -1,i*.7)
finish('park-flowers')

if '--' in sys.argv:
    args=sys.argv[sys.argv.index('--')+1:]
    if len(args)==2 and args[0]=='--blend':
        for o in bpy.context.scene.objects: o.hide_set(False)
        bpy.data.objects['park-fountain'].location.z=.02
        bench=bpy.data.objects['park-bench']
        lamp=bpy.data.objects['park-lantern']
        for i,(x,y) in enumerate(((-6,3.924),(6,3.924),(-6,-3.924),(6,-3.924))):
            o=bench if i==0 else bench.copy()
            if i: bpy.context.collection.objects.link(o)
            o.location=(x,y,.03)
            o.rotation_euler.z=pi if y>0 else 0
        bed=bpy.data.objects['park-flowers']
        for i,(x,y) in enumerate(((-6,4.52),(6,4.52),(-6,-4.52),(6,-4.52))):
            o=bed if i==0 else bed.copy()
            if i: bpy.context.collection.objects.link(o)
            o.location=(x,y,.03)
            o.rotation_euler.z=pi if y>0 else 0
        lamp.location=(-8.5,5,.025)
        other=lamp.copy()
        bpy.context.collection.objects.link(other)
        other.location=(8.5,-5,.025)
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=str(Path(args[1]).resolve()))
