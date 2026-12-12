"""Build original Sunny Cafe interior meshes: blender -b -P build_cafe_interior.py."""
import math
import random
from pathlib import Path
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(17)
output = Path(__file__).with_name("cafe-interior.glb")

def linear(byte):
    c = byte / 255
    return c / 12.92 if c < .04045 else ((c + .055) / 1.055) ** 2.4

class Batch:
    def __init__(self):
        self.vertices, self.faces, self.colors = [], [], []

    def add(self, vertices, faces, color):
        offset = len(self.vertices)
        self.vertices.extend((x, -z, y) for x, y, z in vertices)
        self.faces.extend(tuple(i + offset for i in f) for f in faces)
        color = tuple(linear(int(color[i:i+2], 16)) for i in (0, 2, 4)) + (1,)
        self.colors.extend([color] * len(faces))

    def box(self, x, y, z, w, h, d, color, yaw=0):
        c, s = math.cos(yaw), math.sin(yaw)
        corners = [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]
        self.add([(x+c*i*w/2+s*k*d/2, y+j*h/2, z-s*i*w/2+c*k*d/2) for i,j,k in corners],
                 [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],color)

    def lathe(self, x, z, profile, color, sides=14):
        verts = [(x+r*math.cos(a*math.tau/sides),y,z+r*math.sin(a*math.tau/sides)) for y,r in profile for a in range(sides)]
        faces = [tuple(range(sides)), tuple(reversed(range(len(verts)-sides,len(verts))))]
        faces += [(k*sides+j,(k+1)*sides+j,(k+1)*sides+(j+1)%sides,k*sides+(j+1)%sides)
                  for k in range(len(profile)-1) for j in range(sides)]
        self.add(verts, faces, color)

    def finish(self, name):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.vertices, [], self.faces)
        me.update()
        attribute = me.color_attributes.new(name="Café Palette",type="BYTE_COLOR",domain="CORNER")
        for polygon, rgba in zip(me.polygons, self.colors):
            for i in polygon.loop_indices:
                attribute.data[i].color = rgba
        me.color_attributes.active_color = attribute
        me.materials.append(palette)
        obj = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(obj)
        me.calc_loop_triangles()
        print(f"{name}: {len(me.loop_triangles)} triangles")

palette = bpy.data.materials.new("Sunny Café baked color")
palette.use_nodes = True
nodes = palette.node_tree.nodes
vc = nodes.new("ShaderNodeVertexColor")
vc.layer_name = "Café Palette"
palette.node_tree.links.new(vc.outputs["Color"],nodes.get("Principled BSDF").inputs["Base Color"])
nodes.get("Principled BSDF").inputs["Roughness"].default_value = .88

ink="294642"; teal="42766c"; lighter_teal="58877b"; cream="f5dfb3"; chalk="fff0ce"
oak="b67d49"; oak_dark="865a38"; edge="d59b62"; brass="cfa360"; rose="9b5548"; red="ad6252"
floor = Batch()
# The ceramic floor is purely visual and the original solid floor is retained.
for iz in range(20):
    for ix in range(25):
        x=(ix-12)*.714
        z=(iz-9.5)*.702
        if z < -3.43 and x < .0:
            light = ["ead9ba","ddceb0","e6d6b6"]
            dark = ["4a746e","577e73","527970"]
        else:
            light = ["efdfc3","ebd9b7","eddcbe"]
            dark = ["d4ac86","dbb48d","d7ae86"]
        x0,x1=max(-8.99,x-.355),min(8.99,x+.355)
        zx0,zx1=max(-6.99,z-.349),min(6.99,z+.349)
        floor.add([(x0,.009,zx0),(x0,.009,zx1),(x1,.009,zx1),(x1,.009,zx0)],
                  [(0,1,2,3)],rng.choice(light if (ix+iz)%2==0 else dark))
floor.finish("CeramicFloor")

shell=Batch()
# Low paneling around the dining room. Back kitchen tiles stay outside the work/camera envelope.
for x,z,w,yaw in [(0,-6.975,18,0),(-8.972,0,14,math.pi/2),(8.972,0,14,math.pi/2),
                  (-5.25,6.976,7.47,0),(5.25,6.976,7.47,0)]:
    shell.box(x,.55,z,w,1.09,.038,teal,yaw)
    for i in range(int(w/.42)):
        off=-w/2+.19+i*.42
        shell.box(x+off*math.cos(yaw),.59,z-off*math.sin(yaw),.028,1.02,.056,lighter_teal,yaw)
    for y,h,c in [(0.095,.16,ink),(1.105,.096,oak),(3.84,.11,edge)]:
        shell.box(x,y,z,w,h,.084,c,yaw)
# Straight, readable tiled backsplash behind all three stations.
for j in range(7):
    for i in range(29):
        x=-7.85+i*.211+(.106 if j%2 else 0)
        shell.box(x,1.135+j*.156,-6.943,.201,.146,.029,
                  rng.choice(["eee6cc","e1d9bc","ebdfc3","d6ddcc"]))
shell.box(-4.79,2.25,-6.93,6.27,.062,.095,oak)

# Front door, lintel and fitted doormat. The door glass is an opaque baked tint.
shell.box(0,1.609,7.028,3.02,3.218,.20,ink)
for side in (-1,1):
    x=side*.69
    shell.box(x,1.38,6.908,1.31,2.72,.085,teal)
    shell.box(x,.60,6.848,1.09,.76,.052,lighter_teal)
    shell.box(x,1.83,6.852,1.09,1.23,.056,"9ebaba")
    shell.box(x-.20,2.13,6.819,.23,.52,.017,"bcd3c9")
    shell.box(x,1.83,6.813,.049,1.23,.058,cream)
    shell.box(x,1.83,6.812,1.10,.048,.054,cream)
    shell.box(x-side*.456,1.27,6.818,.075,.19,.055,brass)
    shell.box(x-side*.464,1.29,6.773,.17,.052,.063,brass)
    shell.box(side*1.45,1.605,6.90,.18,3.21,.18,oak)
shell.box(0,2.885,6.871,2.72,.25,.11,"7faba3")
shell.box(0,3.08,6.86,2.94,.132,.159,oak)
shell.box(0,.021,6.226,2.65,.025,1.09,ink)
shell.box(0,.037,6.226,2.53,.011,.995,brass)
shell.box(0,.045,6.226,2.36,.008,.86,teal)
for x in [-1.04,-.91,.91,1.04]:
    shell.box(x,.051,6.226,.036,.006,.61,lighter_teal)

# The plaster underside is one-sided: visible when walking, culled for the above-ceiling prep camera.
shell.add([(-8.99,3.98,-6.99),(8.99,3.98,-6.99),(8.99,3.98,6.99),(-8.99,3.98,6.99)],[(0,1,2,3)],"e9d5b3")
for z in (-1.34,1.68,4.72):
    shell.box(0,3.87,z,17.94,.19,.16,oak_dark)
for x in (-5,5):
    for z in (-.5,3.6):
        shell.lathe(x,z,[(3.13,.025),(3.98,.025)],ink,8)
        shell.lathe(x,z,[(2.84,.30),(2.86,.34),(2.94,.34),(3.15,.118),(3.17,.087)],rose if x<0 else teal)
        shell.lathe(x,z,[(2.831,.247),(2.845,.255)],chalk)
# Wood framed menu attached to the service wall; words are Godot labels.
shell.box(4.13,2.80,-6.91,4.59,1.37,.112,oak)
shell.box(4.13,2.80,-6.839,4.40,1.21,.063,ink)
shell.box(4.13,2.88,-6.801,4.01,.023,.014,brass)
# Compact, lower cashier counter. Its flat top does not cover the barista.
shell.box(4.5,.361,-4.36,2.72,.71,.50,ink)
shell.box(4.5,.126,-4.36,2.75,.065,.54,oak_dark)
shell.box(4.5,.735,-4.36,2.78,.076,.55,edge)
shell.box(4.5,.515,-4.105,1.10,.221,.05,teal)
for col in range(13):
    for row in range(3):
        x=4.5+(col-6)*.196
        y=.195+row*.146
        if row>0 and abs(x-4.5)<.59:
            continue
        shell.box(x,y,-4.100,.181,.128,.034,rng.choice([teal,lighter_teal,"51847a"]))
shell.box(5.30,.859,-4.38,.42,.15,.29,ink)
shell.box(5.30,.906,-4.226,.32,.041,.02,"8aad9a")
# The existing glass stays in place, trimmed inside the wall plane.
for x in (-1.721,1.721):
    shell.box(x,2.36,-6.897,.108,1.83,.112,oak)
for y in (1.462,3.258):
    shell.box(0,y,-6.897,3.54,.105,.112,oak)
shell.box(0,1.402,-6.848,3.65,.08,.24,edge)

# Framed low-relief sunrise prints, abutting the wall rather than floating.
for side in (-1,1):
    wall_yaw=-side*math.pi/2
    for z in (-.55,3.14):
        shell.box(side*8.95,2.32,z,1.74,1.06,.096,oak,wall_yaw)
        shell.box(side*8.891,2.32,z,1.53,.86,.046,chalk,wall_yaw)
        shell.box(side*8.863,2.11,z,1.49,.38,.018,"588579",wall_yaw)
        shell.box(side*8.848,1.999,z+.14,1.20,.098,.015,"386758",wall_yaw)
        center_y, center_z = 2.443,z+.23*side
        disk=[(side*8.843,center_y+.226*math.cos(i*math.tau/20),center_z+.226*math.sin(i*math.tau/20)) for i in range(20)]
        shell.add(disk,[tuple(range(20)) if side==-1 else tuple(reversed(range(20)))],"c7824d")
shell.finish("RoomFinish")

booth=Batch()
booth.box(0,.21,0,.74,.40,.62,oak_dark)
booth.box(0,.433,.016,.78,.09,.68,edge)
booth.box(0,.503,.018,.77,.090,.66,teal)
booth.box(0,.757,-.329,.784,.532,.15,oak)
booth.box(0,.785,-.235,.737,.424,.105,lighter_teal)
for x in (-.24,0,.24):
    booth.box(x,.784,-.180,.014,.416,.008,teal)
booth.box(0,1.028,-.323,.8,.059,.175,edge)
booth.finish("Booth")

table=Batch()
table.box(0,.787,0,1.76,.066,1.24,oak_dark)
table.box(0,.826,0,1.78,.047,1.27,edge)
table.lathe(0,0,[(.0,.36),(.055,.36),(.107,.153),(.724,.12),(.755,.23)],ink)
table.box(-.339,.851,.23,.293,.013,.224,rose,.15)
table.lathe(-.325,.21,[(.857,.104),(.869,.135),(.887,.135)],chalk)
table.lathe(-.325,.21,[(.884,.059),(.901,.076),(1.012,.087),(1.028,.084)],lighter_teal)
table.lathe(-.325,.21,[(1.028,.072),(1.032,.073)],oak_dark)
table.lathe(.312,-.22,[(.850,.121),(.866,.150),(.882,.155)],chalk)
# A hand-folded crescent pastry resting on the saucer.
for i in range(7):
    a=-1.12+i*.37
    r=.056*(.68+.32*math.cos(a))
    table.lathe(.312+.065*math.sin(a),-.22+.045*math.cos(a),
                [(.878,r*.70),(.907,r),(.938,r*.72),(.947,r*.43)],"c88b44" if i%2 else edge,9)
table.finish("CafeTable")

front=Batch()
# Measured fit against the existing service counter; countertop and appliance props are untouched.
front.box(0,.497,.388,3.22,.79,.05,ink)
for row in range(4):
    for col in range(16):
        front.box((col-7.5)*.194,.185+row*.202,.421,.182,.177,.028,
                  rng.choice([teal,lighter_teal,"51847a"]))
front.box(0,.127,.415,3.23,.074,.069,oak_dark)
front.box(0,.894,.415,3.23,.062,.07,brass)
front.finish("ServiceTile")

bpy.ops.export_scene.gltf(filepath=str(output),export_format="GLB",export_vertex_color="ACTIVE")
