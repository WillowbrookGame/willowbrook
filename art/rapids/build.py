"""Blender 5, run in background. A single mesh per prop with a shared vertex palette."""
import bpy, math, sys
from math import sin, cos, pi
from pathlib import Path
bpy.ops.wm.read_factory_settings(use_empty=True)
base = Path(__file__).resolve().parents[2]
out = base/'game'/'rapids'
mat=bpy.data.materials.new('Wildwater enamel')
mat.use_nodes=True
nodes=mat.node_tree.nodes
vc=nodes.new('ShaderNodeVertexColor')
vc.layer_name='Col'
mat.node_tree.links.new(vc.outputs[0],nodes.get('Principled BSDF').inputs[0])
mat.diffuse_color=(1,1,1,1)
iv='fff3cf'; w='fffdf6'; red='f24844'; ink='243455'; glass='316787'; sun='ffb32b'; lime='91d648'
blue='258bc4'; pink='ff8293'; tea='16aca0'; wood='ac6147'; dark='783847'; navy='183652'
verts=[];faces=[];colors=[]
def color(c):
 return tuple((int(c[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
def face(points,c):
 off=len(verts)
 verts.extend((x,-z,y) for x,y,z in points)
 faces.append(list(range(off,len(verts))))
 colors.extend([color(c)]*len(points))
 normals.extend([None]*len(points))
def box(x,y,z,a,b,d,c,angle=0,lean=0):
 v=[]
 for i,j,k in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]:
  u=i*a*.5;t=j*b*.5;s=k*d*.5
  v.append((x+u*cos(angle)-t*sin(angle),y+t*cos(angle)+u*sin(angle)+s*lean,z+s))
 for f in ((3,2,1,0),(4,5,6,7),(0,1,5,4),(2,3,7,6),(1,2,6,5),(3,0,4,7)):
  face([v[i] for i in f],c)
def globe(x,y,z,a,b,d,c,n=8,levels=5):
 def p(i,j):
  t=i*pi*2/n;v=pi*(j/levels-.5)
  return (x+a*cos(v)*cos(t),y+b*sin(v),z+d*cos(v)*sin(t))
 for j in range(levels):
  for i in range(n):
   pts=[p(i,j),p(i,j+1),p(i+1,j+1),p(i+1,j)]
   if j==0: pts=pts[:3]
   elif j==levels-1: pts.pop(1)
   face(pts,c[i%len(c)] if isinstance(c,list) else c)
   normals[-len(pts):]=[Vector(((u-x)/(a*a),-(s-z)/(d*d),(v-y)/(b*b))).normalized() for u,v,s in pts]
# Vertex ambient occlusion keeps the depth of the model on the mobile renderer.
from mathutils import Vector
from mathutils.bvhtree import BVHTree
normals = []
dirs=[]
for j in range(22):
    h=(j+.5)/11-1
    r=math.sqrt(1-h*h)
    dirs.append(Vector((r*cos(2.4*j),r*sin(2.4*j),h)))
def bake(m,name):
    bvh=BVHTree.FromPolygons(verts,faces)
    attr=m.color_attributes.new(name='Col',type='BYTE_COLOR',domain='POINT')
    # Sample from slightly inside each face to catch neighbouring eaves,
    # window frames and leaf clusters without self-intersection.
    for poly in m.polygons:
        n=poly.normal
        center=poly.center
        for i in poly.vertices:
            normal=normals[i] or n
            hit=0.
            origin=Vector(verts[i]).lerp(center,.23)+n*.013
            for ray in dirs:
                cosine=normal.dot(ray)
                if cosine<.03:continue
                d=bvh.ray_cast(origin,ray,1.1)[3]
                if d is not None: hit+=cosine*(1.-d/1.1)
            obscurity=min(.64,.119*hit)
            c=colors[i]
            attr.data[i].color=(c[0]*(1.-obscurity),c[1]*(1.-obscurity*.94),c[2]*(1.-obscurity*.71),1.)
    if any(normals):
        for f in m.polygons:f.use_smooth=True
        m.normals_split_custom_set_from_vertices([v or (0,0,0) for v in normals])
def end(name):
    if name in bpy.data.objects:
        raise ValueError(f'Duplicate Wildwater model {name}')
    m=bpy.data.meshes.new(name)
    m.from_pydata(verts,[],faces)
    m.update()
    m.materials.append(mat)
    bake(m,name)
    o=bpy.data.objects.new(name,m)
    bpy.context.collection.objects.link(o)
    verts.clear();faces.clear();colors.clear();normals.clear()

# Chamfered boxes with a rounded silhouette and a fine rim catching the sun.
def bevel(x,y,z,a,b,d,c,r=.07):
    r=min(r,a*.42,b*.42,d*.45)
    def section(k,q):
        u=a*.5-q;v=b*.5-q;s=r-q*.65
        return [(x+i,y+j,z+k) for i,j in [(-u+s,-v),(u-s,-v),(u,-v+s),(u,v-s),(u-s,v),(-u+s,v),(-u,v-s),(-u,-v+s)]]
    back=section(-d*.5,0)
    lip=section(d*.5-r*.65,0)
    front=section(d*.5,r*.65)
    face(back[::-1],c);face(front,c)
    for row,nxt in [(back,lip),(lip,front)]:
        for i in range(8):face([row[i-1],row[i],nxt[i],nxt[i-1]],c)
def ring(x,y,z,a,b,width,c,n=16,start=0,arc=2*pi):
    def point(i,d):
        t=start+arc*i/n
        return (x+cos(t)*(a-d),y+sin(t)*(b-d),z)
    for i in range(n):face([point(i,0),point(i+1,0),point(i+1,width),point(i,width)],c)
def cone(x,y,z,bottom,top,h,c,n=9,flute=0):
    def p(i,q):
        t=i*2*pi/n
        r=top if q else bottom
        return (x+r*sin(t),y+h*q+(flute*(i%2) if not q else 0),z+r*cos(t))
    for i in range(n):
        face([p(i,0),p(i+1,0),p(i+1,1),p(i,1)],c if isinstance(c,str) else c[i%len(c)])
    if top>.02:face([p(i,1) for i in range(n)],c if isinstance(c,str) else c[0])
def disk(x,y,z,r,c,n=12):
    face([(x+cos(i*pi*2/n)*r,y+sin(i*pi*2/n)*r,z) for i in range(n)],c)
def star(x,y,z,r,c):
    pts=[(x+sin(i*pi/5)*r*(.48 if i%2 else 1),y+cos(i*pi/5)*r*(.48 if i%2 else 1),z) for i in range(10)]
    for i in range(10):face([pts[i],pts[i-1],(x,y,z+r*.22)],c)
def gem(x,y,z,r,c):
    face([(x-r,y,z),(x,y-r*1.5,z),(x+r,y,z),(x,y+r*1.5,z)],c)


# Original geometry helpers above are shared with the Snowbell generator.
from random import Random
rng=Random(9201)
gold='ffbd2d'; mint='67ffdc'; orange='ff6929'; lake='046883'; berry='cf3264'
pine='097568'; light='69cb75'; jade='24a374'; cream='fff1c0'
def tube(rx,rz,y,width,palette,n=48,m=10,x=0,z=0,lift=0):
    def at(i,j):
        a=i*2*pi/n; b=j*2*pi/m
        u=sin(a);v=cos(a)
        # Soft, squared-off bows and circular air chambers.
        return (x+(rx+width*cos(b))*math.copysign(abs(u)**.74,u),y+width*sin(b)+lift*v**6,
                z+(rz+width*cos(b))*math.copysign(abs(v)**.74,v))
    for i in range(n):
        for j in range(m):
            c=palette[i%len(palette)] if type(palette)==list else palette
            face([at(i,j),at(i+1,j),at(i+1,j+1),at(i,j+1)],c)
def log(x,y,z,l,r,c):
    def pt(j,k):
        a=pi*j/6
        return (x+k*l/2,y+r*sin(a),z+r*cos(a))
    for j in range(12):
        face([pt(j,-1),pt(j+1,-1),pt(j+1,1),pt(j,1)],c if j%3 else wood)
    for k in (-1,1): face([pt(k*j,k) for j in range(12)],'f2b565')
def leaf(x,y,z,a,l,c):
    dx=l*sin(a);dz=l*cos(a)
    o=(x,y,z);tip=(x+dx,y+.05,z+dz);p=(x+dx*.48,y+l*.25,z+dz*.48)
    for s in [-1,1]:
        q=(x+dx*.44+dz*s*.25,y+l*.09,z+dz*.44-dx*s*.25)
        face([o,p,q],c);face([p,tip,q],c)

for i,(body,band,trim) in enumerate([(gold,orange,cream),('29e7c2','0987bf',w),('a65cfc','e72b78',gold)]):
    stripes=[body]*3+[trim,band,band,band,trim]+[body]*4
    tube(1.29,1.91,.33,.375,stripes,lift=.18)
    tube(1.29,1.91,.14,.334,navy,lift=.18)
    tube(1.29,1.91,.28,.389,band,m=6,lift=.18)
    tube(1.29,1.91,.686,.041,ink,m=6,lift=.18)
    globe(0,.2,0,1.23,.116,1.93,lake,18,5)
    for s in [-1,1]:
        log(0,.4,s*.58,2.22,.234,cream)
        for j in range(3):
            z=(j-1)*1.04
            bevel(s*1.26,.69,z,.25,.097,.264,navy,.05)
            box(s*1.26,.742,z,.16,.03,.146,trim)
        for z in [-.64,.64]:
            bevel(s*1.613,.46,z,.112,.188,.538,ink,.05)
            bevel(s*1.68,.47,z,.035,.084,.358,cream,.03)
    bevel(0,.69,2.204,.89,.34,.16,navy,.055)
    star(0,.71,2.3,.14,trim)
    for s in [-1,1]:box(s*.32,.688,2.292,.142,.065,.01,mint)
    if i==1:
        for s in [-1,1]:box(s*.93,.84,1.72,.14,.66,.48,band,-.44*s)
    if i==2:
        for s in [-1,1]:
            for j in range(3): globe(s*(1.29+.13*j),.82+.16*j,1.16+.17*j,.208,.108,.35,trim)
    end('Raft'+str(i))
    cone(0,-1.34,0,.048,.045,2.2,ink)
    log(0,.85,0,.34,.063,trim)
    bevel(0,-1.31,0,.39,.74,.073,body,.145)
    bevel(0,-1.41,0,.401,.202,.083,band,.046)
    box(0,-1.03,0,.084,.52,.094,cream)
    end('Oar'+str(i))
    globe(0,.046,0,.379,.271,.36,body,16,7)
    cone(0,-.04,0,.392,.382,.109,band,16)
    globe(0,-.024,-.26,.34,.057,.228,body)
    for s in [-1,1]:
        globe(s*.194,.205,0,.053,.058,.154,ink)
        globe(.381*s,-.08,0,.042,.112,.109,band)
    end('Hat'+str(i))
tube(.53,.53,.04,.148,[red]*5+[w]*3,n=32)
end('Ring')
for i in range(3):
    log(0,.11,i*.33-.33,2.68,.225,dark)
for s in [-1,1]:
    box(.86*s,.15,0,.132,.46,1.14,cream)
end('Float')
log(0,.35,0,4.12,.539,'874035')
for i in [-1,1]:
    box(i*.72,.91,0,.25,.82,.32,wood,-.51*i)
    for j in range(3):leaf(.91*i,1.15,0,2*j,.83,jade)
end('Log')
# Guide lodge with overlapping cedar shingles, raised gables, rails and lifesaver.
for j in range(12):log(0,j*.306+.1,0,8.3,.181,wood if j%2 else 'c16737')
box(0,1.7,-2.68,8,3.47,5.18,wood)
for s in [-1,1]:
    for x in [1.47,3.5]:
        box(s*x,1.8,.2,.19,3.6,.28,dark)
    box(s*2.5,1.95,.213,1.63,1.61,.166,ink)
    for i in [-1,1]:
        for j in [-1,1]:box(s*2.51+i*.387,1.95+j*.353,.33,.669,.61,.09,'ffdc6b')
    box(s*2.51,1.09,.391,1.89,.153,.41,cream)
    box(s*3.79,1.72,1.82,.24,3.49,.24,wood)
    box(s*3.79,2.36,1.82,.299,.12,.299,cream)
    for j in range(9):
        for k in range(9):
            box(s*(.18+.54*j),6.06-.335*j,-5.43+.91*k,.79,.205,.937,[lake,'166c80','208992'][(j+k//3)%3],-.55*s)
    for z in [2.31,-5.85]: box(s*2.39,4.67,z,5.87,.26,.29,cream,-.55*s)
    for i in range(7):
        x=s*(1.3+.381*i)
        box(x,.63,1.79,.15,1.23,.17,dark)
    box(s*2.53,1.22,1.79,2.73,.172,.32,cream)
    for i in range(7):leaf(s*3.7,.05,2.39,i*2.4,1.16,[lime,jade][i%2])
face([(-4.25,3.44,1.94),(4.25,3.44,1.94),(0,6.08,1.94)],dark)
bevel(0,1.48,.28,2.18,2.95,.26,ink)
box(0,1.3,.45,1.89,2.62,.174,tea)
box(0,1.78,.562,1.44,1.15,.1,cream)
globe(.67,.92,.68,.105,.105,.105,gold)
for x in range(-10,11):box(x*.431,0,1.07,.414,.153,2.49,'ce8046')
box(0,3.61,2.16,6.93,.89,.24,navy)
ring(0,4.86,2.225,.68,.68,.245,orange,32)
for j in range(4):ring(0,4.86,2.232,.68,.68,.245,w,4,pi*j/2-.15,.30)
box(-2.71,5.17,-2.11,.89,2.48,.93,dark)
box(-2.71,6.32,-2.11,1.16,.21,1.18,cream)
end('Lodge')
for j in range(3):
    for k in range(6):
        x=sin(k*2.33)*.73;z=cos(k*2.33)*.68
        h=rng.uniform(.6,2.15)*(1.4 if k==0 else 1)
        r=rng.uniform(.21,.48)
        shades=[['55f8fc','9afdfa','3091ff'],['fb64e8','ffbaff','8a68ff'],['ffb426','ffff88','ff7c56']][j]
        cone(x,0,z,r,r,h,shades,5)
        cone(x,h,z,r,.01,.58,[shades[1],w,shades[0]],5)
    end('Quartz'+str(j))
for j in range(3):
    greens=[['126851','17966b','86c852'],['17526b','079187','39bd78'],['993970','eb6381','fe985b']][j]
    cone(0,0,0,.44,.21,4.8,wood)
    for i in range(3):
        y=1.62+1.51*i;r=2.43-i*.52
        cone(0,y,0,r,.04,3.6,greens[i],12,.49)
        cone(0,y+.44,0,r*.904,.03,3.24,[greens[i],greens[min(2,i+1)]],12,.41)
    end('Fir'+str(j))
for j in range(4):
    shades=[['325777','536786','8094a2'],['773949','ab5641','ffad51'],['382a67','725994','ab96e1'],['112c58','204768','318480']][j]
    for k in range(3):
        x=k*.81-.81
        h=[1.83,2.43,1.04][k]
        cone(x,-.57,0,1.21,.97,h,shades[:2],7)
        cone(x,h-.57,0,.97,.649,.388,shades[2],7)
        cone(x,h-.19,0,.65,.01,.11,shades[2],7)
    end('Crag'+str(j))
for i in range(12):leaf(0,.03,0,i*2.4,.65+.68*(i%3),[pine,jade,light][i%3])
for i in range(4):
    x=cos(i*2)*.67;z=sin(i*2)*.64
    cone(x,.1,z,.024,.027,.77,pine)
    for j in range(5):globe(x+.188*sin(j*1.257),.89,z+.188*cos(j*1.257),.154,.1,.161,[pink,cream][i%2],6,3)
    globe(x,.97,z,.13,.08,.13,gold)
end('Bromeliad')
cone(0,.046,0,.38,.38,.82,[gold,'ffe965'],10)
for y in [.03,.86]:cone(0,y,0,.44,.41,.088,berry,10)
cone(0,.95,0,.38,0,.24,orange)
end('Lamp')
for i in range(5):
    x=i*.26-.52
    box(x,.26,0,.245,.46,1.09,wood)
for z in [-.55,.55]:
    for j in [0,.51]:box(0,j,z,1.38,.15,.11,dark)
    box(0,.255,z,1.14,.53,.08,orange)
    star(0,.25,z*1.11,.265,cream)
end('Supply')
# Cedar sleeping house with a round door, layered leaf roof and brass star.
for i,roof in enumerate([jade,blue,berry]):
    for k in range(8):
        cone(0,.14*k,0,1.04,1.04,.147,wood if k%2 else 'd8874c',12)
    for j in range(3):
        cone(0,1.1+j*.31,0,1.38-.375*j,.89-.375*j,.45,roof,12,.044)
    cone(0,2.03,0,.31,.09,.26,gold,12)
    globe(0,2.37,0,.136,.15,.136,cream)
    ring(0,.55,1.04,.52,.58,.52,navy,16,0,pi)
    box(0,.28,1.02,1.04,.56,.06,navy)
    ring(0,.55,1.085,.56,.64,.095,cream,16,0,pi)
    for k in [-1,1]:
        box(k*.512,.282,1.085,.098,.564,.09,cream)
        globe(k*.774,.674,.779,.145,.145,.148,gold)
    box(0,.042,1.21,1.27,.116,.6,'ed9652')
    star(0,1.374,1.168,.246,gold)
    end('Den'+str(i))
# Oversized blooms on the water's edge and in the marsh.
for i,hue in enumerate([pink,cream,'8a64ef']):
    for j in range(9):
        a=j*pi*2/9
        leaf(0,.054,0,a,.94,pine if j%2 else jade)
        globe(sin(a)*.311,.23,cos(a)*.311,.177,.127,.18,hue,6,3)
    globe(0,.32,0,.211,.165,.211,gold)
    end('Lotus'+str(i))
# Wing pivots are at the shoulders for runtime flapping.
globe(0,.07,.03,.197,.207,.451,'30a7ec')
globe(0,.051,.08,.171,.164,.412,cream)
globe(0,.221,-.291,.223,.225,.219,blue)
for s in [-1,1]:
    globe(s*.182,.254,-.402,.044,.057,.042,navy)
    globe(s*.194,.275,-.43,.018,.018,.018,w)
    box(s*.068,.177,.521,.137,.068,.52,blue,s*.22)
globe(0,.185,-.552,.138,.078,.189,orange)
end('Martin')
for i in range(5):
    bevel(.58+i*.068,.0,.122*i-.198,1.18-.093*i,.094,.153,'235497' if i>2 else blue,.04)
end('Feathers')
library, scene = 'wildwater', 'Wildwater Rapids'
if '--sanctuary' in sys.argv or '--dino' in sys.argv:
    # Keep the river and the optional sanctuary library independently exportable.
    library, scene = 'habitats', 'Wildwater Sanctuary'
    for obj in list(bpy.context.scene.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    sys.dont_write_bytecode = True
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    if '--dino' in sys.argv:
        library, scene, out = 'expedition', 'Dino Island', base/'game'/'dino'
        sys.path.insert(0, str(base/'art'/'dino'))
        from island import build
    else:
        from habitats import build
    build(end, face, box, bevel, globe, cone, ring, star, leaf)
bpy.ops.export_scene.gltf(filepath=str(out/(library+'.glb')),export_format='GLB',export_yup=True,
    export_vertex_color='ACTIVE',export_all_vertex_colors=True)
for i,obj in enumerate(bpy.context.scene.objects):
    obj.location=((i%5)*12,(i//5)*10,0)
bpy.ops.wm.save_as_mainfile(filepath=str(base.parent/(scene+'.blend')))
