"""Build original Willowbrook Arcade interior meshes: blender -b -P build_arcade_interior.py."""
import math
import random
from pathlib import Path
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(17)
output = Path(__file__).with_name("arcade-interior.glb")

class Batch:
    def __init__(self):
        self.vertices, self.faces, self.colors = [], [], []

    def add(self, vertices, faces, color):
        offset = len(self.vertices)
        self.vertices.extend((x, -z, y) for x, y, z in vertices)
        self.faces.extend(tuple(i + offset for i in f) for f in faces)
        color = tuple(int(color[i:i+2], 16) / 255 for i in (0, 2, 4)) + (1,)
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
        attribute = me.color_attributes.new(name="Arcade Palette",type="BYTE_COLOR",domain="CORNER")
        for polygon, rgba in zip(me.polygons, self.colors):
            for i in polygon.loop_indices:
                attribute.data[i].color = rgba
        me.color_attributes.active_color = attribute
        me.materials.append(palette)
        obj = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(obj)
        me.calc_loop_triangles()
        print(f"{name}: {len(me.loop_triangles)} triangles")

palette = bpy.data.materials.new("Arcade baked color")
palette.use_nodes = True
nodes = palette.node_tree.nodes
vc = nodes.new("ShaderNodeVertexColor")
vc.layer_name = "Arcade Palette"
palette.node_tree.links.new(vc.outputs["Color"],nodes.get("Principled BSDF").inputs["Base Color"])
nodes.get("Principled BSDF").inputs["Roughness"].default_value = .88

ink="353751"; panel="484664"; cobalt="5b6291"; edge="727ba9"; pink="fc72b5"; aqua="5ce8dc"; yellow="ffd479"; violet="b28cff"
shell=Batch(); glow=Batch(); floor=Batch()
def quad(b,x,y,z,w,d,color,yaw=0):
    c,s=math.cos(yaw),math.sin(yaw)
    b.add([(x+i*w/2*c+j*d/2*s,y,z-i*w/2*s+j*d/2*c) for i,j in [(-1,-1),(-1,1),(1,1),(1,-1)]],[(0,1,2,3)],color)
quad(floor,0,.008,0,18.2,14.2,"42385e")
for row in range(16):
    for col in range(22):
        x=(col-10.5)*.815+rng.uniform(-.185,.185)
        z=(row-7.5)*.859+rng.uniform(-.178,.178)
        if (abs(x)<1.75 and z>1.55) or (x<-2 and -4.1<z<-2.78): continue
        a=rng.randrange(8)*math.pi/4
        color=rng.choice(["c775a6","58b3ad","998ec0","d29f76"])
        if (row+col)%3==0:
            quad(floor,x,.011,z,.047,.215,color,a)
            quad(floor,x,.012,z,.177,.045,color,a)
        elif (row+col)%3==1:
            quad(floor,x,.011,z,.20,.10,color,a)
            quad(floor,x+.105,.011,z-.105,.064,.058,"a499ce",0)
        else:
            floor.add([(x-.11,.011,z+.07),(x+.11,.011,z+.07),(x+.041,.011,z-.095)],[(0,1,2)],color)
# Distinct walking strip from door around the hockey island and to HOOPS.
quad(floor,0,.014,4.30,3.19,5.45,"494567")
for x in [-1.56,1.56]:
    quad(floor,x,.017,4.30,.042,5.44,"655e86")
quad(floor,-3.15,.014,-3.43,6.50,1.20,"494567")
for z in [-4.01,-2.85]:
    quad(floor,-3.15,.017,z,6.50,.043,"695077")
for x in [-5.08,-4.48,-3.88]:
    for side in [-1,1]:
        quad(floor,x,.018,-3.43+side*.079,.25,.045,"b78577",side*.70)
floor.finish("ConfettiCarpet")

def rail(x,z,w,d):
    shell.box(x,.15,z,w,.28,d,ink)
    shell.box(x,.47,z,w,.25,d,panel)
    glow.box(x,.62,z,w,.035,d+.001,pink if abs(x)>7 and z<0 else aqua)
    shell.box(x,3.71,z,w,.15,d,panel)
    glow.box(x,3.68,z,w,.03,d+.002,violet)
rail(0,-7.044,18.15,.105)
for side in [-1,1]:
    rail(side*9.044,0,.105,14.16)
    rail(side*5.32,7.044,7.5,.105)
    for z in [-5.6,-2.8,0,2.8,5.6]:
        shell.box(side*9.035,2.07,z,.16,3.48,.30,cobalt)
        glow.box(side*8.944,2.08,z,.026,2.84,.028,pink if side<0 else aqua)
# Lightbox ceiling: nobody needs an extra real-time light or post-processing.
shell.box(0,4.72,0,18.21,.10,14.25,ink)
for z in [-4.95,0,4.64]:
    shell.box(0,4.62,z,18.15,.14,.39,panel)
    for x in [-5.63,0,5.63]:
        glow.box(x,4.53,z,3.37,.035,.074,aqua if x==0 else violet)
for x in [-8.65,8.65]:
    glow.box(x,4.54,0,.075,.043,12.93,pink)
# Back wall title band and individual neon frames for four game bays.
for x,t in [(-6,yellow),(-2,aqua),(2,pink),(6,violet)]:
    shell.box(x,2.2,-7.045,3.19,3.44,.11,panel)
    shell.box(x,3.12,-6.964,3.14,.59,.071,ink)
    glow.box(x,3.41,-6.92,2.98,.036,.033,t)
    for side in [-1,1]:
        glow.box(x+side*1.45,2.31,-6.920,.032,1.91,.035,t)
# Steel-and-glass double exit, matching the collision behind the jambs.
shell.box(0,1.66,7.077,3.018,3.28,.15,ink)
for side in [-1,1]:
    shell.box(side*.73,1.62,6.999,1.36,3.13,.075,cobalt)
    shell.box(side*.73,2.06,6.955,1.12,1.68,.03,"456280")
    for n in range(3):
        shell.box(side*.73-.29+n*.29,2.06,6.93,.028,1.67,.018,edge)
    shell.box(side*.73,.64,6.945,1.09,.67,.04,panel)
    shell.box(side*.19,1.37,6.91,.20,.065,.10,yellow)
    glow.box(side*1.46,1.60,6.93,.047,3.23,.052,aqua)
shell.box(0,3.39,6.985,3.00,.38,.18,panel)
glow.box(0,3.58,6.884,2.95,.035,.041,pink)
shell.finish("ArcadeShell")
glow.finish("NeonInlays")
# Sculpt a CRT silhouette from its side profile, five swappable printed skins.
cabinet=Batch()
outline=[(-.80,0),(.71,0),(.71,.93),(.86,1.10),(.86,1.28),(.64,1.40),(.456,1.46),(.456,2.05),(.55,2.11),(.55,2.41),(-.80,2.41)]
def sidecase():
    n=len(outline)
    cabinet.add([(x,y,z) for x in [-.73,.73] for z,y in outline],
                [tuple(range(n)),tuple(reversed(range(n,2*n)))]+[(j+n,(j+1)%n+n,(j+1)%n,j) for j in range(n)],ink)
sidecase()
cabinet.box(0,.47,.72,1.26,.68,.044,panel)
cabinet.box(0,1.21,.79,1.38,.13,.165,cobalt)
cabinet.box(0,2.246,.56,1.37,.251,.09,panel)
cabinet.box(0,1.78,.479,1.14,.545,.035,"2e3b54")
for side in [-1,1]:
    cabinet.box(side*.67,1.77,.52,.079,.62,.051,edge)
    cabinet.box(side*.66,.55,.748,.064,.70,.029,edge)
cabinet.box(-.405,1.314,.78,.055,.094,.047,yellow)
cabinet.box(-.405,1.376,.78,.097,.063,.098,pink)
for i in range(3): cabinet.box(.17+i*.147,1.312,.78,.093,.043,.087,[aqua,violet,yellow][i])
cabinet.box(.12,.55,.75,.18,.25,.025,"494d70")
cabinet.box(.12,.59,.77,.083,.036,.018,ink)
cabinet.finish("CabinetCase")
for name,t in [("Memory",aqua),("Crossing",pink),("Blast",violet),("Breakout",yellow),("Survivors","91e39c")]:
    skin=Batch()
    skin.box(0,2.116,.60,1.31,.028,.024,t)
    skin.box(0,2.389,.60,1.31,.028,.024,t)
    skin.box(0,.12,.755,1.24,.051,.025,t)
    for sign in [-1,1]:
        skin.box(sign*.55,1.78,.512,.041,.48,.025,t)
        skin.box(sign*.52,.46,.755,.054,.61,.020,t)
    for i in range(5):
        for j in range(9):
            show={
                "Memory":i in [1,3] and j in [1,2,4,5,7],
                "Crossing":((i+j*2)%6==0 if i!=2 else j%2==0),
                "Blast":abs(i-2)+abs(j-4)<=3 and (j+i)%3!=0,
                "Breakout":(i in [3,4] and j%3!=2) or (i<2 and abs(j-4)<2),
                "Survivors": (i*j+i+j)%5 in [2,4],
            }[name]
            if show: skin.box((j-4)*.10,1.78+(i-2)*.077,.51,.074,.053,.020,t if (i+j)%3 else "c2bfd1")
    skin.finish(name)
bpy.ops.export_scene.gltf(filepath=str(output),export_format="GLB",export_vertex_color="ACTIVE")
