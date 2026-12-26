"""Original humpback mesh. Run with Blender 5.3 from the project root."""
import bpy
import math as m
from pathlib import Path
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
vertices, faces, colors = [], [], []
back, flank, pale, white = "2c5384", "4c83ac", "b3d7e9", "fff9ec"
ink, spots = "122a49", "93c5dc"


def point(p):
    x,y,z = p
    vertices.append((x,-z,y))
    return len(vertices)-1


def join(a,b,tint):
    for i in range(len(a)):
        faces.append((a[i-1],a[i],b[i],b[i-1]))
        colors.append(tint(i-1) if callable(tint) else tint)


def oval(center,r,c,n=12):
    prev = None
    for j in range(9):
        a = m.pi*(j/8-.5)*.999
        ring = []
        for i in range(n):
            b = m.tau*i/n
            p = (r[0]*m.sin(b)*m.cos(a),r[1]*m.sin(a),r[2]*m.cos(b)*m.cos(a))
            ring.append(point(Vector(center)+Vector(p)))
        if prev:
            join(prev,ring,c)
        prev = ring


def ridge(points,r,c,n=7):
    prev = None
    for i,p in enumerate(points):
        axis = (Vector(points[min(i+1,len(points)-1)])-Vector(points[max(0,i-1)])).normalized()
        right = axis.orthogonal().normalized() if abs(axis.z)>.99 else axis.cross(Vector((0,0,1))).normalized()
        if i:
            right = axis.cross(last).normalized()
        last = right.cross(axis)
        ring = []
        for j in range(n):
            a = j*m.tau/n
            ring.append(point(Vector(p)+r*(right*m.cos(a)+last*m.sin(a))))
        if prev:
            join(prev,ring,c)
        prev = ring


# Longitudinal sections, from the tail stock to a broad, gently arched rostrum.
# z, centre height, half breadth, vertical radius
body = [
 (-6.52,.24,.025,.02),(-6.15,.22,.34,.16),(-5.6,.15,.31,.28),
 (-4.8,.08,.37,.45),(-4,0,.52,.62),(-3,-.07,.71,.88),
 (-2,-.09,.98,1.14),(-1,-.04,1.2,1.37),(0,0,1.46,1.59),
 (1,.02,1.61,1.69),(2,.02,1.69,1.66),(2.9,0,1.68,1.56),
 (3.7,-.04,1.59,1.43),(4.5,-.08,1.45,1.21),(5.25,-.08,1.29,.98),
 (5.92,-.03,1.06,.76),(6.46,.06,.75,.52),(6.79,.13,.43,.31),
 (6.92,.16,.12,.115),(6.94,.16,.015,.015)]


def skin(section,a,extra=0):
    z,y,w,h = section
    return (m.sin(a)*(w+extra),y+m.cos(a)*(h+extra),z)


prev = None
for k,section in enumerate(body):
    ring = [point(skin(section,j*m.tau/40)) for j in range(40)]
    if prev:
        def shade(i):
            level = m.cos((i+.5)*m.tau/40)
            if level>.45:
                return back
            if level>-.18 or k<6:
                return flank
            return pale if level>-.43 else white
        join(prev,ring,shade)
    prev = ring

# Pleats curve under the jaw. A chocolate-dark smile separates the pale lips.
for j in range(-7,8):
    pleat = [skin(section,m.pi+j*.135,.007) for section in body[8:18]]
    ridge(pleat,.019,"8eb6d2")
for side in [-1,1]:
    arc = [skin(row,side*(1.93-.066*i),.014) for i,row in enumerate(body[11:19])]
    ridge(arc,.049,ink)
    oval(arc[0],(.058,.059,.062),ink)
    # White eye ring, iris and catchlight.
    oval((1.605*side,-.22,3.34),(.144,.28,.31),ink,20)
    oval((1.67*side,-.21,3.35),(.125,.208,.235),white,18)
    oval((1.72*side,-.215,3.39),(.12,.17,.174),"124463",18)
    oval((1.818*side,-.215,3.41),(.047,.119,.117),"061e39")
    oval((1.851*side,-.153,3.463),(.038,.052,.051),white)
    for k,section in enumerate(body[4:16]):
        for j in range(1+k%3):
            a = side*(1.19+.095*m.sin(k*17+j)+.21*j)
            r = .038+.021*((k+j)%3)
            oval(skin(section,a,-.017),(r,r,1.36*r),spots,7)
    for i,section in enumerate(body[12:18]):
        for a in (.56,1.1):
            r = .074+.017*(i%3)
            oval(skin(section,side*a),(r,r,r*1.26),"6191b6")
    oval((side*.134,1.67,2.12),(.086,.039,.228),ink)

# Loft each flipper across its span. Rounded knuckles, white leading edges
# and swept, notched flukes give the silhouette its distinctive outline.
def wing(sections,side,fluke=False):
    prev = None
    for k,(x,y,z,width,thick) in enumerate(sections):
        ring = []
        for i in range(20):
            a = m.tau*i/20
            ring.append(point((x*side,y+thick*m.sin(a),z+width*m.cos(a))))
        if prev:
            def paint(i):
                a = (i+.5)*m.tau/20
                if k>=len(sections)-2 or m.cos(a)>.84:
                    return pale if fluke else white
                if m.sin(a)<0:
                    return white
                return back if fluke or k<3 else flank
            join(prev,ring,paint)
        prev = ring


for side in [-1,1]:
    wing([(1.15,-.32,1.88,.7,.16),(1.61,-.43,1.7,.77,.26),
          (2.12,-.72,1.36,.81,.22),(2.78,-.99,.79,.72,.17),
          (3.46,-1.17,.10,.57,.15),(4.16,-1.19,-.54,.42,.12),
          (4.67,-1.11,-1.11,.24,.083),(4.9,-1.04,-1.54,.016,.008)],side)
    for j in range(7):
        x = 2.14+.346*j
        oval((side*x,-.72-.49*m.sin(j*.249),2.14-.415*j),(.106,.07,.124),white)
    wing([(0,.23,-6.02,.41,.12),(.32,.216,-6.22,.697,.154),
          (.75,.21,-6.31,.687,.15),(1.32,.24,-6.53,.56,.13),
          (1.87,.32,-6.84,.405,.104),(2.28,.46,-7.17,.264,.08),
          (2.57,.59,-7.51,.018,.01)],side,True)

# Small dorsal hump with swept tip.
prev = None
for y,z,w,r in [(.65,-2.73,.18,1.05),(.92,-2.67,.19,.79),(1.14,-2.63,.11,.48),
                (1.39,-2.94,.072,.27),(1.54,-3.24,.015,.025)]:
    ring = [point((w*m.sin(j*m.pi/8),y,z+r*m.cos(j*m.pi/8))) for j in range(16)]
    if prev:
        join(prev,ring,back)
    prev = ring

mesh = bpy.data.meshes.new("Humpback")
mesh.from_pydata(vertices,[],faces)
mesh.update()
palette = mesh.color_attributes.new(name="Skin",type="BYTE_COLOR",domain="CORNER")
for face,hexcolor in zip(mesh.polygons,colors):
    rgba = tuple(int(hexcolor[j:j+2],16)/255 for j in (0,2,4))+(1,)
    for loop in face.loop_indices:
        palette.data[loop].color_srgb = rgba
    face.use_smooth = True
mesh.color_attributes.active_color = palette
whale = bpy.data.objects.new("Humpback",mesh)
bpy.context.collection.objects.link(whale)
bpy.context.view_layer.objects.active = whale
whale.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.normals_make_consistent(inside=False)
bpy.ops.object.mode_set(mode="OBJECT")
mat = bpy.data.materials.new("Ocean")
mat.use_nodes = True
attr = mat.node_tree.nodes.new("ShaderNodeVertexColor")
attr.layer_name = "Skin"
mat.node_tree.links.new(attr.outputs["Color"],mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])
mesh.materials.append(mat)
bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name("humpback.glb")),
                          export_format="GLB",export_vertex_color="ACTIVE",export_animations=False)
