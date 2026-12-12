"""Small deterministic binary glTF writer for the Willowbrook fish rigs."""
import json
import struct
import zlib
from math import sin, cos, pi

import numpy as np


def png(rgb):
    def chunk(kind, data):
        return (struct.pack(">I", len(data)) + kind + data
                + struct.pack(">I", zlib.crc32(kind + data)))

    h, w, _ = rgb.shape
    pixels = b"".join(b"\0" + row.tobytes() for row in rgb)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(pixels, 9)) + chunk(b"IEND", b""))


def quaternion(x, y, z):
    """XYZ angles, degrees."""
    a, b, c = (v * pi / 360 for v in (x, y, z))
    i, j, k = sin(a), sin(b), sin(c)
    u, v, w = cos(a), cos(b), cos(c)
    return (i*v*w - u*j*k, u*j*w + i*v*k, u*v*k - i*j*w, u*v*w + i*j*k)


def save(path, vertices, triangles, bones, clips, texture):
    data = bytearray()
    views, accessors, animations = [], [], []

    def view(raw):
        data.extend(b"\0" * (-len(data) % 4))
        views.append(dict(buffer=0, byteOffset=len(data), byteLength=len(raw)))
        data.extend(raw)
        return len(views) - 1

    def array(values, shape, dtype="<f4", bounds=False):
        a = np.asarray(values, dtype=dtype)
        entry = dict(bufferView=view(a.tobytes()), count=len(a), type=shape,
                     componentType={"<f4": 5126, "<u2": 5123, "u1": 5121}[dtype])
        if bounds:
            entry.update(min=a.min(axis=0).tolist(), max=a.max(axis=0).tolist())
        accessors.append(entry)
        return len(accessors) - 1

    pos, normals, uv, colors, joints, weights = zip(*vertices)
    srgb = np.array(colors) / 255
    linear = np.where(srgb <= .04045, srgb / 12.92, ((srgb + .055) / 1.055) ** 2.4)
    attrs = dict(POSITION=array(pos, "VEC3", bounds=True), NORMAL=array(normals, "VEC3"),
                 TEXCOORD_0=array(uv, "VEC2"), COLOR_0=array(linear, "VEC3"),
                 JOINTS_0=array(joints, "VEC4", "u1"), WEIGHTS_0=array(weights, "VEC4"))
    primitive = dict(attributes=attrs, material=0,
                     indices=array(np.ravel(triangles), "SCALAR", "<u2"))

    # Bones are specified at world-space pivots, all in a neutral +Z pose.
    nodes, inverses = [], []
    for name, parent, pivot in bones:
        local = pivot.copy()
        if parent is not None:
            nodes[parent].setdefault("children", []).append(len(nodes))
            local -= bones[parent][2]
        nodes.append(dict(name=name, translation=local.tolist()))
        inverse = np.eye(4)
        inverse[3, :3] = -pivot  # glTF stores matrices column first
        inverses.append(inverse)
    nodes.append(dict(name=path.stem, mesh=0, skin=0))
    skin = dict(joints=list(range(len(bones))), skeleton=0,
                inverseBindMatrices=array(inverses, "MAT4"))

    for name, duration, poses in clips:
        times = array(np.linspace(0, duration, len(poses))[:, None], "SCALAR", bounds=True)
        channels, samplers = [], []
        for bone in poses[0]:
            rotations = [quaternion(*pose[bone]) for pose in poses]
            channels.append(dict(sampler=len(samplers), target=dict(node=bone, path="rotation")))
            samplers.append(dict(input=times, output=array(rotations, "VEC4")))
        animations.append(dict(name=name, channels=channels, samplers=samplers))

    image = dict(bufferView=view(png(texture)), mimeType="image/png", name=path.stem + "_paint")
    paint = dict(baseColorTexture=dict(index=0), metallicFactor=0, roughnessFactor=.72)
    doc = dict(asset=dict(version="2.0", generator="Willowbrook fish studio"), scene=0,
               scenes=[dict(nodes=[0, len(bones)])], nodes=nodes, animations=animations,
               skins=[skin], meshes=[dict(primitives=[primitive])],
               materials=[dict(name="Enamel", pbrMetallicRoughness=paint)],
               textures=[dict(source=0, sampler=0)], images=[image],
               samplers=[dict(wrapS=33071, wrapT=33071, magFilter=9729, minFilter=9987)],
               buffers=[dict(byteLength=len(data))], bufferViews=views, accessors=accessors)
    header = json.dumps(doc, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    data.extend(b"\0" * (-len(data) % 4))
    path.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, 28 + len(header) + len(data),
                                 len(header), b"JSON") + header
                     + struct.pack("<I4s", len(data), b"BIN\0") + data)
