"""Blender 5, run in background. A single mesh per prop with a shared vertex palette."""
import bpy, math, os
from math import sin, cos, pi
from pathlib import Path
bpy.ops.wm.read_factory_settings(use_empty=True)
base = Path(__file__).resolve().parents[2]
out = base/'game'/'snowbell'
mat=bpy.data.materials.new('Snowbell enamel')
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
        raise ValueError(f'Duplicate Snowbell model {name}')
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

# Vehicle coordinates are in metres. The driver looks down -Z.
gold='ffc02d'
lemon='fff8ae'
mint='35ffdb'
carbon='15152e'
ruby='f31c51'
steel='9dbcd6'
ice='c7f3ff'
for style,(paint,accent,trim) in enumerate([(ruby,'ff9332',iv),('1fcbbc','1277ba',lemon),('7954eb','fe548e',mint)]):
    bevel(0,.28,0,1.24,.23,1.91,carbon,.11)
    bevel(0,.435,0,1.25,.26,1.8,paint,.115)
    bevel(0,.58,.32,.86,.38,.41,carbon,.12)
    bevel(0,.78,.43,.79,.51,.22,ink,.09)
    # Compound fairing with a contrasting pinstripe and raised cockpit rim.
    globe(0,.53,-.69,.67,.32+.052*style,.58,paint,16,8)
    for k in [-1,1]:
        globe(.159*k,.555,-.731,.066,.316+.047*style,.55,trim,10,8)
        globe(.417*k,.59,-1.1,.15,.126,.073,carbon)
        globe(.417*k,.6,-1.13,.116,.086,.073,lemon)
        globe(.396*k,.63,-1.186,.057,.042,.031,w)
        bevel(.638*k,.49,.024,.352,.4,.76,accent,.13)
        bevel(.69*k,.565,.025,.28,.3,.73,paint,.11)
        for j in range(3):
            box(.834*k,.548,.16-j*.145,.014,.197,.072,carbon,0,.35)
        box(.647*k,.29,0,.38,.069,.835,trim)
        box(.47*k,.84,.747,.074,.486,.086,carbon,-k*.22)
        box(.48*k,.88,.74,.032,.45,.11,gold,-k*.22)
    bevel(0,.316,-1.178,1.54,.188,.232,carbon,.078)
    box(0,.352,-1.303,1.34,.065,.036,gold)
    bevel(0,.679,.693,.924,.493,.639,paint,.105)
    bevel(0,.693,.989,.728,.318,.128,carbon,.067)
    for j in range(4):
        box(0,.579+.071*j,1.062,.53,.034,.038,steel)
    disk(0,.712,1.09,.132,paint)
    star(0,.712,1.094,.105,lemon)
    for k in [-1,1]:
        for r,z,col in [(.184,.94,carbon),(.164,1.077,steel),(.144,1.087,ink),(.109,1.092,carbon),(.068,1.101,'20c5ef')]:
            if z==.94: globe(.443*k,.432,z,r,r,.194,col,12)
            else: disk(.443*k,.432,z,r,col)
        bevel(.382*k,.792,.963,.211,.129,.165,'a50835',.053)
        bevel(.382*k,.801,1.049,.175,.058,.028,'ff8258')
        if style==1:
            globe(k*.65,.723,.74,.184,.185,.52,accent,10)
            disk(.65*k,.72,1.26,.147,trim)
            disk(.65*k,.72,1.266,.091,carbon)
        if style==2:
            for j in range(3):
                box(k*(.63+j*.068),.921+j*.15,.69,.287-j*.055,.122,.73,accent if j==0 else trim,k*.36,.29)
    if style==0:
        for k in [-1,1]:
            bevel(.832*k,1.064,.885,.113,.274,.495,paint,.05)
            box(.831*k,1.164,.864,.134,.036,.518,trim)
    box(0,1.043,.917,1.624,.093,.389,paint,0,.15)
    box(0,1.091,1.104,1.573,.053,.063,trim)
    for j in range(-3,4):
        box(.122*j,1.103,1.147,.113,.063,.013,carbon if j%2 else w)
    end(['Comet','Rally','Aurora'][style])
# Snow-covered ticket lodges with garlands and a clock tower.
for variant,col in enumerate([ruby,'0982aa','9149b2']):
    bevel(0,2.32,0,7.75,4.66,4.92,col,.24)
    box(0,.38,0,7.96,.65,5.08,wood)
    for x in [-3.75,-1.08,1.08,3.75]:
        box(x,2.28,2.51,.21,4.4,.24,iv)
    for k in [-1,1]:
        x=k*2.43
        bevel(x,2.02,2.493,2.343,2.026,.27,dark)
        bevel(x,2.02,2.64,2.175,1.81,.117,lemon)
        for j in [-1,0,1]: box(x+j*.59,2.02,2.731,.076,1.85,.1,wood)
        box(x,2.35,2.733,2.19,.1,.142,wood)
        bevel(x,1.049,2.756,2.49,.195,.462,w)
        for i in range(7):
            box(x+(i-3)*.361,3.17,2.93,.366,.196,.94,iv if i%2 else 'ff5365',0,-.39)
            globe(x+(i-3)*.361,2.96,3.398,.186,.2,.084,iv if i%2 else 'ff5365')
        box(k*2.15,5.23,0,5.034,.49,6.36,dark,-k*.479)
        box(k*2.13,5.53,0,5.12,.27,6.49,w,-k*.479)
        for j in range(9):
            globe(k*(.289+j*.491),6.495-j*.255,3.19,.34,.225,.244,w)
        for j in range(8):
            globe(k*4.47,4.39,j*.801-2.8,.36,.25,.62,w)
    for z in [-2.47,2.47]:
        face([(-3.95,4.4,z),(3.95,4.4,z),(0,6.49,z)],wood)
    bevel(0,1.453,2.55,1.95,3.06,.18,dark)
    bevel(0,1.417,2.698,1.604,2.85,.165,tea)
    bevel(0,1.991,2.801,1.346,1.513,.13,lemon)
    box(0,1.972,2.891,.108,1.58,.09,wood)
    globe(.567,1.048,2.859,.107,.107,.117,gold)
    bevel(0,3.744,2.758,6.88,.968,.37,gold)
    bevel(0,3.744,2.969,6.668,.852,.126,navy)
    for j in range(19):
        globe((j-9)*.397,4.49+.13*cos(j*1.04),3.181,.111,.127,.11,[gold,mint,lemon,pink][j%4],6,3)
    if variant==1:
        bevel(0,7.072,0,3.186,3.123,3.276,col)
        box(0,8.59,0,3.766,.446,3.866,w)
        disk(0,7.286,1.67,1.079,gold,20)
        disk(0,7.286,1.685,.915,iv,20)
        box(0,7.61,1.71,.12,.751,.106,navy)
        box(.22,7.127,1.711,.644,.115,.107,navy,-.59)
        cone(0,8.67,0,2.755,.166,3.74,[ruby,red],8)
        cone(0,10.67,0,1.412,.166,1.847,w,8)
        globe(0,12.66,0,.387,.391,.387,gold)
    else:
        box(-2.77,6,0,.911,2.34,1.18,wood)
        bevel(-2.77,7.18,0,1.129,.261,1.393,w)
    star(0,5.188,2.78,.629,gold)
    end(['Workshop','Clock','School'][variant])
# The Snowbell Express.
bevel(0,1.01,0,2.797,.595,6.756,ruby)
bevel(0,2.222,1.892,2.595,2.446,2.606,tea)
bevel(0,3.531,1.901,3.056,.264,3.082,navy)
bevel(0,3.751,1.901,3.132,.214,3.063,w)
globe(0,1.869,-1.079,1.1,.975,2.489,'19638a',14,7)
for z in [-2.097,-.114]:
    globe(0,1.86,z,1.027,1.008,.166,gold,12)
cone(0,2.59,-1.747,.369,.597,1.279,carbon)
cone(0,3.779,-1.747,.635,.635,.23,ruby)
for k in [-1,1]:
    box(1.301*k,2.528,1.833,.139,1.052,1.922,lemon)
    for j in range(4):
        globe(1.18*k,.699,1.416*j-2.172,.32,.693,.693,carbon,12,6)
        globe(1.431*k,.699,1.416*j-2.172,.158,.473,.473,ruby)
        globe(1.54*k,.699,1.416*j-2.172,.09,.205,.205,gold)
    box(k*1.61,.657,0,.124,.145,4.73,iv)
end('Express')
# A tiny fleet of passenger airships.
globe(0,0,0,2.19,2.15,4.43,[ruby,iv,gold,iv],16,10)
bevel(0,-2.243,0,1.614,.991,2.352,wood)
for k in [-1,1]:
    box(k*.839,-2.205,0,.096,.541,1.975,ice)
    box(1.429*k,.308,3.24,2.109,.146,1.41,tea,k*.37)
box(0,.243,3.806,.199,3.581,1.254,tea)
end('Blimp')
# Chalice, banked spruce branches and a grandstand.
cone(0,0,0,.775,.687,.387,navy,12)
cone(0,.38,0,.52,.239,.25,gold,12)
cone(0,.609,0,.209,.209,.566,gold,12)
cone(0,1.09,0,.303,.936,.93,[gold,'ffda50'],16)
cone(0,2.017,0,.987,.987,.124,lemon,16)
star(0,1.716,.788,.33,iv)
for k in [-1,1]:
    ring(k*.787,1.66,0,.56,.475,.132,gold)
end('Trophy')
cone(0,0,0,.33,.294,2.561,dark)
for j in range(4):
    z=.94+j*1.191
    r=2.3-.347*j
    cone(0,z,0,r,.02,2.75,['116973','0a8580'],14,.262)
    cone(0,z+.526,0,r*.918,.02,2.44,[ice,w],14,.231)
    for i in range(6):
        a=i*pi/3
        globe(.78*r*sin(a),z+.822,.78*r*cos(a),.289,.316,.311,[ruby,gold,tea][(i+j)%3],6,3)
end('Spruce')
for j in range(3):
    box(0,j*.701+.381,-j*.921,9,.782,.952,navy)
    box(0,j*.701+.789,-j*.921,9,.092,.962,red)
    for i in range(8):
        x=i*1.034-3.592
        z=-j*.921
        y=j*.701+1.128
        color1=[blue,ruby,gold,tea,pink][(i+j*3)%5]
        cone(x,y-.293,z,.309,.222,.591,color1,7)
        globe(x,y+.391,z,.253,.278,.257,[iv,'995745','ea9d61'][i%3],6,4)
        globe(x,y+.553,z,.275,.174,.283,color1,6,3)
        for k in [-1,1]:
            box(x+k*.338,y+.136,z,.133,.558,.144,color1,k*.49)
            box(x+k*.091,y+.399,z+.245,.049,.073,.041,ink)
end('Fans')
bpy.ops.export_scene.gltf(filepath=str(out/'festival.glb'),export_format='GLB',export_yup=True,
    export_vertex_color='ACTIVE',export_all_vertex_colors=True)
for i,obj in enumerate(bpy.context.scene.objects):
    obj.location=((i%4)*12,(i//4)*11,0)
bpy.ops.wm.save_as_mainfile(filepath=str(base.parent/'Snowbell Festival.blend'))
