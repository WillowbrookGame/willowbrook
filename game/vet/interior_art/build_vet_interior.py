from pathlib import Path
import bpy, random, math, sys

# All coordinates are in Godot metres; meshes are batched by fixture.
ROOT = Path(__file__).resolve().parent
OUT = Path(sys.argv[sys.argv.index("--")+1]) if "--" in sys.argv else ROOT
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
rng = random.Random(20261207)
M = bpy.data.materials.new("Clinic paint and upholstery")
M.use_nodes = True
nodes = M.node_tree.nodes
color = nodes.new("ShaderNodeVertexColor")
color.layer_name = "Finish"
M.node_tree.links.new(color.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
nodes["Principled BSDF"].inputs["Roughness"].default_value = .88

def rgb(code):
    return tuple((int(code[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)

cream="F3DEC3"; sage="9FB8A0"; fern="50796A"; dark="2D5148"; oak="B77D50"
light="D9A173"; ivory="FFF4DA"; coral="C56F57"; brass="DBC299"; blue="90B8BD"

class Batch:
    def __init__(self):
        self.v=[]; self.f=[]; self.c=[]
    def solid(self,p,f,c):
        m=len(self.v)
        self.v.extend((x,-z,y) for x,y,z in p)
        self.f.extend(tuple(i+m for i in face) for face in f)
        self.c.extend([c]*len(f))
    def box(self,x,y,z,w,h,d,c):
        p=[(x+w*a/2,y+h*b/2,z+d*k/2) for a,b,k in
           ((-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1),(-1,1,-1),
            (1,1,-1),(1,1,1),(-1,1,1))]
        self.solid(p,[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],c)
    def disc(self,x,y,z,r,h,c,axis="y",rz=None,n=14):
        pp=[]
        for u in [-h/2,h/2]:
            for j in range(n):
                a=2*math.pi*j/n
                v=r*math.cos(a); w=(rz or r)*math.sin(a)
                pp.append((x+v,y+u,z+w) if axis=="y" else (x+v,y+w,z+u))
        ff=[tuple(range(n)),tuple(reversed(range(n,2*n)))]
        ff.extend((j,n+j,n+(j+1)%n,(j+1)%n) for j in range(n))
        self.solid(pp,[tuple(reversed(f)) if axis=="z" else f for f in ff],c)
    def export(self,name):
        mesh=bpy.data.meshes.new(name); mesh.from_pydata(self.v,[],self.f); mesh.update()
        ob=bpy.data.objects.new(name,mesh); bpy.context.collection.objects.link(ob)
        ob.data.materials.append(M)
        attribute=mesh.color_attributes.new(name='Finish',type='BYTE_COLOR',domain='CORNER')
        mesh.color_attributes.active_color=attribute
        data=attribute.data
        for poly,c in zip(mesh.polygons,self.c):
            for i in poly.loop_indices: data[i].color=rgb(c)
        bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True)
        bpy.ops.export_scene.gltf(filepath=str(OUT/(name+".glb")),export_format="GLB",use_selection=True,
                                  export_yup=True,export_materials="EXPORT",export_vertex_color="ACTIVE")

def paw(b,x,y,z,s,c,axis="z"):
    def stamp(u,v,r,q):
        coord=(x+u*s,y+v*s,z) if axis=="z" else (x+u*s,y,z-v*s)
        b.disc(*coord,r*s,.013,c,axis,rz=q*s)
    stamp(0,-.12,.29,.22)
    for u,v in [(-.31,.15),(-.12,.33),(.12,.33),(.31,.15)]:
        stamp(u,v,.092,.115)

a=Batch()
# Seams between terracotta-speckled linoleum panels are narrower than a centimetre.
for i in range(15):
    for j in range(12):
        a.box((i-7)*1.2,.004,(j-5.5)*1.165,1.193,.008,1.158,
              rng.choice(["D7BA9E","D9BFA6","D1B39A","DEC4A7","DBC1A5"]))
a.box(0,-.018,0,18,.024,14,oak)
for x,w,z,d in [(0,18,-7.10,.24),(-9.10,.24,0,14),(9.10,.24,0,14),
                (-5.25,7.5,7.10,.24),(5.25,7.5,7.10,.24)]:
    a.box(x,2.52,z,w,2.96,d,cream)
    a.box(x,.52,z,w,1.04,d,sage)
    a.box(x,1.035,z,w+.038,.09,d+.038,ivory)
    a.box(x,.075,z,w+.09,.15,d+.09,fern)
a.box(0,3.60,7.1,3.12,.8,.24,cream)
a.box(0,4.03,0,18.12,.16,14.05,'E4D1B6')
for z in (-4.56,0,4.56): a.box(0,3.91,z,18.12,.17,.20,'C99E71')
for x in (0,6.37): a.box(x,3.40,-6.889,2.48,.58,.19,fern)
# Sky-looking inset panes, skirting, mullions, wood jambs and brass pull handles.
for x in (-1.42,0,1.42):
    a.box(x,1.585,7.00,.11,3.17,.22,dark)
for x in (-.71,.71):
    a.box(x,.59,7.01,1.37,1.18,.14,fern)
    a.box(x,1.95,7.01,1.37,1.52,.10,blue)
    a.box(x,2.51,6.95,1.23,.12,.035,"ADD1D3")
    a.box(x,1.15,6.90,1.39,.11,.14,dark)
    a.box(x,2.73,6.93,1.39,.07,.12,dark)
    a.box(x,.59,6.922,1.21,.88,.025,sage)
    a.box(x/4,1.27,6.89,.067,.25,.14,brass)
a.box(0,2.93,7,2.87,.34,.22,fern)
a.box(0,3.12,6.95,3,.08,.24,dark)
a.box(0,.024,6.11,2.60,.022,.86,fern)
a.box(0,.037,6.11,2.44,.01,.70,sage)
paw(a,0,.054,6.11,.51,ivory,"y")
# Triple glazed backing, framed so each panel has an actual sill.
for x in (-2.35,2.35):
    a.box(x,2.37,-6.947,3.8,1.55,.064,fern)
    for j in range(3):
        a.box(x+(j-1)*1.22,2.37,-6.905,1.16,1.39,.058,blue)
        a.box(x+(j-1)*1.22,2.89,-6.86,1.09,.118,.028,"C7DEDB")
    a.box(x,1.55,-6.89,3.96,.10,.25,oak)
    a.box(x,3.19,-6.94,3.90,.10,.15,ivory)
# Mounted icon plaques. Cream "plus" and paw reads without tutorial text.
def plaque(x,y,z,icon):
    a.box(x,y,z,1.07,1.07,.105,fern)
    a.disc(x,y,z+.058,.445,.033,ivory,"z")
    if icon=="paw": paw(a,x,y,z+.081,.80,fern)
    else:
        a.box(x,y,z+.085,.47,.15,.035,coral)
        a.box(x,y,z+.085,.15,.47,.035,coral)
plaque(0,2.38,-6.90,"plus")
plaque(6.41,2.37,-6.90,"paw")
# Woven seating mat and light clinic-surface inset below the vanity.
for x,z,w,d in [(-5.96,2.24,3.05,4.84),(5,-2,3.84,3.33)]:
    a.box(x,.019,z,w,.022,d,fern)
    a.box(x,.031,z,w-.16,.01,d-.16,sage)
    for m in [-1,1]:
        a.box(x+m*(w/2-.21),.038,z,.04,.012,d-.38,ivory)
        a.box(x,.038,z+m*(d/2-.21),w-.38,.012,.04,ivory)
# Framed illustration over the waiting chairs, flush on the left wall.
a.box(-8.88,2.34,2.22,.23,1.33,2.12,oak)
a.box(-8.745,2.34,2.22,.058,1.10,1.88,ivory)
a.box(-8.70,2.10,2.22,.04,.49,1.72,"DBAC80")
a.box(-8.676,2.095,1.79,.04,.31,.82,sage)
a.box(-8.676,2.18,2.58,.04,.49,.68,blue)
for off,height,col in [(-.49,.33,fern),(-.25,.40,fern),(.22,.33,coral),(.34,.44,coral),(.46,.36,coral)]:
    a.box(-8.648,2.05+height/2,2.22+off,.038,height,.025,col)
    a.box(-8.62,2.05+height,2.22+off,.055,.09,.11,col)
a.export("vet-shell")

# This desk pivots at the existing desk anchor, local -Z is its public face.
a=Batch()
a.box(0,.09,0,2.76,.18,.91,dark)
a.box(0,.405,0,2.85,.66,.98,fern)
for x in [-.94,0,.94]:
    a.box(x,.42,-.498,.81,.40,.024,oak)
    for j in range(8): a.box(x+(j-3.5)*.096,.42,-.515,.045,.36,.022,light)
a.box(0,.749,0,3,.10,1.10,ivory)
a.box(0,.696,0,2.97,.057,1.07,oak)
a.disc(0,.43,-.541,.191,.031,ivory,"z")
paw(a,0,.43,-.568,.38,fern)
# Little ledgers and check-in bell are deliberately away from the actor's face.
for i,c in enumerate([sage,cream,coral]): a.box(-.99,.81+.037*i,.12,.44,.037,.26,c)
a.disc(.98,.805,-.22,.127,.017,fern)
a.disc(.98,.85,-.22,.088,.084,brass)
a.disc(.98,.898,-.22,.024,.028,oak)
a.export("vet-reception")

a=Batch()
for x in (-.43,.43):
    for z in (-.38,.38): a.box(x,.257,z,.12,.514,.12,oak)
    a.box(x,.644,-.005,.104,.084,.91,oak)
    a.box(x,.572,.39,.083,.16,.07,oak)
    a.box(x,.827,-.42,.087,.52,.08,oak)
a.box(0,.546,.02,1.03,.086,.95,oak)
a.box(0,.591,.035,.92,.049,.81,fern)
a.box(0,.605,.036,.83,.024,.75,sage)
a.box(0,.854,-.385,.88,.47,.159,fern)
a.box(0,.861,-.292,.799,.40,.04,sage)
a.export("vet-waiting-chair")

a=Batch()
a.box(0,1.06,-.367,2.38,2.12,.096,fern)
for x in (-1.12,1.12): a.box(x,1.06,.02,.11,2.10,.82,oak)
for y in [.10,.82,1.42,2.07]: a.box(0,y,0,2.40,.105,.86,oak)
for x in (-.57,.57):
    a.box(x,.44,.40,1.02,.54,.089,sage)
    a.box(x,.49,.462,.22,.06,.036,brass)
    for i in range(4):
        color = (ivory,blue,coral,sage)[i]
        a.box(x+(i-1.5)*.19,.899+.012*(i%2),.03,.144,.052,.48,color)
        a.box(x+(i-1.5)*.19,1.505+.012*(i%2),.03,.146,.064,.44,color)
a.export("vet-supply-cabinet")
