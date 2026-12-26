"""Blender 5, run in background. A single mesh per prop with a shared vertex palette."""
import bpy, math, os
from math import sin, cos, pi
from pathlib import Path
bpy.ops.wm.read_factory_settings(use_empty=True)
base = Path(__file__).resolve().parents[2]
out = base/'game'/'mail_dash'
mat=bpy.data.materials.new('Gouache')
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
    detail=name.startswith(('Shop','Tree','Barn','Gate','Lamp','Cart','Van','Depot','Pine','Lodge','Garden','Power','Letter','Cottage','Package','Palm','Balloon','Island','Wheel','Tunnel','Rocket'))
    for poly in m.polygons:
        n=poly.normal
        center=poly.center
        for i in poly.vertices:
            normal=normals[i] or n
            hit=0.
            if detail:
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
        raise ValueError(f'Duplicate route model {name}')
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
def envelope(x,y,z,s,c=w,seal=red):
    bevel(x,y,z,s,.655*s,.135*s,c,s*.074)
    for k in [-1,1]:
        box(x+k*s*.217,y+s*.117,z+s*.084,.54*s,.044*s,.028*s,'b95e25',k*.57)
    globe(x,y-.03*s,z+.11*s,.124*s,.124*s,.049*s,seal,9,4)
    star(x,y-.03*s,z+.164*s,.076*s,'ffea87')
def wing(x,y,z,s):
    for k in [-1,1]:
        for j in range(3):
            a=.31+j*.148
            b=.44+j*.072
            points=[(b-a*.5,j*.142-.183),(b+a*.22,j*.142-.17),(b+a*.45,j*.142-.097),(b+a*.53,j*.142+.043),(b-a*.5,j*.142-.032)]
            face([(x+u*k*s,y+v*s,z) for u,v in points][::k],['ffbb4a','ffe9a5',w][j])
envelope(0,0,0,.79,'ffcf30','e53432')
face([(-.336,.219,.056),(.336,.219,.056),(0,-.006,.056)],'fff488')
end('Letter')
bevel(0,0,0,1.02,.82,.8,'ff9140',.088)
bevel(0,.24,0,1.08,.32,.86,sun,.052)
box(0,0,0,.16,.86,.88,red)
envelope(.04,.02,.46,.61)
for k in (-1,1):box(k*.15,.5,0,.31,.15,.2,red,k*.42)
wing(0,.12,0,1.25)
end('Package')
for k in (-1,1):
    x=k*1.03
    bevel(x,1.5,0,.29,3,.55,'087778')
    bevel(x,.195,0,.46,.39,.68,navy)
    for j in range(4):box(x,.67+j*.58,0,.31,.235,.57,iv)
    globe(x,3.52,0,.16,.17,.16,sun)
    for j in range(3):disk(x,.97+j*.58,.31,.068,'fff277')
bevel(0,3.13,0,2.61,.63,.67,'026c7c',.16)
bevel(0,3.2,.1,2.72,.54,.64,'16be97',.15)
bevel(0,3.49,0,2.74,.12,.7,sun)
wing(0,3.25,.49,1.44)
envelope(0,3.28,.54,1.07)
box(0,.011,0,2,.022,1.9,tea)
for j in range(2):
    for k in (-1,1):box(k*.34,.034,j*.66-.28,.48,.04,.16,iv)
end('Gate')
for name in ['Hop','Duck']:
    low=name=='Hop'
    y=.54 if low else 1.74
    for k in [-1,1]:
        box(.95*k,y*.55,0,.145,y*1.1,.2,ink)
        bevel(.95*k,.09,0,.32,.18,.64,navy)
        globe(.95*k,y+.389,0,.108,.114,.108,'ffc341')
        box(.95*k,y+.29,0,.25,.12,.26,ink)
    bevel(0,y,0,2.27,.65,.28,ink,.09)
    bevel(0,y,.087,2.22,.57,.19,'f53d33' if low else '1675db',.078)
    for i in (-1,1):
        for j in [-1,1]:
            box(i*.82+j*.103,y,.20,.12,.545,.022,iv,-.35)
        box(i*.18,y,.21,.53,.145,.028,w,(-1 if low else 1)*i*.55)
        disk(i*1.027,y,.22,.033,iv)
    end(name)
# A bubble cab, split windscreen, painted metal trim, roof parcel and whitewall tyres.
for name,coat in [('Van','ef5146'),('Cart','13ae99'),('Depot','2975da')]:
    box(0,.36,0,1.87,.38,3.12,ink)
    bevel(0,1.35,-.27,2.04,1.87,2.43,coat,.21)
    bevel(0,1.38,.81,2.02,1.7,1.19,iv,.19)
    bevel(0,1.66,1.406,1.78,.76,.18,navy,.082)
    for k in [-1,1]:
        bevel(.425*k,1.66,1.486,.78,.59,.09,'377e9f',.063)
        for j in range(2):
            box(.42*k-.12+j*.17,1.66,1.54,.084-j*.04,.53,.009,'70c9dc',-.36)
        box(.43*k,1.421,1.555,.49,.042,.024,ink,.21)
        bevel(k*1.09,1.61,1.18,.18,.3,.2,ink)
        box(k*1.01,1.42,-.22,.078,.25,2.35,iv)
        for z in [-.94,1.04]:
            globe(k*.91,.38,z,.19,.39,.394,ink,9,5)
            globe(k*1.066,.38,z,.069,.235,.234,iv)
            globe(k*1.121,.38,z,.049,.141,.14,sun)
    bevel(0,.87,1.32,2.08,.84,.86,coat,.205)
    bevel(0,.49,1.72,2.13,.197,.35,iv,.074)
    bevel(0,.81,1.75,.94,.29,.09,ink)
    for j in range(6):box(j*.139-.347,.81,1.804,.055,.21,.03,glass)
    for k in [-1,1]:
        for z,r,c in [(1.765,.216,'994354'),(1.79,.185,iv),(1.8,.147,'fff7aa')]:
            disk(k*.743,.89,z,r,c)
        box(k*.69,.54,1.91,.24,.15,.06,ink)
    star(0,1.124,1.765,.14,'ffdb50')
    bevel(0,2.27,-.01,2.16,.18,3.14,coat,.088)
    bevel(0,2.375,0,1.92,.119,1.47,iv)
    wing(0,2.56,.755,1.21)
    envelope(0,2.55,.86,.91,sun)
    if name=='Depot':
        # A tiny postal sorting garage with a checkered forecourt.
        # The lettering lives on the physical marquee in depot.tscn.
        box(0,.015,.39,4.39,.052,4.94,'c98059')
        for u in range(6):
            for j in range(6):
                box((u-2.5)*.715,.043,j*.713-1.63,.7,.022,.697,'f6cd95' if (j+u)%2 else 'fadba3')
        for k in [-1,1]:
            x=k*1.9
            bevel(x,1.56,.25,.36,3.14,1.12,iv)
            bevel(x,1.56,.814,.243,3.14,.13,'1671b5')
            for j in range(6):
                box(x,1.23+j*.298,.9,.249,.122,.045,iv,-.32)
            for y in [.11,2.74]:
                bevel(x,y,.25,.49,.21,1.23,navy)
            box(x,2.86,.25,.47,.116,1.22,sun)
            globe(x,3.88,.41,.155,.173,.159,sun)
            bevel(x,2.39,1,.41,.518,.31,ink)
            bevel(x,2.39,1.136,.32,.367,.22,'fff7a3')
            bevel(x,2.678,1,.503,.106,.49,red)
            bevel(x,2.13,1,.439,.11,.37,navy)
            for j in range(2):
                bevel(k*(1.59+j*.109),.427+j*.628,.92,.812-.21*j,.714-.15*j,.792,
                      'ffad33' if j==0 else ('e75b56' if k<0 else '56beae'))
                box(k*(1.59+j*.109),.427+j*.628,.925,.136,.728-.15*j,.805,red if j==0 else iv)
                envelope(k*(1.59+j*.109),.453+j*.628,1.342,.45-.12*j)
        box(0,3.048,-.36,4.36,.236,3.34,ink)
        for j in range(15):
            x=(j-7)*.294
            c=iv if j%2 else red
            box(x,3.03,1.17,.295,.136,.82,c,0,-.28)
            disk(x,2.913,1.585,.147,c,10)
            box(x,2.968,1.53,.294,.13,.1,c)
        bevel(0,3.492,.76,4.24,.891,1.02,red,.198)
        bevel(0,3.475,1.27,4.37,.837,.231,'ffb128',.166)
        bevel(0,3.475,1.348,4.24,.708,.166,'163967',.123)
        for k in [-1,1]:
            star(k*1.851,3.47,1.46,.165,'ffcc35')
            for j in range(4):globe(k*(.96+j*.251),3.951,.74,.071,.096,.073,'fff891',7,4)
        wing(0,4.166,.835,2.04)
        envelope(0,4.191,.952,1.367,'ffcf41')
        box(0,.047,2.486,4.38,.02,.778,red)
        for i in range(14):
            for j in range(2):box((i-6.5)*.302,.061,2.329+j*.303,.302,.014,.303,w if (i+j)%2 else ink)
    end(name)
box(0,1.06,0,2.18,.18,6,tea,0,-.33)
for k in [-1,1]:
    face([(k*1.076,.04,2.97),(k*1.076,2.052,-2.97),(k*1.076,.04,-2.97)],'087b81')
for j in range(9):box(0,1.153-(j-4)*.63*.33,(j-4)*.63,1.84,.02,.045,'3bdac0',0,-.33)
for k in (-1,1):box(k,1.14,0,.14,.08,6,sun,0,-.33)
for j in [-2,0,2]:
 for k in (-1,1):box(k*.25,1.19-j*.33,j,.47,.05,.27,iv,0,-.33)
end('Ramp')
box(0,.94,0,2.12,1.88,12,blue)
box(0,1.94,0,2.21,.12,12,iv)
bevel(0,.91,6.02,1.98,1.76,.1,navy)
for k in (-1,1):
    bevel(k*.457,1,6.1,.878,1.476,.12,'398cc9')
    for j in range(4):box(k*.457,.61+.26*j,6.172,.768,.044,.02,'2469a5')
    box(k*.121,.88,6.18,.053,.371,.065,sun)
    box(k*1.064,1.05,0,.063,.17,11.83,iv)
    box(k*1.064,.84,0,.066,.09,11.83,sun)
    box(k*.754,.21,6.09,.372,.145,.15,red)
for j in range(11):box(0,2.001,j-5,1.922,.012,.035,'d3b483')
for k in (-1,1):
 box(k,2.017,0,.11,.06,12,sun)
 for j in [-5,-3,3,5]:globe(k,.31,j,.13,.32,.32,ink)
end('Roof')
for i,coat in enumerate([red,blue,tea,pink]):
    for k in [-1,1]:
        globe(0,0,k*.55,.286,.067,.286,coat)
        globe(0,.044,k*.55,.241,.032,.222,sun)
        for j in [-1,1]:
            globe(j*.22,-.09,k*.43,.082,.106,.106,ink)
            globe(j*.294,-.09,k*.43,.028,.06,.06,'ffeb83',6,4)
    box(0,0,0,.572,.12,1.12,coat)
    for k in [-1,1]:box(k*.13,.061,0,.053,.035,1.13,iv)
    end('Board'+str(i))

for i,c in enumerate([pink,'80cc45','25ade7','ffa316','f54b45']):
    wing(0,0,0,1.23)
    globe(0,0,0,.604,.604,.288,c,12,6)
    ring(0,0,.185,.536,.536,.047,'ffeb9c',20)
    disk(0,0,.293,.438,c,16)
    if i==0:
        ring(0,.007,.31,.29,.29,.166,iv,10,-pi,pi)
        for k in [-1,1]:
            box(.206*k,.129,.329,.166,.28,.051,iv)
            box(.206*k,.261,.35,.166,.12,.05,ink)
    elif i==1:
        bevel(-.034,.101,.31,.304,.401,.07,iv)
        bevel(.054,-.096,.32,.53,.223,.08,iv)
        for j in range(2):box(.011,-.218-j*.07,.33,.34,.041,.03,ink,.14)
    elif i==2:
        for k in [-1,1]:
            bevel(.165*k,.09,.32,.22,.43,.058,iv)
            face([(.159*k,-.35,.336),(.151*k-.088,-.13,.336),(.151*k+.088,-.13,.336)],sun)
    elif i==3:
        for y in [.23,-.219]:box(.089,y,.32,.34,.095,.05,w)
        box(.095,.0,.32,.502,.102,.05,w,.86)
        box(.239,.158,.32,.087,.122,.05,w)
        for k in [-1,1]:box(-.23,0,.32,.082,.248,.05,ink,.8*k)
    else:
        globe(0,0,.34,.149,.343,.046,w,8,5)
        disk(0,.062,.397,.076,blue)
        for k in [-1,1]:box(.14*k,-.142,.33,.089,.223,.04,iv,.45*k)
        gem(0,-.316,.37,.075,sun)
    end('Power'+str(i))
# Sweet shops, fruit stalls and attic apartments.
for i,c in enumerate(['ffad74','69d4c5','ffce61','ff8e8b','81bbee','ffbfc6']):
    roof=['d5434d','188a8c','2972a2','c34055','345883','a74e72'][i]
    h=5.46+i%3*.54
    box(0,h*.5,0,6.58,h,6.86,c)
    box(0,.22,0,6.65,.44,7,'9d5647')
    box(0,2.99,0,6.69,.19,7.33,iv)
    for k in [-1,1]:
        box(k*3.12,h*.5,3.44,.22,h,.1,iv)
        box(k*1.73,h+.72,0,4.04,.27,7.48,roof,-k*.48)
        box(k*1.71,h+.69,3.71,3.94,.23,.3,w,-k*.48)
        for layer in range(3):
            box(k*(.9+layer*.94),h+1.45-layer*.48,0,.17,.2,7.21,roof,-k*.48)
        for z in (-1.85,1.85):
            box(k*3.308,1.52,z,.06,1.81,1.34,roof)
            box(k*3.35,1.52,z,.05,1.5,1.08,'4d91a3')
            box(k*3.382,1.8,z,.06,.11,1.17,w)
            box(k*3.382,1.52,z,.06,1.59,.08,w)
    box(0,h-.04,0,7.05,.25,7.25,roof)
    for k in [1,-1]:face([(-3.21,h,3.48*k),(3.21,h,3.48*k),(0,h+1.57,3.48*k)][::k],iv)
    disk(0,h+.62,3.5,.48,roof)
    disk(0,h+.62,3.53,.39,'fef2c5')
    box(.07,h+.7,3.55,.046,.28,.07,ink,-.73)
    box(-.11,h+.55,3.56,.04,.31,.07,ink,-1.03)
    box(2.25,h+1,1,.6,1.7,.62,wood)
    box(2.25,h+1.88,1,.78,.22,.78,iv)
    for x in [-2,0,2]:
        for y in [1.36,h-1.31]:
            box(x,y,3.475,1.55,1.87,.137,iv)
            box(x,y,3.571,1.27,1.61,.08,'2e607e')
            box(x,y-.09,3.62,1.14,1.26,.033,'4f91ab' if (i+x)%3 else 'ffb452')
            for j in range(2):
                box(x-.25+.19*j,y-.09,3.65,.07+j*.07,1.13,.02,'85d4db' if (i+x)%3 else 'ffdc8c',-.35)
            box(x,y,3.68,.091,1.64,.06,w)
            box(x,y+.35,3.68,1.24,.086,.04,w)
            box(x,y-.89,3.65,1.59,.16,.39,roof)
            if y>2:
                box(x,y-.76,3.87,1.36,.29,.35,wood)
                for j in range(3):
                    globe(x+.43*(j-1),y-.56,3.89,.295,.21,.23,'68a743',5,3)
                    disk(x+.43*(j-1),y-.53,4.124,.095,[pink,sun,w][j],6)
        if x:
            for j in range(3):
                box(x+(j-1)*.364,1.03,3.84,.32,.27+.12*(j%2),.25,[red,sun,tea][(i+j)%3])
    box(0,1.12,3.75,1.43,2.24,.11,roof)
    box(0,1.48,3.84,1.12,.95,.11,glass)
    box(0,1.48,3.911,.078,.95,.05,iv)
    globe(.45,.88,3.98,.095,.08,.09,sun,6,3)
    for j in range(13):
        x=(j-6)*.496
        ac=iv if j%2 else roof
        box(x,2.7,3.99,.497,.115,1.15,ac,0,-.33)
        box(x,2.39,4.51,.496,.22,.096,ac)
        disk(x,2.29,4.56,.247,ac,9)
    # A hanging sign faces the oncoming runner on either side of the street.
    for k in [-1,1]:
        box(k*2.78,3.54,4.27,.073,.074,1.51,navy)
        box(k*2.78,3.08,4.94,.17,.81,.86,roof)
        for side in [-1,1]:
            box(k*2.78+side*.09,3.08,4.94,.02,.64,.69,iv)
            globe(k*2.78+side*.12,3.08,4.94,.055,.197,.23,[red,tea,red][i%3],7,4)
    end('Shop'+str(i))
# Gently fluted foliage. The clusters vary by neighbourhood.
for i,c in enumerate(['4bba72','369e89','e7863a','574398','85bedd','ef7899']):
    cone(0,0,0,.32,.13,3.21,'995339',7)
    for k in [-1,1]:
        box(.46*k,2.4,0,.28,1.5,.28,wood,-.62*k)
    light=['99db4e','62d3a3','ffca46','9d66bc','e9fbff','ffb1be'][i]
    for j in range(5):
        t=j*1.2566
        globe(.84*cos(t),3.22+.21*sin(3*t),.84*sin(t),1.06,1.12,1.16,c,7,4)
    globe(0,4.23,0,1.38,1.51,1.43,light,8,5)
    for j in range(6):
        t=j*2.4
        globe(cos(t),4.11+.34*sin(t*3.29),sin(t),.56,.66,.55,light,6,3)
    if i in (0,1,5):
        for j in range(10):
            t=j*2.4
            globe(1.67*cos(t),3.31+.49*sin(t*3),1.67*sin(t),.123,.149,.123,'ff6955' if i!=5 else w,6,3)
    end('Tree'+str(i))
for j in [-1,0,1]:globe(2.31*j,-abs(j)*.39,0,2.71,2.11-abs(j),1.95,w,9,6)
end('Cloud')
for i,c in enumerate([red,tea,pink,sun]):
 globe(0,0,0,2.65,3.11,2.65,[c,iv],12,8)
 for j in [-1,1]:box(j*.51,-3,0,.08,2,.08,wood,-j*.12)
 box(0,-3.8,0,1.22,.84,1.24,wood)
 box(0,-3.5,0,1.31,.14,1.35,sun)
 end('Balloon'+str(i))
box(0,1.76,0,.13,3.52,.13,navy)
box(0,.32,0,.26,.64,.26,navy)
box(0,3.58,0,.43,.69,.43,'fff495')
for y in [3.25,3.97]:box(0,y,0,.61,.12,.61,navy)
globe(0,4.1,0,.14,.16,.14,sun)
end('Lamp')
for k in [-1,1]:box(k*3.55,2.78,0,.14,5.56,.14,wood)
for i in range(17):
 if i%2:globe((i-8)*.43,4.94+.055*((i-8)*.43)**2,0,.09,.09,.09,'ffef96',6,3)
 x=(i-8)*.43;y=4.86+.055*x*x
 box(x,y,0,.46,.045,.05,iv,.11*x)
 face([(x-.2,y,0),(x,y-.49,0),(x+.2,y,0)],[pink,iv,tea,sun,red][i%5])
end('Flags')
for k in range(6):
 a=k*pi/3
 box(1.27*sin(a),4.1+1.27*cos(a),0,.54,3,.13,iv,-a)
globe(0,4.1,.13,.41,.41,.24,red)
end('Sails')
box(0,2,0,2.43,4,2.46,iv)
globe(0,4,0,1.78,1.16,1.66,red)
box(0,.94,1.26,.86,1.88,.18,wood)
end('Mill')
for k in [-1,1]:box(k*1.75,.37,0,.16,.74,.16,iv)
for y in [.25,.62]:box(0,y,0,4,.11,.11,iv)
end('Fence')
# Region silhouettes and power-up signs
for name,coat in [('Barn','d84637'),('Lodge','5b87ae')]:
 box(0,1.68,0,6.9,3.35,5.5,coat)
 for d in [-1,1]:
  box(d*1.79,4.1,0,4.12,.27,6.12,iv if name=='Lodge' else ink,-d*.49)
  face([(-3.48,3.33,2.76*d),(3.48,3.33,2.76*d),(0,5.15,2.76*d)][::d],coat)
  box(3.34*d,1.82,2.78,.24,3.64,.18,iv)
  box(d*2.47,1.89,2.79,1.15,1.19,.12,iv)
  box(d*2.47,1.89,2.9,.93,.95,.11,sun)
  box(d*2.47,1.89,2.99,.1,.95,.07,wood)
 box(0,1.3,2.79,2.94,2.6,.15,iv)
 box(0,1.21,2.9,2.64,2.42,.12,wood)
 for d in [-1,1]:box(0,1.21,3.02,3.45,.16,.11,iv,d*.74)
 globe(0,3.8,2.86,.44,.44,.08,iv)
 globe(0,3.8,2.93,.31,.31,.08,glass)
 end(name)
for x,y in [(-1,.65),(1,.65),(0,1.94)]:
 box(x,y,0,1.94,1.27,1.5,'ffbf39')
 for k in [-1,1]:
  box(x+.53*k,y,0,.13,1.3,1.54,wood)
end('Hay')
for i in range(8):
 x=(i*5%8-4)*.6
 for k in [-1,1]:
  globe(x,.23,k*.77,.63,.33,.82,'679f49',6,4)
  globe(x,.42,k*.77,.24,.18,.22,[pink,sun,iv,red][i%4],6,4)
end('Hedge')
for j in range(5):
 box(0,.44+j*.74,0,.34,.95,.36,'c58855',-.14)
for k in range(6):
 a=pi*k/3
 def leaf(u,v,h):return (u*cos(a)+v*sin(a),h,u*sin(a)-v*cos(a))
 for d in [-1,1]:
  face([leaf(0,0,3.7),leaf(1,.47*d,4.3),leaf(2.12,0,3.35),leaf(1,0,4.5)],['45ad71','7bd960'][k%2])
 globe(.39*cos(a),3.56,.39*sin(a),.25,.26,.25,wood,6,4)
end('Palm')
for k in [1,-1]:
 box(k*.32,1.73,0,.06,3.41,.08,iv,-k*.25)
 box(k*.76,3.49,0,.42,.12,.41,sun)
box(0,2.57,0,2.2,.38,1.63,navy)
box(0,3.16,0,1.95,.89,1.48,glass)
for i in range(5):box(i*.46-.92,3.14,.76,.085,.93,.09,iv)
box(0,3.76,0,2.48,.27,2.02,red)
box(0,4.48,0,.08,1.33,.08,iv)
globe(0,5.1,0,.18,.18,.18,sun)
end('Tower')
for d in [-1,1]:
 for j in range(4):
  box(d*(.53+j*.04),.12+j*.18,0,.19,.19,.19,[tea,iv,sun,iv][j])
globe(0,.58,0,.56,.56,.28,pink,10,6)
end('Beacon')

# Garden and farmland
for j in range(7):
    x=j*.59-1.77
    y=.49+.32*sin(j*1.33)**2
    box(x,y*.48,0,.06,y,.062,'47894a')
    for k in [-1,1]:box(x+.132*k,y*.37,0,.317,.137,.091,'83d248',.56*k)
    for i in range(7):
        t=i*2*pi/7
        disk(x+.17*cos(t),y+.17*sin(t),.05,.109,'ffca19',6)
    disk(x,y,.075,.144,'a85634',8)
end('Garden')
for j in [-1,1]:
    box(j*2.24,2.7,0,.28,6,.28,navy,-j*.541)
for j in [0,5.42]:
    box(0,j,0,7 if j==0 else 1,.27,.76,red)
end('Stand')
for t in (0,.31):
    ring(0,0,t,4.76,4.76,.18,iv,36)
    ring(0,0,t,4.43,4.43,.068,sun,36)
for j in range(12):
    t=j*pi/6
    x,y=4.63*cos(t),4.63*sin(t)
    box(x/2,y/2,.097,4.73,.113,.124,iv,t)
    disk(x,y,.37,.548,[red,tea,sun,'ff79a7'][j%4])
    disk(x,y,.38,.342,'ffebb7')
    disk(x,y,.39,.26,'528ea3')
disk(0,0,.42,.93,red)
star(0,0,.45,.82,'fff080')
end('Wheel')
for i,c in enumerate([red,tea,pink]):
    cone(0,.01,0,2.85,2.93,2.5,[iv,c],16)
    cone(0,2.29,0,3.37,.04,2.91,[iv,c],16,.34)
    box(0,.95,2.86,1.53,1.91,.11,ink)
    box(0,5.59,0,.088,1.32,.111,iv)
    face([(0,5.59,0),(1.51,5.94,0),(0,6.35,0)],sun)
    end('Tent'+str(i))
# Sea glass and strawberry parasols
for i,c in enumerate([red,tea,sun]):
    globe(0,-.13,0,4.14,.51,3.71,'ffe1a0',11,5)
    cone(0,0,0,.081,.085,2.52,iv)
    cone(0,2.21,0,2.11,.074,.92,[iv,c],14,.22)
    globe(0,3.14,0,.135,.138,.135,c)
    globe(.72,.708,1.39,.437,.451,.437,[iv,c,iv,blue])
    for k in [-1,1]:box(k*.79,.314,.53,.763,.06,1.84,c)
    end('Island'+str(i))
for j in range(5):
    cone(0,j*1.73,0,2.17-j*.216,1.954-j*.216,1.74,iv if j%2==0 else red,14)
    disk(0,.76+j*1.73,2.112-j*.216,.315,navy)
cone(0,8.62,0,1.72,1.72,.39,navy)
cone(0,8.96,0,1.14,1.14,1.36,'ffea79')
for j in range(8):box(1.1*cos(.785*j),9.64,1.1*sin(.785*j),.125,1.45,.116,navy)
cone(0,10.31,0,1.67,.12,1.25,red)
globe(0,11.66,0,.204,.256,.204,sun)
end('BeaconHouse')
globe(0,.27,0,2.21,.628,.87,red)
box(0,.46,0,4.01,.23,1.46,iv)
box(0,2.17,0,.097,3.62,.099,wood)
for k in [-1,1]:
    face([(.07*k,1,0),(1.9*k,1,0),(.07*k,3.74+.51*k,0)][::k],w if k<0 else 'ffe578')
end('Yacht')

# Lantern mushrooms, snow lanterns and frosted firs
for i,cap in enumerate(['ea6b98','7563db']):
    for x,h,z in [(.63,.93,.54),(-.88,1.37,-.18),(.26,2.65,-.58)]:
        cone(x,0,z,.234*h,.107*h,h,'fee897',7)
        globe(x,h,z,.604*h,.47*h,.607*h,cap,9,6)
        globe(x,.902*h,z,.638*h,.197*h,.631*h,'ffb768',9,4)
        for j in range(7):
            t=j*.898
            globe(x+.44*h*cos(t),h*1.274,z+.44*h*sin(t),.099*h,.113*h,.095*h,'fff1b4',6,3)
    end('Lantern'+str(i))
box(0,1.25,0,.57,2.5,.57,wood)
for j in range(4):
    y=1+j*1.137
    a=2.19-j*.335
    cone(0,y,0,a,.102,2.61,'317489' if j%2 else '215772',12,.36)
    cone(0,y+.316,0,a*.96,.04,2.323,'ecfaff',12,.265)
    for k in range(6):
        t=k*pi/3+j*.31
        globe(a*cos(t)*.945,y+.375,a*sin(t)*.945,.17,.21,.17,[sun,red,'89fff5'][k%3],6,4)
star(0,7,0,.622,sun)
end('Pine')
for y,r in [(.76,.823),(1.72,.622)]:
    globe(0,y,0,r,r,r,'f7ffff',10,6)
for k in [-1,1]:
    disk(k*.18,1.794,.615,.067,navy)
    box(k*.895,1.115,0,.95,.083,.083,wood,.56*k)
for j in range(3):disk(0,.58+j*.223,.833,.074,ink)
globe(0,1.666,.639,.118,.114,.266,'fe852c')
cone(0,1.159,0,.64,.586,.213,red)
cone(0,2.09,0,.73,.734,.132,ink)
cone(0,2.15,0,.43,.454,.584,ink)
cone(0,2.21,0,.464,.464,.148,red)
end('Snowman')
for k in range(3):
    x=(k-1)*5.3
    h=[8,14,10][k]
    cone(x,0,2*abs(k-1),7.3,.23,h,'658abd',8)
    cone(x,h*.602,2*abs(k-1),3.44,.251,h*.411,'e6f6ff',8,1.04)
end('Peaks')
# Opal columns, suspended rocks, aurora planet
for j in range(7):
    x,z=1.12*cos(j*2.41),1.12*sin(j*2.41)
    h=1.29+(j*7%5)*.578
    co=['6eefff','ff9cff','a088fa'][j%3]
    cone(x,0,z,.632,.412,h,[co,'7c70dc',co],6)
    cone(x,h,z,.417,.025,.917,[co,'eeeaff'],6)
end('Crystal')
cone(0,-2.36,0,.325,2.87,2.31,['6741a7','8054c6'],8)
cone(0,-.122,0,2.996,2.746,.471,'be7eff',8)
for k in [-1,1]:
    star(k*2.56,2.92+k,0,.631,sun)
    gem(k*1.81,2.02,0,.235,iv)
end('Asteroid')
globe(0,0,0,4,4,4,'f68dbe',16,12)
for j in range(3):
    y=(j-1)*1.32-.18
    r=math.sqrt(16-y*y)+.07
    cone(0,y-.21,0,r+.21*y/r,r-.21*y/r,.42,['ffdf99','ffb2a8','e073c6'][j],18)
for j in range(3):
    def band(i,w):
        t=i*2*pi/36
        return (w*cos(t),w*.285*sin(t),w*sin(t))
    r=5.46+j*.77
    for i in range(36):
        face([band(i,r),band(i+1,r),band(i+1,r+.66),band(i,r+.66)],['ffb7e8','ffefbf','b2eeff'][j])
end('Saturn')

# District challenges. Y up, positive Z faces the courier.
def arrow(y,z,low=True):
    bevel(0,y,z,.97,.42,.12,red if low else blue)
    for k in [-1,1]:
        box(k*.17,y,z+.075,.48,.114,.028,w,(-1 if low else 1)*k*.50)
for x in [-3.82,-1.275,1.275,3.82]:
    bevel(x,1.75,0,.14,3.5,.31,navy)
    for j in range(5):box(x,.33+j*.64,.16,.14,.27,.08,sun,-.18)
bevel(0,3.6,0,7.98,.52,.63,'dc4b52')
for k in [-1,1]:
    for j in range(4): box(k*(1.04+j*.72),3.59,.34,.43,.45,.07,iv,-.21)
wing(0,3.72,.37,1.47)
envelope(0,3.71,.43,1.08)
end('Garage')
for name,coat in [('Door','64789a'),('Open','14b396')]:
    bevel(0,1.62,0,2.41,3.24,.19,coat)
    for i in range(10):box(0,i*.305+.21,.105,2.38,.031,.015,navy)
    bevel(0,1.55,.12,1.27,1.16,.14,coat if name=='Open' else red)
    for k in [-1,1]:
        if name=='Open':box(k*.20,1.56,.21,.71,.16,.03,w,-k*.72)
        else:box(0,1.55,.21,1.18,.18,.03,w,k*.785)
    box(0,.1,0,2.4,.2,.24,ink)
    end(name)
# The tractor shares the van's metre scale and front contact plane.
bevel(0,.64,0,1.43,.71,3.16,'319d6c')
bevel(0,1.07,.93,1.24,.82,1.67,'5fc549')
bevel(0,1.76,-.68,1.34,1.14,1.51,glass)
bevel(0,2.29,-.68,1.64,.17,1.81,'8cdc53')
bevel(0,.51,1.79,1.61,.25,.30,sun)
for k in [-1,1]:
    box(.625*k,1.69,.093,.13,.99,.14,'57b64d')
    for j,z in enumerate([1.08,-.95]):
        r=.48+j*.27
        globe(.83*k,r,z,.31,r,r,ink,10,6)
        globe(k*1.068,r,z,.12,r*.56,r*.56,sun)
    disk(k*.43,1.25,1.78,.118,iv)
for j in range(5):box((j-2)*.12,1.11,1.777,.068,.51,.05,ink)
box(.53,1.65,.54,.13,1.23,.14,navy)
end('Tractor')
bevel(0,.39,0,2.15,.78,.73,'ffb22d',.12)
for j in range(13):box((j-6)*.15,.41,.365,.067,.53+(j%3)*.09,.031,'ffdf62',.07*sin(j))
for k in [-1,1]:bevel(.69*k,.405,0,.12,.81,.79,wood)
arrow(.44,.425)
end('Bale')
for high in [False,True]:
    h=1.71 if high else .48
    globe(0,h,0,1.25,.38,.38,'96513f',10)
    for k in [-1,1]:
        if high:bevel(k*1.024,.93,0,.24,1.86,.33,wood)
        for j in range(3):
            globe(k*(.61+j*.19),h+.27+.071*(j%2),.06,.29,.24,.27,'68cb89')
            disk(k*(.65+j*.18),h+.4,.32,.061,'fff989')
    arrow(h,.41,not high)
    end('Branch' if high else 'Log')
# A raised pier and a high trail above the boardwalk.
for j in range(12):bevel(0,1.93,-5.5+j,2.04,.16,.97,'e7ae6c')
for k in [-1,1]:
    for z in [-5,0,5]:
        bevel(.86*k,1,z,.24,2,.27,'9e614d')
        for y in [.24,1.55]:box(.86*k,y,z,.27,.14,.3,iv)
    box(.99*k,1.84,0,.14,.22,12,tea)
bevel(0,1.77,5.89,2.1,.31,.23,tea)
end('Pier')
bevel(0,.39,0,1.87,.22,3.6,ink)
bevel(0,.42,1.83,2,.29,.22,sun)
for k in [-1,1]:
    for z in [-1.31,1.31]:globe(.77*k,.29,z,.18,.29,.29,navy)
for i,c in enumerate([red,tea,blue]):
    z=(i-1)*1.09
    bevel(0,1,z,1.65,.99,.88,c,.14)
    for k in [-1,1]:box(.57*k,1,z,.105,1.02,.93,sun)
    box(0,1.55,z,.41,.14,.2,navy)
envelope(0,1,1.55,.69)
end('Baggage')
for j in [-1,1]:bevel(.52*j,.44,0,.94,.84,.79,pink if j==1 else blue)
arrow(.44,.42)
end('Cases')
globe(0,0,0,1,1,1,'d5f3ff',12,7)
for j in range(8):
    a=j*2*pi/8
    globe(.25*sin(3*a),.94*sin(a),.94*cos(a),.21,.115,.13,'a0dafa')
end('Snowball')
bevel(0,.016,0,2.37,.032,11.96,'7fd3f9')
for i in range(8):
    box(.79*sin(i*3),.04,i*1.38-4.6,.044,.009,.88 if i%2 else 1.54,iv)
for k in [-1,1]:box(1.14*k,.04,0,.046,.01,11.83,'eafeff')
end('Ice')
globe(0,.46,0,.88,.54,.62,'774796',9)
for t in range(6):
    globe(.67*cos(1.04*t),.5+.36*sin(t*1.04),.3,.24,.18,.21,'ff794b')
arrow(.5,.62)
end('Meteor')
# Winged buoys, glowing seals, airborne rings and the golden post.
for name,col in [('Seal','ffc215'),('Firefly','b9ff41'),('SkyRing','43f0ff')]:
    ring(0,0,0,.762,.762,.13,col,28)
    ring(0,0,.02,.699,.699,.05,iv,28)
    for i in range(8):disk(.70*cos(i*pi/4),.70*sin(i*pi/4),.04,.043,w)
    if name=='Seal':
        disk(0,0,.03,.47,'ec7809')
        star(0,0,.08,.42,'fff460')
    else:
        wing(0,.02,0,.76)
        globe(0,0,.055,.21,.28,.21,col)
    end(name)
for k in [-1,1]:
    for j in range(5):bevel(k*1.05,.028,j*2.33+1.3,.09,.05,1.86,sun)
    for j in range(3):box(k*.82,.057,j*3.2+1.5,.23,.02,.43,'ffe757')
end('GoldTrail')
for k in [-1,1]:
    bevel(k*1.08,1.61,0,.29,3.22,.5,'fb920a')
    for j in range(5):bevel(k*1.08,.35+j*.595,0,.33,.21,.55,'fff27c')
    globe(k*1.08,3.48,0,.21,.21,.21,'fff491')
bevel(0,3.25,0,2.6,.68,.68,'ff8b0b')
bevel(0,3.29,.13,2.48,.51,.55,'ffd838')
wing(0,3.35,.42,1.45)
disk(0,3.36,.50,.51,'dc5e1a')
star(0,3.36,.55,.485,'fff579')
end('GoldGate')
bevel(0,.78,0,1.24,1.27,.8,'158b9c',.19)
bevel(0,1.417,0,1.1,.032,.71,navy,.01)
envelope(0,.76,.42,.79)
for k in [-1,1]:box(.45*k,.16,0,.15,.32,.39,navy)
end('Postbox')
bevel(0,.157,.45,1.39,.39,.94,red,.18)
box(0,.16,.94,.93,.114,.03,navy)
end('PostLid')
bevel(0,.38,0,.10,.86,.11,ink)
bevel(.18,.68,0,.45,.28,.12,'f43942')
star(.18,.68,.07,.11,iv)
end('PostFlag')
globe(0,0,0,1,1,1,'814b99',12,7)
for j in range(9):
    a=2*pi*j/9
    globe(.36*sin(j*4),.91*sin(a),.91*cos(a),.21,.19,.16,'ff6936' if j%2 else 'ffdc54',7,4)
end('Comet')

# Linear packed masks for a 12 x 24 metre strip. Mipmaps keep the seams
# quiet at the vanishing point. Red is stone, green is planks, blue is shade.
def pave():
    import numpy as np
    import zlib,struct
    rng=np.random.default_rng(9)
    n=512
    z,x=np.mgrid[:2*n,:n].astype(np.float32)
    z=(z+.5)*12/n
    x=(x+.5)*12/n-6
    def ramp(s):
        q=np.clip(s,0,1)
        return q*q*(3-2*q)
    def brick(u,v,roundness):
        a=np.abs(u%1-.5)
        b=np.abs(v%1-.5)
        sdf=np.hypot(np.maximum(0,a-.5+roundness*.57),np.maximum(0,b-.5+roundness))-roundness
        sdf=np.maximum(sdf,np.maximum((a-.5)*1.75,b-.5))
        block=rng.uniform(-.052,.052,(64,64))[np.floor(u).astype(int),np.floor(v).astype(int)]
        return .838+block-.227*ramp((sdf+.038)*38)+.116*ramp((sdf+.078)*26)*(v%1<.55)
    stone=brick(x/1.26+np.floor(z/.75)*.5,z/.75,.093)
    planks=brick(x/3+np.floor(z*2)*.5,z*2,.049)+.021*np.sin(107*z+np.sin(3*x+56*z))
    shade=ramp((np.abs(x)-2.82)*.48)*.53
    # Dappled light from overhanging trees and the building line.
    for side in (-1,1):
        for i in (0,1):
            u=x*side
            v=(z+12-12*i-5+(u-5.9)*.51)%24-12
            q=u-4.7+.59*side+.23*i
            canopy=ramp((2.15-np.hypot(q,v))/.59)*.76
            for j in range(42):
                a=rng.uniform(0,6.28)
                r=rng.uniform(1.39,2.37)
                d=np.hypot(q-r*np.cos(a),v-r*np.sin(a))
                canopy=np.maximum(canopy,ramp((rng.uniform(.14,.76)-d)/.226)*rng.uniform(.44,1))
            shade=np.maximum(shade,canopy)
    seed=rng.normal(0,.013,x.shape)
    data=np.dstack([stone+seed,planks+seed,shade])
    def chunk(tag,data):
        return struct.pack('>I',len(data))+tag+data+struct.pack('>I',zlib.crc32(tag+data))
    pixels=b''.join(b'\0'+row.tobytes() for row in np.uint8(np.clip(data*255,0,255)))
    hdr=struct.pack('>IIBBBBB',n,n*2,8,2,0,0,0)
    (out/'paving.png').write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',hdr)+chunk(b'IDAT',zlib.compress(pixels,9))+chunk(b'IEND',b''))
pave()
# Keep the Town landmark independent from the full runner scenery.
for town,filename in [(True,'postal_stop.glb'),(False,'post.glb')]:
    for obj in bpy.context.scene.objects:
        obj.select_set((obj.name=='Depot')==town)
    bpy.ops.export_scene.gltf(filepath=str(out/filename),export_format='GLB',export_yup=True,
        export_vertex_color='ACTIVE',export_all_vertex_colors=True,use_selection=True)
for i,o in enumerate(sorted(bpy.context.scene.objects,key=lambda x:x.name)):
 o.location=((i%8)*20,(i//8)*17,0)
bpy.ops.wm.save_as_mainfile(filepath=str(base.parent/'Air Mail Dash.blend'))
