"""Shared vertex-painted Blender primitives, in metres on the Godot axes."""
from math import cos, sin
from functools import lru_cache
import bpy
from mathutils import Vector as V
from build_bugs import Part, angles

UP=V((0,1,0))


def ring(t,r=1):
    return V((r*cos(t),0,r*sin(t)))


@lru_cache(None)
def rgb(c):
    return [((int(c[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4)]


class Batch(Part):
    def finish(self):
        # Use point colors. Weld identical painted vertices within each batch.
        indexes, points, colors, faces = {}, [], [], []
        for face, color in zip(self.faces,self.paint):
            row = []
            for j in face:
                p = tuple(round(a,4) for a in self.verts[j])
                key = (p,color)
                if key not in indexes:
                    indexes[key] = len(points)
                    points.append(p)
                    colors.extend(rgb(color)+[1])
                if indexes[key] not in row:
                    row.append(indexes[key])
            if len(row)>=3:
                faces.append(row)
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(points,[],faces)
        mesh.validate()
        layer = mesh.color_attributes.new(name="Pigment", type="BYTE_COLOR",domain="POINT")
        layer.data.foreach_set("color", colors)
        obj = bpy.data.objects.new(self.name,mesh)
        bpy.context.collection.objects.link(obj)
        print(self.name,len(mesh.vertices),len(mesh.polygons))

    def disk(self, at, rx, rz, c, n=32, inner=0):
        rim = [V(at)+V((rx*cos(t),0,rz*sin(t))) for t in angles(n)]
        core = [V(at).lerp(p,inner) for p in rim]
        self.strip(rim,core,c)

    def gem(self, at, w, h, color, n=6):
        at=V(at)
        rim = [at+ring(t,w) for t in angles(n)]
        for j,p in enumerate(rim):
            for d in [-1,1]:
                self.face([p,rim[j-1],at+UP*(d*h)],color)

    def box(self, at, size, c):
        x,y,z=at
        w,h,d=[a/2 for a in size]
        bottom = [(x+i*w,y-h,z+j*d) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
        top = [(x,y+h,z) for x,_,z in bottom]
        self.strip(bottom,top,c)
        self.face(top,c)
        self.face(bottom,c)
