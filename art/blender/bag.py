# Leather belt pouch (ref art/ref/bag.png): open top, rolled rim, front pocket with a rivet, belt loop at the back.
# Blender: X across, -Y front (towards the player's view forward), Z up; origin at the pouch centre.
import math
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *  # noqa
from lib import _obj

W, D, H, R = 0.2, 0.1, 0.18, 0.03


def rrect(w, d, r, n=6):
    pts = []
    for cx, cy, a0 in [(w / 2 - r, d / 2 - r, 0), (-w / 2 + r, d / 2 - r, 90), (-w / 2 + r, -d / 2 + r, 180), (w / 2 - r, -d / 2 + r, 270)]:
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def shell(name, material, rings, thick):
    """rings: [(z, sx, sy)] bottom→top of the rounded-rect outline; closed bottom, open top, solidified inwards."""
    bm = bmesh.new()
    base = rrect(W, D, R)
    loops = [[bm.verts.new((x * sx, y * sy, z)) for x, y in base] for z, sx, sy in rings]
    n = len(base)
    for a, b in zip(loops, loops[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bm.faces.new(loops[0][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = _obj(name, bm, material)
    m = o.modifiers.new('s', 'SOLIDIFY')
    m.thickness = thick
    m.offset = -1
    m.material_offset = 1
    o.data.materials.append(mat('leather_dark'))
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier='s')
    return o


def stitches(name, pts, every=0.012, size=(0.006, 0.0016, 0.0016)):
    total = 0.0
    seg = []
    for a, b in zip(pts, pts[1:]):
        seg.append((Vector(a), Vector(b)))
        total += (Vector(b) - Vector(a)).length
    d = 0.0
    k = 0
    for a, b in seg:
        L = (b - a).length
        while d < L:
            p = a + (b - a) * (d / L)
            s = box('%s%d' % (name, k), 'stitch', size, loc=tuple(p))
            s.rotation_euler = (b - a).to_track_quat('X', 'Z').to_euler()
            k += 1
            d += every
        d -= L


def build():
    body = shell('Body', 'leather', [(-H / 2, 0.86, 0.7), (-H / 2 + 0.02, 0.97, 0.95), (-0.02, 1.03, 1.06), (H / 2 - 0.02, 1.0, 1.0), (H / 2, 1.0, 1.0)], 0.007)
    bevel(body, 0.004, 2, 30)
    rim = rrect(W + 0.008, D + 0.008, R + 0.004, 8)
    bm = bmesh.new()
    loops = []
    for z, grow in [(H / 2 - 0.035, 0.0), (H / 2 - 0.03, 0.004), (H / 2 + 0.002, 0.004), (H / 2 + 0.006, -0.002), (H / 2 + 0.006, -0.01)]:
        loops.append([bm.verts.new((x * (1 + grow / 0.1), y * (1 + grow / 0.05), z)) for x, y in rim])
    n = len(rim)
    for a, b in zip(loops, loops[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    _obj('Rim', bm, 'leather')
    ring = [(x * 1.06, y * 1.12, H / 2 - 0.016) for x, y in rim] + [(rim[0][0] * 1.06, rim[0][1] * 1.12, H / 2 - 0.016)]
    stitches('RimSt', ring)
    # front pocket: a rounded slab on the front face, stitched, with a brass rivet
    pw, ph = 0.13, 0.1
    pocket = box('Pocket', 'leather', (pw, 0.012, ph), loc=(0, -D / 2 * 1.06 - 0.004, -0.025))
    bevel(pocket, 0.008, 3, 30)
    yf = -D / 2 * 1.06 - 0.0105
    edge = [(-pw / 2 + 0.008, yf, 0.017), (-pw / 2 + 0.008, yf, -0.067), (pw / 2 - 0.008, yf, -0.067), (pw / 2 - 0.008, yf, 0.017)]
    stitches('PocketSt', edge)
    sphere('Rivet', 'brass', 0.009, loc=(0, yf - 0.002, -0.005), scale=(1, 0.5, 1), segments=16, rings=8)
    # belt loop at the back, rising above the rim
    loop = box('Loop', 'leather', (0.075, 0.012, 0.16), loc=(0.03, D / 2 + 0.012, 0.075))
    bevel(loop, 0.006, 3, 30)
    top = torus('LoopTop', 'leather', 0.016, 0.006, loc=(0.03, D / 2 + 0.028, 0.155), rot=(0, math.pi / 2, 0), arc=math.pi)
    top.scale = (1, 1, 6.2)
    back = box('LoopBack', 'leather', (0.075, 0.012, 0.06), loc=(0.03, D / 2 + 0.044, 0.125))
    bevel(back, 0.006, 3, 30)
    stitches('LoopSt', [(0.03 - 0.03, D / 2 + 0.019, 0.14), (0.03 - 0.03, D / 2 + 0.019, 0.02)])
    stitches('LoopSt2', [(0.03 + 0.03, D / 2 + 0.019, 0.14), (0.03 + 0.03, D / 2 + 0.019, 0.02)])


run_all({'bag': build})
