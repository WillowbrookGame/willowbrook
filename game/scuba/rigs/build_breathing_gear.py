"""Build a hose-free Reef tank variant and the original low-poly mouth regulator."""
from pathlib import Path
import math
import bpy
import bmesh

out = Path(__file__).resolve().parent
source = out.parents[1] / 'town_assets/scuba-starter/twin-scuba-tank-rig.glb'

def reset():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)

def export(name):
    bpy.ops.export_scene.gltf(filepath=str(out / (name + '.glb')), export_format='GLB')

reset()
bpy.ops.import_scene.gltf(filepath=str(source))
mesh, = [o for o in bpy.context.scene.objects if o.type == 'MESH']
# Weld adjacency by position without touching UVs/normals on the surviving faces.
# The baked hose and hanging gauge are disconnected parts of the CC0 tank mesh.
faces = mesh.data.polygons
groups = {}
for face in faces:
    for index in face.vertices:
        v=mesh.matrix_world @ mesh.data.vertices[index].co
        groups.setdefault((face.material_index, tuple(round(n, 5) for n in v)), []).append(face.index)
positions = {}
for key, linked in groups.items():
    for index in linked:
        positions.setdefault(index, []).append(key)
seen=set(); remove=set(); removed_parts=0
for seed in faces:
    if seed.index in seen: continue
    component=[seed.index]; seen.add(seed.index)
    xmax=-math.inf
    for index in component:
        for key in positions[index]:
            xmax=max(xmax,key[1][0])
            for adj in groups[key]:
                if adj not in seen:
                    component.append(adj); seen.add(adj)
    material=mesh.data.materials[seed.material_index].name.split('.')[0]
    if (material=='dark' and xmax>.40) or (material=='pale' and xmax>.30):
        remove.update(component); removed_parts+=1
if removed_parts!=2: raise RuntimeError(f'Expected to remove the baked hose and gauge, got {removed_parts}')
bm=bmesh.new()
bm.from_mesh(mesh.data); bm.faces.ensure_lookup_table()
bmesh.ops.delete(bm, geom=[bm.faces[i] for i in remove], context='FACES')
bm.to_mesh(mesh.data); bm.free()
mesh.name='ReefTwinTank'
export('reef-twin-tank')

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
