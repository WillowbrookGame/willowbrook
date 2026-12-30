"""Generate Willowbrook's original Reef terrain and landmarks. Gear lives in build_dive_gear.py.

Run Blender in background: blender -b -P game/scuba/reef_kit/build_reef.py
"""
import math
import random
import sys
from pathlib import Path
import bpy
from mathutils import Vector

ROOT=Path(__file__).resolve().parent
R=random.Random(722)
TAU=math.tau
# Split long batches along routes. Keep each connected rock or plant whole,
# including its normals and (on the walls) all the faces of its collider.
SECTORS={
    'reef-bay': ((0,58), (-30,)),
    'reef-shoals': ((0,58), (-30,)),
    'reef-kingdom-gardens': ((-32,), (46,)),
    'reef-sanctuary-gardens': ((16,), (46,)),
}

class Mesh:
    def __init__(self):
        self.v=[]; self.f=[]; self.c=[]
    def vertex(self, point):
        x,y,z=point
        self.v.append((x,-z,y))
        return len(self.v)-1
    def face(self, inds, c):
        self.f.append(inds); self.c.append(c)
    def polygon(self, pts, c):
        self.face([self.vertex(p) for p in pts],c)
    def box(self, x,y,z, w,h,d, c):
        pi=len(self.v)
        for dx,dy,dz in [(-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1),(-1,1,-1),(1,1,-1),(1,1,1),(-1,1,1)]:
            self.vertex((x+dx*w/2,y+dy*h/2,z+dz*d/2))
        for f in [(0,1,2,3),(4,7,6,5),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)]:
            self.face([pi+i for i in f],c)
    def column(self, x,y,z, levels, palette, n=9, twist=0.03, irregular=.22):
        start=len(self.v)
        factors=[R.uniform(1-irregular,1+irregular) for _ in range(n)]
        for j,(dy,rx,rz,ox,oz) in enumerate(levels):
            for i in range(n):
                a=TAU*i/n+twist*j
                b=factors[i]
                self.vertex((x+ox+math.cos(a)*rx*b,y+dy,z+oz+math.sin(a)*rz*b))
        for j in range(len(levels)-1):
            a=start+j*n
            for i in range(n):
                t=(i+1)%n
                cc=palette[min(j,len(palette)-1)]
                c=R.choice(cc) if isinstance(cc,list) else cc
                self.face([a+i,a+n+i,a+n+t,a+t],c)
        tail=start+(len(levels)-1)*n
        top=palette[-1]
        self.face([tail+i for i in range(n-1,-1,-1)],R.choice(top) if isinstance(top,list) else top)
        bot=palette[0]
        self.face([start+i for i in range(n)],R.choice(bot) if isinstance(bot,list) else bot)
    def stem(self, a,b,ra,rb,c,n=5):
        u=Vector(b)-Vector(a)
        if u.length<.0001:return
        orth=u.normalized()
        v=orth.cross(Vector((1,0,0)))
        if v.length<.1:v=orth.cross(Vector((0,0,1)))
        v.normalize()
        w=orth.cross(v)
        p=len(self.v)
        for P,rad in ((a,ra),(b,rb)):
            for i in range(n):
                v2=v*math.cos(TAU*i/n)+w*math.sin(TAU*i/n)
                self.vertex(Vector(P)+v2*rad)
        for i in range(n):
            j=(i+1)%n
            self.face([p+i,p+j,p+n+j,p+n+i],c)
        self.face([p+i for i in range(n-1,-1,-1)],c)
        self.face([p+n+i for i in range(n)],c)
    def split(self,name):
        roots=list(range(len(self.v)))
        def root(i):
            while i!=roots[i]:
                roots[i]=roots[roots[i]]
                i=roots[i]
            return i
        for face in self.f:
            first=root(face[0])
            for i in face[1:]:
                roots[root(i)]=first
        xs,zs=SECTORS[name]
        parts={}
        for face,color in zip(self.f,self.c):
            x,y,_=self.v[root(face[0])]
            cell=sum(x>cut for cut in xs)+(1+len(xs))*sum(-y>cut for cut in zs)
            if cell not in parts:parts[cell]=(Mesh(),{})
            piece,indices=parts[cell]
            for i in face:
                if i not in indices:
                    indices[i]=len(piece.v)
                    piece.v.append(self.v[i])
            piece.face([indices[i] for i in face],color)
        assert sum(len(m.f) for m,_ in parts.values())==len(self.f)
        scene=['[gd_scene format=3]', '',
               '[ext_resource type="Script" path="res://game/scuba/reef_sector.gd" id="1"]', '',
               '[node name="'+name+'" type="Node3D"]','script = ExtResource("1")','pieces = {']
        for index,key in enumerate(sorted(parts)):
            piece,_=parts[key]
            tile=name+(f'-{key}' if index else '')
            piece.write_glb(tile)
            x,y,_=zip(*piece.v)
            a,b=math.floor(min(x)),math.floor(-max(y))
            w,h=math.ceil(max(x))-a,math.ceil(-min(y))-b
            scene.append(f'"{tile}.glb": Rect2({a}, {b}, {w}, {h}),')
        scene[-1]=scene[-1].rstrip(',')
        (ROOT/(name+'.tscn')).write_text('\n'.join(scene+['}','']),encoding='utf-8',newline='\n')
    def export(self,name):
        if '--stream-only' in sys.argv and name not in SECTORS:return
        if '--cavern-mouth-only' in sys.argv and name!='reef-bay':
            return
        if '--valley-only' in sys.argv and name not in ('reef-sand','reef-bay','reef-shoals'):
            return
        if '--kingdom-only' in sys.argv and not name.startswith(('reef-sanctuary','reef-kingdom')):
            return
        if '--sanctuary-only' in sys.argv and not name.startswith('reef-sanctuary'):
            return
        if '--boat-only' in sys.argv and name not in ('reef-boarding','reef-bay','reef-shoals','reef-sand'):
            return
        if '--bay-only' in sys.argv and name not in (
                'reef-sand','reef-gardens','reef-bluewater','reef-caverns',
                'reef-crystals','reef-bay','reef-shoals','reef-mailboat'):
            return
        if name in SECTORS:self.split(name)
        else:self.write_glb(name)
    def write_glb(self,name):
        bpy.ops.object.select_all(action='SELECT')
        bpy.ops.object.delete(use_global=False)
        mesh=bpy.data.meshes.new(name+'Surface')
        mesh.from_pydata(self.v,[],self.f); mesh.update()
        o=bpy.data.objects.new(name,mesh)
        bpy.context.collection.objects.link(o)
        bpy.context.view_layer.objects.active=o
        o.select_set(True)
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode='OBJECT')
        pal=mesh.color_attributes.new(name='Palette',type='BYTE_COLOR',domain='CORNER')
        for face,c in zip(mesh.polygons,self.c):
            rgba=tuple((int(c[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
            for ix in face.loop_indices:pal.data[ix].color=rgba
        mesh.color_attributes.active_color=pal
        m=bpy.data.materials.new(name+'Palette')
        m.use_nodes=True
        m.use_backface_culling=True
        shader=m.node_tree.nodes.get('Principled BSDF')
        shader.inputs['Roughness'].default_value=.9
        attr=m.node_tree.nodes.new('ShaderNodeVertexColor')
        attr.layer_name='Palette'
        m.node_tree.links.new(attr.outputs['Color'],shader.inputs['Base Color'])
        mesh.materials.append(m)
        mesh.calc_loop_triangles()
        print(f'REEF {name}: {len(mesh.loop_triangles)} tris, 1 surface')
        bpy.ops.export_scene.gltf(filepath=str(ROOT/(name+'.glb')),export_format='GLB',export_vertex_color='ACTIVE')
def floor(z):
    return -6.4-max(0,min(22,8-z))*.5-max(0,min(30,-30-z))*.42
def mix(a,b,t):
    return ''.join(f'{round(int(a[i:i+2],16)*(1-t)+int(b[i:i+2],16)*t):02x}' for i in (0,2,4))

sand=Mesh()
xs=range(-64,129,2)
zs=range(-84,35,2)
offshore=random.Random(418)
valley=random.Random(931)
for j,z in enumerate(zs):
    for x in xs:
        sand.vertex((x,floor(z)-.055,z))
for j,z in enumerate(zs[:-1]):
    for i,x in enumerate(xs[:-1]):
        a=j*len(xs)+i
        xx=x+1; zz=z+1
        center=2.2*math.sin((zz+2)*.14)
        dist=abs(xx-center)
        t=max(0,min(1,(8-zz)/24))
        channel=mix('e4d09b','a3b4a5',t)
        shelf=mix('baa47e','789595',t)
        f=max(0,min(1,(dist-2.7)/10))*.60
        c=mix(channel,shelf,f)
        rng=R if -36<=x<36 and z>=-34 else (offshore if x<64 else valley)
        c=mix(c,'556c90',min(.58,max(0,(-30-zz)/55)))
        c=mix(c,'dce6c0' if rng.random()<.65 else '8e9587',rng.uniform(0,.1))
        sand.face([a,a+len(xs),a+len(xs)+1,a+1],c)
# Thin sinuous ripples contour each bed; all are within 1cm of the swim floor.
for _ in range(80):
    x=R.uniform(-24,24); z=R.uniform(-25,24)
    span=R.uniform(.40,2.2)
    tint=R.choice(['cbb998','d6c39d','bbad90']) if z>1 else R.choice(['a8b1a2','a2b1a8','99a99e'])
    last=None
    for i in range(6):
        xx=x+span*i/5; zz=z+.10*math.sin(i*.85)
        w=.068*math.sin(math.pi*((i+.7)/6.4))
        p=(xx,floor(zz)-.042,zz-w); q=(xx,floor(zz)-.041,zz+w)
        if last:sand.polygon([last[0],last[1],q,p],tint)
        last=p,q
# A shallow viewing angle from the surface can see past the old shore edge.
# Continue the last strip of sand under the water beyond the swim boundary.
for i,x in enumerate(xs[:-1]):
    a=(len(zs)-1)*len(xs)+i
    c=sand.c[(len(zs)-2)*(len(xs)-1)+i]
    sand.face([a,sand.vertex((x,-6.455,108)),sand.vertex((xs[i+1],-6.455,108)),a+1],c)
sand.export('reef-sand')

reef=Mesh()
stone=['23586c','417b83','7fb1a1','bad29e','89aa9c']
dark=['253462','3d5281','477e91','74aea8','9bb4a5']
crag=['30456e','345a79','518891','70adb1','799b98']
def terrace(m,x,y,z,w,d,h,palette=stone, n=10):
    lowers=[(0,w*.79,d*.84,0,0),(.21*h,w,d,0,0),(.29*h,w*.975,d*.97,.025*w,0),
            (.48*h,w*.90,d*.9,.06*w,0),(.60*h,w*.89,d*.88,.07*w,-.02*d),
            (.72*h,w*.72,d*.68,.08*w,-.055*d),(h,w*.50,d*.52,.14*w,-.085*d)]
    m.column(x,y,z,lowers,[palette[0],palette[1],palette[2],palette[0],palette[1],palette[2],palette[3]],n=n)
def stone_at(x,z,w,d,h,palette=stone):
    y=floor(z)-.28
    terrace(reef,x,y,z,w,d,h,palette)
    return y+h
def coral(m,x,y,z,h,palette, tilt=0):
    c,deep,tip=palette
    m.stem((x,y,z),(x+.13*tilt,y+.60*h,z),.11*h,.046*h,deep)
    m.stem((x+.13*tilt,y+.60*h,z),(x+.24*tilt,y+.98*h,z+.07*h),.048*h,.022*h,c)
    for i in range(5):
        a=TAU*i/5+tilt
        dx=math.cos(a)*h
        dz=math.sin(a)*h
        start=(x+.05*tilt,y+h*R.uniform(.21,.55),z)
        elbow=(x+.34*dx,y+.61*h,z+.33*dz)
        edge=(x+.46*dx,y+h*R.uniform(.68,1.01),z+.46*dz)
        m.stem(start,elbow,.062*h,.037*h,c)
        m.stem(elbow,edge,.038*h,.019*h,c)
        t=(edge[0]+.032*dx,edge[1]+.08*h,edge[2]+.032*dz)
        m.stem(edge,t,.020*h,.012*h,tip)
        if i%2==0:
            m.stem(elbow,(elbow[0]+.05*dx,elbow[1]+.24*h,elbow[2]-.20*dz),.031*h,.013*h,tip)
def fan(m,x,y,z,h,a,palette):
    # Fluted sea fans. Two-sided folded blades share a dark base and bright tips.
    c,d,p=palette
    def point(u,v,bend):
        return (x+h*(math.cos(a)*u+math.sin(a)*bend), y+h*v,
                z+h*(math.sin(a)*u-math.cos(a)*bend))
    for i in range(-4,5):
        q=i/4
        height=(1-.37*q*q)*R.uniform(.82,1.12)
        curl=.11*math.sin(i*2.3)
        sections=[]
        for u,v,w,b in [(q*.12,-.04,.037,0),(q*.45,height*.49,.077,curl*.5),
                        (q*.65,height*.92,.067,curl),(q*.66,height,.029,curl-.05)]:
            sections.append((point(u-w,v+q*w,b),point(u+w,v-q*w,b)))
        for j,tint in enumerate((d,c if i%2 else mix(c,p,.31),p)):
            l,r=sections[j]
            ll,rr=sections[j+1]
            m.polygon([l,r,rr,ll],tint)
def sponge(m,x,y,z,h,c,inner):
    n=6; p=len(m.v)
    for dy,r in [(0,.18*h),(.94*h,.31*h),(h,.26*h),(.86*h,.18*h),(.64*h,.14*h)]:
        for i in range(n):
            a=TAU*i/n
            m.vertex((x+math.cos(a)*r+.09*dy,y+dy,z+math.sin(a)*r))
    for j in range(4):
        for i in range(n):
            a=p+j*n; q=(i+1)%n
            m.face([a+i,a+n+i,a+n+q,a+q],c if j<2 else inner)
    m.face([p+4*n+i for i in range(n-1,-1,-1)],inner)
pink=('ff5b56','b52655','ffbe70')
berry=('df449d','802d85','ff9eb4')
yellow=('ffa735','db5534','fff188')
cool=('17ceaa','12687b','a0fa89')

def kelp(m,x,y,z,h):
    # Bent ribbons in silhouette, with lighter growth near the surface.
    for i in range(5):
        angle=i*2.4
        height=h*R.uniform(.5,1.1)
        last=None
        for j in range(5):
            t=j/4
            u=x+math.cos(angle)*(.18+t*.6)+.19*math.sin(i+t*6)
            v=y+height*t
            w=z+math.sin(angle)*(.14+t*.55)
            width=(.08+.045*math.sin(t*math.pi)) if j<4 else .012
            d=width*math.sin(angle+t)
            pair=((u-width,v,w-d),(u+width,v,w+d))
            if last:
                m.polygon([*last,*reversed(pair)],mix('07516a','6aef94' if i%2 else '2bdac0',t*.95))
            last=pair

def star(m,x,z,r):
    y=floor(z)
    for i in range(10):
        def arm(k):
            a=k*TAU/10+.23
            s=r*(.45 if k%2 else 1)
            zz=z+s*math.sin(a)
            return (x+s*math.cos(a),floor(zz)+.012,zz)
        m.polygon([(x,y+.14,z),arm(i),arm(i+1)],'ff7840' if i%2 else 'ffb032')

# Framing beds stick to edges: the continuous central lane stays low and uncluttered.
plantations=[
 (-7,10,1.72,1.29,1.27,pink),(-10,7.4,2.15,1.8,1.17,yellow),(-13,5,3,2,2.0,pink),(-15,3.5,2.15,1.4,1.38,yellow),
 (8.1,8.8,1.77,1.29,1.16,yellow),(11,7.3,2.04,1.90,1.35,pink),(14,5,3.3,2.3,1.96,cool),
 (-8,2.4,1.97,1.40,1.14,berry),(-10.5,-.5,2.55,1.49,1.72,berry),(-13,-3.7,2.77,1.89,1.79,yellow),
 (7.80,.3,1.50,1.67,1.34,berry),(10.3,-2.2,2.28,1.95,1.92,pink),(13.4,-4.5,3.2,2.45,1.71,cool),
 (-7.9,-6.8,1.53,1.12,1.28,pink),(-13,-8,2.7,1.85,1.41,berry),(8,-8,1.70,1.38,1.22,yellow),(11,-10,2.2,1.55,1.65,pink),
 (-10,-11.2,1.90,1.39,1.40,berry),(-15,-13.5,2.71,1.98,1.4,cool),(12.6,-13.1,2.15,1.68,1.52,berry),
 (-9,-23.3,2.75,1.35,1.01,cool),(-15.9,-22.8,2.25,1.52,1.39,berry),(15,-22.9,2.8,1.7,1.3,cool)]
for i,(x,z,w,d,h,pal) in enumerate(plantations):
    y=stone_at(x,z,w,d,h,stone if z>=-9 else dark)
    fan(reef,x,y-.10,z,R.uniform(1.7,2.9),R.uniform(-.85,.85),pal)
    fan(reef,x-.54*w,y-.21,z+.22*d,1.2,-.72,yellow if i%2 else pink)
    kelp(reef,x+.7*w,floor(z)-.08,z,2.95 if z>0 else 4.25)
    for p in range(3):
        y2=floor(z+.76*d)-.13
        sponge(reef,x+(-.54+.31*p)*w,y2,z+.76*d,[.75,1.28,.92][p],pal[0],pal[2])
# Scattered growth frames the sloping channel. Keep the ring path clear.
for i,(x,z,h) in enumerate([(-4.7,13,1.1),(4.7,13,1.4),(-4,7,1.35),(5.4,5,1.5),
        (-3.4,2,2.4),(5,-1,1.85),(-6,-12,2.1),(3.8,-12,2.8),(-7,-18,1.6),
        (7,-17,1.5),(-12,-21,2.2),(15,-19,2.3),(-18,-16,2.1),(2,-25,2.8)]):
    y=stone_at(x,z,1.25,1,.58)
    fan(reef,x,y-.1,z,h,.45 if i%2 else -.45,[pink,yellow,berry][i%3])
    kelp(reef,x+(.8 if x>0 else -.8),floor(z)-.14,z,h*1.6)
    for j in range(3):
        sponge(reef,x-.42+j*.37,floor(z+.66)-.12,z+.66,.62+.26*(j%2),'ba528d','ffa887')
for x,z in [(-1.9,11.3),(2.6,10.5),(-2.7,6),(1.25,2.6),(-1,-4),(3,-9),(-4,-16),(-10,-17),(1,-22)]:
    star(reef,x,z,.44)
for _ in range(85):
    x=R.uniform(-28,28); z=R.uniform(-25,24)
    if abs(x)<5.8 and z<13:continue
    if z<-15 and abs(x)<16:continue
    y=floor(z)-.11
    w=R.uniform(.14,.46)
    reef.column(x,y,z,[(0,w,w*.75,0,0),(.17*w,w,w,0,0),(.64*w,w*.55,w*.52,w*.19,0)],['92a58d','aeb199','b8b499'],n=5)
# Outer silhouettes stay beyond existing exploration corridors.
for side in (-1,1):
    for z in range(-29,26,5):
        x=side*R.uniform(28.5,32.5)
        y=floor(z)-.85
        terrace(reef,x,y,z,R.uniform(2.2,5.0),R.uniform(2.9,5.1),R.uniform(1.7,4.5),crag)
for x in range(-27,28,6):
    z=R.uniform(-31.5,-28.9)
    # Keep existing garden seeds stable as we cut channels through this ridge.
    terrace(reef if x in (-9,21,27) else Mesh(),x,floor(z)-.55,z,R.uniform(3.2,5.3),R.uniform(2.5,4.1),R.uniform(5.2,12.4),dark)
reef.export('reef-gardens')

gate=Mesh()
# Fossil limestone opening, with a scalloped underside and warmer corals.
for side in (-1,1):
    x=side*3.36
    gate.column(x,-2.35,0,[(0,1.25,1.2,0,0),(1.15,1.12,1.08,0,0),
       (2.45,.96,.98,0,0),(3.05,.91,.91,0,0),(3.42,.84,.93,-.12*side,0),
       (4.31,.81,.83,-.17*side,-.04),(5.55,.73,.78,-.12*side,0),
       (6.45,.82,.81,-.23*side,0),(7.95,.86,.82,-.45*side,0)],
       ['6e9893','b5bf9c','9eb4a0','cad0ad','8eaaa3','b2c2ac','99afa1','c1c6a6'],n=9)
    for i in range(3):
        coral(gate,x+side*(.28+.35*i),-1.7+i*.16,.69+.09*i,.67+i*.10,pink if side<0 else yellow,i*.7)
span=[(-3.75,5.30,5.95),(-3.05,4.26,6),(-2.31,4.55,6.13),(-1.3,4.89,6.30),(0,5.00,6.18),
      (1.18,4.90,6.29),(2.2,4.57,6.09),(3.1,4.31,6.01),(3.84,5.30,5.76)]
for i,(a,b) in enumerate(zip(span,span[1:])):
    x,l,h=a; xx,ll,hh=b
    for z,tint in [(.70,'bac9ae'),(-.67,'98b6a8')]:
        gate.polygon([(x,l,z),(xx,ll,z),(xx,hh,z),(x,h,z)],mix(tint,'9dbeae',i%3*.13))
        gate.polygon([(x,l+.23,z+.02),(xx,ll+.23,z+.02),(xx,ll+.37,z+.02),(x,l+.37,z+.02)],'c7c4a4') if z>0 else None
    gate.polygon([(x,l,.70),(xx,ll,.70),(xx,ll,-.67),(x,l,-.67)],'819f97')
    gate.polygon([(x,h,.70),(xx,hh,.70),(xx,hh,-.67),(x,h,-.67)],'c2cbb3')
for side in [-1,1]:
    for i,(x,y,h) in enumerate([(2.8,5.88,1.85),(2,6.0,1.1),(1,6.12,.92)]):
        fan(gate,x*side,y,-.13,h,.24*side,[pink,yellow,berry][i])
    kelp(gate,side*4,-1.8,-.15,5.9)
    for i in range(4):
        x=side*(3.35+.32*i)
        sponge(gate,x,-1.65,.86,.86+.24*(i%3),'f45164','ffc28b')
    fan(gate,side*3.65,-1.6,.95,2.28,.36*side,berry)
    for j in range(3):
        # Colourful plates growing out of the outer edges of the arch.
        gate.column(side*(3.95+.13*j),1.15+j*1.23,.18,[(0,.32,.31,0,0),(.22,.87,.62,0,0),(.32,.85,.63,0,0)],
                    ['bc3366','ff9542','ffcf66'],n=9)
gate.export('reef-coral-gate')

wreck=Mesh()
# Upright collision remains the existing cockpit volume. Shape a stripped,
# washed-up fuselage around it, with angular ribs and a broken tail throat.
def fuselage(m, stations):
    n=12;p=len(m.v)
    for z,y,rx,ry in stations:
        for i in range(n):
            a=TAU*i/n
            m.vertex((math.cos(a)*rx,y+math.sin(a)*ry,z))
    colors=['838c85','a49c87','a9a38b','736c66','5d625d','96907d']
    for j in range(len(stations)-1):
        for i in range(n):
            k=(i+1)%n; a=p+j*n
            m.face([a+i,a+k,a+n+k,a+n+i],'b47c57' if i in (0,5,6,11) and j in (2,3) else colors[(i+j)%len(colors)])
    for j in (0,len(stations)-1):
        a=p+j*n
        m.face([a+i for i in range(n)],'4b6665')
fuselage(wreck,[(-2.57,.84,.57,.42),(-1.96,1.05,1.18,.80),(-.95,1.14,1.59,1.04),(.55,1.21,1.48,1.06),(1.65,1.10,1.02,.85),(2.24,.90,.56,.52)])
for side in (-1,1):
    # Dark cockpit windows and framing seams.
    for z in (-1.07,-.24,.57,1.13):
        x=side*(1.55 if z<.8 else 1.27)
        top=2.23 if z<.8 else 2.02
        wreck.polygon([(x*.99,1.49,z-.28),(x*.96,1.46,z+.26),(x*.61,top,z+.22),(x*.64,top,z-.28)],'2d5860')
        wreck.stem((x*.94,1.46,z-.29),(x*.62,top+.035,z-.29),.035,.022,'b19f7c',5)
    pts=[(side*1.4,.74,-.4),(side*3.7,.45,-1.3),(side*4.6,.21,-2.2),(side*2.55,.42,-2.2),(side*1.14,.64,-1.61)]
    wreck.polygon(pts,'768b80')
    wreck.polygon([(x,y+.062,z) for x,y,z in pts[::-1]],'94a38c')
    for z in (-1.72,-.9,.1):
        wreck.stem((side*.54,.24,z),(side*1.31,.22,z),.075,.055,'75806b')
    for z in (-.92,-.36,.2,.77):
        wreck.stem((side*1.45,.42,z),(side*1.40,.38,z+.22),.035,.03,'bba477')
wreck.box(0,.87,2.22,.74,.49,.11,'375452')
wreck.export('reef-wreck')

trench=Mesh()
# Detached sheet-metal wing and an opposing limestone shoulder make the deep
# landmarks tell apart even through fog. Keep every geyser's base free.
for x,z,w,d,h in [(-22,-23,3.7,2.65,.61),(-20,-26.1,3.2,1.1,.68),(-25,-22,2.8,3,5.0),(-17,-25.9,2.2,2.1,4.8),(-15.7,-26,2.1,1.9,5.7),
                   (20,-22,3.0,2.45,2.32),(24,-22.6,4,2.4,3.0),(17.1,-26,3.0,2.5,3.7)]:
    terrace(trench,x,floor(z)-.45,z,w,d,h,dark)
for x,z in [(-20.9,-22.5),(-23.1,-21.9),(-20,-24.4),(-17.1,-25.1),(21.4,-22.3)]:
    for i in range(5):
        sponge(trench,x+i*.43,floor(z)-.04,z+.1*i,.46+.16*(i%3),'688bae','436c8e')
for i in range(7):
    x=-5.8+i*.41; z=-24.7+R.uniform(-.5,.5)
    trench.box(x,floor(z)+.14,z,.37,.29,.57,'7e9787')
trench.polygon([(-7,-17.23,-24.45),(-2.0,-16.93,-24.85),(-.8,-16.48,-23.31),(-3.4,-16.82,-22.73),(-6.04,-17.12,-23.44)],'9baa99')
for i in range(4):
    x=-6+i*1.05
    trench.stem((x,-17.18,-24.6),(x+.20,-16.85,-23.8),.039,.028,'bca176')
# Continuous overhead shelf with enough room to swim underneath. The
# matching authored collider spans only the visible heavy slab, not below it.
arches=[(-25.8,-14.66,-11.96),(-24.65,-13.08,-11.69),(-23.05,-12.98,-11.46),(-21.66,-13.03,-11.30),(-20.14,-12.93,-11.49),(-18.62,-13.29,-11.92),(-17.27,-14.46,-12.85)]
for i,(a,b) in enumerate(zip(arches,arches[1:])):
    x,l,h=a
    xx,ll,hh=b
    z1=-21.8+(i%3)*.09
    z2=-24.7+(i%2)*.12
    trench.polygon([(x,l,z1),(xx,ll,z1),(xx,hh,z1),(x,h,z1)],crag[i%len(crag)])
    trench.polygon([(x,l,z2),(xx,ll,z2),(xx,hh,z2),(x,h,z2)],dark[i%len(dark)])
    trench.polygon([(x,l,z1),(xx,ll,z1),(xx,ll,z2),(x,l,z2)],'516c79')
    trench.polygon([(x,h,z1),(xx,hh,z1),(xx,hh,z2),(x,h,z2)],'8fa8a4')
    trench.polygon([(x,l+.44,z1+.016),(xx,ll+.44,z1+.016),(xx,ll+.68,z1+.016),(x,l+.68,z1+.016)],'a6b7a4')
for x,y,z in [(-24.0,-11.55,-22.82),(-21.1,-11.35,-23.45),(-18.7,-11.95,-22.6)]:
    fan(trench,x,y-.11,z,2.1,.4,cool)
    kelp(trench,x+1,y-.24,z,3.7)
for x,z in [(-24,-19),(-18,-21),(-13,-24),(12,-24),(19,-18),(22,-19),(-20,-12),(23,-13)]:
    for j in range(4):
        h=R.uniform(.9,2.7)
        # Bluewater bell corals with luminous rims.
        trench.column(x+j*.86,floor(z)-.1,z+.5*math.sin(j),[(0,.18,.18,0,0),(.78*h,.12,.13,0,0),
                  (.81*h,.68,.64,0,0),(.88*h,.65,.61,0,0),(h,.26,.26,0,0)],
                  ['4e579c','5a31af','59ffef','628bec','8cfcfc'],n=8)
trench.export('reef-bluewater')
rock=Mesh()
for x,z,w,d,h in [(-1.03,0,.82,.64,1.73),(.03,-.044,.87,.65,1.76),(1.08,-.07,.76,.58,1.66)]:
    terrace(rock,x,-.05,z,w,d,h,crag,n=7)
for x,z in [(-.87,.28),(.63,.31),(1.40,.12)]:
    sponge(rock,x,1.22,z,.28,'859cab','577383')
rock.export('reef-limestone-wall')

# Departure backdrop. All palms, cloud banks and islands share one surface.
coast=Mesh()
def palm(x,z,h,lean):
    dx=h*lean
    coast.column(x,.35,z,[(0,.22,.22,0,0),(.46*h,.16,.16,dx*.3,0),(h,.14,.14,dx,0)],
                 ['835837','af7241','764532'],n=6)
    for i in range(9):
        a=i*2.4
        def leaf(t,w,y):
            return (x+dx+h*(math.cos(a)*t+math.sin(a)*w),.35+h*(1+y),
                    z+h*(math.sin(a)*t-math.cos(a)*w))
        k=.18 if i%2 else .09
        tip=leaf(.54,0,k-.30)
        for side,c in [(-1,'27b878'),(1,'7ed660')]:
            mid=leaf(.26,.11*side,k-.05)
            coast.polygon([leaf(0,0,0),mid,leaf(.26,0,k)],c)
            coast.polygon([mid,tip,leaf(.26,0,k)],c if i%2 else '189b80')
for x,z,r in [(-12,-33,8),(33,-43,12),(60,-61,7),(-33,-69,14)]:
    coast.column(x,-.63,z,[(0,r*1.38,5,0,0),(.46,r*1.2,4,0,0),(.55,r,3,0,0),
                          (1.23,r*.75,2.5,0,0),(1.5,r*.61,2,0,0)],
                 ['26dacd','afffe9','ffd994','8ece55','9de053'],n=16,irregular=.085)
    for j in range(6):
        h=R.uniform(1.6,4.6)
        coast.column(x+r*(j/4-.63),.27,z-1,[(0,2.5,1.6,0,0),(.6*h,2,1.3,0,0),(h,.92,.8,.4,0)],
                     ['197976','26ab78','79d850'],n=7)
    palm(x-.68*r,z+1,4.45,-.42)
    palm(x+.43*r,z+.88,5.2,.31)
    palm(x+.22*r,z+1.4,3.3,-.2)
for x,y,z in [(-37,9,-60),(8,6,-70),(40,10,-80),(65,6,-75),(103,9,-58)]:
    for j in range(5):
        h=[1.7,3.3,5.3,2.4,1.3][j]
        coast.column(x+j*4,y,z,[(0,4,3,0,0),(.37*h,5,4,0,0),(.85*h,3.2,2,0,0),(h,1.9,1,0,0)],
                     ['d3f3ff','fcffff','ffffff','ffffff'],n=8)
coast.export('dive-islands')

# A single draw per musical hoop, including beads. The runtime shader
# animates the leading hoop and tints the others using the same geometry.
ring=Mesh()
for i in range(32):
    for j in range(6):
        a=TAU*i/32
        b=TAU*j/6
        r=1.58+.092*math.cos(b)
        ring.vertex((r*math.cos(a),r*math.sin(a),.092*math.sin(b)))
for i in range(32):
    for j in range(6):
        a=i*6
        b=(i+1)%32*6
        k=(j+1)%6
        ring.face([a+j,a+k,b+k,b+j],'ffba37')
for i in range(8):
    a=TAU*i/8
    ring.column(1.58*math.cos(a),1.58*math.sin(a),0,
                [(-.15,.06,.06,0,0),(0,.155,.155,0,0),(.15,.06,.06,0,0)],['ffffff'],n=6,irregular=0)
ring.export('melody-ring')

# Two vaulted chambers with a narrow saddle between them. The same shell
# renders both faces and supplies the camera and swimming collision mesh.
R.seed(556)
cave=Mesh()
gems=Mesh()
bay=Mesh()
plants=Mesh()
boat=Mesh()
facets=[['536abc','58cadf','92f6fd','dcffff'],['6d46ac','9473e9','df9cfa','ffe5ff'],
        ['147e9d','25d5c3','9fffdb','edfff6']]
def cluster(x,y,z,h,down=1):
    for i in range(5):
        angle=i*2.4
        a=math.cos(angle); b=math.sin(angle)
        length=h*(1 if i==0 else R.uniform(.28,.76))
        p=Vector((x+a*i*h*.05,y,z+b*i*h*.05))
        axis=Vector((a*i*.16,down,b*i*.16)).normalized()*length
        tip=p+axis
        pal=R.choice(facets)
        def rim(j):
            return Vector((math.cos(j*TAU/5),0,math.sin(j*TAU/5)))*length*.142
        for j in range(5):
            u=rim(j); v=rim(j+1)
            q=p+axis*.74
            gems.polygon([p+u,p+v,q+v,q+u],pal[j%3])
            gems.polygon([q+u,q+v,tip],pal[2+j%2])

sections=[(-21.65,-26.6,4.25,6),(-22,-30,5.1,7),(-24,-35,7,9.6),
          (-27,-39,7.4,10),(-30,-44,4.7,7),(-30,-48,5.15,7.2),
          (-28,-52,7.8,11),(-25,-56,8.4,10.7),(-22,-60,5.7,8),(-21,-64,5.5,7.8)]
inside=['233861','274673','37547c','386385','235272','505589']
outside=['2f4267','466589','45879c','468391','648f9f']
last=None
for number,(x,z,w,h) in enumerate(sections):
    y=floor(z)
    frame=[(-1,-.19),(-1,.31),(-.86,.67),(-.5,.91),(0,1),(.55,.9),(.88,.62),(1,.26),(1,-.19)]
    inner=[(x+dx*w,y+dy*h,z) for dx,dy in frame]
    outer=[(x+dx*(w+R.uniform(3.8,6.4)),y+dy*(h+R.uniform(2,4.1)),z) for dx,dy in frame]
    rim=inner+outer[::-1]
    if last:
        for j in range(len(rim)):
            cave.polygon([rim[j-1],rim[j],last[j],last[j-1]],R.choice(inside if 0<j<len(inner) else outside))
    last=rim
    if number in (0,len(sections)-1):
        for j in range(1,len(inner)):
            cave.polygon([inner[j-1],inner[j],outer[j],outer[j-1]],R.choice(outside))
        for i in range(-3,4):
            cluster(x+i*w*.27,y+h*(1.1-.036*i*i),z,R.uniform(1.6,3))
    for side in (-1,1):
        cluster(x+side*(w-1.22),y-.12,z,R.uniform(1.8,4))
        cluster(x+side*w*.45,y+h*.96,z,R.uniform(1.18,2.95),-1)
        for i in range(3):
            terrace(bay,x+side*(w-.63),y-.75,z+i*.67,1.35,1.55,R.uniform(.9,2),dark,6)
        fan(plants,x+side*w*.8,y,z+.85,2,.65,cool if number%2 else berry)
    for i in range(3):
        cluster(x+R.uniform(-1,1),y-.05,z+i*.85,.28)
cave.export('reef-caverns')
gems.export('reef-crystals')

# Perimeter cliffs, outer gardens and a sheltered path west of the bay current.
for side in [-1,1]:
    for z in range(-78,30,7):
        rim=120 if side==1 and -52<=z<=24 else 61*side
        terrace(bay,rim,floor(z)-3,z,5.8,6.8,min(R.uniform(7,16),-floor(z)+1.8),crag,7)
for x in range(-57,58,8):
    # Open the two pillars in line with the cave exit. Still consume their
    # random samples so every other landmark keeps its authored position.
    terrace(Mesh() if x in (-25,-17) else bay,x,-32,-81,7.6,5.5,R.uniform(9,18),dark,8)
beds=[(-6,-42,4),(-6,-50,7),(-3,-57,3),(22,-42,7),(25,-54,5),
      (9,-70,3),(-10,-75,6),(-33,-70,6),(35,-69,8),(-13,-37,7)]
for sign in (-1,1):
    for z in range(-64,24,12):
        beds.append((sign*R.uniform(45,51),z,R.uniform(3,10)))
        if sign>0 or z>=-16:
            beds.append((sign*R.uniform(34,40),z+R.uniform(-2,4),R.uniform(3,7)))
for i,(x,z,h) in enumerate(beds):
    pal=[pink,berry,yellow,cool][i%4]
    y=floor(z)
    # Leave room for the tallest sea fans under the new waterline.
    h=min(h,-y-4.8)
    terrace(bay,x,y-2,z,4.6,3.7,h+2,dark if z<-20 else stone,8)
    for j in [-1,1]:
        fan(plants,x+j,y+h-.18,z,R.uniform(2.7,4.2),j*.62,pal)
        kelp(plants,x+j*3.8,y-.4,z,h+1.8)
        for k in range(4):
            sponge(plants,x+j*k*.42,y+h-.12,z+.88,.85+k*.19,pal[0],pal[2])
    coral(plants,x,y+h-.18,z,2.5,yellow if i%2 else pink)
# Current Valley. Keep the canyon run and the inside bypass clear. Isolate
# the new seed so the rest of the reef, including shell sites, stays fixed.
previous=R
R=valley
for x in range(61,121,7):
    for z in (-55,27):
        terrace(bay,x,floor(z)-3,z,7,6,min(-floor(z)+2.1,R.uniform(12,21)),crag,8)

def pinnacle(x,z,rise,width,pal):
    base=floor(z)
    top=min(-2.6,base+rise)
    terrace(bay,x,base-2.5,z,width,width*.87,top-base+2.5,dark if z<-8 else stone,8)
    # Shelves of brightly rimmed table coral grow along the faces.
    for j in range(5):
        a=2.4*j+x
        t=.38+j*.12
        w=width*(1.08-.42*t)
        r=min(width*.53,1.8)*R.uniform(.6,1.1)
        plants.column(x+w*math.cos(a),base+(top-base)*t,z+.86*w*math.sin(a),
            [(0,.25*r,.22*r,0,0),(.32,r,.8*r,0,0),(.43,r,.8*r,0,0),(.49,.86*r,.68*r,0,0)],
            [pal[1],pal[0],pal[2],pal[0]],n=9,irregular=.11)
    fan(plants,x,top-.18,z,min(-top-.4,3.7),R.uniform(-1.4,1.4),pal)
    for j in (-1,1):
        sponge(plants,x+j*.66,top-.1,z+.72,1.1,pal[0],pal[2])
        kelp(plants,x+width*j,base-.1,z,min(-base-1,rise*.8))

# Long spurs separate the calm inner garden from the moving water.
for i,(x,z,h,w) in enumerate([
        (60,19,2,4),(70,21,3,5),(81,15,3,4),(90,11,3,4),(101,6,6,4),
        (111,-4,9,4),(114,-27,14,5),(107,-40,11,5),(94,-46,10,5),
        (81,-49,17,6),(68,-46,10,5),(59,-19,9,4),(70,-2,6,4),(81,-7,9,4),
        (89,-14,12,4),(90,-23,9,4),(79,-27,13,4),(63,-27,6,4),
        (73,-16,3,2.8),(83,-20,4,2),(106,16,2,4),(113,12,3,4)]):
    pinnacle(x,z,h,w,[pink,yellow,cool,berry][i%4])
# Two natural bridges. Each has real collision and room below for a chase camera.
for x,z,cap,ax,az in [(101,-17,-5,1,0),(81,-38,-10,0,1)]:
    for sign in (-1,1):
        px=x+ax*8.7*sign; pz=z+az*8.7*sign
        pinnacle(px,pz,cap-floor(pz),3.7,cool if sign>0 else pink)
    def bridge(t):
        return (x+ax*t,cap+1.9-.04*t*t,z+az*t)
    for j in range(-9,9,3):
        bay.stem(bridge(j),bridge(j+3),1.35+abs(j)*.09,1.35+abs(j+3)*.09,crag[(j//3)%4],8)
    for j in (-6,-2,3,6):
        px,py,pz=bridge(j)
        coral(plants,px,py+1.1,pz,1.6,yellow if j<0 else pink)

R=previous
bay.export('reef-bay')

# Scattered sealed envelopes mark a safe route down to the mail boat.
for i in range(11):
    z=-27-3.18*i; x=-1+1.37*i+math.sin(i*1.4)*1.35; y=floor(z)+1.27
    def letter(a,b):
        return (x+a,y+b,z+b*.45+a*.25*math.cos(i))
    plants.polygon([letter(-.58,-.33),letter(.58,-.33),letter(.58,.33),letter(-.58,.33)],'fff0bd')
    for sign in [-1,1]:
        plants.stem(letter(.56*sign,.31),letter(0,-.1),.042,.042,'db493d')
    plants.stem(letter(0,-.1),letter(.01,-.1),.113,.113,'fa652b',8)
    plants.stem((x,y-1.4,z),(x,y-.29,z),.035,.03,'be8540')
plants.export('reef-shoals')

# A listing postal launch. Clinker planks taper to a raised prow, with
# portholes, a glazed wheelhouse, bent mast and a matching mail flag.
outline=[(-2.6,-5.2),(2.6,-5.2),(2.9,.8),(2.25,3.7),(0,6.6),(-2.25,3.7),(-2.9,.8)]
last=None
for y,s,c in [(-30.65,.58,'192853'),(-29,.84,'303e60'),(-28.28,.96,'ae433a'),
              (-28,1,'ffc452'),(-26.7,1,'265677'),(-26.43,1.04,'fff0bd')]:
    rim=[(22+x*s,y-x*.13,-64+z*s) for x,z in outline]
    if last:
        for j in range(len(rim)):
            boat.polygon([rim[j-1],rim[j],last[j],last[j-1]],c)
    last=rim
boat.polygon(last,'965445')
for side in (-1,1):
    for i in range(4):
        p=Vector((22+side*2.95,-27.34-side*.34,-68+i*1.26))
        out=Vector((side,0,0))
        boat.stem(p-out*.56,p+out*.13,.36,.36,'ffc457',10)
        boat.stem(p+out*.13,p+out*.17,.248,.248,'103557',10)
boat.box(22,-25.68,-64,4,2.1,4,'ffc259')
boat.box(22,-24.12,-64,3.85,1.17,3.9,'1a5375')
for a in [-1,0,1]:
    for b in [-1,1]:
        boat.box(22+a*1.9,-24,-64+1.9*b,.19,1.45,.19,'fee6be')
boat.box(22,-23.42,-64,4.6,.32,4.5,'d44b44')
boat.stem((22,-24,-65),(21.66,-21.6,-65),.57,.55,'204861',9)
boat.stem((21.66,-21.6,-65),(21.57,-21.1,-65),.63,.63,'ef6854',9)
boat.stem((22,-27,-61),(20,-19,-62),.19,.09,'ae7658')
boat.stem((20,-19,-62),(20,-18.6,-62),.18,.18,'ffc259')
boat.box(21.52,-19.92,-62,2.75,1.6,.07,'e83837')
for side in (-1,1):
    z=-62+.06*side
    boat.box(21.52,-19.92,z,1.75,1,.044,'fff1c6')
    for sign in (-1,1):
        boat.stem((21.52+sign*.86,-19.43,z),(21.52,-20.1,z),.065,.065,'e94b40')
boat.export('reef-mailboat')

# Local to ReturnBoat in the shallows. The charter launch is displayed at 1.7x.
# Its existing steel handrails end at y=-.36, z=-5.56. Extend them into the
# water so swimmers can see and reach the ladder from below the surface.
boarding=Mesh()
steel='bbecf3'
gold='ffbb22'
navy='163355'
cream='fff9df'
red='ff442c'
for side,rail in [(-1,-.544),(1,.034)]:
    end=-.255+side*.54
    boarding.stem((rail,-.31,-5.55),(end,-.83,-5.76),.058,.077,steel,8)
    boarding.stem((end,-.83,-5.76),(end,-3.26,-6),.077,.077,steel,8)
    boarding.stem((end,-2.99,-5.97),(end,-3.3,-6),.098,.098,gold,8)
    boarding.stem((end,-.79,-5.76),(end,-1.19,-5.8),.095,.095,red,8)
for i in range(7):
    y=-.82-i*.38
    z=-5.76-i*.038
    boarding.box(-.255,y,z,1.09,.086,.19,gold if i%3==0 else cream)
    for j in range(-2,3):
        boarding.box(-.255+j*.134,y+.046,z,.07,.019,.144,navy)

# Orange and white rescue ring, clipped to the aft platform.
def hoop(m,origin,r,tube,count,colors,flat=False):
    x,y,z=origin
    def p(i):
        a=TAU*i/count
        return (x+r*math.cos(a),y if flat else y+r*math.sin(a),z+r*math.sin(a) if flat else z)
    for i in range(count):
        m.stem(p(i),p(i+1),tube,tube,colors[i%len(colors)],7)
hoop(boarding,(1.21,.85,-5.08),.49,.135,24,[red,red,red,red,cream,cream])
hoop(boarding,(1.21,.85,-5.08),.68,.027,24,['f6cb81'])
boarding.stem((1.21,1.32,-5.08),(1.6,1.32,-4.1),.062,.062,navy,8)

# A striped mooring buoy with a weighted line and diver-down pennant.
bx,bz=-3.42,-5.13
for bottom,top,r1,r2,color in [
        (-1.63,-1.41,.15,.38,navy),(-1.41,-1.1,.38,.57,gold),
        (-1.1,-.76,.57,.66,red),(-.76,-.47,.66,.66,cream),
        (-.47,-.12,.66,.57,red),(-.12,.14,.57,.46,cream),
        (.14,.41,.46,.26,red),(.41,.52,.26,.18,navy),(.5,2.18,.044,.044,steel)]:
    boarding.stem((bx,bottom+.62,bz),(bx,top+.62,bz),r1,r2,color,16)
boarding.stem((bx,-.96,bz),(bx,-1.56,bz),.039,.039,'eccc91',6)
for i in range(3):
    boarding.stem((bx,-1.54-1.68*i,bz),(bx,-3.22-1.68*i,bz),.039,.039,'eccc91',6)
    boarding.stem((bx,-2.5-i*1.68,bz),(bx,-2.64-i*1.68,bz),.072,.072,red,8)
def flag(n,line):
    y=[0,.04+.19*n,.23+.19*n,1.03][line]
    return (bx-n*.36,2.74-y-.05*n,bz+.11*math.sin(n*2))
for i in range(4):
    for j,c in enumerate([red,cream,red]):
        boarding.polygon([flag(i,j),flag(i,j+1),flag(i+1,j+1),flag(i+1,j)],c)
for r in [.71,1.04]:
    hoop(boarding,(bx,0,bz),r,.028,22,['abfff6','e2fffb','70d9eb'],True)
boarding.export('reef-boarding')

# Shell Cove extends the sunny shelf beyond the boat. The sand already runs
# under this inlet. Split hard silhouettes from the soft, swimmable beds.
R=random.Random(3037)
banks=Mesh()
beds=Mesh()
lavender=('bd89f5','713e9d','ffdfed')
lagoon=['144564','1b6976','429288','aae5bd','86bb9a']
def bank(x,z,w,d,h,colors,full=True):
    terrace(banks,x,-7.3,z,w,d,h+.9,lagoon if z<47 else crag,9)
    if not full:return
    y=-6.48+h
    fan(beds,x,y,z,min(5.8-h,2.1),R.uniform(-1,1),colors)
    for j in (-1,1):
        a=x+w*.76*j
        kelp(beds,a,-6.58,z+d*.31,R.uniform(2,4.8))
        sponge(beds,x+.38*j,y,z+.18,R.uniform(.48,.87),colors[0],colors[2])
    if h<3.8:coral(beds,x+.22,y,z-.27,1.7,colors,R.random()*4)

# Rim and backdrop, with distinct hues as the diver rounds each bend.
for i,z in enumerate(range(30,79,6)):
    for x in [-2.2,60.5]:
        # A gap at +42 links the two gardens. Move that buttress to the far shore.
        height=R.uniform(4.1,6.7)
        if x<0 and z==30:
            # Clear the swim lane below the platform glass (−2.35, 29.11).
            # Keep the height draw above so the remaining banks stay fixed.
            bank(-5.7,32,5.1,5.0,1.5,lavender,False)
            continue
        bank(-60.5 if x<0 and z==42 else x,z,5.1,5.0,height,[lavender,cool,yellow][i%3],i%2==1)
for i,x in enumerate(range(4,60,7)):
    bank(x,74.6,5.7,5.1,R.uniform(4.3,6.7),cool,i%2==0)
for i,x in enumerate(range(-58,-2,7)):
    bank(x,74.6,5.3,4.3,R.uniform(2.1,4.9),pink,i%2==1)
# Jellyfish channel, X 9 to 19. Leave room for surfacing and the follow camera.
for i,z in enumerate([22,27,32,36]):
    for side in [-1,1]:
        bank(14+8.65*side,z,3.6,3.7,[2.25,4.8,3.8,2.8][i],lavender if side==1 else berry)
        kelp(beds,14+6.3*side,-6.55,z-.67,4.5)
# Current breaks. Each rock has a pocket of calm on its +Z side.
for x in [21,29]:
    bank(x,37.6,1.92,1.63,4.4,yellow)
    for j in [-1,0,1]:
        sponge(beds,x+.64*j,-6.45,39.5,.64+.14*j,'ff9033','ffef96')
for i,x in enumerate([7,12,18,24,29,33]):
    bank(x,47.7,3.3,2.45,1.8+1.5*math.sin(.72*i)**2,yellow)
# Quiet side passages around the patrol and a kelp forest leading back home.
for i,(x,z) in enumerate([(30,30),(36,33),(46,28),(52,36),(47,43),
        (51,49),(53,55),(52,64),(35,62),(30,56),(23,56),(16,61),(8,53),(6,66),(24,68)]):
    bank(x,z,3.4,3.3,R.uniform(1.45,4.4),[pink,cool,lavender][i%3])
    for k in range(3):
        kelp(beds,x+R.uniform(-3,3),-6.5,z+2.8,4.3)
# Two linked swim-throughs in the quiet water behind the channel.
for x,z in [(14,54),(21,62)]:
    for s in [-1,1]:
        bank(x+3.75*s,z,1.7,2,5.1,cool)
    banks.column(x,-1.85,z,[(0,4.5,1.28,0,0),(.78,5.45,1.62,0,0),(1.28,3.9,1.13,.2,.2)],['225472','619899','bee1ad'],10,irregular=.06)
for i in range(68):
    x=R.uniform(3,55); z=R.uniform(25,69)
    star(beds,x,z,R.uniform(.17,.48))
    if i%2:kelp(beds,x,-6.5,z,R.uniform(.38,.87))
banks.export('reef-sanctuary')
beds.export('reef-sanctuary-gardens')

# Coral Kingdom. Keep the sand lanes through the two gates clear for the
# school. Soft plate coral, sea fans and sponges are a separate draw batch.
R=random.Random(8703)
palace=Mesh()
garden=Mesh()
royal=['332163','643f87','a05292','df858a','ffba80']
peach=('ff8974','d4365f','ffe592')
orchid=('ea68d2','783896','ffc7de')
aqua=('37e1c3','086996','dcfb82')
palettes=[peach,orchid,yellow,aqua]
def plates(x,y,z,r,pal):
    c,d,lip=pal
    for j in range(3):
        a=j*2.4+x
        s=r*(1-j*.16)
        garden.column(x+math.sin(a)*r*.28,y+j*.34,z+math.cos(a)*r*.34,
            [(0,s*.28,s*.28,0,0),(.18,s*.91,s*.81,0,0),(.24,s,s*.92,0,0),
             (.30,s,s*.92,0,0),(.33,s*.87,s*.79,0,0),(.29,s*.31,s*.28,0,0)],
             [d,c,lip,lip,c,d],14,.0,.13)
def tower(x,z,r,h,pal):
    terrace(palace,x,-7.18,z,r,r*.92,h+.78,royal,9)
    y=h-6.48
    plates(x,y,z,r*.65,pal)
    for j in range(2):
        a=math.pi*j+x
        px=x+math.sin(a)*r*.91
        pz=z+math.cos(a)*r*.91
        fan(garden,px,-6.52,pz,R.uniform(2.5,4.7),a+1.6,pal)
        kelp(garden,px+.38,-6.6,pz+.35,R.uniform(2.0,4.9))
        for k in range(3):
            sponge(garden,px+k*.39,-6.51,pz-.63,R.uniform(.5,1.35),pal[0],pal[2])
    if h<3.65: coral(garden,x,y+.54,z,min(2.7,5.52-h),pal,.35)

# Fan-lined gateway and the crown at the far end of the palace.
for i,z in enumerate(range(30,73,6)):
    if z!=42:tower(-60,z,4.7,R.uniform(3.2,5.28),palettes[i%4])
for i,(x,z,r,h) in enumerate([
        (-10,31,3.15,3.5),(-28,27,2.9,3.6),(-40,24,2.85,2.6),(-51,26,2.35,3.3),
        (-31,41,2.0,2.6),(-46,39,1.86,2.3),(-53,47,2.1,2.1),(-51,53,2.25,3.4),
        (-46,56,2.48,4.55),(-41,56,2.6,3.45),(-37,58,2.15,2.54),
        (-28,58,3.17,4.26),(-22,57,3.62,2.41),(-11,53,3.15,3.27),
        (-12,63,3.01,4.44),(-33,66,2.55,4.54),(-53,67,3.51,3.85)]):
    tower(x,z,r,h,palettes[i%4])
def passage(x,z,dx,dz,pal):
    for s in [-1,1]:
        ax=x+s*dx*5.8
        az=z+s*dz*5.8
        tower(ax,az,2.32,4.53,pal)
        coral(garden,ax-s*dx*1.99,-6.48,az-s*dz*1.99,2.45,pal,.2)
    # Tapered lobes arch over the open lane.
    for j in range(-4,5):
        v=j*1.29
        y=-1.43-.055*v*v
        w,d=(1.36,1.06) if dx else (1.06,1.36)
        palace.column(x+v*dx,y,z+v*dz,[(0,w*.61,d*.56,0,0),(.31,w,d,0,0),
            (.81,w*.83,d*.94,0,0),(1.04,w*.51,d*.53,0,0)],royal[1:],9,.03,.1)
        if abs(j)>=3:plates(x+v*dx,y+.85,z+v*dz,.69,pal)
passage(-20,40,1,0,peach)
passage(-32,48,0,1,aqua)
passage(-43,63,1,0,orchid)
# The garden at the end of the route. A crown of staghorns around the nest.
for j in range(15):
    a=.73+4.82*j/14
    x=-44+math.cos(a)*4.6
    z=48+math.sin(a)*4.6
    h=1.6+1.95*math.sin(j*math.pi/14)**2
    coral(garden,x,-6.47,z,h,peach if j%2 else orchid,j*.4)
    plates(x,-6.44,z,.74,yellow if j%2 else aqua)
for i in range(82):
    x=R.uniform(-55,-5)
    z=R.uniform(26,70)
    star(garden,x,z,R.uniform(.2,.55))
    if z>56 or x>-10:
        kelp(garden,x,-6.53,z,R.uniform(1.55,4.3))
palace.export('reef-kingdom')
garden.export('reef-kingdom-gardens')
