"""Original Little Nursery art. Run Blender in background with --python on this file."""
import bpy, math, random, sys
from pathlib import Path
from mathutils import Vector
from math import sin, cos, pi

ROOT = Path(__file__).resolve().parent
SOURCE = Path(sys.argv[sys.argv.index("--")+1]) if "--" in sys.argv else ROOT / "little_nursery.blend"
rng = random.Random(16)
bpy.ops.wm.read_factory_settings(use_empty=True)
assets = {}
active = None

def material(name, hx, metallic=0.0, rough=.72, alpha=1.0):
    color = [int(hx[i:i+2],16)/255 for i in (0,2,4)]
    linear = [v/12.92 if v<.04045 else ((v+.055)/1.055)**2.4 for v in color]
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*linear,alpha)
    m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    for key,value in (("Base Color",(*linear,1)),("Roughness",rough),("Metallic",metallic),("Alpha",alpha)):
        p.inputs[key].default_value=value
    return m

wood=[material("Cedar: "+str(i),c) for i,c in enumerate(["AF7851","BB895B","C79665","996849","DBAC70"])]
frame=material("Sage enamel","537864")
edge=material("Forest trim","2C574A")
ivory=material("Ivory trim","F6DBAA")
glass=material("Ribbed pale polycarbonate","B9DFCC",rough=.42)
darkglass=material("Window mint","84B6AA",rough=.55,alpha=.46)
brick=[material("Paver "+str(i),v) for i,v in enumerate(["C8A794","D8B9A4","C2A08A","BE9B85","DEC2AA"])]
terra=material("Baked terracotta","D58156",rough=.86)
clay_edge=material("Rolled terracotta rim","E5A077",rough=.84)
clay_inside=material("Terracotta interior","8D4B37")
soil=[material("Compost "+str(i),v) for i,v in enumerate(["513429","6F4934","82583D","967053"])]
leafs=[material("Leaf "+str(i),v) for i,v in enumerate(["397D43","59A454","87B954","2B624B","ADD266"])]
blossoms=[
    [material("Coral petal","F57860"),material("Blush petal","FFAB8E"),material("Cherry petal","D8434A")],
    [material("Lilac petal","AE84CF"),material("Soft lilac","D1ACE6"),material("Plum petal","8956B5")],
    [material("Honey petal","FFCC5B"),material("Lemon petal","FCE48C"),material("Marigold","F7A747")],
]
pollen=material("Golden pollen","F5B635")
center=material("Flower heart","9A542C")
teal=material("Enameled watering can","4FAEA8",.14,.36)
teal_light=material("Watering can highlights","8AD3C4",.08,.35)
metal=material("Brushed steel","A4BAB7",.48,.40)
brass=material("Brass hardware","BC9453",.36,.42)
craft=material("Seed paper","FFE0AF")
ink=material("Seed packet ink","B94640")
mat_surface=material("Sage rubber","57766B")

# Coordinates are specified in Godot Y-up axes. Blender stores Z-up.
def co(p):
    return (p[0],-p[2],p[1])

def start(name):
    global active
    active=bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(active)
    assets[name]=active

def finish(obj,name,m):
    obj.name=name
    obj.data.materials.append(m)
    for c in list(obj.users_collection): c.objects.unlink(obj)
    active.objects.link(obj)
    return obj

def mesh(name,pts,faces,m,smooth=False):
    data=bpy.data.meshes.new(name)
    data.from_pydata([co(p) for p in pts],[],faces)
    data.update()
    o=bpy.data.objects.new(name,data)
    active.objects.link(o)
    data.materials.append(m)
    if smooth:
        for p in data.polygons: p.use_smooth=True
    return o

def box(name,p,dim,m,b=.018,angle=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=co(p))
    o=finish(bpy.context.object,name,m)
    o.dimensions=(dim[0],dim[2],dim[1])
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.rotation_euler.z=-angle
    if b:
        mod=o.modifiers.new("Softened edges","BEVEL")
        mod.width=b
        mod.segments=1 if active.name=="little-nursery" else 2
        mod.harden_normals=True
        o.modifiers.new("Stable normals","WEIGHTED_NORMAL")
    return o

def uv(name,p,sz,m,seg=12,rings=6):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg,ring_count=rings,radius=1,location=co(p))
    o=finish(bpy.context.object,name,m)
    o.scale=(sz[0],sz[2],sz[1])
    for f in o.data.polygons: f.use_smooth=True
    return o

def tube(name,points,radii,m,n=9):
    points=[Vector(p) for p in points]
    vs=[]
    for j,(p,r) in enumerate(zip(points,radii)):
        direction=(points[min(j+1,len(points)-1)]-points[max(j-1,0)]).normalized()
        base=direction.cross(Vector((0,0,1)))
        if base.length<.01: base=direction.cross(Vector((1,0,0)))
        base.normalize()
        second=direction.cross(base)
        vs.extend(tuple(p+r*(cos(2*pi*i/n)*base+sin(2*pi*i/n)*second)) for i in range(n))
    f=[tuple(range(n-1,-1,-1))]
    for j in range(len(points)-1):
        f.extend((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for i in range(n))
    f.append(tuple(range((len(points)-1)*n,len(points)*n)))
    return mesh(name,vs,f,m,True)

def rail(name,a,b,dim,m):
    a,b=Vector(co(a)),Vector(co(b))
    obj=box(name,(0,0,0),(dim[0],(b-a).length,dim[1]),m,min(dim)*.11)
    obj.location=(a+b)/2
    obj.rotation_euler=(b-a).to_track_quat("Z","Y").to_euler()
    return obj

def lathe(name,pos,profile,m,n=28,ratio=1):
    vs=[(pos[0]+r*cos(2*pi*i/n),pos[1]+h,pos[2]+ratio*r*sin(2*pi*i/n)) for h,r in profile for i in range(n)]
    faces=[(j*n+i,(j+1)*n+i,(j+1)*n+(i+1)%n,j*n+(i+1)%n) for j in range(len(profile)-1) for i in range(n)]
    return mesh(name,vs,faces,m,True)

def planter(p,s=1):
    lathe("Hollow fired clay",p,[(0,.003*s),(0,.112*s),(.015*s,.126*s),(.156*s,.169*s),(.179*s,.169*s),
        (.183*s,.147*s),(.039*s,.094*s),(.033*s,.003*s)],terra,n=20 if active.name=="little-nursery" else 28)
    lathe("Rolled lip",p,[(.151*s,.163*s),(.154*s,.183*s),(.176*s,.188*s),(.191*s,.178*s),(.189*s,.15*s),
        (.161*s,.149*s),(.151*s,.163*s)],clay_edge,n=20 if active.name=="little-nursery" else 28)
    lathe("Pot foot",p,[(.005*s,.118*s),(.006*s,.133*s),(.024*s,.133*s),(.027*s,.118*s)],clay_edge,n=20 if active.name=="little-nursery" else 28)

def leaf(name,base,direction,length,width,m,bend=.036):
    b=Vector(base)
    d=Vector(direction).normalized()
    cross=d.cross(Vector((0,1,0)))
    if cross.length<.01: cross=d.cross(Vector((1,0,0)))
    cross.normalize()
    a=b+d*length*.44
    t=b+d*length+Vector((0,bend,0))
    hump=a+Vector((0,bend,0))
    vs=[b,a+cross*width,hump,a-cross*width,t]
    faces=[(0,2,1),(0,3,2),(1,2,4),(2,3,4)]
    return mesh(name,vs,faces,m)

def plant(p,s=1,palette=0,count=3,shift=0):
    def at(x,y,z): return (p[0]+x*s,p[1]+y*s,p[2]+z*s)
    for i in range(7):
        a=i*2.399+shift
        leaf("Basal foliage",at(.014*cos(a),.025,.014*sin(a)),(cos(a)*.80,.42+rng.random()*.46,sin(a)*.80),
            s*rng.uniform(.15,.24),s*rng.uniform(.035,.057),leafs[i%len(leafs)],s*.022)
    for j in range(count):
        a=j*2.399+shift
        side = (0.025 if j==0 else .205)
        x,z = cos(a)*side,sin(a)*side
        h=[.48,.34,.40,.25][j%4]
        tube("Curved stem",[at(0,0,0),at(x*.39,h*.40,z*.42),at(x*.78,h*.79,z*.78),at(x,h,z)],
            [s*.014,s*.013,s*.011,s*.009],leafs[3],7)
        leaf("Stem leaf",at(x*.50,h*.43,z*.55),(cos(a-.70),.52,sin(a-.70)),s*.17,s*.038,leafs[1])
        leaf("Stem leaf",at(x*.71,h*.65,z*.65),(cos(a+1.30),.50,sin(a+1.30)),s*.14,s*.032,leafs[2])
        cp=Vector(at(x,h,z))
        normal=Vector((.11*cos(a),.87,.52+.15*sin(a))).normalized()
        u=normal.cross(Vector((0,0,1))).normalized()
        v=normal.cross(u)
        petal_count=7
        factor=1.0 if j==0 else .80
        for k in range(petal_count):
            angle=k*2*pi/petal_count+j*.13
            outward=u*cos(angle)+v*sin(angle)
            tangent=normal.cross(outward)
            radius=s*.135*factor
            w=s*.048*factor
            pts=[cp+outward*.014*s,cp+outward*(radius*.47)+tangent*w,
                 cp+outward*(radius*.82)+tangent*(w*.65)+normal*.015*s,
                 cp+outward*radius+normal*.035*s,
                 cp+outward*(radius*.82)-tangent*(w*.65)+normal*.015*s,
                 cp+outward*(radius*.45)-tangent*w,
                 cp+outward*(radius*.56)+normal*.020*s]
            mesh("Folded petal",pts,[(i,(i+1)%6,6) for i in range(6)],
                blossoms[palette][(k+j)%3])
        uv("Pollen center",tuple(cp+normal*.026*s),(.046*s,.032*s,.046*s),pollen)
        uv("Flower heart",tuple(cp+normal*.043*s),(.021*s,.022*s,.021*s),center)

def slats(x,z,y,w,d,material_set,n=6,b=.008):
    spacing=d/n
    for i in range(n):
        box("Board",(x,y,z-d/2+spacing*(i+.5)),(w,.075,spacing-.014),material_set[i%len(material_set)],b)

def display_table(x,z):
    slats(x,z,.79,1.06,1.76,wood)
    slats(x,z,.285,1.0,1.62,wood[1:],5)
    for dx in (-.45,.45):
        for dz in (-.69,.69):
            box("Display stand leg",(x+dx,.415,z+dz),(.10,.83,.10),frame)
    for dx in (-.43,.43):
        box("Display apron",(x+dx,.71,z),(.082,.13,1.60),edge)

start("little-nursery")
# Open-front greenhouse with raised timber threshold and walkable aisle.
for i in range(14):
    for j in range(7):
        x=(j-3)*1.40+(i%2)*.11
        z=-1.9+i*.65
        box("Courtyard paver",(x,-.145,z),(1.378,.070,.625),brick[(i+3*j)%len(brick)],.014)
for x in (-5.02,5.02):
    for k in range(11):
        box("Brick garden edging",(x,-.01,-1.6+k*.83),(.23,.34,.80),brick[k%5],.035)
for z in (3.48,5.24,7.0):
    for x in (-3.87,3.87):
        box("Sage frame post",(x,1.36,z),(.16,2.72,.17),edge,.02)
        box("Brick post plinth",(x,.11,z),(.30,.26,.28),brick[2],.025)
    for x in (-3.87,3.87):
        rail("Rafter",(x,2.65,z),(0,3.94,z),(.15,.18),frame)
    rail("Crossbeam",(-3.87,2.69,z),(3.87,2.69,z),(.15,.19),edge)
for x in (-3.88,3.88):
    rail("Eave trim",(x,2.63,3.31),(x,2.63,7.18),(.17,.16),ivory)
    for j in range(6):
        z=3.69+j*.57
        box("Painted base cladding",(x,.41,z),(.09,.73,.55),frame,.012)
        box("Translucent side pane",(x,1.63,z),(.037,1.60,.535),darkglass,.003)
        box("Window mullion",(x,1.65,z+.284),(.07,1.69,.047),ivory,.007)
    rail("Window sill",(x,.82,3.5),(x,.82,7.0),(.11,.09),ivory)
for i in range(10):
    x=-3.47+i*.77
    box("Back panel",(x,.42,7.0),(.75,.82,.11),frame)
    box("Rear glazing",(x,1.63,7.0),(.74,1.59,.04),darkglass,.007)
    box("Rear window divider",(x+.38,1.63,7.0),(.055,1.65,.07),ivory,.008)
for side in (-1,1):
    for j in range(7):
        z=3.43+j*.56
        pts=[(.025*side,3.95,z-.274),(3.98*side,2.62,z-.274),(3.98*side,2.62,z+.274),(.025*side,3.95,z+.274)]
        mesh("Milk-glass roof panel",pts,[(0,1,2,3)],glass)
        rail("Roof seam",(0,3.963,z-.276),(4.02*side,2.632,z-.276),(.045,.042),ivory)
rail("Ridge cap",(0,3.98,3.11),(0,3.98,7.145),(.20,.14),frame)
box("Little Nursery nameboard",(0,2.89,3.37),(3.22,.46,.17),edge,.068)
box("Little Nursery nameboard insert",(0,2.89,3.274),(3.02,.33,.038),frame,.04)
for x in (-1.36,1.36):
    uv("Nameboard fastener",(x,2.9,3.251),(.040,.040,.013),brass)
for x in (-2.7,2.7):
    for z in (2.72,5.30):
        display_table(x,z)
        for k in range(4):
            t=0.93 if z<3.5 else .89
            px=x+(-.15 if k%2==0 else .20)
            pz=z-.57+k*.37
            planter((px,.83,pz),t)
            lathe("Soil in display pot",(px,.83,pz),[(.14*t,0),(.147*t,.146*t),(.153*t,0)],soil[0],18)
            plant((px,.83+.153*t,pz),t*(.78+.11*(k%3)),(k+(x>0))%3,3,k)
        for k in range(3):
            planter((x+.07,.325,z+(k-1)*.42),.77)
# Front statement planters and seedling trays frame the visitor approach.
for side in (-1,1):
    for k in range(2):
        x,z=side*(3.85-.28*k),-.72+1.31*k
        planter((x,-.10,z),2.18)
        lathe("Courtyard potting mix",(x,-.10,z),[(.30,0),(.33,.317),(.334,0)],soil[0],24)
        plant((x,.234,z),1.60,(k+int(side>0))%3,4,side)
        for a in range(4):
            ang=a*pi/2+k
            plant((x+cos(ang)*.22,.234,z+sin(ang)*.22),.73,(a+k)%3,2,ang)

start("potting-bench")
slats(0,0,.982,3.55,1.52,wood,6,.013)
for x in (-1.68,1.68):
    box("Breadboard end",(x,.968,0),(.18,.098,1.52),wood[3],.016)
for x in (-1.55,1.55):
    for z in (-.57,.57):
        box("Tapered timber leg",(x,.436,z),(.143,.872,.151),frame,.031)
        box("Bench foot",(x,.033,z),(.178,.066,.18),edge,.015)
for z in (-.60,.60):
    box("Painted apron",(0,.836,z),(3.25,.18,.115),frame,.035)
    box("Shaped apron lip",(0,.762,z),(3.31,.052,.131),edge,.012)
for x in (-1.53,1.53):
    box("End brace",(x,.43,0),(.112,.13,1.12),edge)
slats(0,0,.313,3.33,1.23,wood[1:],5)
for x in (-1.24,1.24):
    for z in (-.60,.60):
        uv("Blackened bolt",(x,.86,z+(.062 if z>0 else -.062)),(.031,.031,.02),brass)
for i in range(4): planter((-1.06+i*.23,.351,-.33),.65)
for j in range(6):
    x=.65+(j%2)*.3
    box("Folded compost sack",(x,.38+(j//2)*.052,-.28),(.27,.046,.40),[craft,wood[4]][j%2],.02)

start("terracotta-pot")
planter((0,0,0))

start("red-flower")
plant((0,0,0),.99,0,3,.50)

start("potting-mat")
box("Rubber mat",(0,.006,0),(.80,.029,.62),mat_surface,.032)
for x in (-.359,.359):
    box("Raised mat end",(x,.022,0),(.029,.019,.508),leafs[3],.008)
for z in (-.266,.266):
    box("Raised mat edge",(0,.022,z),(.72,.018,.025),leafs[3],.008)
for i in range(9):
    box("Mat rib",(0,.023,(i-4)*.049),(.65,.006,.012),frame,.003)

start("order-tray")
box("Cedar tray floor",(0,.025,0),(.76,.05,.58),wood[4],.023)
for x in (-.36,.36):
    box("Smooth tray cheeks",(x,.070,0),(.052,.09,.57),wood[3],.019)
for z in (-.265,.265):
    box("Tray shaped ends",(0,.072,z),(.70,.103,.053),wood[0],.021)
for i in range(4):
    box("Tray board seam",(0,.051,(i-1.5)*.109),(.655,.003,.008),wood[0],.002)

start("soil-bin")
box("Compost crate bottom",(0,.033,0),(.747,.066,.426),wood[3],.025)
for x in (-.35,.35):
    box("Crate side",(x,.102,0),(.053,.149,.424),frame,.018)
for z in (-.186,.186):
    box("Crate panel",(0,.092,z),(.702,.132,.055),frame,.018)
    box("Crate lip",(0,.151,z),(.745,.047,.056),edge,.015)
for i in range(26):
    p=(rng.uniform(-.29,.29),rng.uniform(.109,.132),rng.uniform(-.138,.138))
    uv("Loose compost",p,(rng.uniform(.06,.12),.026,rng.uniform(.045,.104)),soil[i%4],9,4)
box("Compost bed",(0,.103,0),(.635,.049,.31),soil[0],.012)
box("Compost label",(0,.092,.221),(.225,.078,.013),ivory,.012)
for i in range(3): uv("Compost label marking",((i-1)*.043,.09,.233),(.015,.012,.005),soil[i])

start("potting-scoop")
vs=[]
for layer in range(2):
    for j in range(5):
        u=j/4
        for k in range(11):
            a=k*2*pi/11
            r=u
            vs.append((-.105+.165*r*cos(a),-.035+.066*r*r-.019*layer,.110*r*sin(a)))
faces=[]
for layer in range(2):
    for j in range(4):
        for k in range(11):
            o=layer*55+j*11
            f=(o+k,o+(k+1)%11,o+11+(k+1)%11,o+11+k)
            faces.append(f if layer else tuple(reversed(f)))
for k in range(11): faces.append((44+k,99+k,99+(k+1)%11,44+(k+1)%11))
mesh("Deep concave steel scoop",vs,faces,metal,True)
tube("Scoop shank",[(.035,.02,0),(.105,.044,0),(.175,.053,0)],[.022,.025,.025],metal,12)
tube("Turned handle",[(.120,.052,0),(.158,.06,0),(.235,.066,0),(.300,.068,0),(.320,.068,0)],
     [.033,.042,.041,.037,.026],wood[4],14)
tube("Ferrule",[(.119,.055,0),(.157,.057,0)],[.034,.034],brass,13)
for i in range(7):
    uv("Scoop soil",(-.11+rng.uniform(-.088,.08),.007+rng.uniform(0,.023),rng.uniform(-.059,.059)),(.049,.025,.044),soil[i%4],9,5)

start("seed-packet")
box("Folded paper seed packet",(0,.004,0),(.269,.057,.285),craft,.018,-.16)
box("Crimped paper end",(0,.010,-.116),(.255,.045,.035),ivory,.006,-.16)
box("Packet color block",(0,.036,0),(.189,.006,.180),ink,.009,-.16)
for j in range(7):
    a=j*2*pi/7
    uv("Printed petal",(cos(a)*.029,.042,sin(a)*.029),(.019,.006,.019),blossoms[0][1],8,4)
uv("Printed heart",(0,.046,0),(.016,.004,.016),pollen,11,4)
for j in range(3):
    box("Packet lower ink rule",(0,.035,.076+j*.012),(.100-.013*j,.004,.004),edge,.002,-.16)

start("watering-can")
lathe("Pressed oval enamel body",(0,0,0),[(0,.0),(0,.136),(.015,.164),(.047,.184),(.189,.179),(.228,.160),
    (.247,.123),(.256,.071),(.241,.061),(.185,.086),(.033,.135),(.027,0)],teal,32,.83)
lathe("Raised filler collar",(0,0,0),[(.239,.058),(.253,.067),(.268,.071),(.271,.055),(.247,.053)],teal_light,26)
lathe("Watering can belly seam",(0,0,0),[(.045,.184),(.050,.189),(.059,.189),(.064,.183)],teal_light,28,.83)
tube("Swept tapering spout",[(.132,.093,0),(.202,.113,0),(.252,.168,0),(.299,.228,0),(.353,.263,0)],
    [.060,.054,.044,.036,.035],teal,13)
tube("Brass sprinkler head",[(.336,.253,0),(.364,.275,0),(.390,.288,0)], [.038,.057,.052],brass,16)
disk_center=Vector((.391,.290,0))
for j in range(10):
    a=j*2*pi/10
    pt=disk_center+Vector((-.40*cos(a),.81*cos(a),.91*sin(a)))*.040
    uv("Sprinkler perforation",tuple(pt),(.005,.004,.005),edge,8,4)
tube("Rounded enamel handle",[(-.139,.079,0),(-.238,.073,0),(-.284,.100,0),(-.298,.157,0),(-.280,.225,0),
    (-.233,.263,0),(-.156,.260,0),(-.097,.235,0)],[.024]*8,teal_light,11)
for p in [(-.146,.078,0),(-.103,.232,0)]: uv("Handle rivet",p,(.032,.031,.030),brass)

# Preserve separate editable parts in the Blender file. Consolidate by material
# for in-game exports to keep GPU draw counts low.
layers = list(bpy.context.view_layer.layer_collection.children)
for layer in layers: layer.exclude = layer.name != "little-nursery"
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "VIEW_3D":
            space = area.spaces.active
            space.shading.color_type = "MATERIAL"
            space.region_3d.view_location = co((0,1.25,2.7))
            space.region_3d.view_distance = 15.5
            eye = Vector(co((8.0,5.2,-8.0))) - Vector(co((0,1.25,2.7)))
            space.region_3d.view_rotation = eye.to_track_quat("Z","Y")
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE))
for layer in layers: layer.exclude = False
for asset, coll in assets.items():
    bpy.ops.object.select_all(action="DESELECT")
    groups={}
    for obj in list(coll.objects):
        groups.setdefault(obj.data.materials[0].name,[]).append(obj)
    result=[]
    for mat,objs in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for ob in objs: ob.select_set(True)
        bpy.context.view_layer.objects.active=objs[0]
        bpy.ops.object.convert(target="MESH")
        if len(objs)>1: bpy.ops.object.join()
        obj=bpy.context.view_layer.objects.active
        obj.name=asset+" - "+mat
        result.append(obj)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in result: obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(ROOT/(asset+".glb")),export_format="GLB",use_selection=True,
                             export_materials="EXPORT",export_yup=True,export_apply=True)
    triangles=sum(len(ob.data.loop_triangles) for ob in result if not ob.data.calc_loop_triangles())
    print("NURSERY_ART",asset,len(result),triangles)
