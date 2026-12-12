"""Build the mouth regulator. Shared fins and tanks come from ../build_dive_gear.py."""
from pathlib import Path
import math
import bpy

out = Path(__file__).resolve().parent

def reset():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)

def export(name):
    bpy.ops.export_scene.gltf(filepath=str(out / (name + '.glb')), export_format='GLB')

reset()
def mat(name, color):
    m=bpy.data.materials.new(name); m.use_nodes=True; m.diffuse_color=(*color,1)
    m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(*color,1)
    m.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.83
    return m
rubber=mat('Rubber',(.035,.068,.075))
shell=mat('Shell',(.073,.15,.17))
edge=mat('Rim',(.15,.25,.26))
purge=mat('Purge',(.64,.83,.79))
def cylinder(name, pos, radius, length, material, axis='z', n=16):
    x,y,z=pos
    bpy.ops.mesh.primitive_cylinder_add(vertices=n,radius=radius,depth=length,location=(x,-z,y))
    o=bpy.context.object; o.name=name
    o.rotation_euler={'z':(math.pi/2,0,0),'x':(0,math.pi/2,0)}[axis]
    o.data.materials.append(material)
    return o
# +Z faces out; the origin is the lip contact, not the front of the housing.
cylinder('Bite mouthpiece',(0,0,.005),.024,.036,rubber).scale.x=1.22
cylinder('Second stage housing',(0,0,.037),.047,.049,shell)
cylinder('Purge ring',(0,0,.063),.043,.009,edge)
cylinder('Purge button',(0,0,.069),.026,.006,purge)
cylinder('Hose coupling',(-.050,0,.039),.014,.029,edge,'x',10)
cylinder('Strain relief',(-.065,0,.039),.010,.014,rubber,'x',10)
export('mouth-regulator')
