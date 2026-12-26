"""Rebuild the Dive Shop vitrine and four freestanding prizes with Blender 5.3."""
from pathlib import Path
import math as m
import bpy
from mathutils import Vector

HERE = Path(__file__).parent
bpy.ops.wm.read_factory_settings(use_empty=True)
navy, sea, teal = "254c72", "268caa", "46c3c9"
walnut, teak, maple = "692f21", "ad5730", "f39b55"
brass, gold, ivory = "c97929", "ffc855", "fff3c5"
rose, mint, amber = "ff5285", "1ad4b1", "ff842a"
groups = {}


def build(name, verts, faces, color, smooth=False, bevel=0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x, -z, y) for x, y, z in verts], [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if bevel:
        mod = obj.modifiers.new("Eased edges", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
    for face in mesh.polygons:
        face.use_smooth = smooth
    layer = mesh.color_attributes.new(name="Enamel", type="BYTE_COLOR", domain="CORNER")
    tint = tuple(int(color[i:i+2], 16)/255 for i in (0, 2, 4)) + (1,)
    for loop in layer.data:
        loop.color_srgb = tint
    mesh.color_attributes.active_color = layer
    groups.setdefault(name, []).append(obj)


def export(filename):
    for name, objects in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        obj = objects[0]
        bpy.context.view_layer.objects.active = obj
        if len(objects) > 1:
            bpy.ops.object.join()
        obj.name = name
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        mat.use_backface_culling = True
        attr = mat.node_tree.nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Enamel"
        shader = mat.node_tree.nodes.get("Principled BSDF")
        mat.node_tree.links.new(attr.outputs["Color"], shader.inputs["Base Color"])
        shader.inputs["Roughness"].default_value = .34
        obj.data.materials.append(mat)
    bpy.ops.export_scene.gltf(filepath=str(HERE/(filename+".glb")), export_format="GLB",
                              export_vertex_color="ACTIVE", export_animations=False)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    groups.clear()


def prism(points, z, depth, color, bevel=0, group="Enamel"):
    n = len(points)
    ring = list(range(n))
    if sum(points[j-1][0]*points[j][1]-points[j-1][1]*points[j][0] for j in ring) < 0:
        points = points[::-1]
    verts = [(x,y,d) for d in (z-depth/2, z+depth/2) for x,y in points]
    faces = [ring[::-1], [j+n for j in ring]]
    faces += [(j,(j+1)%n,(j+1)%n+n,j+n) for j in ring]
    build(group, verts, faces, color, bevel=bevel)


def box(x,y,z,w,h,d,color,bevel=.007):
    prism([(x-w/2,y-h/2),(x+w/2,y-h/2),(x+w/2,y+h/2),(x-w/2,y+h/2)],z,d,color,bevel)


def lathe(x,y,z,profile,color,group="Enamel",n=32):
    verts, faces = [], []
    for h,r in profile:
        verts += [(x+r*m.sin(i*m.tau/n),y+h,z+r*m.cos(i*m.tau/n)) for i in range(n)]
    for i in range(len(profile)-1):
        for j in range(n):
            a,b = i*n+j,i*n+(j+1)%n
            faces.append((a,b,b+n,a+n))
    faces += [list(reversed(range(n))),list(range(len(verts)-n,len(verts)))]
    build(group,verts,faces,color)


def gem(x,y,z,rx,ry,rz,color,tilt=0,n=18):
    verts, faces = [], []
    for j in range(11):
        a = (j/10-.5)*m.pi*.999
        for i in range(n):
            b = i*m.tau/n
            u,v = rx*m.sin(b)*m.cos(a),ry*m.sin(a)
            verts.append((x+u*m.cos(tilt)-v*m.sin(tilt),y+v*m.cos(tilt)+u*m.sin(tilt),z+rz*m.cos(b)*m.cos(a)))
            if j:
                p,q = (j-1)*n+i,(j-1)*n+(i+1)%n
                faces.append((p,q,q+n,p+n))
    build("Enamel",verts,faces,color,True)


def bead(x,y,z,r,c):
    gem(x,y,z,r,r,r,c,n=12)


def tube(points,r,color,n=8):
    verts, faces = [], []
    for i,point in enumerate(points):
        axis = (Vector(points[min(i+1,len(points)-1)])-Vector(points[max(0,i-1)])).normalized()
        side = axis.cross(Vector((0,0,1))).normalized()
        up = axis.cross(side)
        for j in range(n):
            a = m.tau*j/n
            verts.append(Vector(point)+r*(side*m.cos(a)+up*m.sin(a)))
            if i:
                p,q = (i-1)*n+j,(i-1)*n+(j+1)%n
                faces.append((p,q,q+n,p+n))
    faces += [list(reversed(range(n))),list(range(len(verts)-n,len(verts)))]
    build("Enamel",verts,faces,color,True)


def star(x,y,z,r,color):
    pts = [(x+m.sin(i*m.pi/5)*r*(.48 if i%2 else 1),y+m.cos(i*m.pi/5)*r*(.48 if i%2 else 1)) for i in range(10)]
    prism(pts,z,.014,color,.002)


# Recessed drawers, stepped trim, lit shelf, sea mural and inlaid header.
box(0,.306,0,3.32,.51,.71,walnut,.025)
for x in (-1.2,-.4,.4,1.2):
    box(x,.30,.352,.766,.345,.06,teak,.022)
    box(x,.30,.382,.695,.28,.026,maple)
    box(x,.30,.399,.669,.252,.021,teak)
    gem(x,.30,.422,.071,.071,.024,brass)
    gem(x,.30,.45,.05,.05,.036,gold)
for y,w,h,d,c in [(.064,3.41,.10,.78,teak),(.514,3.37,.047,.778,brass),
                  (.636,3.42,.208,.81,navy),(.752,3.49,.043,.84,gold),
                  (.79,3.46,.054,.82,teak),(1.66,3.43,.057,.80,gold),
                  (1.77,3.47,.18,.82,teak),(1.874,3.54,.055,.87,maple)]:
    box(0,y,0,w,h,d,c,.012)
box(0,1.234,-.348,3.40,.856,.083,navy)
box(0,.818,0,3.26,.024,.68,sea)
for x in (-1.2,-.4,.4,1.2):
    box(x,.631,.411,.771,.19,.03,brass)
    box(x,.631,.43,.748,.17,.02,navy)
    lathe(x,.827,0,[(0,.293),(.013,.303),(.024,.289)],navy)
    lathe(x,.852,0,[(0,.282),(.01,.282)],brass)
    lathe(x,.863,0,[(0,.27),(.009,.269)],navy)
    box(x,1.618,0,.49,.026,.27,ivory)
for side in (-1,1):
    x = side*1.647
    for z in (-.278,.329):
        box(x,1.22,z,.087,.89,.079,teak)
        box(x,1.22,z+.04,.033,.88,.016,gold)
        for y in (.856,1.58):
            box(x,y,z,.116,.084,.12,brass)
            bead(x,y,z+.064,.024,gold)
    box(side*1.192,1.77,.413,.725,.038,.024,brass)
    for i in range(3):
        star(side*(1.08+i*.168),1.77,.437,.066 if i==1 else .045,ivory)
box(0,1.774,.412,1.82,.246,.075,gold,.025)
box(0,1.774,.457,1.767,.205,.036,navy,.02)
for side in (-1,1):
    bead(.821*side,1.776,.474,.026,gold)
for j,c in enumerate(("255c80","266d89","24889a")):
    outline = [(-1.61,.81),(1.61,.81)]
    for i in range(55):
        x = 1.61-i*3.22/54
        outline.append((x,1.06-j*.079+.059*m.sin(6*x+j*2)+.034*m.cos(x*11)))
    prism(outline,-.286+j*.018,.015,c)
for x in (-1.57,-.8,0,.8,1.57):
    for j in range(4):
        y = .899+.108*j
        direction = -1 if (j%2==0 and x>-.99) or x>1 else 1
        tube([(x,.855,-.205),(x,y,-.205),(x+.055*direction,y+.06,-.205),
              (x+.055*direction,y+.112,-.205)],.014,teal)
        bead(x+.055*direction,y+.112,-.205,.014,teal)
    for j in range(3):
        r = .019+.006*j
        cx = x*.92+.056*m.sin(j*4)
        cy = 1.41+.072*j
        tube([(cx+r*m.cos(i*m.tau/16),cy+r*m.sin(i*m.tau/16),-.24) for i in range(17)],.005,"51bcca",6)
# Narrow highlights on the glazing. The glass material is translucent in Godot.
for side in (-1,1):
    for x,w in [(1.31,.057),(1.398,.018)]:
        p = [(x,1.62),(x+w,1.62),(x+.185+w,1.323),(x+.185,1.323)]
        prism([(side*a,b) for a,b in p],.361,.003,"d7ffff",group="Glints")
export("reef-vitrine")


def pedestal():
    lathe(0,0,0,[(0,.212),(.018,.24),(.042,.24),(.065,.205),(.092,.20),
                 (.105,.21),(.117,.21),(.14,.178)],"ffffff","Medal")
    lathe(0,0,0,[(.063,.208),(.09,.208)],navy)
    lathe(0,0,0,[(.14,.177),(.15,.154)],sea)
    lathe(0,0,0,[(.149,.127),(.175,.087),(.26,.039)],gold)


# Sunfin in orange enamel with cream and copper bands, paired eyes and fins.
pedestal()
prism([(-.1,.465),(-.35,.612),(-.324,.455),(-.35,.306)],0,.078,amber,.021)
prism([(-.078,.484),(-.166,.675),(.042,.642),(.147,.544)],0,.06,amber,.016)
prism([(-.15,.402),(-.10,.26),(.095,.348)],0,.055,amber,.01)
gem(.044,.455,0,.283,.196,.15,gold,n=32)
for x in (-.112,.055):
    for dx,r,c in [(0,.044,"d35327"),(.003,.022,ivory)]:
        pts = []
        for i in range(41):
            a = m.tau*i/40
            xx = x-.032*m.cos(a)+dx
            w = m.sqrt(1-((xx-.044)/.283)**2)
            lift = .032 if c==ivory else 0
            pts.append((xx,.455+(.196*w+lift)*m.cos(a),(.15*w+lift)*m.sin(a)))
        tube(pts,r,c)
for s in (-1,1):
    gem(-.055,.41,s*.152,.103,.046,.033,amber,.44)
    bead(.205,.494,s*.117,.053,ivory)
    bead(.214,.496,s*.137,.041,navy)
    bead(.228,.515,s*.172,.012,"ffffff")
    tube([(.257,.421,s*.092),(.278,.407,s*.075),(.309,.418,s*.043)],.007,walnut)
export("sunfin-medal")

# Nautilus with a raised gold-edged spiral on both sides.
pedestal()
gem(-.031,.437,0,.276,.262,.174,rose,n=32)
gem(.143,.30,0,.175,.114,.16,"ed3867",.24)
for s in (-1,1):
    gem(.152,.303,s*.119,.145,.082,.041,ivory,.24)
    gem(.157,.301,s*.136,.114,.061,.03,"9d245e",.24)
    pts = []
    for i in range(85):
        a = i*.15
        r = .019+i*.00274
        pts.append((-.032+r*m.sin(a),.444+r*m.cos(a),s*.174*m.sqrt(max(.01,1-(r/.261)**2))))
    tube(pts,.024,"cd2057")
    tube([(x,y,z+s*.011) for x,y,z in pts],.017,ivory)
    bead(-.031,.462,s*.194,.034,gold)
for i in range(11):
    a = .22+i*.252
    bead(-.031-.273*m.sin(a),.437+.26*m.cos(a),0,.024,"ffadad")
export("rose-spiral")

# Spire of twisting whorls with pearl beading along each lip.
pedestal()
for i in range(5):
    r = .215-i*.038
    y = .281+.128*i-.004*i*i
    x = -.064+.034*i
    gem(x,y,0,r,.116-i*.01,r*.75,mint,.21,n=26)
    pts = [(x+r*m.sin(a),y-.025+.18*r*m.sin(a),r*.75*m.cos(a)) for a in (j*m.tau/32 for j in range(33))]
    tube(pts,.021-i*.002,"087276")
    tube([(a,b+.022,c) for a,b,c in pts],.014-i*.001,ivory)
    for j in range(0,32,4):
        a,b,c = pts[j]
        bead(a,b+.04,c,.016-i*.001,gold)
gem(.088,.254,.083,.144,.091,.102,"0db399",.34)
gem(.111,.253,.151,.101,.051,.045,"135b6d",.36)
export("jade-spire")

# Scallop with fluted ribs, two hinge wings and a pearl.
pedestal()
for j in range(-4,5):
    angle = .224*j
    h = .518-.006*j*j
    sn,cs = m.sin(angle),m.cos(angle)
    x,y = h*sn,.189+h*cs
    prism([(0,.18),(x-.065*cs,y+.065*sn),(x+.065*cs,y-.065*sn)],0,.064,"e54b27",.006)
    gem(x*.56,.189+h*.56*cs,0,.074,h*.52,.075,amber if j%2 else "ffae33",-angle)
    for s in (-1,1):
        tube([(x*t,.189+h*t*cs,s*z) for t,z in ((.18,.053),(.53,.077),(.87,.065),(1,.037))],.012,ivory)
    bead(x,y,0,.039,gold)
for s in (-1,1):
    gem(.106*s,.222,0,.11,.052,.064,"df5438",s*.21)
    bead(0,.223,.086*s,.077,ivory)
    bead(.02,.246,.149*s,.02,"ffffff")
export("sunset-fan")
