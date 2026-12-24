"""Blender 5.3 --background --factory-startup --python game/firefly/bugs/build_bugs.py
Faceted, pivoted meshes. Dimensions in metres, Godot axes, faces towards +Z.
Named material slots are the paint masks. Animation is driven by the live rig.
"""
from pathlib import Path
from math import sin, cos, tau, pi
import bpy
from mathutils import Vector as V

OUT = Path(__file__).parent
palette = dict(Ink="231d42", Velvet="482865", Cream="fff2c2", Glint="ffffff",
               Body="19ad96", Trim="ffbc38", Spot="ff6b53", Light="fff88b",
               Glass="84eaff", Jade="67f5cd", Bark="844338", Honey="f6a452",
               Cord="6e3c53", Silk="d5fffc", Web="86e4d4", Moss="388579")


def begin():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for key, val in palette.items():
        mat = bpy.data.materials.new(key)
        mat.diffuse_color = [((int(val[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4)] + [1]
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = mat.diffuse_color
        shader.inputs["Roughness"].default_value = .58
        mat.use_backface_culling = False


def save(name):
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+".glb")), export_format='GLB',
                               export_yup=True, export_animations=False, export_cameras=False)


def xyz(p):
    return (p[0],-p[2],p[1])


class Part:
    def __init__(self, name, at=(0,0,0)):
        self.at = V(at)
        self.name = name
        self.verts, self.faces, self.paint = [], [], []

    def face(self, points, mat):
        self.faces.append(list(range(len(self.verts),len(self.verts)+len(points))))
        self.verts.extend(xyz(V(p)-self.at) for p in points)
        self.paint.append(mat)

    def strip(self, a, b, mat):
        for j in range(len(a)):
            self.face([a[j-1],a[j],b[j],b[j-1]],mat)

    def oval(self, at, size, mat, n=9, rings=6):
        x,y,z = at
        a,b,c = size
        for k in range(rings+1):
            f = pi*(k/rings-.5)
            row = [(x+a*cos(t)*cos(f),y+b*sin(f),z+c*sin(t)*cos(f)) for t in angles(n)]
            if k:
                self.strip(row,prev,mat)
            prev = row

    def rod(self, p, q, r, mat, end=None, n=7):
        p,q = V(p),V(q)
        a = (q-p).orthogonal().normalized()
        b = (q-p).normalized().cross(a)
        circle = [a*cos(t)+b*sin(t) for t in angles(n)]
        lo = [p+d*r for d in circle]
        hi = [q+d*(r if end is None else end) for d in circle]
        self.strip(lo,hi,mat)
        self.face(lo[::-1],mat)
        self.face(hi,mat)

    def line(self, pts, r, mat, n=6):
        for p,q in zip(pts,pts[1:]):
            self.rod(p,q,r,mat,n=n)

    def leaf(self, p, q, width, mat, axis=(0,0,1)):
        p,q = V(p),V(q)
        m = p.lerp(q,.46)
        w = (q-p).cross(V(axis)).normalized()*width
        peak = m+V(axis)*width*.48
        rim = [p,m+w,q,m-w]
        for i in range(4):
            self.face([rim[i-1],rim[i],peak],mat)

    def finish(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.verts,[],self.faces)
        keys = list(dict.fromkeys(self.paint))
        for key in keys:
            mesh.materials.append(bpy.data.materials[key])
        for f,key in zip(mesh.polygons,self.paint):
            f.material_index = keys.index(key)
        obj = bpy.data.objects.new(self.name,mesh)
        obj.location = xyz(self.at)
        bpy.context.collection.objects.link(obj)


def angles(n):
    return [tau*i/n for i in range(n)]


def net():
    begin()
    p = Part("Grip")
    p.rod((0,-.19,0),(0,.63,0),.031,"Honey",.021,10)
    p.rod((0,-.15,0),(0,.13,0),.039,"Cord")
    for i in range(9):
        p.rod((0,-.145+i*.032,0),(0,-.123+i*.032,0),.04,"Moss" if i%3 else "Jade")
    for y in (-.185,.144,.495,.55,.61):
        p.rod((0,y-.014,0),(0,y+.014,0),.043,"Trim",.039,10)
    p.oval((0,-.2,0),(.05,.045,.05),"Honey")
    for s in (-1,1):
        p.line([(0,.52,0),(.082*s,.614,0),(.18*s,.674,0)],.021,"Bark")
    p.finish()
    p = Part("Hoop",(0,.63,0))
    def hoop(t,r=.397,y=1.028,z=0):
        return (sin(t)*r,y-cos(t)*r,z)
    for i,t in enumerate(angles(48)):
        p.rod(hoop(t),hoop(t+tau/48),.026,"Honey" if i%4 else "Trim")
        for a in (0,pi):
            def vine(v):
                return hoop(v,.397+.023*cos(v*16+a),z=.024*sin(v*16+a))
            p.line([vine(t+j*tau/144) for j in range(4)],.008,"Cream" if a else "Cord",4)
    p.finish()
    p = Part("Bag",(0,1.028,0))
    for k,(r,z) in enumerate([(.393,0),(.369,.13),(.318,.266),(.25,.385),(.15,.49),(.014,.55)]):
        row = [hoop(t+k*pi/20,r,1.028,z) for t in angles(20)]
        if k:
            p.strip(prev,row,"Silk")
            for j,v in enumerate(row):
                for w in (prev[j],prev[(j+1)%20]):
                    p.rod(v,w,.004,"Web",n=4)
        prev=row
    p.finish()
    for i in range(3):
        x = (i-1)*.085
        p = Part("Bud"+str(i),(0,.56,0))
        p.line([(0,.56,0),(x,.51,-.045)],.007,"Cord")
        p.leaf((x,.51,-.045),(x*1.65,.37+abs(x)*.5,-.07),.047,"Jade")
        p.rod((x,.51,-.052),(x*1.5,.39+abs(x)*.5,-.08),.005,"Cream")
        p.finish()
    save("willow_net")
    begin()
    p = Part("Fork")
    for s in (-1,1):
        p.rod((s*.24,0,.1),(0,.36,0),.056,"Bark")
        p.rod((0,.45,0),(s*.14,.77,0),.042,"Honey",.027)
        p.leaf((s*.08,.63,0),(s*.34,.78,0),.095,"Moss")
        p.oval((s*.145,.77,0),(.049,)*3,"Light")
    p.rod((0,0,0),(0,.55,0),.064,"Bark")
    p.rod((0,.37,0),(0,.42,0),.075,"Jade")
    p.finish()
    save("net_stand")


def face(p,z,y,wide):
    for s in (-1,1):
        x = s*wide
        p.oval((x,y,z),(.041,.048,.041),"Cream")
        p.oval((x,y,z+.015),(.039,.046,.036),"Ink")
        p.oval((x-.01,y+.016,z+.047),(.014,)*3,"Glint",6,4)
        p.oval((x+.011,y-.016,z+.048),(.006,)*3,"Jade",5,3)
        p.oval((x*1.22,y-.045,z),(.025,.012,.021),"Spot",6,4)
    p.line([(-.015,y-.025,z+.04),(0,y-.034,z+.045),(.015,y-.025,z+.04)],.004,"Ink")


def insect(kind):
    twig = kind=="twig"
    stag = kind=="stag"
    begin()
    body = Part("Coat")
    body.oval((0,0,-.077),(.058 if twig else .139 if stag else .049,.103 if stag else .053,.29 if twig else .212),"Ink" if stag else "Body")
    body.oval((0,.01,.08),(.133 if stag else .079,.104 if stag else .078,.093),"Body")
    for i in range(4):
        z = -.032-i*(.083 if twig else .052)
        a = .058 if twig else .13 if stag else .048
        body.oval((0,.003,z),(a+.003,.086 if stag else .055,.022),"Trim" if i%2==0 else "Spot")
    if twig:
        for s in (-1,1):
            body.leaf((0,0,-.28),(.084*s,.088,-.428),.057,"Trim",(0,1,0))
            body.leaf((0,.032,-.04),(.126*s,.05,-.18),.046,"Body",(0,1,0))
        body.rod((0,.01,-.28),(0,.084,-.388),.019,"Honey")
    if stag:
        body.oval((0,.079,.089),(.076,.04,.062),"Trim")
        body.oval((0,.095,.089),(.048,.041,.045),"Spot")
    body.finish()
    h = Part("Face",(0,.011,.109))
    h.oval((0,.031,.172),(.118 if stag else .101,.092,.095),"Velvet" if stag else "Body",12)
    face(h,.219,.052,.064)
    for s in (-1,1):
        if stag:
            path=[(s*.063,.008,.202),(s*.126,.034,.276),(s*.116,.073,.371),(s*.06,.113,.43)]
            for j in range(3):
                h.rod(path[j],path[j+1],.037-j*.008,"Trim" if j==2 else "Bark",.026-j*.011)
                if j:
                    h.rod(path[j],(s*(.048 if j==1 else .163),.098,.327 if j==1 else .413),.019,"Trim",.004)
        if twig:
            h.leaf((s*.042,.094,.151),(s*.147,.205,.107),.055,"Body")
            h.leaf((s*.029,.092,.168),(s*.085,.176,.17),.036,"Trim")
    h.finish()
    for s,side in ((1,"L"),(-1,"R")):
        p = Part("Feeler"+side,(s*.037,.1,.182))
        p.line([p.at,(s*.069,.177,.188),(s*.141,.209,.205),(s*.168,.199,.228)],.008,"Ink")
        p.oval((s*.168,.199,.228),(.018,)*3,"Light",7,4)
        p.finish()
        for j in range(3):
            z = .09-j*(.129 if twig else .091)
            leg=Part("Leg"+side+str(j),(s*.04,-.009,z))
            w=.263 if twig else .206 if stag else .118
            k=(w*.76*s,.074 if twig else .03,z+(1-j)*.114)
            tip=(w*s,-.13 if twig or stag else -.094,z+(1-j)*.15)
            leg.rod(leg.at,k,.018,"Bark" if twig else "Ink",.012)
            leg.oval(k,(.021,)*3,"Trim",6,4)
            leg.rod(k,tip,.015,"Body" if twig else "Ink",.008)
            leg.oval(tip,(.03,.014,.022),"Trim",7,4)
            if twig:
                leg.leaf(k,(s*w*.96,.099,k[2]-.084),.03,"Body")
            leg.finish()
        if twig:
            continue
        if stag:
            p=Part("Shell"+side,(s*.028,.068,.034))
            p.oval((s*.077,.047,-.126),(.083,.087,.168),"Body",12,8)
            p.line([(s*.014,.112,-.03),(s*.013,.125,-.14),(s*.023,.091,-.251)],.009,"Trim")
            for j in range(3):
                p.oval((s*.113,.121,-.07-j*.052),(.021,.011,.021),"Spot" if j!=1 else "Light",7,4)
            p.finish()
        wing=Part("Wing"+side,(s*.032,.046,.061))
        # Two rose windows with a raised boss and a dark scalloped leading edge.
        for lobe,outline in enumerate((
            [(0,0),(.18,.124),(.392,.202),(.497,.166),(.505,.085),(.442,-.02),(.315,-.093),(.184,-.118)],
            [(0,0),(.209,-.068),(.367,-.135),(.357,-.235),(.306,-.304),(.221,-.326),(.162,-.299),(.115,-.369)])):
            def point(x,z):
                return wing.at+V((s*x,.056*x,z))*(.78 if stag else 1)
            center=point(.26,.022) if not lobe else point(.203,-.193)
            center.y+=.034
            rim=[point(*v) for v in outline]
            for j,v in enumerate(rim):
                prev=rim[j-1]
                inner=[center.lerp(k,.82) for k in (prev,v)]
                wing.face([center,*inner],"Glass" if j%3 else "Body")
                wing.face([prev,v,*inner[::-1]],"Trim" if j%2 else "Spot")
                wing.rod(v,prev,.012,"Ink",n=5)
                wing.rod(v,center,.0065,"Trim",n=4)
                if j>1:
                    wing.oval(v.lerp(prev,.5)+V((0,.007,0)),(.014,.012,.014),"Light",6,4)
            wing.oval(center,(.055,.017,.042),"Ink")
            wing.oval(center+V((0,.009,0)),(.037,.02,.031),"Light" if lobe else "Spot")
        wing.finish()
    save(kind)


if __name__ == "__main__":
    net()
    for species in ("twig","stag","glass"):
        insect(species)
