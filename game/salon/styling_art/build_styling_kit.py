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
for side in (-1,1):
    tube("Behind-ear wave",[(side*.260,.519,-.139),(side*.340,.365,-.139),(side*.351,.196,-.130),(side*.307,.055,-.158)],[.074,.073,.063,.021],shadow,12)
# Individually pivoting strokes, all at the head origin in the exported scene.
for i,(x,dx) in enumerate(((-.21,-.135),(0,-.023),(.20,.114))):
    path=[(x*.72,.571,.17),(x+.023,.600,.267),(x+dx*.38,.50,.334),(x+dx,.367+.03*i,.270)]
    lock=tube("Lock"+str(i),path,[.053,.083,.057,.009],hair,16,.62)
    sill=tube("Copper streak",[(x*.77,.59,.205),(x+.04,.617,.309),(x+dx*.32,.525,.382),(x+dx*.84,.435+.022*i,.328)],[.005,.010,.009,.002],highlight,7,.7)
    strand=join([lock,sill],"Lock"+str(i))
    bpy.context.scene.cursor.location=coords(path[0])
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
bpy.context.scene.cursor.location=(0,0,0)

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
