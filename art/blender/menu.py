# Level map props. Reference: concepts/r1/12-map-ground.png. Layout (Godot x, z): art/menu_layout.json.
# Run: blender --background --factory-startup --python $PWD/art/blender/menu.py [-- name ...]
import json
import math
import sys
import bmesh
from mathutils import Vector
sys.path.insert(0, '/home/pxm/projects/games/gaikin-vr/art/blender')
from lib import *  # noqa
from lib import _obj

L = json.load(open('/home/pxm/projects/games/gaikin-vr/art/menu_layout.json'))


def gz(x, z, y=0.0):
    return Vector((x, -z, y))


def catmull(pts, per=12):
    out = []
    p = [pts[0]] + pts + [pts[-1]]
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
        for k in range(per):
            t = k / per
            out.append(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t ** 3))
    out.append(pts[-1])
    return out


def tube(name, material, path, r, seg=16):
    bm = bmesh.new()
    rings = []
    up = Vector((0, 0, 1))
    for i, c in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        n = up.cross(t).normalized()
        b = t.cross(n).normalized()
        rings.append([bm.verts.new(c + (n * math.cos(a) + b * math.sin(a)) * r)
                      for a in [math.tau * j / seg for j in range(seg)]])
    for a, b in zip(rings, rings[1:]):
        for j in range(seg):
            bm.faces.new((a[j], a[(j + 1) % seg], b[(j + 1) % seg], b[j]))
    for ring in (rings[0], rings[-1]):
        bm.faces.new(ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _obj(name, bm, material)


def ribbon(name, material, path, w, z):
    bm = bmesh.new()
    prev = None
    for i, c in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        n = Vector((-t.y, t.x, 0)) * (w / 2)
        row = (bm.verts.new(c - n + Vector((0, 0, z))), bm.verts.new(c + n + Vector((0, 0, z))))
        if prev:
            bm.faces.new((row[0], row[1], prev[1], prev[0]))
        prev = row
    return _obj(name, bm, material)


def pipe_path():
    y = L['pipe_y']
    pts = [gz(*L['pipe_start'], y)] + [gz(x, z, y) for x, z in L['stops']]
    path = catmull(pts, 14)
    tube('Pipe', 'copper', path, 0.07)
    dist = 0.0
    for a, b in zip(path, path[1:]):
        dist += (b - a).length
        if dist > 1.4:
            dist = 0.0
            t = (b - a).normalized()
            o = cylinder('Collar', 'copper', 0.085, 0.07, loc=b, segments=20)
            o.rotation_mode = 'QUATERNION'
            o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(t)
            n = Vector((-t.y, t.x, 0))
            for s in (-1, 1):
                p = b + n * (0.1 * s)
                box('Stake', 'wood_dark', (0.05, 0.05, y + 0.12), loc=(p.x, p.y, (y + 0.12) / 2 - 0.03))
            box('Strap', 'wood_dark', (0.05, 0.05, 0.25), loc=(b.x, b.y, y + 0.09),
                rot=(0, math.pi / 2, math.atan2(n.y, n.x)))


def pads():
    for i, (x, z) in enumerate(L['stops']):
        cylinder('Pad%d' % i, 'soil', 1.0, 0.04, loc=gz(x, z, 0.01), segments=40)


def deck():
    for i in range(8):
        o = box('Plank%d' % i, 'wood', (3.2, 0.24, 0.06), (0, -0.95 + i * 0.26, 0.27))
        bevel(o, 0.01, 2, 30)
    for x in (-1.5, 1.5):
        for y in (-1.0, 0.9):
            box('Leg', 'wood_dark', (0.1, 0.1, 0.3), (x, y, 0.12))
    for x in (-1.5, -0.5, 0.5, 1.5):
        o = cylinder('Post', 'wood_dark', 0.07, 0.9, loc=(x, 1.1, 0.7), segments=12)
        cylinder('PostTop', 'wood', 0.072, 0.02, loc=(x, 1.1, 1.15), segments=12)
    for a, b in ((-1.5, -0.5), (0.5, 1.5)):
        tube('Rope', 'stitch', catmull([Vector((a, 1.1, 1.0)), Vector(((a + b) / 2, 1.1, 0.88)), Vector((b, 1.1, 1.0))], 8), 0.02, 8)


def stream():
    pts = catmull([gz(x, z) for x, z in L['stream']], 10)
    ribbon('Banks', 'soil', pts, 2.0, 0.015)
    ribbon('Water', 'water', pts, 1.4, 0.03)
    bx, bz = L['bridge']
    for i in range(7):
        box('BridgePlank', 'wood', (0.4, 0.22, 0.05), (bx - 0.75 + i * 0.25, -bz, 0.18))
    for s in (-1, 1):
        tube('Rail', 'wood_dark', catmull([gz(bx - 0.9, bz + s * 0.22, 0.05), gz(bx, bz + s * 0.22, 0.45),
                                            gz(bx + 0.9, bz + s * 0.22, 0.05)], 8), 0.03, 8)


def ground():
    pipe_path()
    pads()
    deck()
    stream()


def sign():
    o = box('Board', 'fence', (0.7, 0.06, 0.5), (0, 0, 1.25))
    bevel(o, 0.015, 2, 30)
    box('Post', 'wood_dark', (0.09, 0.09, 1.3), (0, 0.06, 0.65))


def padlock():
    o = box('Body', 'brass', (0.16, 0.06, 0.13), (0, 0, 0.065))
    bevel(o, 0.015, 2, 30)
    torus('Shackle', 'steel', 0.05, 0.013, loc=(0, 0, 0.13), rot=(math.pi / 2, 0, 0), arc=math.pi)
    for s in (-1, 1):
        cylinder('Leg', 'steel', 0.013, 0.03, loc=(s * 0.05, 0, 0.13), segments=10)
    cylinder('Keyhole', 'rubber', 0.014, 0.02, loc=(0, -0.03, 0.07), rot=(math.pi / 2, 0, 0), segments=10)


run_all({'menu_ground': ground, 'sign': sign, 'padlock': padlock})
