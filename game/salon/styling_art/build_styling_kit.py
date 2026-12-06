"""Blender source for Willowbrook's salon customer, paddle brush, bows and styling cart."""
import argparse, math, os, sys
import bpy
from mathutils import Vector

arg=argparse.ArgumentParser()
arg.add_argument("--blend")
opt=arg.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
out=os.path.dirname(os.path.abspath(__file__))
pi=math.pi

def lin(x): return x/12.92 if x <= .04045 else ((x+.055)/1.055)**2.4
def mat(name, rgb, rough=.8, metal=0):
    m=bpy.data.materials.new(name); m.use_nodes=True
    c=tuple(lin(int(rgb[i:i+2],16)/255) for i in (0,2,4))+(1,)
    m.diffuse_color=c
    s=m.node_tree.nodes.get("Principled BSDF")
    s.inputs["Base Color"].default_value=c
    s.inputs["Roughness"].default_value=rough
    s.inputs["Metallic"].default_value=metal
    return m

skin=mat("Warm skin","bf7e59")
blush=mat("Soft blush","c66e62")
dark=mat("Espresso","352427")
hair=mat("Chestnut","633b32",.73)
shadow=mat("Chestnut deep","553128",.81)
highlight=mat("Copper grain","955543",.72)
lip=mat("Warm smile","783b3a")
ivory=mat("Cream","f6dfba")
jade=mat("Jade lacquer","69a69b",.49)
jade_deep=mat("Jade trim","3c746f")
brass=mat("Antique brass","bf9763",.4,.2)
plum=mat("Wisteria handle","784c85",.45)
rose=mat("Ribbon shell","dd6e8e",.52)
seam=mat("Ribbon fold","a24669",.64)
tip=mat("Brush pins","483a4c")
cape_mat=mat("Styling cape","82abb0",.9)
cape_seam=mat("Cape piping","ddece4",.85)

bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete(use_global=False)
assets={}
active=None
def group(name):
    global active
    active=bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(active)
    assets[name]=active
def keep(o,name,m):
    o.name=name
    if o.type=="MESH": o.data.materials.append(m)
    for c in list(o.users_collection): c.objects.unlink(o)
    active.objects.link(o)
    return o
def coords(v): return (v[0],-v[2],v[1])
def bead(name,center,radii,m,segments=16,rings=10):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments,ring_count=rings,location=coords(center))
    o=keep(bpy.context.object,name,m)
    o.scale=(radii[0],radii[2],radii[1])
    for p in o.data.polygons: p.use_smooth=True
    return o
def box(name,center,dims,m,bevel=.025):
    bpy.ops.mesh.primitive_cube_add(size=1,location=coords(center))
    o=keep(bpy.context.object,name,m)
    o.scale=(dims[0],dims[2],dims[1]); bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if bevel:
        f=o.modifiers.new("Soft corners","BEVEL"); f.width=bevel; f.segments=2
        f=o.modifiers.new("Face normals","WEIGHTED_NORMAL"); f.keep_sharp=True
    return o
def mesh(name,vs,faces,m):
    me=bpy.data.meshes.new(name); me.from_pydata([coords(v) for v in vs],[],faces); me.update()
    o=bpy.data.objects.new(name,me); active.objects.link(o); o.data.materials.append(m)
    for p in me.polygons: p.use_smooth=True
    return o
def tube(name,points,radii,m,n=10,scale_y=1.):
    vs=[]
    for i,(p,r) in enumerate(zip(points,radii)):
        axis=(Vector(points[min(i+1,len(points)-1)])-Vector(points[max(i-1,0)])).normalized()
        u=axis.cross(Vector((0,0,1)) if abs(axis.z)<.95 else Vector((0,1,0))).normalized(); v=axis.cross(u)
        for k in range(n): vs.append(tuple(Vector(p)+r*(math.cos(2*pi*k/n)*u+math.sin(2*pi*k/n)*v*scale_y)))
    faces=[]
    for i in range(len(points)-1):
        for k in range(n):
            a=i*n+k; b=i*n+(k+1)%n
            faces.append((a,b,b+n,a+n))
    faces.extend((tuple(reversed(range(n))),tuple((len(points)-1)*n+i for i in range(n))))
    return mesh(name,vs,faces,m)
def join(parts,name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]
    bpy.ops.object.join(); bpy.context.object.name=name
    return bpy.context.object

group("salon-customer")
bead("Rounded face",(0,.273,0),(.357,.361,.306),skin,24,15)
for side in (-1,1):
    bead("Ear",(side*.336,.235,.045),(.066,.094,.049),skin)
    bead("Rose cheek",(side*.218,.186,.239),(.064,.035,.012),blush)
    eye=bead("Dark oval eye",(side*.134,.307,.286),(.029,.045,.017),dark)
    eye.rotation_euler[2]=side*.15
    bead("Eye glint",(side*.134-.007,.321,.301),(.007,.01,.005),ivory)
    tube("Soft brow",[(side*.088,.382,.295),(side*.139,.398,.287),(side*.19,.382,.253)],[.009,.015,.009],shadow,6)
bead("Nose",(0,.249,.311),(.043,.036,.044),skin)
tube("Smile",[(-.073,.164,.274),(-.038,.144,.287),(0,.139,.296),(.038,.146,.285),(.073,.167,.274)],[.004,.011,.012,.011,.004],lip,8)
# Hair cap: front edge stops above eyebrows, then wraps low at the nape.
vertices=[(0,.666,0)]
segments=32; rows=11
for j in range(1,rows+1):
    for i in range(segments):
        a=2*pi*i/segments
        front=max(0.,math.sin(a))
        th=(2.55-1.42*front)*(j/rows)
        vertices.append((.390*math.sin(th)*math.cos(a),.284+.396*math.cos(th),.358*math.sin(th)*math.sin(a)-.024))
faces=[]
for i in range(segments): faces.append((0,1+i,1+(i+1)%segments))
for j in range(rows-1):
    for i in range(segments):
        a=1+j*segments+i; b=1+j*segments+(i+1)%segments
        faces.append((b,a,a+segments,b+segments))
shell=mesh("Swept scalp",vertices,faces,hair)
shell.modifiers.new("Hairline thickness","SOLIDIFY").thickness=.019
# Layered hair bundles use matching loft topology so Godot can blend real
# Blender-authored shapes, not rotate blocks in front of the face.
def cat(v0,v1,v2,v3,t):
    return .5*((2*v1)+(-v0+v2)*t+(2*v0-5*v1+4*v2-v3)*t*t+(-v0+3*v1-3*v2+v3)*t*t*t)
def curve_rows(points,widths,sub=5):
    ps=[Vector(p) for p in points]
    rows=[]
    for i in range(len(ps)-1):
        a,b,c,d=ps[max(i-1,0)],ps[i],ps[i+1],ps[min(i+2,len(ps)-1)]
        for j in range(sub):
            t=j/sub
            rows.append((cat(a,b,c,d,t),max(.003,(1-t)*widths[i]+t*widths[i+1])))
    rows.append((ps[-1],widths[-1]))
    return rows

def bundle(points,widths,lane,depth,kind):
    rows=curve_rows(points,widths)
    n=12; vs=[]
    for j,(p,w) in enumerate(rows):
        t=j/(len(rows)-1)
        axis=(rows[min(j+1,len(rows)-1)][0]-rows[max(j-1,0)][0]).normalized()
        u=axis.cross(Vector((0,0,1))).normalized()
        v=axis.cross(u).normalized()
        if v.z<0: v=-v
        mid=p.copy()
        if kind:
            mid+=u*(lane*w*.57)+v*(depth+.019*math.sin(t*pi))
            rad=w*(.103 if kind==1 else .072)
            height=rad*.27
        else:
            mid+=u*(lane*w*.54)+v*(depth+.013*math.sin(t*pi))
            rad=w*.63
            height=max(.006,w*.48)
        for i in range(n):
            a=2*pi*i/n
            vs.append(tuple(mid+u*math.cos(a)*rad+v*math.sin(a)*height))
    faces=[]
    for j in range(len(rows)-1):
        for i in range(n):
            a=j*n+i; b=j*n+(i+1)%n
            faces.append((a,a+n,b+n,b))
    faces += [tuple(range(n)), tuple(reversed(range(len(vs)-n,len(vs))))]
    return vs,faces

cinnamon=mat("Warm chestnut sheen","805042",.70)
def sculpt_hair(name,loose,width,gather=None,gather_width=None,straight=None,cut=None):
    vertices=[]; target=[]; even=[]; shortened=[]; faces=[]; slots=[]
    specs=[(-.63,-.020,0,shadow),(-.14,-.057,0,hair),(.50,-.033,0,hair),
           (-.34,-.096,1,cinnamon),(.28,-.096,1,cinnamon),(.65,-.079,2,highlight)]
    materials=[shadow,hair,cinnamon,highlight]
    for lane,depth,kind,col in specs:
        v,f=bundle(loose,width,lane,depth,kind)
        faces.extend(tuple(i+len(vertices) for i in face) for face in f)
        vertices.extend(v)
        slots.extend([materials.index(col)]*len(f))
        if gather:
            gv,_=bundle(gather,gather_width,lane,depth,kind)
            target.extend(gv)
        if straight and cut:
            sv,_=bundle(straight,width,lane,depth,kind)
            cv,_=bundle(cut,[*width[:-1],width[-2]*.66],lane,depth,kind)
            even.extend(sv)
            shortened.extend(tuple(Vector(a)+Vector(c)-Vector(b)) for a,b,c in zip(v,sv,cv))
    obj=mesh(name,vertices,faces,materials[0])
    for m in materials[1:]: obj.data.materials.append(m)
    for poly,l in zip(obj.data.polygons,slots): poly.material_index=l
    if target:
        obj.shape_key_add(name="Basis")
        key=obj.shape_key_add(name="Gather")
        for v,p in zip(key.data,target): v.co=coords(p)
        for label,shape in (("Straighten",even),("Trim",shortened)):
            if shape:
                key=obj.shape_key_add(name=label)
                for v,p in zip(key.data,shape): v.co=coords(p)
    return obj

# Fine cheek-framing locks, kept in silhouette when seen in profile.
for side in (-1,1):
    tube("Sideburns",[(side*.265,.496,.075),(side*.348,.392,.071),(side*.355,.264,.041),(side*.329,.209,.040)],[.059,.047,.029,.008],shadow,12)

for i,side in enumerate((-1,0,1)):
    x=side*.231
    loose=[(x*.75,.553,-.216),(x*1.14,.407,-.303),
           (x*1.28+.019,.155,-.48),(x*1.34-.027,-.127,-.66),
           (x*1.16+.027,-.401,-.680),(x*.89+.046,-.594+abs(side)*.060,-.645)]
    gathered=[loose[0],(x*1.09,.431,-.297),
              (x*.95,.343,-.324),(x*.66,.273,-.360),
              (x*.44,.218,-.396),(x*.30,.175,-.467)]
    straight=[loose[0],(x*1.08,.411,-.313),(x*1.21,.155,-.495),
              (x*1.23,-.127,-.662),(x*1.10,-.411,-.678),(x*1.02,-.603,-.635)]
    cut=[*straight[:3],(x*1.22,-.116,-.657),
         (x*1.12,-.314,-.679),(x*1.06,-.414,-.677)]
    sculpt_hair("Lock"+str(i),loose,[.063,.116,.150,.150,.119,.025],
                gathered,[.066,.100,.097,.075,.055,.044],straight,cut)

tie=(0,.172,-.485)
pony_path=[tie,(.014,.128,-.583),(.054,-.018,-.612),(.088,-.234,-.632),
           (.055,-.432,-.637),(-.029,-.558,-.611)]
pony=sculpt_hair("Ponytail",pony_path,[.081,.116,.145,.132,.097,.016])
bpy.ops.object.select_all(action="DESELECT"); pony.select_set(True); bpy.context.view_layer.objects.active=pony
bpy.context.scene.cursor.location=coords(tie)
bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
bpy.context.scene.cursor.location=(0,0,0)
tube("HairTie",[(0,.183,-.443),(0,.158,-.514)],[.093,.099],ivory,16,.88)

group("salon-chair")
chair_pad=mat("Dusty rose upholstery","cf8a9e",.85)
chair_trim=mat("Mauve upholstery seam","a76b86",.83)
chair_steel=mat("Chair steel","8f888a",.4,.24)
tube("Chair pedestal",[(0,.09,0),(0,.58,0)],[.103,.071],chair_steel,16)
tube("Foot",[(0,.028,0),(0,.089,0)],[.52,.45],chair_steel,24)
box("Seat base",(0,.548,0),(1.09,.078,.94),chair_trim,.06)
box("Seat cushion",(0,.655,0),(1.11,.22,.95),chair_pad,.095)
box("Low curved back",(0,.884,.224),(1.06,.43,.116),chair_pad,.073)
box("Back welt",(0,1.076,.284),(.88,.033,.018),chair_trim,.012)
for side in (-1,1):
    tube("Arm brace",[(side*.481,.62,.20),(side*.56,.96,.13)],[.035,.032],chair_steel,12)
    box("Arm rest",(side*.568,.985,.072),(.19,.11,.56),chair_pad,.052)

group("salon-brush")
bead("Paddle shell",(0,.041,-.112),(.102,.041,.148),plum,24)
bead("Cushion",(0,.019,-.112),(.083,.027,.128),tip,20)
tube("Rounded grip",[(0,.026,-.024),(0,.028,.062),(0,.028,.18),(0,.023,.206)],[.050,.033,.033,.016],plum,12)
tube("Grip inlay",[(0,.059,.071),(0,.057,.153),(0,.049,.181)],[.007,.010,.005],brass,8)
pins=[]
for j in range(7):
    for i in range(5):
        x=(i-2)*.028; z=(j-3)*.032-.121
        if (x/.078)**2+((z+.121)/.115)**2>1: continue
        pins.append(tube("Soft pin",[(x,.007,z),(x,-.041,z-.005)],[.005,.0037],ivory,6))
join(pins,"Brush bristles")

group("salon-scissors")
steel=mat("Brushed scissor steel","c9d4d5",.34,.32)
scissor_grip=mat("Plum scissors grip","775085",.59)
for side,name in ((1,"BladeTop"),(-1,"BladeBottom")):
    grip_points=[(-.048,.022*side,0),(-.094,.059*side,0),(-.139,.070*side,0),
                 (-.170,.048*side,0),(-.162,.014*side,0),(-.121,.002*side,0),
                 (-.080,.016*side,0),(-.048,.022*side,0)]
    grip=tube("Finger loop",grip_points,[.013,.016,.016,.016,.015,.014,.014,.013],scissor_grip,10)
    arm=tube("Scissor shank",[(-.075,.031*side,0),(-.04,.014*side,0),(0,0,0)],
             [.018,.016,.018],steel,9,.65)
    blade=tube("Rounded scissors blade",[(0,0,0),(.076,.012*side,0),(.143,.028*side,0),
                                               (.181,.034*side,0)],
               [.021,.016,.011,.004],steel,8,.53)
    pivot=join([grip,arm,blade],name)
    bpy.context.scene.cursor.location=(0,0,0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
bead("Brass pivot",(0,0,.012),(.023,.023,.009),brass,18)

group("salon-ribbon")
# A pinched satin bow with shaped lobes, knot and two split tails.
for s in (-1,1):
    tube("Satin loop",[(0,0,0),(s*.06,.023,.013),(s*.139,.046,.012),(s*.182,.033,-.005),(s*.174,-.026,-.015),(s*.116,-.043,.003),(s*.028,-.009,.014)],
         [.027,.034,.039,.033,.031,.032,.020],rose,12,.70)
    tube("Fold line",[(s*.026,0,.035),(s*.083,.017,.047),(s*.137,.025,.035)],[.004,.008,.002],seam,7,.75)
    tail=[(s*.018,-.008,-.013),(s*.073,-.045,-.012),(s*.108,-.134,-.024),(s*.067,-.114,-.027),(s*.039,-.140,-.025),(s*.010,-.049,-.004)]
    mesh("Swallowtail",tail,[(0,1,5),(1,3,5),(1,2,3),(3,4,5)],rose)
bead("Knot",(0,.001,.028),(.044,.046,.031),rose,16)
bead("Knot sheen",(-.007,.016,.055),(.020,.009,.003),ivory,12)

group("salon-cart")
box("Top tray",(0,1.175,0),(.95,.09,.64),jade,.04)
for side in (-1,1):
    box("Tray lip",(side*.46,1.229,0),(.042,.10,.64),jade_deep,.015)
    box("Tray lip",(0,1.216,side*.30),(.94,.052,.036),jade_deep,.015)
    for z in (-.231,.231):
        tube("Tapered leg",[(side*.365,.072,z),(side*.402,1.136,z)],[.044,.031],brass,9)
        bead("Rubber foot",(side*.365,.061,z),(.056,.060,.053),tip)
box("Lower shelf",(0,.39,0),(.86,.07,.57),jade_deep,.032)
for i in range(3):
    box("Folded towel",(-.139,.440+i*.047,-.023),(.40,.053,.35),ivory,.026)

group("salon-cape")
# Pegged under the head; curved rows clear the chest and drape over the knees.
rows=[(-.074,.25,.258,.174),(-.20,.405,.484,.159),(-.35,.454,.681,.115),(-.52,.446,.729,.090),(-.67,.379,.716,.082)]
v=[]
for k,(y,w,z,curve) in enumerate(rows):
    for i in range(9):
        t=(i-4)/4
        v.append((w*t,y+(.023 if k in (0,4) else .013)*abs(t),z-curve*t*t))
quads=[]
for j in range(len(rows)-1):
    for i in range(8):
        a=j*9+i
        quads.append((a,a+9,a+10,a+1))
mesh("Cape drape",v,quads,cape_mat)
rim=[v[j*9] for j in range(len(rows))]+v[-8:]+[v[j*9+8] for j in range(len(rows)-2,-1,-1)]
tube("Cape edge",rim,[.009]*len(rim),cape_seam,8)
tube("Cape collar",v[:9],[.014]*9,cape_seam,8)

for name,collection in assets.items():
    bpy.ops.object.select_all(action="DESELECT")
    for ob in collection.objects: ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out,name+".glb"),export_format="GLB",use_selection=True,export_cameras=False,export_lights=False)
if opt.blend:
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(opt.blend))
