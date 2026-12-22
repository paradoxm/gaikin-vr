# Cartoon right hand for the VR controller. Godot: fingers point -Z, palm faces -X, Y up.
# Separate objects with pivots at the knuckles: F0..F3, Thumb (curl = rotation around Godot Y).
import math
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *  # noqa


def capsule(name, material, r, length, segs=20, scale=(1, 1, 1)):
    prof = [(0.0, 0.0)]
    for i in range(1, 7):
        a = -math.pi / 2 + (math.pi / 2) * i / 6
        prof.append((r * math.cos(a), r + r * math.sin(a)))
    for i in range(1, 7):
        a = (math.pi / 2) * i / 6
        prof.append((r * math.cos(a), length - r + r * math.sin(a)))
    o = lathe(name, material, prof, segs)
    # lathe runs along Z; fingers run along Blender +Y (Godot -Z)
    o.data.transform(Matrix.Rotation(-math.pi / 2, 4, 'X'))
    o.data.transform(Matrix.Diagonal((*scale, 1)))
    return o


def build():
    palm = sphere('Palm', 'skin', 0.05, scale=(0.42, 1.0, 0.86), segments=32, rings=16)
    palm.data.transform(Matrix.Translation(Vector((0, -0.005, 0))))
    for i, (z, ln) in enumerate([(0.026, 0.062), (0.009, 0.07), (-0.009, 0.066), (-0.026, 0.052)]):
        f = capsule('F%d' % i, 'skin', 0.0105, ln, scale=(1.05, 1, 1))
        f.location = (-0.002, 0.04, z)
    t = capsule('Thumb', 'skin', 0.012, 0.055)
    t.location = (-0.018, 0.0, 0.03)
    cuff = lathe('Cuff', 'skin', [(0.0, -0.11), (0.03, -0.108), (0.034, -0.08), (0.036, -0.04)], 24)
    cuff.data.transform(Matrix.Rotation(-math.pi / 2, 4, 'X'))
    cuff.data.transform(Matrix.Diagonal((0.8, 1, 1, 1)))
    cuff.data.transform(Matrix.Translation(Vector((0, -0.02, 0))))


run_all({'hand': build}, keep_parts=('hand',))
