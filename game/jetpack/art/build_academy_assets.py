"""Original low-poly Skyhill Flight Research set, CC0-1.0.
Run: blender -b -t 2 --python build_academy_assets.py -- <glb-directory> [<source.blend>] [--only <asset-name>]
Coordinates below are in game axes (+Y up). Visuals only; scoring owns collision.
"""
import bpy
from math import cos, sin, tau, pi
from mathutils import Vector
from pathlib import Path
import random
import sys

args = sys.argv[sys.argv.index("--") + 1:]
only = None
if '--only' in args:
    i = args.index('--only')
    only = args.pop(i + 1)
    args.pop(i)
out = Path(args[0])
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'


def v(g):
    x,y,z = g
    return Vector((x,-z,y))


def color(code):
    def linear(c):
        return c/12.92 if c<.04045 else ((c+.055)/1.055)**2.4
    return tuple(linear(int(code[i:i+2],16)/255) for i in (0,2,4))


def mat(name, code, rough=.63, metal=0, alpha=1, glow=0):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    n=m.node_tree.nodes.get('Principled BSDF')
    c=color(code)
    m.diffuse_color=(*c,alpha)
    for key,value in [('Base Color',(*c,1)),('Roughness',rough),('Metallic',metal),('Alpha',alpha),('Emission Color',(*c,1)),('Emission Strength',glow)]:
        n.inputs[key].default_value=value
    if alpha<1:
        m.surface_render_method='BLENDED'
    return m


navy=mat('Storm blue enamel','19334C')
teal=mat('Petrol blue anodized alloy','228D8D',.41,.22)
light=mat('Parchment powder coat','F1E4C1')
yellow=mat('Signal amber ceramic','F6B547')
amber=mat('Warm guide lights','FFA346',.46,glow=.48)
metal=mat('Brushed alloy','9AB1B6',.45,.48)
rubber=mat('Textured carbon and rubber','22343D',.78)
glass=mat('Smoked alpine glazing','5EB8BF',.24,alpha=.42)
lit=mat('Aqua status lights','63E2D6',.35,glow=.42)
dark_glass=mat('Deep blue cabin glazing','3B7586',.38,.12,alpha=.70)
earth=[mat('Gneiss strata '+str(i),c) for i,c in enumerate(['6A8281','798D8B','526A73','465B64','92A19A','637974'])]
turf=[mat('Alpine grass '+str(i),c) for i,c in enumerate(['809955','789557','88A363','738D52','98AC6A','799962'])]
trees=[mat('Pine needles '+str(i),c) for i,c in enumerate(['264C45','386759','57816A','456F60'])]
wood=mat('Oiled cedar','826349')
rust=mat('Rescue orange','EC713A')
rock=mat('Deep scree','5A6C69')


def move(obj):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    collection.objects.link(obj)
    return obj


def mesh(name, verts, faces, materials, indices=None):
    data=bpy.data.meshes.new(name)
    data.from_pydata([v(p) for p in verts], [], faces)
    data.update()
    obj=bpy.data.objects.new(name,data)
    collection.objects.link(obj)
    for m in materials: data.materials.append(m)
    for poly in data.polygons:
        if indices: poly.material_index=indices[poly.index]
    # Correct imported normals for closed silhouettes authored in game axes.
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    obj.select_set(False)
    return obj


def bevel(obj, distance=.035, segments=2):
    if distance:
        m=obj.modifiers.new('Rounded real edges','BEVEL')
        m.width=distance
        m.segments=segments
        m.affect='EDGES'
    n=obj.modifiers.new('Corner normals','WEIGHTED_NORMAL')
    n.keep_sharp=True
    return obj


def box(name,p,size,m,b=.045):
    bpy.ops.mesh.primitive_cube_add(size=1,location=v(p))
    obj=move(bpy.context.object)
    obj.name=name
    obj.dimensions=(size[0],size[2],size[1])
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    obj.data.materials.append(m)
    return bevel(obj,b)


def rod(name,a,b,r,m,sides=16,r2=None):
    a,b=v(a),v(b)
    bpy.ops.mesh.primitive_cone_add(vertices=sides,radius1=r,radius2=r if r2 is None else r2,depth=(b-a).length,location=(a+b)*.5)
    obj=move(bpy.context.object)
    obj.name=name
    obj.rotation_mode='QUATERNION'
    obj.rotation_quaternion=(b-a).to_track_quat('Z','Y')
    obj.data.materials.append(m)
    return bevel(obj,min(.018,r*.12),2)


def profile(name,xy,front,back,m,b=.06):
    """Closed cross-section (x,height), extruded between game z planes."""
    n=len(xy)
    points=[(x,y,z) for z in (front,back) for x,y in xy]
    faces=[tuple(range(n)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    return bevel(mesh(name,points,faces,[m]),b)


def radial(name,center,sections,m,sides=40):
    """Lathed solid specified by (relative height, radius) rings."""
    x,y,z=center
    verts=[(x+r*cos(tau*i/sides),y+h,z+r*sin(tau*i/sides)) for h,r in sections for i in range(sides)]
    faces=[tuple(range(sides)),tuple(range(len(verts)-sides,len(verts)))]
    for j in range(len(sections)-1):
        for i in range(sides):
            k=(i+1)%sides
            faces.append((j*sides+i,j*sides+k,(j+1)*sides+k,(j+1)*sides+i))
    return mesh(name,verts,faces,[m])


def arc(name, lo, hi, y0, y1, a, b, m, slices=12):
    verts=[(r*cos(a+(b-a)*i/slices),y,r*sin(a+(b-a)*i/slices)) for y in (y0,y1) for i in range(slices+1) for r in (lo,hi)]
    n=(slices+1)*2
    faces=[(0,1,n+1,n),(n-2,n-1,2*n-1,2*n-2)]
    for i in range(slices):
        k=i*2
        for add in (0,n): faces.append(tuple(add+j for j in (k,k+1,k+3,k+2)))
        faces+= [(k,k+2,n+k+2,n+k),(k+1,k+3,n+k+3,n+k+1)]
    return bevel(mesh(name,verts,faces,[m]),.008,1)


def academy():
    box('Basalt equipment apron',(0,-.065,0),(9.1,.13,8.0),navy,.08)
    box('Sealed hangar floor',(0,.018,-.18),(8.1,.036,7.28),metal,.016)
    box('Rear hangar wall',(0,1.5,-3.7),(8.6,3.0,.36),light)
    for side in [-1,1]:
        for z in [-3.45,-1.10,1.22,3.45]:
            box('Steel weather frame',(side*4.10,1.48,z),(.26,2.96,.30),navy)
        for z in [-2.28,.04,2.35]:
            box('Cedar wind baffle',(side*4.12,.68,z),(.17,1.36,2.10),wood)
            box('Window surround',(side*4.13,1.94,z),(.19,1.10,2.10),navy)
            box('Observation glazing',(side*4.10,1.94,z),(.23,.87,1.84),dark_glass,.024)
            for zz in [z-.30,z+.30]:
                box('Window mullion',(side*4.25,1.94,zz),(.062,.91,.053),metal,.014)
        box('Academy front pier',(side*3.59,1.37,3.50),(1.18,2.74,.32),light)
        box('Amber door jamb',(side*2.96,1.26,3.69),(.11,2.52,.13),yellow)
        box('Open hangar door track',(side*2.89,2.64,3.60),(.10,.12,.65),metal)
        for j in range(6):
            tile=box('Painted threshold segment',(side*(.45+j*.39),.040,3.62),(.30,.012,.23),yellow,.012)
            tile.rotation_euler.z=.44*side
        for zz in [-2.7,-1.95,-1.2]:
            box('Mechanical work bench',(side*3.17,1.0,zz),(1.26,.12,.63),navy)
            for leg in [-.43,.43]:
                box('Bench leg',(side*3.17+leg,.49,zz),(.12,.99,.48),metal,.018)
            box('Parts tray',(side*3.20,1.20,zz),(.73,.23,.46),teal,.058)
    roof=[(-4.40,2.95),(-3.88,3.37),(-1.85,3.77),(1.85,3.77),(3.88,3.37),(4.40,2.95),(4.40,2.78),(-4.40,2.78)]
    profile('Folded standing-seam roof',roof,3.94,-3.95,teal,.065)
    for x in [-3.28,-2.46,-1.60,-.8,0,.8,1.6,2.46,3.28]:
        y=3.80-max(abs(x)-1.8,0)*.19
        box('Standing seam',(x,y,.0),(.036,.053,7.76),metal,.012)
    box('Academy nameplate',(0,2.72,3.78),(5.17,.54,.22),navy,.09)
    box('Center ceiling luminaire',(0,2.74,.52),(5.14,.07,.19),lit,.025)
    box('Rear ceiling luminaire',(0,2.74,-2.59),(5.14,.07,.19),lit,.025)
    for x in [-1.65,0,1.65]:
        box('Folding jetpack service locker',(x,.89,-3.26),(1.36,1.78,.53),teal,.075)
        box('Locker inset face',(x,.99,-2.96),(1.15,1.42,.075),metal,.032)
        box('Locker vertical latch',(x+.28,.93,-2.889),(.07,.22,.08),navy,.021)
        for i in range(4):
            box('Vent slot',(x,1.56-i*.083,-2.908),(.55,.039,.055),navy,.009)


def gondola():
    hull=[(-1.14,.15),(-.96,.035),(.96,.035),(1.14,.15),(1.14,.56),(.94,.61),(-.94,.61),(-1.14,.56)]
    profile('Pressed lower shell',hull,.84,-.84,teal,.077)
    roof=[(-1.17,1.89),(-1.13,2.16),(-.95,2.28),(.95,2.28),(1.13,2.16),(1.17,1.89)]
    profile('Aero roof',roof,.88,-.88,light,.082)
    box('Non-slip deck',(0,.07,0),(2.10,.13,1.54),rubber)
    for side in [-1,1]:
        s=side
        for z in [-.72,.72]:
            rod('Raked cabin post',(s*1.015,.41,z),(s*.95,2.04,z),.070,navy,8)
        box('Tall observation pane',(s*1.029,1.21,0),(.062,1.32,1.38),glass,.025)
        box('Glazing beltline stripe',(s*1.065,.63,0),(.046,.104,1.45),yellow,.017)
        box('Bench seat',(s*.73,.52,0),(.45,.115,1.41),light,.063)
        box('Bench back',(s*.94,.75,0),(.086,.49,1.40),light,.051)
        box('Passenger lower apron',(0,.43,s*.858),(2.10,.48,.06),teal,.05)
        box('Open end grab rail',(0,.90,s*.857),(1.79,.065,.07),metal,.025)
        for x in [-.73,.73]:
            box('Marker lamp',(x,.50,s*.91),(.21,.14,.093),amber,.031)
        box('Glass eyebrow',(0,1.89,s*.79),(1.93,.055,.060),navy,.018)
    for z in [-.42,.42]:
        rod('Suspension yoke',(0,2.13,z),(.04,2.77,z*.56),.082,navy)
    rod('Cable clamp',(-.43,2.77,0),(.43,2.77,0),.114,metal)
    for x in [-.36,.36]:
        rod('Load wheel',(x,2.83,-.10),(x,2.83,.10),.127,rubber)
    for i in range(7):
        box('Cabin floor grip ribs',(-.83+i*.27,.153,0),(.08,.024,1.25),metal,.01)


def terminal():
    for x in [-1.48,1.48]:
        box('Stone anchor',(x,.18,0),(.43,.36,.51),rock,.052)
        rod('Riveted gantry upright',(x,.23,0),(x*.91,2.74,0),.11,navy,8)
        for sign in [-1,1]:
            rod('Gusset brace',(x,.54,sign*.42),(x*.93,1.18,.00),.053,metal,8)
        box('Amber collar',(x,.70,0),(.23,.16,.25),yellow,.032)
        box('Gate status light',(x,1.18,.126),(.13,.21,.089),lit,.025)
    profile('Stamped gantry canopy',[(-1.70,2.73),(-1.61,2.94),(-1.21,3.14),(1.21,3.14),(1.61,2.94),(1.70,2.73)],.35,-.33,teal,.045)
    box('Cable car sign mount',(0,3.11,.34),(2.74,.37,.11),navy)
    for i in range(8):
        box('Hazard stripe inset',(-1.10+i*.31,.023,.66),(.20,.043,.26),yellow,.015)


def cable_dock():
    # Two grounded boarding wings, with a clear channel for the cabin to
    # swing below dock level as it leaves the raised end of the straight span.
    box('Masonry foundation',(0,-1.43,0),(4.14,.75,4.56),rock,.07)
    for x in [-1.73,1.73]:
        box('Wing masonry',(x,-.55,0),(.94,1.04,4.8),earth[1],.044)
        box('Wing coping',(x,-.17,0),(.95,.29,4.80),rock,.035)
        box('Flush boarding surface',(x,-.071,0),(.94,.14,4.8),navy,.025)
    box('Inboard crosswalk',(0,-.073,-1.82),(2.52,.14,1.16),navy,.025)
    box('Inboard crosswalk support',(0,-.55,-1.82),(2.50,1.05,1.16),rock,.045)
    for x in [-1.91,-1.49,1.49,1.91]:
        for z in [-2,-1.2,-.4,.4,1.2,2]:
            box('Deck panel',(x,.004,z),(.36,.015,.72),metal,.012)
    for x in [-2.09,-1.31,1.31,2.09]:
        box('Contrast edge stripe',(x,.014,0),(.071,.023,4.6),yellow,.007)


def cable_upper_approach():
    # Apron joins the inboard crosswalk to the Academy plateau. The terrain
    # shoulders stay outside the boarding wings and drop away into the span.
    box('Gravel approach',(0,-.082,-3.47),(4.89,.18,2.16),earth[1],.030)
    for side in [-1,1]:
        box('Stone shoulders of the platform',(side*2.29,-.18,0),(.34,.36,4.8),earth[1],.042)
        rings=[
            [(2.24,-.18,-5.25),(4.0,-.13,-5.65),(5.36,-.65,-3.75),(5.61,-1.15,-1.2),(4.20,-1.65,1.95),(2.30,-1.13,2.95)],
            [(2.27,-2.10,-5.25),(4.73,-2.2,-5.7),(5.82,-2.7,-3.73),(5.94,-3.1,-.8),(4.50,-3.35,2.3),(2.25,-3.25,3.25)],
            [(2.23,-5,-5),(4.4,-5.33,-5.05),(5.28,-5.65,-3.8),(5.38,-5.8,-1),(4.2,-5.9,2),(2.25,-5.5,2.84)],
        ]
        verts=[(side*x,y,z) for ring in rings for x,y,z in ring]
        verts.append((side*3.45,-.58,-1.95))
        faces=[((i+1)%6,i,18) for i in range(6)]
        indices=[i%3 for i in range(6)]
        for j in range(2):
            for i in range(6):
                v0=j*6+i
                v1=j*6+(i+1)%6
                faces.extend([(v0,v1,v0+6),(v1,v1+6,v0+6)])
                indices.extend([3+(i+j)%4,3+(i+j+2)%4])
        if side<0: faces=[f[::-1] for f in faces]
        mesh('Carved ridge shoulder',verts,faces,turf[:3]+earth[:4],indices)
    def rail(a,b):
        length=((a[0]-b[0])**2+(a[1]-b[1])**2)**.5
        segments=max(1,round(length/1.15))
        for i in range(segments+1):
            x=a[0]+(b[0]-a[0])*i/segments; z=a[1]+(b[1]-a[1])*i/segments
            box('Bolted railing post',(x,.55,z),(.095,1.10,.095),teal,.016)
        for h,m in [(.52,metal),(1.02,yellow)]:
            rod('Dock guardrail',(a[0],h,a[1]),(b[0],h,b[1]),.044,m,10)
    for side in [-1,1]:
        outer,inner=side*2.40,side*1.33
        rail((outer,-4.45),(outer,2.29))
        rail((inner,-1.28),(inner,2.29))
        rail((inner,2.29),(outer,2.29))
    rail((-1.33,-1.28),(1.33,-1.28))


def jetpack():
    profile('Thermoformed backpack spine',[(-.21,.62),(-.235,1.13),(-.14,1.27),(.14,1.27),(.235,1.13),(.21,.62),(.13,.54),(-.13,.54)],-.20,-.38,navy,.048)
    box('Raised airframe shield',(0,.94,-.386),(.35,.49,.13),teal,.056)
    box('Fuel sight stripe',(0,.955,-.460),(.08,.34,.035),lit,.014)
    for x in [-.245,.245]:
        radial('Ceramic thruster pod',(x,0,-.34),[(.57,.093),(.64,.124),(.79,.133),(1.11,.134),(1.20,.087),(1.23,.049)],teal,20)
        radial('Titanium exhaust bell',(x,0,-.34),[(.49,.109),(.54,.106),(.63,.080),(.69,.076)],metal,20)
        radial('Inset nozzle throat',(x,0,-.34),[(.482,.064),(.51,.071)],rubber,20)
        for y in [.67,1.05]:
            radial('Amber safety band',(x,0,-.34),[(y,.136),(y+.043,.136)],yellow,20)
        for i in range(3):
            box('Cooling grille',(x,.81+i*.062,-.472),(.145,.025,.021),navy,.008)
        rod('Flexible shoulder line',(x,.99,-.29),(x*.56,1.19,-.19),.041,rubber,10)
        box('Bracket boot',(x,.60,-.23),(.16,.12,.15),navy,.04)
    box('Harness release badge',(0,.69,-.467),(.144,.079,.036),yellow,.016)


def landing_pad():
    radial('Beveled platform shoe',(0,-.078,0),[(.009,1.04),(.045,1.05),(.105,.96),(.112,.94)],navy,48)
    radial('Nonslip center rubber',(0,.037,0),[(0,.81),(.024,.83)],rubber,48)
    for i in range(12):
        a=tau*i/12
        arc('Changeable edge plate',.81,1.03,.042,.086,a+.027,a+tau/12-.027,metal if i%3 else amber,6)
        arc('Painted aim stripe',.65,.73,.063,.069,a+.07,a+tau/12-.07,light,5)
    radial('Recessed marking',(0,.063,0),[(0,.50),(.010,.50)],teal,40)
    radial('Bullseye target',(0,.076,0),[(0,.22),(.010,.22)],yellow,36)
    for t in range(4):
        arc('Bullseye white brackets',.32,.40,.072,.079,t*pi/2+.2,t*pi/2+1.36,light,9)


def gate():
    for i in range(12):
        a=tau*i/12
        arc('Gate housing section',.915,1.055,-.064,.064,a+.012,a+tau/12-.012,navy,8)
        arc('Glowing range marker',.924,1.015,.060,.084,a+.031,a+tau/12-.031,amber if i%3 else lit,8)
        arc('Back reflector',.94,1.019,-.073,-.057,a+.035,a+tau/12-.035,light,8)
    for x in [-1,1]:
        box('Gate sensor housing',(x*1.042,0,0),(.155,.19,.16),teal,.04)


def survey_drone():
    profile('Impact-resistant sensor fuselage',[(-.40,-.12),(-.38,.11),(-.24,.23),(.24,.23),(.38,.11),(.40,-.12),(.29,-.20),(-.29,-.20)],.25,-.27,rust,.07)
    box('Sensor mask',(0,.01,.275),(.48,.20,.13),navy,.065)
    for x in [-.12,.12]:
        rod('Binocular camera ring',(x,.005,.307),(x,.005,.378),.076,metal,24)
        rod('Camera lens',(x,.005,.365),(x,.005,.388),.045,lit,24)
    for x in [-1,1]:
        for z in [-1,1]:
            p=(x*.49,.105,z*.39)
            rod('Folding arm',(x*.21,.04,z*.13),p,.055,navy,12)
            radial('Ducted rotor body',p,[(-.04,.163),(.052,.182),(.078,.159)],rubber,32)
            for i in range(4):
                arc_mesh=box('Rotor blade',p,(.292,.022,.039),metal,.012)
                arc_mesh.rotation_euler.z=i*pi/4
            radial('Motor cap',p,[(.06,.052),(.097,.046)],yellow,22)
    rod('Radio whip',(0,.19,-.17),(0,.43,-.23),.015,metal,12)
    radial('Radio beacon',(0,.426,-.23),[(0,.047),(.058,.039)],lit,20)


def pine():
    rng=random.Random(69)
    rod('Crooked cinnamon trunk',(0,-.07,0),(.11,3.01,.038),.19,wood,9,.076)
    for layer,(height,w) in enumerate([(1.16,1.25),(1.74,1.04),(2.28,.80),(2.82,.59),(3.16,.40)]):
        p=[]
        for i in range(13):
            a=tau*i/13+layer*.33
            r=w*rng.uniform(.75,1.19)
            p.append((r*cos(a)+layer*.032,height+rng.uniform(-.22,.11),r*sin(a)))
        p +=[(.10+layer*.035,height+1.02,-.03),(.07,height+.22,0)]
        f=[(i,(i+1)%13,13) for i in range(13)]+[((i+1)%13,i,14) for i in range(13)]
        mesh('Hand-cut pine skirt',p,f,trees,[rng.randrange(4) for _ in f])


def escarpment(width,depth,seed):
    r=random.Random(seed)
    # Exact upper footprint, irregular stepped rock below and patchwork insets on top.
    w,d=width/2,depth/2
    border=[(-w,-d),(-w,-d*.56),(-w,.04*d),(-w,.55*d),(-w,d),(-w*.57,d),(0,d),(.50*w,d),(w,d),(w,.57*d),(w,0),(w,-.51*d),(w,-d),(.53*w,-d),(0,-d),(-.54*w,-d)]
    n=len(border)
    verts=[]
    for j,h in enumerate([-.006,-.53,-2.18,-5.60,-9.2,-14.4]):
        for x,z in border:
            scale=[1,1.013,1.025,.91,.78,.62][j]
            amp=0 if j==0 else (.3 if j==1 else 1.4)
            verts.append((x*scale+r.uniform(-amp,amp),h+(r.uniform(-.78,.65) if j>=2 else 0),z*scale+r.uniform(-amp,amp)))
    verts.extend([(r.uniform(-2,2),-.006,r.uniform(-2,2)),(1,-14.2,.5)])
    faces=[]; pal=[]
    for i in range(n):
        k=(i+1)%n
        faces.extend([(i,k,6*n),(5*n+k,5*n+i,6*n+1)])
        pal.extend([len(earth)+r.randrange(len(turf)),r.randrange(len(earth))])
    for j in range(5):
        for i in range(n):
            k=(i+1)%n; a,b=j*n+i,j*n+k; c,dn=(j+1)*n+i,(j+1)*n+k
            faces.extend([(a,b,c),(b,dn,c)])
            pal.extend([r.randrange(len(earth)),r.randrange(len(earth))])
    mesh('Alpine rock face and turf plateau',verts,faces,earth+turf,pal)


def peak():
    rng=random.Random(141)
    rings=[(-15,7.5,0,0),(-7,6.9,.2,.6),(-.25,5.2,-1.0,.9),(4.5,3.4,-1.5,1.0),(8.8,1.6,-2.7,1.5)]
    sides=11
    p=[(cx+cos(i*tau/sides)*r*rng.uniform(.66,1.19),y+rng.uniform(-.91,.88),cz+sin(i*tau/sides)*r*rng.uniform(.76,1.16)) for y,r,cx,cz in rings for i in range(sides)]
    p+=[(-3.2,10.2,1.3)]
    f=[tuple(range(sides))]
    for j in range(len(rings)-1):
        for i in range(sides):
            a=j*sides+i
            b=j*sides+(i+1)%sides
            f.extend([(a,b,a+sides),(b,b+sides,a+sides)])
    f.extend([(len(p)-1,4*sides+i,4*sides+(i+1)%sides) for i in range(sides)])
    mesh('Weathered granite ridgeline',p,f,earth,[rng.randrange(len(earth)) for _ in f])


def threshold():
    for i in range(13):
        box('Inlaid approach stripe',(i*1.8-10.8,.015,0),(.90,.030,.30),light if i%2 else yellow,.028)
    for x in [-12.4,12.4]:
        box('Protective threshold beacon foot',(x,.065,0),(.41,.13,.52),navy,.046)
        box('Threshold light',(x,.145,0),(.275,.14,.28),lit,.065)


def export_runtime(name):
    # Bake the editable parts into one mesh per material. Keep transparent
    # windows separate (their alpha order is useful to the game renderer).
    temp=bpy.data.collections.new('__Runtime')
    scene.collection.children.link(temp)
    deps=bpy.context.evaluated_depsgraph_get()
    groups={}
    for part in collection.objects:
        evaluated=part.evaluated_get(deps)
        copy=bpy.data.objects.new(part.name+' runtime',bpy.data.meshes.new_from_object(evaluated,depsgraph=deps))
        temp.objects.link(copy)
        copy.matrix_world=part.matrix_world.copy()
        copy.data.transform(copy.matrix_world)
        copy.matrix_world.identity()
        key=copy.data.materials[0].name if len(copy.data.materials)==1 and copy.data.materials[0] not in (glass,dark_glass) else part.name
        groups.setdefault(key,[]).append(copy)
    for key,parts in groups.items():
        if len(parts)<2: continue
        bpy.ops.object.select_all(action='DESELECT')
        for part in parts: part.select_set(True)
        bpy.context.view_layer.objects.active=parts[0]
        bpy.ops.object.join()
        bpy.context.object.name=key+' batch'
    bpy.ops.object.select_all(action='DESELECT')
    for part in temp.objects: part.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',use_selection=True,export_yup=True)
    for part in list(temp.objects):
        bpy.data.objects.remove(part,do_unlink=True)
    bpy.data.collections.remove(temp)


kits=[
    ('research-hangar',academy),('glass-gondola',gondola),('cable-terminal',terminal),
    ('pilot-jetpack',jetpack),('landing-pad',landing_pad),('course-gate',gate),
    ('survey-drone',survey_drone),('ridge-pine',pine),
    ('academy-ridge',lambda:escarpment(34,34,88)),('far-ridge',lambda:escarpment(30,21,36)),('distant-crag',peak),('landing-threshold',threshold)
]
kits += [('cable-dock',cable_dock),('cable-upper-approach',cable_upper_approach)]
if only:
    kits=[kit for kit in kits if kit[0] == only]
    if not kits:
        raise ValueError(f'Unknown Academy asset: {only}')
for index,(name,builder) in enumerate(kits):
    collection=bpy.data.collections.new(name)
    scene.collection.children.link(collection)
    builder()
    export_runtime(name)
    # Spread the editable masters into a single workshop file after exporting.
    slot=(index%4*24, index//4*44, 0)
    for obj in collection.objects:
        obj.location+=Vector(slot)
    bpy.ops.object.select_all(action='DESELECT')

if len(args)>1:
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(args[1])))
