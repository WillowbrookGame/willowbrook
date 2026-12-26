"""Blender 5.3 • blender -b -t 4 -P art/tiny/bake.py
Mesh library for Willowbrook. Bake ambient occlusion into point colours once.
Coordinates in play space (+Y up, -Z into the screen).
"""
import bpy, math, random
from math import pi, sin, cos, sqrt, exp
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
from pathlib import Path
bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(__file__).resolve().parents[2]/'game'/'tiny'
mat=bpy.data.materials.new('Honey')
mat.use_nodes=True
tree=mat.node_tree
col=tree.nodes.new('ShaderNodeVertexColor')
col.layer_name='Tint'
tree.links.new(col.outputs[0],tree.nodes.get('Principled BSDF').inputs[0])
rng=random.Random(149)
T=2*pi
white='fffaf0'; cream='ffe7ae'; red='f23b44'; gold='ffc233'; brown='97412c'; ice='80e3ff'
paper='fff3cf'; green='82c532'; teal='27b4a7'; rose='ff819f'; espresso='522641'; navy='202647'
verts=[]; normals=[]; faces=[]; colors=[]
# Insect skin weights. Each vertex carries its part ID and a local joint
# coordinate. The mobile vertex shader animates an entire bug in one draw.
bones=[]; part=0
def pt(p,c,n=None):
    x,y,z=p
    verts.append((x,-z,y))
    bones.append((part,0.))
    normals.append(V((n[0],-n[2],n[1])).normalized() if n is not None else None)
    colors.append(tuple((int(c[j:j+2],16)/255)**2.2 for j in (0,2,4)))
    return len(verts)-1
def face(q,c):
    faces.append(tuple(pt(p,c) for p in q))
def skin(fn,n,l,c,nf=None,cap=False,loop=True):
    # Parametric surface with shared smooth normals and variable ring colours.
    a=[T*j/n for j in range(n if loop else n+1)]
    steps=[[V(fn(t,i/l)) for t in a] for i in range(l+1)]
    start=len(verts)
    for i,row in enumerate(steps):
        for j,p in enumerate(row):
            delta=row[(j+1)%len(a) if loop else min(n,j+1)]-row[j-1 if loop else max(0,j-1)]
            up=steps[min(l,i+1)][j]-steps[max(0,i-1)][j]
            norm=nf(p) if nf else up.cross(delta)
            pt(p,c if isinstance(c,str) else c(a[j],i/l),norm)
    for i in range(l):
        for j in range(n):
            b=start+i*len(a); k=(j+1)%len(a)
            faces.append((b+j,b+j+len(a),b+k+len(a),b+k))
    if cap:
        face(steps[0],c if isinstance(c,str) else c(0,0))
        face(steps[-1][::-1],c if isinstance(c,str) else c(0,1))
def ball(x,y,z,w,h,d,c,n=10,l=6):
    def p(t,v):
        u=(v-.5)*3.137
        return x+w*cos(t)*cos(u),y+h*sin(u),z+d*sin(t)*cos(u)
    skin(p,n,l,c,lambda q: V(((q.x-x)/w**2,(q.y-y)/h**2,(q.z-z)/d**2)))
def lathe(x,y,z,profile,c,n=18,cap=True):
    def p(t,v):
        r,h=profile[round(v*(len(profile)-1))]
        return x+cos(t)*r,y+h,z+sin(t)*r
    skin(p,n,len(profile)-1,c,cap=cap)
def tube(points,r,c,n=7,segmented=False):
    first=len(verts)
    path=list(map(V,points))
    def p(t,v):
        i=round(v*(len(path)-1))
        axis=(path[min(i+1,len(path)-1)]-path[max(0,i-1)]).normalized()
        normal=axis.cross(V((0,0,1))).normalized()
        b=normal.cross(axis)
        return path[i]+(normal*cos(t)+b*sin(t))*(r if type(r)!=list else r[i])
    skin(p,n,len(path)-1,c,cap=True)
    if segmented:
        for ix in range(first,len(verts)):
            ring=(ix-first)//n
            if ring>=len(path): ring=0 if ring==len(path) else len(path)-1
            bones[ix]=(part,ring/2)
def box(x,y,z,w,h,d,c,r=.06):
    r=min(r,w*.43,d*.43,h*.43)
    def layer(offset,inset):
        a=w/2-inset;b=d/2-inset;s=r-inset*.77
        return [(x+i,y+offset,z+j) for i,j in [(a,-b+s),(a,b-s),(a-s,b),(-a+s,b),(-a,b-s),(-a,-b+s),(-a+s,-b),(a-s,-b)]]
    path=[layer(-h/2,r*.8),layer(-h/2+r,0),layer(h/2-r,0),layer(h/2,r*.8)]
    face(path[0],c);face(path[-1][::-1],c)
    for a,b in zip(path,path[1:]):
        for i in range(8):face([a[i-1],b[i-1],b[i],a[i]],c)
def sparkle(x,y,z,r,c):
    pts=[(x+r*sin(i*pi/5)*(.48 if i%2 else 1),y+r*cos(i*pi/5)*(.48 if i%2 else 1),z) for i in range(10)]
    for i in range(10):face([pts[i],pts[i-1],(x,y,z+r*.32)],c)
def finish(name):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces);mesh.update()
    mesh.materials.append(mat)
    if any(i for i,j in bones):
        uv=mesh.uv_layers.new(name="Joints")
        for loop in mesh.loops:
            i,j=bones[loop.vertex_index]
            uv.data[loop.index].uv=(i/32,1-j)
    for poly in mesh.polygons:
        for index in poly.vertices:
            if normals[index] is None: normals[index]=poly.normal.copy()
    mesh.normals_split_custom_set_from_vertices(normals)
    ao=mesh.color_attributes.new(name='Tint',type='BYTE_COLOR',domain='POINT')
    bvh=BVHTree.FromPolygons(verts,faces)
    rays=[]
    for j in range(24):
        h=(j+.5)/12-1; r=sqrt(1-h*h)
        rays.append(V((r*cos(j*2.4),r*sin(j*2.4),h)))
    for i,q in enumerate(verts):
        k=0.; normal=normals[i]; p=V(q)+normal*.018
        for ray in rays:
            weight=normal.dot(ray)
            if weight<=.04:continue
            distance=bvh.ray_cast(p,ray,1.32)[3]
            if distance is not None:k+=weight*(1-distance/1.32)
        k=min(.7,k*.145)
        r,g,b=colors[i]
        ao.data[i].color=(r*(1-k),g*(1-k*.91),b*(1-k*.67),1.)
    obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj)
    verts.clear();faces.clear();colors.clear();normals.clear();bones.clear()

def frond(center,angle,length,rise,bow,width,c,n=5):
    def p(t,v):
        along=length*v
        across=(t/pi-1)*width*(.02+sin(v*pi)**.75)
        return center[0]+cos(angle)*along+sin(angle)*across,center[1]+rise*v+bow*4*v*(1-v)+abs(across)*.32,center[2]+sin(angle)*along-cos(angle)*across
    skin(p,2,n,c,loop=False)

# Waxy, gently curling blades, clover, and beads of dew.
for i in range(19):
    a=rng.random()*T; h=rng.uniform(2.6,10)
    frond((rng.uniform(-1.2,1.2),-.14,rng.uniform(-1.35,1.35)),a,rng.uniform(1.1,3.9),h,h*.3,rng.uniform(.22,.67),rng.choice(['00845c','6abc32','2bb044','bcde39','35a549']),4)
finish('Blades')
for i in range(11):
    frond((0,0,0),i*2.4,rng.uniform(.56,1.6),rng.uniform(.14,1.),rng.uniform(.19,.59),.35,rng.choice(['3cb449','79bb27','aedd31']),4)
for i in range(3):
    x=.43-i*.53;z=-.64+i*.34;y=1.12+.38*sin(i*1.7)
    tube([(0,0,0),(x*.7,y*.5,z*.6),(x,y,z)],.049,'268447',5)
    for j in range(5):
        a=j*T/5
        ball(x+.225*cos(a),y+.08*sin(a),z+.225*sin(a),.178,.097,.178,white if i!=2 else rose,6,3)
    ball(x,y+.058,z,.184,.11,.184,gold,7,4)
finish('Woodruff')
for kind,h,hue,tip in [('Daisy',7.8,'ffd392',white),('Aster',6.6,'ff554e','ffaeab'),('Marigold',9.7,'ff751b','ffe63b')]:
    tube([(sin(i*.8)*.35,i*h/5,0) for i in range(6)], [.26,.245,.21,.204,.185,.19],'60b83e')
    for i in range(3):frond((.1,h*(.2+.187*i),0),i*2.55,2.6,.67,.42,.86,'85cf36' if i!=1 else '3dba5f')
    for i in range(12):
        q=i*T/12
        def petal(t,v):
            a=.43+2.19*v
            b=.657*(.03+sin(pi*v)**.5)*(t/pi-1)
            xx=a*cos(q)+b*sin(q); yy=a*sin(q)-b*cos(q)
            up=abs(b)*.47+.62*v*v+.13*(i%2)
            return -.265+xx,h+up*.74+yy*.67,-yy*.74+up*.67
        skin(petal,2,6,lambda t,v: hue if v<.38 else tip,loop=False)
    ball(-.27,h+.14,.12,1.04,.88,.91,gold,14,8)
    for i in range(16):
        t=i*2.4;r=.2*sqrt(i)
        ball(-.27+r*cos(t),h+.17+.74*sqrt(1-r*r)+r*sin(t)*.66,.17+.64*sqrt(1-r*r)-r*sin(t)*.74,.148,.15,.148,'ffcf32' if i%3 else 'ff9323',6,3)
    finish(kind)

lathe(0,0,0,[(.93,0),(1.01,.45),(.86,1.2),(.62,2.1),(.84,2.69)],'ffedbb')
lathe(0,0,0,[(.41,2.53),(2,2.56),(2.76,2.68),(3.18,2.86)],'ffce91',24)
lathe(0,0,0,[(3.07,2.68),(3.23,2.83),(3.24,3.09),(2.91,3.67),(2.15,4.34),(1.24,4.71),(.07,4.93)],lambda t,v: 'ce2041' if v<.3 else 'ff4834',24)
for i in range(12):
    a=T*i/12
    for j in [0,1]:
        if j and i%2: continue
        b=a+j*.36; r=2.99-j*1.29;s=.15+.13*(i%2)+j*.228
        ball(r*cos(b),3.43+1.045*j,r*sin(b),s,.26,s,'fff5ce',8,4)
for i in range(16):
    a=T*i/16
    tube([(.77*cos(a),2.47,.77*sin(a)),(2.91*cos(a),2.77,2.91*sin(a))],.042,'f89e54',4)
ball(0,4.91,0,.64,.1,.68,white)
finish('Parasol')

# Acorn lantern cottages with scalloped roofs and warm window glass.
lathe(0,0,0,[(1.7,0),(2.14,1.4),(1.88,2.76),(1.56,3.5)],'d97839',16)
for i in range(12):
    a=i*T/12
    ball(1.75*cos(a),3.61,1.75*sin(a),.73,.85,.73,'a13939' if i%2 else 'bf5236',8,5)
lathe(0,0,0,[(2.4,3.91),(2.29,4.25),(1.66,4.89),(.83,5.22),(.31,5.33)],'90343f')
tube([(0,5.28,0),(0,5.63,0),(.51,5.97,.1)],.195,espresso)
frond((.32,5.84,.1),2.8,1.79,.22,.39,.64,green)
box(0,.91,2.04,1.52,2.31,.32,espresso,.24)
box(0,.95,2.26,1.22,2.09,.18,'009583',.14)
ball(.34,.94,2.4,.12,.12,.12,gold)
for s in [-1,1]:
    ball(s*1.22,2.38,1.53,.67,.7,.42,espresso)
    ball(s*1.22,2.38,1.65,.53,.54,.43,'ffdd57')
    box(s*1.22,2.38,2.09,.81,.079,.06,brown)
    box(s*1.22,2.38,2.09,.081,.9,.06,brown)
sparkle(0,1.52,2.37,.25,gold)
finish('Acorn')

# Nursery bear, squashy feet, contrast pads, bow and embroidered freckles.
fur='c57c44'; face_c='ffdfac'
ball(0,2.88,0,2.68,2.92,2.23,fur,18,10)
ball(0,2.62,.69,2.07,2.3,1.71,face_c,15,8)
ball(0,6.01,.11,3.11,2.64,2.35,fur,22,14)
for s in [-1,1]:
    ball(s*2.33,7.91,.14,1.21,1.22,.81,fur,14,8)
    ball(s*2.33,7.91,.53,.851,.813,.53,'ffb480',12,7)
    ball(s*1.28,6.52,2.2,.27,.35,.26,navy)
    ball(s*1.28-.071,6.62,2.413,.097,.094,.062,white,7,4)
    ball(s*1.75,5.84,2.035,.37,.21,.12,'fa9279')
    ball(s*2.53,3.18,.54,1.14,1.74,1.27,fur,12,7)
    ball(s*1.92,1.45,2.01,1.56,1.43,1.47,fur,14,8)
    ball(s*1.92,1.39,2.98,1.12,1.02,.62,face_c)
    ball(s*1.92,1.15,3.47,.65,.49,.19,'c78157')
    for i in range(3):ball(s*1.92+(i-1)*.47,1.84-.11*abs(i-1),3.49,.185,.206,.11,'c78157',7,4)
    ball(s*.79,3.8,2.25,.98,.62,.41,teal,12,6)
ball(0,3.8,2.55,.61,.54,.42,'006887')
ball(0,5.66,2.22,1.4,.94,.81,face_c,14,9)
ball(0,5.97,3.01,.5,.31,.29,espresso)
tube([(0,5.83,3.04),(0,5.46,3.04)],.045,espresso)
for s in [-1,1]:tube([(0,5.51,3.047),(s*.24,5.39,3.03),(s*.48,5.51,2.975)],.05,espresso)
finish('Bear')

# Miniature train, enamel wheels, brass rims.
box(0,.91,0,3.4,.49,6.6,red,.16)
box(0,1.95,.81,2.94,1.86,4.58,teal,.29)
box(0,2.62,-1.88,3.1,3.11,2.66,'2387ef',.14)
box(0,4.16,-1.88,3.69,.45,3.17,gold,.16)
box(0,3.46,-.521,2.18,.95,.125,navy)
lathe(0,2.8,1.75,[(.61,0),(.49,.62),(.82,1.53),(.75,1.74)],red)
ball(0,2.1,3.07,.77,.71,.32,navy)
ball(0,2.1,3.22,.53,.53,.29,gold)
for s in [-1,1]:
    box(s*1.53,3.34,-1.88,.14,1.18,1.54,ice)
    for j in range(3):
        ball(s*1.6,.89,(j-1)*2.08,.39,.9,.9,navy)
        ball(s*1.8,.89,(j-1)*2.08,.28,.65,.65,red)
        ball(s*2.03,.89,(j-1)*2.08,.13,.27,.27,gold)
finish('Train')

lathe(0,0,0,[(2.7,0),(3.,.37),(2.54,.79),(.53,1.26),(.29,2.),(.29,8.)],teal)
lathe(0,6.2,0,[(4.11,0),(4.03,.4),(2.41,5.1)],lambda t,v: 'ff8c50' if round(t/T*24)%2 else gold,24)
for i in range(12):
    t=T*i/12
    ball(cos(t)*3.91,6.23,sin(t)*3.91,1.07,.48,1.07,'ffcd49',8,4)
ball(0,11.62,0,.56,.58,.59,'ffb329')
finish('Lamp')

# Stacked blueberry pancakes with rolled lips and thick maple syrup.
def cake():
    for i in range(5):
        r=3.24-i*.21; h=1.31*(i+1); z=-3.45*i
        for j in range(i+1):
            y=h-j*1.31
            lathe(0,y,z,[(r-.17,-1.31),(r-.03,-1.19),(r+.02,-.81),(r,-.31),(r-.16,-.12),(r-.48,-.04),(.04,0)],lambda t,v:'cc6926' if v<.24 else 'ffb744' if v<.7 else 'ed8931',24)
        def drip(t,v):
            d=sum(.49*exp(-30*sin((t-a)*.5)**2) for a in (1.2,1.52,2.29,3.56,5.26))
            w=r*(.82+.22*sin(t*3+i)*.48+.104*cos(t*7))
            rad=[w-.05,w,w-.17,.13][round(v*3)]
            return rad*cos(t),h+[.05-.83*d,.04,.107,.125][round(v*3)],z+rad*sin(t)
        skin(drip,48,3,lambda t,v:'9e370f' if v<.17 else 'd85c0c',cap=True)
        for side in (-1,1):
            for j in range(3 if i%2 else 2):
                x=side*(r-.62-.33*j); pz=z+.21+.62*j
                ball(x,h+.29,pz,.37,.34,.38,'5051a9',10,6)
                ball(x,h+.51,pz+.12,.15,.093,.16,navy,7,3)
    box(.35,6.91,-13.96,2.11,.59,1.46,'ffe557',.14)
cake()
finish('Shortstack')
def berry():
    lathe(0,0,0,[(.15,0),(.68,.43),(1.27,1.21),(1.64,2.36),(1.48,2.93),(.95,3.32),(.11,3.39)],'f3294a',18)
    for j,r in enumerate([.75,1.11,1.36,1.52,1.61,1.48]):
        for i in range(5+j):
            t=i*T/(5+j)+j*.86
            ball(r*cos(t),.55+.46*j,r*sin(t),.073,.138,.072,'ffde77',5,3)
    for i in range(7):frond((0,3.52,0),i*T/7,1.71,-.68,.14,.49,green,4)
    tube([(0,3.31,0),(.14,4.11,.23)],.163,'488b39')
berry()
finish('Berry')
lathe(0,0,0,[(1.9,0),(2.27,.1),(2.6,.63),(2.67,4.94),(2.72,5.27),(2.55,5.46),(2.35,5.31),(2.31,4.88)],'1dbfbb',24,False)
lathe(0,4.92,0,[(2.35,0),(2.39,.03)],brown,24)
for i in range(11):
    a=T*i/11
    for j in range(3):
        ball(2.65*cos(a+.24*j),1.2+j*1.42,2.65*sin(a+.24*j),.286,.284,.105,white,7,4)
tube([(2.42+2.26*sin(i*pi/12),2.87+1.61*cos(i*pi/12),0) for i in range(13)],.43,teal,10)
finish('Mug')
for j in range(5):
    lathe(0,j*.52,0,[(2.55,.0),(3.43,.21),(4.49,.83),(4.45,1.02),(4.14,1.09),(2.67,.6),(.16,.49)],white if j%2 else '91dfff',22)
finish('Plates')

lathe(0,0,0,[(2.4,0),(2.57,.31),(2.64,5.3),(2.34,5.62),(1.27,6.78),(1.14,8.01)],'fff1d4',20)
lathe(0,7.83,0,[(1.44,0),(1.38,.72),(1.21,.83)],red)
lathe(0,1.2,0,[(2.61,0),(2.68,3.2)],'548af6',20)
for x in (-1,1):sparkle(x*1.48,3.15,2.26,.52,gold)
ball(0,2.89,2.57,1.07,1.22,.32,white)
ball(0,3.09,2.85,.55,.47,.11,'43cfe6')
finish('Milk')
box(0,3.07,0,8.62,5.85,5.26,red,.72)
box(0,5.87,0,8.71,.53,5.39,navy,.25)
for z in (-1.17,1.17):
    box(0,6.17,z,7.21,.17,1.53,espresso)
    box(0,7.4,z,5.46,3.07,.93,brown,.42)
    box(0,7.46,z+.39,5.18,2.41,.24,'e9a34b')
    for s in (-1,1):ball(s*1.37,8.81,z,1.77,1.21,.541,'e89849')
for x in (-3.1,3.1):ball(x,1,2.62,.62,.62,.257,cream)
box(0,3.3,2.67,3.35,1.32,.24,white,.26)
sparkle(0,3.35,2.82,.54,red)
finish('Toaster')

# Articulation is done by the game. Keep the mount bodies below 2500 triangles.
for j,name in enumerate(['Dot','Pip','Skipper','Worker']):
    shell=[red,'83d43b','16cbb7','ac452b'][j]
    dark=[navy,'245338','15426b','612336'][j]
    part=14
    ball(0,.54,.14,.83 if j==0 else .48,.53 if j==0 else .4,.99 if j!=2 else .69,shell,16,9)
    if j==0:
        for s in (-1,1):
            for t in range(3):
                ball(s*(.58 if t==1 else .39),.923 if t==1 else .912,t*.5-.36,.166,.117,.155,navy,9,5)
            ball(.34*s,.713,.98,.143,.117,.159,navy,8,4)
            ball(.46*s,.795,.82,.06,.051,.071,cream,6,3)
        tube([(0,.89,-.59),(0,1.09,.14),(0,1.01,.67),(0,.79,1.02),(0,.53,1.14)],.037,navy,6)
    if j==1:
        for s in (-1,1):
            ball(.27*s,.72,.33,.21,.263,.78,'42af63')
            tube([(.43*s,.77,-.16),(.45*s,.91,.43),(.3*s,.85,.95)],.037,'dbf969')
    if j==2:
        for i in range(6):
            part=15
            ball(0,.51+i*.033,.56+.31*i,.24-i*.018,.23-i*.014,.32,dark if i%2 else ice,8,5)
        ball(0,.75,2.52,.17,.17,.21,'ffdb45')
    part=13
    ball(0,.68,-.72,.64,.56,.56,dark if j==0 else shell,14,8)
    tube([(-.135,.55,-1.257),(0,.503,-1.294),(.135,.55,-1.257)],.021,cream if j==0 else navy,5)
    for s in (-1,1):
        part=10
        ball(.32*s,.86,-1.09,.261,.314,.262,white,10,6)
        ball(.32*s,.87,-1.23,.176,.228,.179,navy,10,6)
        ball(.32*s+.054,.96,-1.37,.067,.066,.052,white,6,4)
        part=13
        ball(.47*s,.597,-1.067,.121,.071,.061,rose,7,4)
        part=12
        tube([(.19*s,1.05,-.63),(.27*s,1.46,-.8),(.51*s,1.52,-.88)],.042,dark,5)
        ball(s*.52,1.52,-.88,.097,.093,.094,gold,7,4)
        for i in range(3):
            u=.46*i-.43
            high=i==2 and j==1
            part=1+i+(3 if s>0 else 0)
            span=.34*(i-1)
            foot=(s*(1.14 if high else 1.02),.117,u+span)
            knee=(s*(.97 if high else .777),1.41 if high else .6,u+span*.33)
            tube([(.24*s,.51,u),knee,foot],[.098,.148 if high else .098,.056],dark,6,True)
            first=len(verts)
            ball(*knee,.151 if high else .105,.159 if high else .105,.121,shell,7,4)
            for ix in range(first,len(verts)):bones[ix]=(part,.5)
            first=len(verts)
            ball(*foot,.135,.113,.224,dark,8,4)
            for ix in range(first,len(verts)):bones[ix]=(part,1.)
        if j in [0,2]:
            for i in range(1 if j==0 else 2):
                part=16+i
                length=1.78 if j==0 else 2.32-i*.37
                z=-.23+.49*i
                def wing(a,v):
                    width=.36*(.05+sin(v*pi)**.65)
                    return s*(.21+length*v),.74+.23*v+.14*sin(v*pi)+.026*cos(a),z+sin(a)*width+v*(.94*i-.45)
                skin(wing,6,8,lambda t,v: ('fff8be' if j==0 else '99f8ff') if v<.77 else 'efffff',cap=True)
                for a in (pi/2,3*pi/2):
                    tube([wing(a,l/8) for l in range(9)],.029,'f8b627' if j==0 else '399ad8',5)
                for k in [3,5]:
                    tube([wing(pi/2,k/8),wing(3*pi/2,(k+1)/8)],.021,white,4)
    part=0
    finish(name)

# Nocturne, a clockwork moth with velvet antennae and articulated eyespot wings.
part=14
ball(0,.22,.38,.65,.67,1.61,'563364',14,8)
for i in range(3):ball(0,.23,.31+.52*i,.681-i*.044,.69-i*.047,.25,'ffd15b')
part=13
ball(0,.47,-.78,.98,.94,.91,'403067',16,9)
for s in (-1,1):
    part=10
    ball(.435*s,.86,-1.475,.427,.479,.34,'fff7c1')
    ball(.435*s,.86,-1.752,.296,.352,.157,'281745')
    ball(.435*s-.12,1.01,-1.895,.1,.112,.071,white,7,4)
    part=12
    tube([(.3*s,1.02,-.99),(.69*s,1.96,-.71),(1.37*s,2.12,-.5)],.08,'da80dc')
    ball(1.37*s,2.12,-.5,.18,.22,.18,'ffbb52')
    for i in range(2):
        part=18+i
        for k,r in enumerate([1.,.87,.66]):
            x=s*(2.18-.44*i); y=1.04-1.66*i
            ball(x,y,-.02-k*.112,r*(2.04-.51*i),r*(1.38-.31*i),.19,['392155','e96ba1' if not i else '7b58fa','aa30a3' if not i else '3f3180'][k],14,6)
        for k,c in enumerate([gold,navy,'56f4ef',white]):
            size=(.71-.172*k)*(.68 if i else 1.)
            ball(s*(2.71-.65*i),y+.07,-.331-.076*k,size,size,.137,c,10,5)
        for n in range(5):
            ball(x+s*(n-2)*.4,y+(-1 if i else 1)*(.82+.32*(1-i)-.084*(n-2)**2),-.29,.09,.117,.102,cream,6,3)
part=0
finish('Nocturne')
# Wind-up racer with a striped cowling and a big brass key.
box(0,.44,0,1.91,.59,3.04,'cc1b30',.24)
box(0,.77,-.73,1.65,.47,1.52,red,.18)
box(0,.72,.99,1.76,.66,.85,red,.21)
box(0,.89,.24,1.41,.34,.66,espresso,.1)
box(0,1.08,-.22,1.46,.39,.158,ice)
box(0,.32,1.44,1.85,.143,.22,navy)
for s in (-1,1):
    box(.19*s,1.013,-.91,.163,.026,1.08,white)
    box(.19*s,1.063,1.03,.163,.026,.56,white)
    ball(.6*s,.65,1.45,.189,.163,.112,'ffb039')
    ball(.61*s,.71,-1.443,.207,.19,.13,white)
    ball(.34*s,.23,1.55,.151,.099,.17,espresso)
    for k in (-1,1):
        ball(.94*s,.413,.91*k,.263,.433,.442,navy,12,8)
        ball(1.13*s,.413,.91*k,.122,.273,.277,gold)
        ball(1.21*s,.413,.91*k,.063,.159,.151,white)
    tube([(.69*s,.62,1.23),(.73*s,1.15,1.43)],.057,navy,6)
    tube([(s*.19+.186*cos(T*i/14),1.531+.18*sin(T*i/14),1.18) for i in range(15)],.058,gold)
box(0,1.23,1.41,1.97,.13,.34,navy)
tube([(0,1.04,1.18),(0,1.51,1.18)],.072,gold)
finish('Racer')

# Robot sweeper. A second pair of little lights reads from above.
lathe(0,0,0,[(2.68,.097),(2.99,.28),(3.02,.72),(2.98,.9)],navy,28)
lathe(0,0,0,[(2.98,.91),(3.02,1.16),(2.84,1.56),(2.59,1.67)],teal,28)
lathe(0,1.69,0,[(2.48,0),(2.33,.14)],white,24)
lathe(0,1.82,.56,[(.92,0),(.93,.37),(.83,.47)],navy,16)
lathe(0,2.26,.56,[(.76,0),(.71,.13)],red)
for s in (-1,1):
    ball(s*.91,1.47,-2.34,.67,.68,.71,white,14,9)
    ball(s*.91,1.53,-2.88,.354,.38,.34,navy,12,7)
    ball(s*.81,1.68,-3.14,.122,.12,.12,white)
    ball(s*1.42,1.87,0,.39,.1,.32,gold)
    for i in range(6):
        tube([(1.47*s,.14,-1.91),((.61+.41*i)*s,.14,-3.5+.12*abs(i-2))],.136,rose)
for j in range(9):box((j-4)*.23,.57,-2.99+.01*(j-4)**2,.104,.3,.132,cream)
finish('Sweeper')

# Fluted strawberry jellies and a milk-white piped scallop.
def flan(a,v):
    radius,y=[(2.04,0),(2.23,.13),(2.14,.52),(1.93,.91),(1.69,1.),(.08,1.01)][round(v*5)]
    r=radius*(1+.067*cos(a*12))
    return cos(a)*r,y,sin(a)*r
skin(flan,48,5,lambda t,v:'bd134b' if v<.3 else 'fc3771' if v<.68 else 'ff86a9',cap=True)
for i in range(12):
    a=T*i/12
    ball(1.86*cos(a),.943,1.86*sin(a),.138,.11,.139,'ffd3c6',6,3)
finish('Jelly')

# Firefly lanterns and giant wooden sewing spools under the floor.
lathe(0,-.89,0,[(.16,0),(.22,.08),(.22,.22),(.14,.31)],'73374d')
lathe(0,-.6,0,[(.29,0),(.49,.21),(.56,.57),(.49,.89),(.26,1.09)],'ffdd62',12)
for i in range(8):
    a=T*i/8
    tube([(r*cos(a),y,r*sin(a)) for r,y in [(.31,-.6),(.567,-.07),(.32,.53)]],.037,'ad5351',4)
lathe(0,.48,0,[(.55,0),(.53,.114),(.13,.51)],'b5394d',10)
ball(0,.96,0,.156,.13,.157,gold,7,4)
finish('Lantern')
for i in range(10):
    a=pi*i/5
    x,z=cos(a),sin(a)
    tube([(x*1.8,0,z*1.8),(x*2.88,4,z*2.88)],.064,cream,4)
for y in [.19,4.12]:
    lathe(0,y,0,[(2.5,-.19),(2.6,-.08),(2.6,.08),(2.5,.19)],'e5a457')
for i in range(11):
    lathe(0,.33+i*.342,0,[(1.96,0),(2.1,.17),(1.96,.36)],['d2507b','ee72ad','8e397c'][i%3],16)
finish('Spool')
for i in range(8):
    x,z=sin(2.41*i)*1.9,cos(2.41*i)*1.9
    h=1.69+i*.67
    lathe(x,0,z,[(.52,0),(.49,h),(.01,h+1.13)],lambda t,v:('6e44c3' if i%2 else '10699c') if v<.29 else ('fc8ded' if i%2 else '3ee6ff') if v<.72 else white,6)
finish('Geode')
bpy.ops.export_scene.gltf(filepath=str(out/'craft.glb'),export_format='GLB',export_yup=True,export_vertex_color='ACTIVE',export_all_vertex_colors=True)
for i,obj in enumerate(sorted(bpy.context.scene.objects,key=lambda o:o.name)):
    obj.location=((i%5)*14,(i//5)*19,0)
bpy.ops.wm.save_as_mainfile(filepath=str(Path(__file__).resolve().with_name('Tiny Workshop.blend')))
