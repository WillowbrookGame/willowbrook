"""Build the three reusable low-poly Willowbrook Town skyline silhouettes."""
from pathlib import Path
from random import Random

import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(__file__).parent
# Silhouette control heights (meters) across a roughly 58 m ridge.
profiles = {
    "shoulder": [0, 3, 7.5, 11, 12.5, 16.0, 17.6, 16.9, 12.3, 9.5, 10.6, 8.3, 3.2, 0],
    "double":   [0, 4, 10, 16.0, 19.7, 18.4, 13.1, 11.2, 14.8, 16.1, 13.4, 9.5, 4.1, 0],
    "coastal":  [0, 3, 6.5, 9, 12.4, 13.1, 12.8, 10.6, 8.0, 6.6, 6.0, 4.1, 1.6, 0],
}
palettes = {
    "shoulder": (.16, .32, .30),
    "double": (.195, .34, .43),
    "coastal": (.18, .36, .26),
}
material = bpy.data.materials.new("Faceted hillside")
material.use_nodes = True
principled = material.node_tree.nodes.get("Principled BSDF")
principled.inputs["Roughness"].default_value = 1.0
color = material.node_tree.nodes.new("ShaderNodeVertexColor")
color.layer_name = "Slope tones"
material.node_tree.links.new(color.outputs["Color"], principled.inputs["Base Color"])

for variant, peaks in profiles.items():
    rng = Random(305 + len(variant))
    verts, faces = [], []
    # The mesh rises off a buried lower edge and shows softer shoulders on both sides.
    factors = [0, .28, .63, 1, .70, .30, 0]
    for row, factor in enumerate(factors):
        y = 5.0 * (row - 3)
        inset = 1.0 - .09 * factor
        for i, peak in enumerate(peaks):
            x = (i/(len(peaks)-1) - .5) * 58 * inset
            rz = rng.uniform(-1.1,1.1) * factor if row != 3 else 0
            z = -1.5 + peak*factor + rz
            verts.append((x+rng.uniform(-.6,.6),y+rng.uniform(-1.8,1.8),z))
    n = len(peaks)
    for row in range(len(factors)-1):
        for i in range(n-1):
            a = row*n+i
            if (row+i)%2:
                faces.extend([(a,a+1,a+n),(a+1,a+n+1,a+n)])
            else:
                faces.extend([(a,a+1,a+n+1),(a,a+n+1,a+n)])
    mesh = bpy.data.meshes.new(variant + " ridge")
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    mesh.materials.append(material)
    colors = mesh.color_attributes.new(name="Slope tones",type="FLOAT_COLOR",domain="CORNER")
    for face in mesh.polygons:
        y = face.center.y
        shade = .94 + .19*(1.0 - min(abs(y)/15, 1.0)) + rng.uniform(-.085,.085)
        base = palettes[variant]
        for index in face.loop_indices:
            colors.data[index].color = (*(c*shade for c in base),1)
    obj = bpy.data.objects.new(variant.capitalize() + " ridge",mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(out / (variant+".glb")),export_format="GLB",
                              use_selection=True,export_animations=False)
    bpy.data.objects.remove(obj,do_unlink=True)
