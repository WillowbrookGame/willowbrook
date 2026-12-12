"""Original Little Nursery pond. Blender background entry point."""
import bpy, json, math, random, sys
from pathlib import Path
from mathutils import Vector
from math import sin, cos, pi

ROOT=Path(__file__).resolve().parent
data=json.loads((ROOT/"pond-shape.json").read_text())
outline=data["edge"]
water_y=data["waterY"]
rng=random.Random(34)
bpy.ops.wm.read_factory_settings(use_empty=True)
parts=bpy.data.collections.new("Pond shore and planting")
bpy.context.scene.collection.children.link(parts)

def coord(p): return (p[0],-p[2],p[1])

def mat(name,hex,rough=.83):
    vals=[int(hex[i:i+2],16)/255 for i in (0,2,4)]
    rgb=[v/12.92 if v<.04045 else ((v+.055)/1.055)**2.4 for v in vals]
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*rgb,1)
    m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value=(*rgb,1)
    p.inputs["Roughness"].default_value=rough
    return m

bank=[mat(f"Shore pebble {i}",hx) for i,hx in enumerate(("958478","87796D","B0A094","9D8D81","7B746C"))]
sand=[mat(f"Bank {i}",hx) for i,hx in enumerate(("8F876C","9F9370","B4A381"))]
greens=[mat(f"Foliage {i}",hx) for i,hx in enumerate(("3D774F","589056","789B53","91B35A","345C4D"))]
petals=[mat(f"Water lily petal {i}",hx) for i,hx in enumerate(("F4DCE4","FFC1CB","DE8FBE"))]
yellow=mat("Pollen","FFD166")
cattail=mat("Cattail seed head","8E5B3C")
stem=mat("Reed stem","68854D")
iris=mat("Water iris","9287DA")
water=mat("Pond water","2E8A86",.28)

def mesh(name,vs,faces,m,smooth=False):
    data=bpy.data.meshes.new(name)
    data.from_pydata([coord(p) for p in vs],[],faces)
    data.update()
    o=bpy.data.objects.new(name,data)
    parts.objects.link(o)
    data.materials.append(m)
    if smooth:
        for p in data.polygons:p.use_smooth=True
    return o

def earth_points(scale,y):
    return [(x*scale,y,z*scale) for x,z in outline]

# Shelves of shallow natural stone wrap around a visibly irregular shoreline.
for a,b,y1,y2,mats in ((1.105,1.056,.012,.062,sand),(1.056,.990,.062,.102,bank),(.990,.933,.102,.039,bank)):
    outer=earth_points(a,y1)
    inner=earth_points(b,y2)
    for i,p in enumerate(outer):
        j=(i+1)%len(outer)
        mesh("Faceted shoreline",[p,outer[j],inner[j],inner[i]],[(3,2,1,0)],rng.choice(mats))
pts=earth_points(.980,water_y)
water_mesh=mesh("PondWaterSurface",[(0,water_y,0)]+pts,
    [(0,(i+1)%len(pts)+1,i+1) for i in range(len(pts))],water)

def stone(x,z,sx,sy,sz,i):
    height=.038
    theta=rng.uniform(-pi,pi)
    verts=[]
    for ring,ry in ((1.0,height),(.87,height+sy*.55),(.53,height+sy)):
        for k in range(7):
            a=k*2*pi/7
            u=cos(a)*sx*ring*rng.uniform(.84,1.16)
            v=sin(a)*sz*ring*rng.uniform(.84,1.16)
            verts.append((x+u*cos(theta)-v*sin(theta),ry+rng.uniform(-.02,.02),z+u*sin(theta)+v*cos(theta)))
    faces=[]
    for ring in range(2):
        for k in range(7):
            j=(k+1)%7;a=ring*7
            faces.extend([(a+k,a+k+7,a+j+7),(a+k,a+j+7,a+j)])
    faces.append(tuple(range(20,13,-1)))
    mesh("Rounded slate",verts,faces,bank[i%len(bank)])

for j,(x,z) in enumerate(outline):
    for k in range(2):
        s=rng.uniform(.955,1.047)
        size=(.22 if k else .30)+rng.random()*.09
        stone(x*s+rng.uniform(-.10,.10),z*s+rng.uniform(-.10,.10),size,
              rng.uniform(.09,.28 if j%4==0 else .19),size*rng.uniform(.55,.90),j+k)

def blade(base,yaw,h,w,lean,m):
    bx,by,bz=base
    c,s=cos(yaw),sin(yaw)
    pts=[]
    for t,width in ((0,.7),(.25,1),(.65,.65),(1,.035)):
        cx,cz=bx+c*lean*t*t,bz+s*lean*t*t
        pts.extend([(cx+s*w*width,by+h*t,cz-c*w*width),(cx-s*w*width,by+h*t,cz+c*w*width)])
    return mesh("Reed blade",pts,[(i,i+1,i+3,i+2) for i in (0,2,4)],m)

def uv(p,r,m,seg=10,rings=5):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg,ring_count=rings,radius=1,location=coord(p))
    o=bpy.context.object
    o.name=m.name
    o.scale=(r[0],r[2],r[1])
    for collection in list(o.users_collection): collection.objects.unlink(o)
    parts.objects.link(o)
    o.data.materials.append(m)
    for face in o.data.polygons:face.use_smooth=True

def rod(p,q,r,m):
    a=Vector(coord(p)); b=Vector(coord(q))
    bpy.ops.mesh.primitive_cylinder_add(vertices=7,radius=r,depth=(b-a).length,location=(a+b)*.5)
    o=bpy.context.object
    o.name=m.name
    o.rotation_euler=(b-a).to_track_quat("Z","Y").to_euler()
    for c in list(o.users_collection):c.objects.unlink(o)
    parts.objects.link(o)
    o.data.materials.append(m)

for batch,idx in enumerate((1,5,9,13,18,22,28,34)):
    x,z=outline[idx]
    for i in range(12):
        p=(x*rng.uniform(.95,1.039)+rng.uniform(-.27,.27),.04,z*rng.uniform(.94,1.04)+rng.uniform(-.22,.22))
        h=rng.uniform(.30,.65)
        blade(p,rng.uniform(0,2*pi),h,rng.uniform(.022,.044),rng.uniform(.08,.31),greens[i%len(greens)])
    for k in range(3):
        px,pz=x*.983+rng.uniform(-.21,.21),z*.983+rng.uniform(-.15,.15)
        h=rng.uniform(.46,.84)
        dx,dz=rng.uniform(-.15,.15),rng.uniform(-.15,.15)
        rod((px,.04,pz),(px+dx,h,pz+dz),.011,stem)
        if batch%3!=0: uv((px+dx,h,pz+dz),(.036,.100,.035),cattail)
        else:
            for j in range(4):
                a=j*pi/2+.4
                uv((px+dx+cos(a)*.062,h+.03,pz+dz+sin(a)*.062),(.058,.033,.058),iris)
            uv((px+dx,h+.062,pz+dz),(.027,.024,.027),yellow)

def lily(x,z,r,angle,flower):
    y=water_y+.025
    vs=[(x,y-.002,z)]
    for j in range(17):
        a=angle+.34+(2*pi-.68)*j/16
        rr=r*(.95+.06*cos(j*.82))
        vs.append((x+cos(a)*rr,y+.010*sin(j*.6),z+sin(a)*rr))
    mesh("Notched floating lily pad",vs,[(0,i+1,i) for i in range(1,17)],greens[rng.choice([0,1,4])])
    for j in range(2,16,3):
        px,_,pz=vs[j]
        mesh("Lily vein",[(x,y+.004,z),(x+(px-x)*.83,y+.009,z+(pz-z)*.83),(x+.008,y+.004,z+.008)],[(0,2,1)],greens[2])
    if not flower:return
    fx,fz=x+.065*cos(angle+pi),z+.065*sin(angle+pi)
    for ring in range(2):
        n=7 if ring==0 else 5
        reach=.18 if ring==0 else .128
        for k in range(n):
            a=k*2*pi/n+ring*.43
            v=Vector((cos(a),0,sin(a)))
            side=Vector((sin(a),0,-cos(a)))
            base=Vector((fx,y+.044+ring*.024,fz))
            pts=[base,base+v*(reach*.53)+side*.056,
                 base+v*reach+Vector((0,.058+ring*.032,0)),
                 base+v*(reach*.53)-side*.056,base+v*(reach*.55)+Vector((0,.022,0))]
            mesh("Lily bloom petal",pts,[(0,1,4),(1,2,4),(2,3,4),(3,0,4)],petals[(ring+k)%3])
    uv((fx,y+.105,fz),(.050,.035,.050),yellow)

for group,(x,z) in enumerate(((-2.56,.69),(-.84,-1.81),(.87,1.49),(2.30,-.67),(2.73,.71),(-1.55,1.77))):
    for i in range(3):
        a=i*2.399+group
        dx,dz=cos(a)*(.40 if i else 0),sin(a)*(.38 if i else 0)
        lily(x+dx,z+dz,rng.uniform(.25,.38),a,i==0 and group not in (2,4))
# Save editable meshes before combining batches.
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=="VIEW_3D":
            space=area.spaces.active
            space.shading.color_type="MATERIAL"
            space.region_3d.view_location=coord((0,0,0))
            space.region_3d.view_distance=15
            space.region_3d.view_rotation=Vector(coord((6.0,7,-10))).to_track_quat("Z","Y")
bpy.context.preferences.filepaths.save_version=0
source=Path(sys.argv[sys.argv.index("--")+1]) if "--" in sys.argv else ROOT/"willow-pond.blend"
bpy.ops.wm.save_as_mainfile(filepath=str(source))
batches={}
for o in parts.objects:
    if o!=water_mesh:batches.setdefault(o.data.materials[0].name,[]).append(o)
out=[water_mesh]
for name,objs in batches.items():
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    if len(objs)>1:bpy.ops.object.join()
    joined=bpy.context.object
    joined.name="Bank - "+name
    out.append(joined)
bpy.ops.object.select_all(action="DESELECT")
for o in out:o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(ROOT/"willow-pond.glb"),export_format="GLB",use_selection=True,export_yup=True)
print("POND_ASSET",len(out),sum(len(o.data.polygons) for o in out))
