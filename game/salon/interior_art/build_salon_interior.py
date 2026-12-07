"""Original Beauty Salon interior. Run Blender in background with --python."""
from pathlib import Path
import bpy, math
from math import sin, cos, pi

bpy.ops.wm.read_factory_settings(use_empty=True)
pal=dict(rose="b87b92",pink="e2a8ba",blush="f4d8dd", plum="42273c",ink="312837", jade="51988f",mint="96c9af", deep="275957", brass="c28c42",gold="e7c284",cream="f5e6cf",white="fff3e3",glass="9bbfc0",shade="7ba5a7",light="b8d8d5")
mat=bpy.data.materials.new("Salon vertex palette")
mat.use_nodes=True
n=mat.node_tree.nodes.new("ShaderNodeVertexColor")
n.layer_name="Palette"
mat.node_tree.links.new(n.outputs["Color"],mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])
mat.node_tree.nodes.get("Principled BSDF").inputs["Roughness"].default_value=.86

class Batch:
    def __init__(self): self.v=[]; self.f=[]; self.c=[]
    def add(self,v,f,c):
        i=len(self.v);self.v.extend((x,-z,y) for x,y,z in v)
        self.f.extend(tuple(i+k for k in p) for p in f);self.c.extend([c]*len(f))
    def box(self,x,y,z,w,h,d,c,angle=0):
        pts=[]
        for yy in (-h/2,h/2):
            for xx,zz in [(-w/2,-d/2),(-w/2,d/2),(w/2,d/2),(w/2,-d/2)]:
                pts.append((x+xx*cos(angle)+zz*sin(angle), y+yy, z-xx*sin(angle)+zz*cos(angle)))
        self.add(pts,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],c)
    def prism(self,pts,a,b,c,vertical=False):
        if vertical:
            verts=[(x,y,z) for z in (a,b) for x,y in pts]
        else:
            verts=[(x,y,z) for y in (a,b) for x,z in pts]
        count=len(pts)
        faces=[tuple(reversed(range(count))),tuple(range(count,count*2))]+[(i,(i+1)%count,(i+1)%count+count,i+count) for i in range(count)]
        self.add(verts,faces,c)
    def rounded(self,w,d,r,y0,y1,c,x=0,z=0):
        points=[]
        for k,(sx,sz) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
            for step in range(5):
                angle=(k+step/4)*pi/2
                points.append((x+sx*(w/2-r)+r*cos(angle),z+sz*(d/2-r)+r*sin(angle)))
        self.prism(points[::-1],y0,y1,c)
    def arch(self,x,y,w,h,z0,z1,c):
        r=w/2
        pts=[(x-r,y),(x+r,y)]+[(x+r*cos(i*pi/20),y+h-r+r*sin(i*pi/20)) for i in range(21)]
        self.prism(pts,z0,z1,c,True)
    def finish(self,name):
        mesh=bpy.data.meshes.new(name);mesh.from_pydata(self.v,[],self.f);mesh.update()
        ob=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(ob)
        # Recalculate all normals on the closed, disconnected solids.
        import bmesh
        bm=bmesh.new();bm.from_mesh(mesh);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(mesh);bm.free()
        def linear(n):
            v=n/255;return v/12.92 if v<.04045 else ((v+.055)/1.055)**2.4
        co=mesh.color_attributes.new(name="Palette",type="BYTE_COLOR",domain="CORNER")
        for f,key in zip(mesh.polygons,self.c):
            rgb=pal.get(key,key); rgba=tuple(linear(int(rgb[i:i+2],16)) for i in (0,2,4))+(1,)
            for loop in f.loop_indices: co.data[loop].color=rgba
        mesh.color_attributes.active_color=co
        mesh.materials.append(mat);mesh.calc_loop_triangles()
        print(name,len(mesh.loop_triangles),"triangles")

r=Batch()
# Warm terrazzo floor with an inlaid central runner and long perimeter borders.
r.box(0,.000,0,18.01,.020,14.015,"cream")
r.box(0,.012,-.28,3.31,.009,12.85,"plum")
r.box(0,.018,-.28,3.17,.008,12.71,"brass")
r.box(0,.023,-.28,3.02,.007,12.57,"blush")
for t in range(13):
    z=-5.95+t*.94
    for x in (-1.24,1.24):
        r.box(x,.029,z,.16,.004,.16,"rose",pi/4)
for x in (-8.28,8.28):
    r.box(x,.015,0,.19,.008,13.68,"jade")
    r.box(x+(.145 if x<0 else -.145),.016,0,.036,.008,13.68,"brass")
# Fine wall fluting and lined dado, attached to the original collision shell.
for face,cx,cz,length in [(0,0,-6.98,18.04),(pi,5.25,6.98,7.47),(pi,-5.25,6.98,7.47),(pi/2,-8.98,0,13.98),(-pi/2,8.98,0,13.98)]:
    def wall(x,y,z,w,h,d,c):
        r.box(cx+x*cos(face)+z*sin(face),y,cz-x*sin(face)+z*cos(face),w,h,d,c,face)
    wall(0,.66,.021,length,1.32,.044,"rose")
    wall(0,.13,.049,length,.23,.057,"plum")
    wall(0,1.31,.042,length,.095,.053,"gold")
    wall(0,3.91,.028,length,.16,.046,"rose")
    for i in range(int(length/.32)):
        x=-length/2+.17+i*.32
        wall(x,.70,.049,.029,.88,.026,"pink")
# Ceiling and beams close the room without new lights or textures.
r.box(0,4.025,0,18.17,.16,14.20,"white")
for z in (-4,0,4): r.box(0,3.895,z,18.04,.12,.18,"plum")
# Interior-facing Deco doors at the existing exit.
r.box(0,1.60,7.044,2.98,3.21,.15,"plum")
for side in (-1,1):
    x=side*.705
    r.box(x,1.52,6.963,1.38,2.94,.09,"deep")
    r.box(x,.62,6.905,1.16,.98,.035,"jade")
    r.arch(x,1.25,1.06,1.52,6.874,6.925,"brass")
    r.arch(x,1.32,.93,1.375,6.857,6.884,"shade")
    for u in (-.28,-.14,0,.14,.28):
        r.box(x+u,1.87,6.847,.019,1.10,.021,"gold")
    r.box(x-side*.43,1.46,6.816,.053,.34,.079,"brass")
r.box(0,3.083,6.91,3.0,.24,.154,"rose")
r.box(0,3.13,6.82,1.09,.195,.042,"plum")
# Narrow presentation panels on each side wall in the waiting area.
for s in (-1,1):
    r.box(s*8.93,2.48,2.95,.12,1.46,2.40,"brass")
    r.box(s*8.845,2.48,2.95,.061,1.34,2.26,"plum")
    for dz,h in [(-.47,.40),(-.31,.58),(-.15,.74),(0,.93),(.15,.74),(.31,.58),(.47,.40)]:
        r.box(s*8.81,2.48,2.95+dz,.022,h,.039,"gold")
for x in (-5,5):
    for w,d,y,c in [(3.72,3.29,.018,"plum"),(3.59,3.16,.022,"brass"),(3.47,3.04,.026,"deep")]:
        r.box(x,y,3.1,w,.008,d,c)
    for side in (-1,1):
        for k in range(8):
            r.box(x-1.43+k*.40,.031,3.1+side*1.35,.13,.006,.13,"mint",pi/4)
# Reception lettering sits on a physical back-wall board, over the old window.
r.box(0,2.59,-6.88,3.63,1.72,.17,"plum")
r.box(0,2.59,-6.771,3.43,1.55,.078,"rose")
r.box(0,2.59,-6.721,3.25,1.32,.040,"deep")
for x in (-1.37,1.37):
    for i in range(4): r.box(x+(.044*i if x<0 else -.044*i),2.58,-6.692,.024,.68-i*.10,.018,"brass")
# Shallow wood plinth behind the desk gives the stylist clear sight over the counter.
r.rounded(1.78,.86,.12,.009,.129,"plum",0,-5.70)
r.rounded(1.68,.82,.11,.129,.151,"rose",0,-5.70)
r.finish("SalonShell")

v=Batch()
v.rounded(2.57,.78,.18,.01,.10,"plum")
v.rounded(2.48,.74,.17,.10,.93,"jade")
for x in (-.85,0,.85):
    v.box(x,.51,.368,.68,.57,.029,"deep")
    v.box(x,.60,.392,.25,.024,.026,"brass")
v.rounded(2.58,.80,.19,.91,1.021,"brass")
v.rounded(2.54,.79,.17,1.021,1.073,"white")
# Mirror rings are shallow colored geometry, never a real-time reflection.
v.arch(0,1.04,1.84,2.46,-.35,-.13,"plum")
v.arch(0,1.12,1.72,2.29,-.13,-.095,"brass")
v.arch(0,1.19,1.57,2.15,-.095,-.075,"shade")
v.arch(0,1.23,1.46,2.02,-.075,-.059,"glass")
v.box(-.43,2.09,-.048,.047,1.42,.017,"light")
v.box(-.34,2.17,-.048,.022,1.18,.017,"light")
for x in (-1.04,1.04):
    # The side bulbs are carried by a brass-edged post seated on the countertop.
    v.box(x,1.79,-.164,.127,1.44,.18,"plum")
    v.box(x,1.78,-.057,.077,1.43,.034,"brass")
    v.box(x,2.21,-.024,.19,.78,.10,"deep")
    for yy in (1.94,2.20,2.45):
        v.rounded(.145,.125,.045,yy-.085,yy+.085,"cream",x,.032)
for x,y,h,c in [(-.95,1.17,.19,"pink"),(-1.10,1.21,.27,"mint"),(.95,1.18,.21,"rose"),(1.07,1.16,.17,"deep")]:
    v.rounded(.11,.09,.03,1.071,1.071+h,c,x,.18)
    v.rounded(.080,.07,.028,1.069+h,1.117+h,"gold",x,.18)
v.finish("DecoVanity")

d=Batch()
d.rounded(3.14,.98,.37,0,.09,"plum")
d.rounded(3.04,.91,.34,.09,.70,"deep")
d.rounded(3.16,1,.37,.66,.75,"brass")
d.rounded(3.16,.99,.36,.75,.82,"white")
for i in range(13):
    x=-1.08+.18*i
    d.box(x,.37,.456,.09,.49,.052,"jade")
d.rounded(.52,.28,.04,.82,.885,"plum",.93,.04)
d.box(.93,.915,-.005,.46,.13,.053,"shade",-.10)
d.rounded(.27,.24,.06,.82,.861,"brass",-1.07,.11)
d.finish("Reception")

c=Batch()
c.rounded(1.19,1.0,.22,0,.09,"plum")
c.rounded(1.21,1.02,.24,.09,.50,"rose")
c.rounded(1.22,1.02,.24,.50,.547,"brass")
c.rounded(1.12,.91,.18,.54,.678,"pink")
c.arch(0,.53,1.14,.78,-.56,-.32,"plum")
c.arch(0,.598,1.056,.67,-.32,-.24,"pink")
for x in (-.27,0,.27): c.box(x,.87,-.229,.024,.53,.02,"rose")
c.finish("WaitingSeat")

t=Batch()
for x in (-.40,.40):
    for z in (-.28,.28):
        t.rounded(.085,.083,.029,.01,1.15,"brass",x,z)
for y in (.24,.61,1.05):
    t.rounded(1.07,.752,.11,y,y+.074,"deep")
    t.rounded(1.00,.695,.10,y+.074,y+.079,"mint")
for i in range(4):
    x=-.30+.19*i
    t.rounded(.156,.25,.035,1.129,1.194+i*.009,("cream","blush","pink","rose")[i],x,.06)
t.finish("LinenTrolley")

l=Batch()
l.rounded(.54,.54,.23,0,.095,"deep")
l.rounded(.095,.095,.039,.095,1.51,"brass")
l.rounded(.56,.56,.25,1.47,1.53,"plum")
l.rounded(.50,.50,.23,1.53,1.81,"cream")
l.rounded(.45,.45,.20,1.81,1.87,"brass")
l.finish("FloorLamp")

bpy.ops.export_scene.gltf(filepath=str(Path(__file__).with_name("salon-interior.glb")),export_format="GLB",export_vertex_color="ACTIVE")
