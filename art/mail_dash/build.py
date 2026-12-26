"""Blender 5, run in background. A single mesh per prop with a shared vertex palette."""
import bpy, math, os
from math import sin, cos, pi
from pathlib import Path
bpy.ops.wm.read_factory_settings(use_empty=True)
base = Path(__file__).resolve().parents[2]
out = base/'game'/'mail_dash'
mat=bpy.data.materials.new('Gouache')
mat.use_nodes=True
nodes=mat.node_tree.nodes
vc=nodes.new('ShaderNodeVertexColor')
vc.layer_name='Col'
mat.node_tree.links.new(vc.outputs[0],nodes.get('Principled BSDF').inputs[0])
mat.diffuse_color=(1,1,1,1)
iv='fff3cf'; w='fffdf6'; red='f24844'; ink='243455'; glass='316787'; sun='ffb32b'; lime='91d648'
blue='258bc4'; pink='ff8293'; tea='16aca0'; wood='ac6147'; dark='783847'; navy='183652'
verts=[];faces=[];colors=[]
def color(c):
 return tuple((int(c[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
def face(points,c):
 off=len(verts)
 verts.extend((x,-z,y) for x,y,z in points)
 faces.append(list(range(off,len(verts))))
 colors.extend([color(c)]*len(points))
def box(x,y,z,a,b,d,c,angle=0,lean=0):
 v=[]
 for i,j,k in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]:
  u=i*a*.5;t=j*b*.5;s=k*d*.5
  v.append((x+u*cos(angle)-t*sin(angle),y+t*cos(angle)+u*sin(angle)+s*lean,z+s))
 for f in ((3,2,1,0),(4,5,6,7),(0,1,5,4),(2,3,7,6),(1,2,6,5),(3,0,4,7)):
  face([v[i] for i in f],c)
def globe(x,y,z,a,b,d,c,n=8,levels=5):
 def p(i,j):
  t=i*pi*2/n;v=pi*(j/levels-.5)
  return (x+a*cos(v)*cos(t),y+b*sin(v),z+d*cos(v)*sin(t))
 for j in range(levels):
  for i in range(n):
   pts=[p(i,j),p(i,j+1),p(i+1,j+1),p(i+1,j)]
   if j==0: pts=pts[:3]
   elif j==levels-1: pts.pop(1)
   face(pts,c[i%len(c)] if isinstance(c,list) else c)
def end(name):
 m=bpy.data.meshes.new(name)
 m.from_pydata(verts,[],faces)
 m.materials.append(mat)
 attr=m.color_attributes.new(name='Col',type='BYTE_COLOR',domain='POINT')
 for v,c in zip(attr.data,colors):v.color=c
 o=bpy.data.objects.new(name,m)
 bpy.context.collection.objects.link(o)
 verts.clear();faces.clear();colors.clear()
def envelope(x,y,z,s,c=w,seal=red):
 box(x,y,z,s,.65*s,.11*s,c)
 for k in [-1,1]:
  box(x+k*s*.215,y+s*.11,z+s*.064,.54*s,.045*s,.024*s,wood,-k*-.6)
 globe(x,y-.042*s,z+.08*s,.112*s,.112*s,.042*s,seal,8,4)
def wing(x,y,z,s):
 for k in [-1,1]:
  for j in range(3):
   box(x+k*s*(.46+j*.07),y+s*(j-1)*.145,z,(.25+j*.105)*s,.118*s,.08*s,iv,k*.15)
envelope(0,0,0,.74,'ffe24b')
end('Letter')
box(0,0,0,.92,.8,.77,sun)
box(0,.05,0,.95,.15,.79,red)
box(0,0,0,.17,.82,.81,red)
envelope(.15,.12,.43,.48)
for k in (-1,1):box(k*.15,.47,0,.29,.12,.2,red,k*.42)
wing(0,.12,0,1.16)
end('Package')
for k in (-1,1):
 box(k*.96,1.7,0,.22,3.4,.44,tea)
 box(k*.96,.15,0,.38,.3,.65,navy)
 for j in range(4):box(k*.96,.6+j*.62,0,.24,.26,.46,iv)
box(0,3.24,0,2.38,.47,.54,tea)
box(0,3.48,0,2.48,.09,.6,sun)
wing(0,3.27,.32,1.18)
envelope(0,3.26,.39,1.05)
box(0,.018,0,2,.035,1.9,tea)
for k in (-1,1):box(k*.22,.04,0,.52,.04,.16,w)
end('Gate')
for name in ['Hop','Duck']:
 low=name=='Hop'
 basey=.54 if low else 1.68
 for k in [-1,1]:
  box(.95*k,basey*.54,0,.13,basey*1.08,.22,ink)
  box(.95*k,.08,0,.32,.16,.63,ink)
  globe(.95*k,basey+.35,0,.12,.12,.12,sun)
 box(0,basey,0,2.25,.63,.24,red if low else blue)
 for i in (-1,1):
  for j in [-1,1]:
   box(i*.87+j*.09,basey,.135,.12,.62,.035,iv,-.35)
  box(i*.18,basey,.15,.53,.15,.035,w,(-1 if low else 1)*i*.58)
 end(name)
for name,coat in [('Van',red),('Cart',tea),('Depot',blue)]:
 box(0,.36,0,1.87,.38,3.12,ink)
 box(0,1.35,-.2,2.04,1.84,2.65,coat)
 box(0,1.49,1.08,1.97,1.22,.64,coat)
 box(0,1.62,1.41,1.72,.65,.06,glass)
 box(0,1.93,1.456,1.63,.05,.038,'92e3e6')
 box(0,1.65,1.47,.07,.64,.075,ink)
 box(0,.86,1.36,2.03,.68,.85,coat)
 box(0,.43,1.71,2.13,.17,.32,iv)
 box(0,.81,1.79,.96,.3,.085,ink)
 for k in [-1,1]:
  box(k*.99,1.44,.06,.09,.25,2.65,iv)
  box(k*.78,.85,1.81,.34,.26,.08,'fff29d')
  box(k*1.08,1.61,1.18,.15,.28,.17,ink)
  for z in [-.92,1]:
   globe(k*.91,.35,z,.2,.4,.41,ink,10,6)
   globe(k*1.075,.35,z,.06,.2,.2,iv)
 box(0,2.26,-.02,2.07,.14,3,iv)
 wing(0,2.44,.72,.93)
 envelope(0,2.44,.8,.89,sun)
 if name=='Depot':
  for k in [-1,1]:
   box(1.64*k,.36,.78,.88,.72,.89,sun)
   box(1.64*k,.36,.78,.15,.76,.91,red)
  for i in range(15):
   for j in range(2):box((i-7)*.31,.013,2.3+j*.31,.31,.026,.31,w if (i+j)%2 else ink)
 end(name)
box(0,1.06,0,2.18,.18,6,tea,0,-.33)
for k in (-1,1):box(k,1.14,0,.14,.08,6,sun,0,-.33)
for j in [-2,0,2]:
 for k in (-1,1):box(k*.25,1.19-j*.33,j,.47,.05,.27,iv,0,-.33)
end('Ramp')
box(0,.94,0,2.12,1.88,12,blue)
box(0,1.94,0,2.21,.12,12,iv)
for k in (-1,1):
 box(k,2.017,0,.11,.06,12,sun)
 for j in [-5,-3,3,5]:globe(k,.31,j,.13,.32,.32,ink)
end('Roof')
for i in range(4):
 box(0,0,0,.47,.09,1.29,[red,blue,tea,pink][i])
 box(0,.005,0,.19,.1,1.26,sun)
 for k in [-1,1]:
  box(0,.046,k*.61,.46,.14,.24,iv)
  for j in [-1,1]:globe(j*.19,-.09,k*.43,.079,.084,.084,ink)
 end('Board'+str(i))
for i,c in enumerate([pink,lime,blue,sun,red]):
 globe(0,0,0,.57,.57,.32,c,12,8)
 for k in [-1,1]:box(k*.1,0,.33,.21,.43,.05,iv,-.38)
 box(0,.14,.345,.42,.12,.06,iv)
 wing(0,0,0,1.1)
 end('Power'+str(i))
for i,c in enumerate(['ffad70','7edbce','ffd867','e77878','8aa5dc','f692b5']):
 roof=[red,tea,blue,red,navy,'a66697'][i]
 h=5.2+i%3*1.18
 box(0,h*.5,0,6.5,h,6.86,c)
 box(0,.2,0,6.65,.4,7,wood)
 box(0,2.95,0,6.66,.18,7,iv)
 for k in [-1,1]:
  box(k*3.12,h*.5,3.44,.22,h,.1,iv)
  box(k*1.73,h+.6,0,3.95,.29,7.5,roof,-k*.41)
  box(k*1.67,h+.56,3.63,3.79,.18,.3,w,-k*.41)
 box(0,h-.02,0,7,.22,7.24,roof)
 for k in [1,-1]:face([(-3.2,h,3.48*k),(3.2,h,3.48*k),(0,h+1.39,3.48*k)][::k],iv)
 globe(0,h+.54,3.5,.33,.33,.06,glass,8,4)
 box(2.25,h+1,1,.6,1.7,.62,wood)
 box(2.25,h+1.88,1,.78,.22,.78,iv)
 for x in [-2,0,2]:
  for y in [1.39,h-1.18]:
   box(x,y,3.47,1.47,1.86,.14,iv)
   box(x,y,3.57,1.22,1.58,.08,glass if i%3!=1 else 'ffdf98')
   box(x,y,3.65,.08,1.63,.06,w)
   box(x,y+.23,3.64,1.24,.07,.04,w)
   box(x,y-.89,3.62,1.57,.16,.38,roof)
   if y>2 and i%2==0:
    for j in range(3):globe(x+.42*(j-1),y-.69,3.79,.29,.21,.19,lime if j!=1 else pink,6,4)
 for j in range(13):
  ac=iv if j%2 else roof
  box((j-6)*.49,2.68,3.93,.49,.13,1.09,ac,0,-.35)
  box((j-6)*.49,2.38,4.45,.49,.24,.1,ac)
 end('Shop'+str(i))
for i,c in enumerate(['66b95a','379483','f29d42','695699','e8fafc','f48eb6']):
 box(0,1.6,0,.43,3.2,.43,wood)
 for k in [-1,1]:
  box(.46*k,2.4,0,.28,1.5,.28,wood,-.62*k)
  globe(k*.71,3.3,0,1.06,1.22,1.21,c,7,5)
 globe(0,4.35,0,1.33,1.63,1.43,c if i!=0 else '97d84b',8,5)
 for j in [-1,0,1]:globe(j*.51,.43,.4,.68,.58,.77,c,6,4)
 end('Tree'+str(i))
for j in [-1,0,1]:globe(2.2*j,-abs(j)*.44,0,2.45,2.2-abs(j),1.98,w,7,5)
end('Cloud')
for i,c in enumerate([red,tea,pink,sun]):
 globe(0,0,0,2.65,3.11,2.65,[c,iv],12,8)
 for j in [-1,1]:box(j*.51,-3,0,.08,2,.08,wood,-j*.12)
 box(0,-3.8,0,1.22,.84,1.24,wood)
 box(0,-3.5,0,1.31,.14,1.35,sun)
 end('Balloon'+str(i))
box(0,1.76,0,.13,3.52,.13,navy)
box(0,.32,0,.26,.64,.26,navy)
box(0,3.58,0,.43,.69,.43,'fff495')
for y in [3.25,3.97]:box(0,y,0,.61,.12,.61,navy)
globe(0,4.1,0,.14,.16,.14,sun)
end('Lamp')
for k in [-1,1]:box(k*3.55,2.78,0,.14,5.56,.14,wood)
for i in range(17):
 x=(i-8)*.43;y=4.86+.055*x*x
 box(x,y,0,.46,.045,.05,iv,.11*x)
 face([(x-.2,y,0),(x,y-.49,0),(x+.2,y,0)],[pink,iv,tea,sun,red][i%5])
end('Flags')
for k in range(6):
 a=k*pi/3
 box(1.27*sin(a),4.1+1.27*cos(a),0,.54,3,.13,iv,-a)
globe(0,4.1,.13,.41,.41,.24,red)
end('Sails')
box(0,2,0,2.43,4,2.46,iv)
globe(0,4,0,1.78,1.16,1.66,red)
box(0,.94,1.26,.86,1.88,.18,wood)
end('Mill')
for k in [-1,1]:box(k*1.75,.37,0,.16,.74,.16,iv)
for y in [.25,.62]:box(0,y,0,4,.11,.11,iv)
end('Fence')
# Region silhouettes and power-up signs
for name,coat in [('Barn','d84637'),('Lodge','5b87ae')]:
 box(0,1.68,0,6.9,3.35,5.5,coat)
 for d in [-1,1]:
  box(d*1.79,4.1,0,4.12,.27,6.12,iv if name=='Lodge' else ink,-d*.49)
  face([(-3.48,3.33,2.76*d),(3.48,3.33,2.76*d),(0,5.15,2.76*d)][::d],coat)
  box(3.34*d,1.82,2.78,.24,3.64,.18,iv)
  box(d*2.47,1.89,2.79,1.15,1.19,.12,iv)
  box(d*2.47,1.89,2.9,.93,.95,.11,sun)
  box(d*2.47,1.89,2.99,.1,.95,.07,wood)
 box(0,1.3,2.79,2.94,2.6,.15,iv)
 box(0,1.21,2.9,2.64,2.42,.12,wood)
 for d in [-1,1]:box(0,1.21,3.02,3.45,.16,.11,iv,d*.74)
 globe(0,3.8,2.86,.44,.44,.08,iv)
 globe(0,3.8,2.93,.31,.31,.08,glass)
 end(name)
for x,y in [(-1,.65),(1,.65),(0,1.94)]:
 box(x,y,0,1.94,1.27,1.5,'ffbf39')
 for k in [-1,1]:
  box(x+.53*k,y,0,.13,1.3,1.54,wood)
end('Hay')
for i in range(8):
 x=(i*5%8-4)*.6
 for k in [-1,1]:
  globe(x,.23,k*.77,.63,.33,.82,'679f49',6,4)
  globe(x,.42,k*.77,.24,.18,.22,[pink,sun,iv,red][i%4],6,4)
end('Hedge')
for j in range(5):
 box(0,.44+j*.74,0,.34,.95,.36,'c58855',-.14)
for k in range(6):
 a=pi*k/3
 def leaf(u,v,h):return (u*cos(a)+v*sin(a),h,u*sin(a)-v*cos(a))
 for d in [-1,1]:
  face([leaf(0,0,3.7),leaf(1,.47*d,4.3),leaf(2.12,0,3.35),leaf(1,0,4.5)],['45ad71','7bd960'][k%2])
 globe(.39*cos(a),3.56,.39*sin(a),.25,.26,.25,wood,6,4)
end('Palm')
for k in [1,-1]:
 box(k*.32,1.73,0,.06,3.41,.08,iv,-k*.25)
 box(k*.76,3.49,0,.42,.12,.41,sun)
box(0,2.57,0,2.2,.38,1.63,navy)
box(0,3.16,0,1.95,.89,1.48,glass)
for i in range(5):box(i*.46-.92,3.14,.76,.085,.93,.09,iv)
box(0,3.76,0,2.48,.27,2.02,red)
box(0,4.48,0,.08,1.33,.08,iv)
globe(0,5.1,0,.18,.18,.18,sun)
end('Tower')
for d in [-1,1]:
 for j in range(4):
  box(d*(.53+j*.04),.12+j*.18,0,.19,.19,.19,[tea,iv,sun,iv][j])
globe(0,.58,0,.56,.56,.28,pink,10,6)
end('Beacon')
for j in range(5):
 s=.78+j*.047
 box(0,.17+j*.24,0,s,.2,s,red if j%2==0 else iv)
globe(0,1.42,0,.59,.53,.6,w)
globe(0,1.52,.49,.23,.21,.21,sun)
end('Snowman')
for j in range(6):
 t=j*math.pi/3
 x,z=math.cos(t)*.41,math.sin(t)*.41
 face([(x-.18,.18,z-.14),(x+.18,.18,z+.14),(x*1.8,1+j*.23,z*1.8)],['71e5ff','fa95ef','ae82ff'][j%3])
end('Crystal')
bpy.ops.export_scene.gltf(filepath=str(out/'post.glb'),export_format='GLB',export_yup=True,export_vertex_color='ACTIVE',export_all_vertex_colors=True)
for i,o in enumerate(sorted(bpy.context.scene.objects,key=lambda x:x.name)):
 o.location=((i%7)*10,(i//7)*12,0)
bpy.ops.wm.save_as_mainfile(filepath=str(base.parent/'Air Mail Dash.blend'))
