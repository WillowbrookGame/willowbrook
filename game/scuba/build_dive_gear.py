"""Blender 5.3. Shared Reef and Island Dive Shop equipment in avatar rest space.

Run blender -b --factory-startup --python-exit-code 1 -P game/scuba/build_dive_gear.py
Dimensions below are thousandths of a Godot unit, with Y up and +Z forward.
"""
from math import cos, sin, tau, copysign
from pathlib import Path

import bpy
import bmesh

ROOT = Path(__file__).resolve().parent
INK, NAVY, SLATE = '11243a', '1d3951', '345876'
OCEAN, SURF, FOAM = '05669a', '06bac6', '76f4df'
GOLD, SUN, ICE = 'ec8622', 'ffca32', 'fff6cd'
STEEL, SILVER = '6d97ac', 'bfe1e3'


def ring(x, y, z, rx, rz, n=12, power=1):
    def curve(v):
        return copysign(abs(v) ** power, v)
    return [(x + rx*curve(cos(tau*i/n)), y, z + rz*curve(sin(tau*i/n))) for i in range(n)]


class Gear:
    """Join closed cross sections into a single flat-shaded vertex-color surface."""
    def __init__(self):
        self.points, self.faces, self.colors = [], [], []

    def vertices(self, points):
        start = len(self.points)
        self.points.extend((x/1000, -z/1000, y/1000) for x, y, z in points)
        return list(range(start, len(self.points)))

    def face(self, ids, color):
        self.faces.append(ids)
        self.colors.append(color)

    def loft(self, sections, colors):
        rows = [self.vertices(section) for section in sections]
        if isinstance(colors, str):
            colors = [colors] * (len(rows)-1)
        for a, b, color in zip(rows[:-1], rows[1:], colors, strict=True):
            for i in range(len(a)):
                self.face([a[i-1], a[i], b[i], b[i-1]], color)
        self.face(rows[0], colors[0])
        self.face(rows[-1][::-1], colors[-1])

    def block(self, x, y, z, w, h, d, color, bevel=0):
        def corners(t):
            return [(x+sx*(w/2-t), y+sy*(h/2-t)) for sx, sy in [(-1,-1),(1,-1),(1,1),(-1,1)]]
        rows = [(-d/2, bevel), (d/2, bevel)]
        if bevel:
            rows[1:1] = [(-d/2+bevel, 0), (d/2-bevel, 0)]
        self.loft([[(u,v,z+depth) for u,v in corners(t)] for depth,t in rows], color)

    def pin(self, x, y, z, radius, length, color, axis='x', n=10):
        def section(k):
            return [(x+k,y+a,z+b) if axis == 'x' else (x+a,y+b,z+k)
                    for a,_,b in ring(0,0,0,radius,radius,n)]
        self.loft([section(-length/2), section(length/2)], color)

    def export(self, filename, name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.points, [], self.faces)
        mesh.update()
        palette = mesh.color_attributes.new(name='Palette', type='BYTE_COLOR', domain='CORNER')
        for face, color in zip(mesh.polygons, self.colors, strict=True):
            rgba = tuple(int(color[i:i+2],16)/255 for i in (0,2,4)) + (1,)
            for ix in face.loop_indices:
                palette.data[ix].color_srgb = rgba
        mesh.color_attributes.active_color = palette
        bm = bmesh.new()
        bm.from_mesh(mesh)
        assert all(e.is_manifold for e in bm.edges), name
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(mesh)
        bm.free()
        mat = bpy.data.materials.new(name+'Palette')
        mat.use_backface_culling = True
        shader = mat.node_tree.nodes.get('Principled BSDF')
        shader.inputs['Roughness'].default_value = .78
        attr = mat.node_tree.nodes.new('ShaderNodeVertexColor')
        attr.layer_name = 'Palette'
        mat.node_tree.links.new(attr.outputs['Color'], shader.inputs['Base Color'])
        mesh.materials.append(mat)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        mesh.calc_loop_triangles()
        print(f'{name}: {len(mesh.loop_triangles)} triangles')
        bpy.ops.export_scene.gltf(filepath=str(ROOT/filename), export_format='GLB',
                                  export_vertex_color='ACTIVE', export_yup=True)


def flipper():
    fin = Gear()
    # A continuous cupped blade with flexible channels, rail guards, a pair
    # of swept stripes and a shallow notch. Both faces show during a kick.
    cols = [(-1,1),(-.94,5),(-.81,3),(-.70,0),(-.52,0),(-.39,4),
            (-.27,0),(0,-2),(.27,0),(.39,4),(.52,0),(.70,0),(.81,3),(.94,5),(1,1)]
    # distance along foot, half width, height, sweep, corner trim
    profile = [(50,48,0,0,0),(87,54,-1,0,0),(110,51,-3,2,0),(135,53,-7,12,0),
               (145,55,-9,12,0),(156,57,-11,12,0),(211,67,-20,7,0),
               (250,72,-25,-6,0),(269,73,-26,-13,1),(283,72,-25,-16,9),
               (289,71,-24,-16,14)]
    surfaces = []
    for face in (1,-1):
        grid = []
        for z,w,y,sweep,trim in profile:
            grid.append(fin.vertices([(u*w, y+face*(4+ridge*.66)+u*u*4,
                                       z+sweep*(1-abs(u))-trim*abs(u)**10) for u,ridge in cols]))
        surfaces.append(grid)
        for i,(a,b) in enumerate(zip(grid,grid[1:])):
            for j in range(len(cols)-1):
                edge = min(j,len(cols)-2-j)
                color = [NAVY,OCEAN,FOAM,SURF,OCEAN,SURF,SURF][edge]
                if i<2 and edge>1: color = OCEAN
                if i==3 and edge>1: color = ICE
                if i==4 and edge>1: color = OCEAN
                if i==7 and edge>1: color = FOAM
                if i==8 and edge>1: color = SUN
                if i==9: color = NAVY
                fin.face([a[j],a[j+1],b[j+1],b[j]],color)
    top, bottom = surfaces
    for a,b in [(top[0],bottom[0]),(top[-1],bottom[-1])] + [
            ([r[i] for r in top],[r[i] for r in bottom]) for i in [0,-1]]:
        for j in range(1,len(a)):
            fin.face([a[j-1],a[j],b[j],b[j-1]], NAVY)

    # The recessed opening is shaped around the ankle and wraps the sneaker.
    levels = [(-12,55,85,2),(-7,63,92,2),(5,64,94,2),(11,64,93,2),
              (26,62,90,1),(42,58,83,-3),(53,55,69,-13),(61,54,56,-24),
              (66,54,54,-26),(71,51,51,-26),(71,43,43,-26),(32,40,40,-26)]
    fin.loft([ring(0,y,z,w,d,16,.72) for y,w,d,z in levels],
             [INK,NAVY,SURF,NAVY,NAVY,OCEAN,NAVY,SURF,FOAM,INK,INK])
    # Instep strap with inset pin fasteners.
    fin.loft([[(x,y+dy,z+dz) for dy,dz in [(-3,-9),(3,-9),(3,9),(-3,9)]]
              for x,y,z in [(-60,33,36),(-46,51,38),(-27,57,40),(0,59,40),
                            (27,57,40),(46,51,38),(60,33,36)]], SUN)
    for s in (-1,1):
        fin.pin(s*60,33,36,13,10,INK)
        fin.pin(s*66,33,36,8,4,GOLD)
        fin.pin(s*68,33,36,5,2,SUN)
    fin.block(0,43,-87,34,14,10,SUN,3)
    # The chase camera sees the undersides, especially at full extension.
    for z, width, tint in [(-48,31,OCEAN),(-19,40,SLATE),(10,40,SLATE),(39,34,OCEAN)]:
        fin.loft([[(x, y, z+offset+dz) for y,dz in [(-16,-5),(-11,-5),(-11,5),(-16,5)]]
                  for x,offset in [(-width,-5),(0,6),(width,-5)]], tint)
    fin.export('reef_kit/molded-dive-fin.glb','LagoonFin')


def pack():
    tank = Gear()
    # Tank origin at the bottom of the back pad. +Z faces away from the diver.
    tank.block(0,83,9,164,142,34,NAVY,8)
    tank.block(0,84,24,184,113,18,SLATE,6)
    for side in (-1,1):
        # Straps wrap over the jacket shoulder and around the ribs back to the pad.
        strap = [(63,126,12),(72,178,-17),(72,193,-52),(72,190,-94),
                 (67,168,-141),(65,125,-159),(70,85,-155),(84,71,-142),
                 (115,67,-104),(122,67,-61),(101,67,-17),(68,67,9)]
        sections = []
        for i,(x,y,z) in enumerate(strap):
            a = strap[max(0,i-1)]
            b = strap[min(len(strap)-1,i+1)]
            if i < 7:
                dy, dz = b[1]-a[1], b[2]-a[2]
                length = (dy**2+dz**2)**.5
                sections.append([(side*(x+u*15),y+v*dz/length*6,z-v*dy/length*6)
                                 for u,v in [(-1,-1),(1,-1),(1,1),(-1,1)]])
            else:
                dx, dz = b[0]-a[0], b[2]-a[2]
                length = (dx**2+dz**2)**.5
                sections.append([(side*(x+u*dz/length*6),y+v*13,z-u*dx/length*6)
                                 for u,v in [(-1,-1),(1,-1),(1,1),(-1,1)]])
        tank.loft(sections,[NAVY,NAVY,SLATE,NAVY,NAVY,INK,NAVY,NAVY,NAVY,SLATE,NAVY])
        tank.block(side*65,125,-161,34,31,16,SLATE,4)
        tank.block(side*65,125,-170,24,13,6,SUN,2)
        # Rounded aluminium cylinders with protective boots and two retaining bands.
        x = side*47
        levels = [(0,33),(5,41),(15,43),(21,42),(23,40),(104,40),
                  (112,38),(119,33),(125,24),(128,14),(134,14)]
        tank.loft([ring(x,y,64,r,r,16) for y,r in levels],
                  [INK,NAVY,SURF,GOLD,SUN,SUN,SUN,GOLD,STEEL,SILVER])
        for y,h,r,c in [(32,14,43,NAVY),(84,14,43,NAVY),(100,7,41,ICE),
                         (68,6,41,OCEAN),(54,14,41,SURF)]:
            tank.loft([ring(x,y+k,64,w,w,16) for k,w in [(0,r-2),(2,r),(h-2,r),(h,r-2)]],c)
        tank.pin(side*66,137,64,9,38,STEEL)
        tank.pin(side*85,137,64,12,14,NAVY)
        tank.pin(side*93,137,64,8,5,SURF)
    tank.pin(0,137,64,8,106,SILVER)
    tank.pin(0,137,64,12,30,NAVY)
    for y in (39,91):
        tank.block(0,y,103,96,14,10,NAVY,3)
    tank.block(0,65,107,22,63,12,INK,4)
    tank.pin(0,65,115,23,10,NAVY,'z',12)
    tank.pin(0,65,121,18,5,OCEAN,'z',12)
    # A little four-point glint on the center buckle.
    tank.loft([[(x,65+y,z) for x,y in [(0,16),(4,5),(14,0),(4,-5),
                                         (0,-16),(-4,-5),(-14,0),(-4,5)]]
               for z in (123,126)], ICE)
    tank.export('rigs/reef-twin-tank.glb','LagoonTanks')


flipper()
pack()
