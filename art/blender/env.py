# Backyard props. Reference: concepts/r1/2-places.png (backyard, top right).
# Run: blender --background --factory-startup --python $PWD/art/blender/env.py [-- name ...]
import math
import os
import random
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *  # noqa
from lib import _obj

TAU = math.tau


def plank(name, material, size, loc, rot=(0, 0, 0), bev=0.008):
    o = box(name, material, size, loc, rot)
    bevel(o, bev, 2, 30)
    return o


def workbench():
    # top surface at Godot y = 0.85 (Blender z); 1.2 x 1.0
    for i in range(5):
        plank('Top%d' % i, 'wood', (1.22, 0.195, 0.06), (0, -0.4 + i * 0.2, 0.82))
    for x in (-0.55, 0.55):
        for y in (-0.44, 0.44):
            plank('Leg', 'wood_dark', (0.08, 0.08, 0.79), (x, y, 0.395))
        plank('SideRail', 'wood_dark', (0.06, 0.9, 0.08), (x, 0, 0.18))
    plank('Shelf', 'wood_dark', (1.1, 0.8, 0.03), (0, 0, 0.22))
    plank('Apron', 'wood_dark', (1.1, 0.05, 0.1), (0, 0.47, 0.74))
    plank('Apron2', 'wood_dark', (1.1, 0.05, 0.1), (0, -0.47, 0.74))


def crate():
    # open parts crate on legs: inner floor at Godot y = 0.7; 0.8 x 0.8
    plank('Floor', 'wood', (0.8, 0.8, 0.04), (0, 0, 0.675))
    for i, (sx, sy, x, y) in enumerate([(0.82, 0.04, 0, 0.39), (0.82, 0.04, 0, -0.39), (0.04, 0.82, 0.39, 0), (0.04, 0.82, -0.39, 0)]):
        for k in range(2):
            plank('Side%d_%d' % (i, k), 'wood', (sx, sy, 0.07), (x, y, 0.72 + k * 0.08), bev=0.006)
    for x in (-0.37, 0.37):
        for y in (-0.37, 0.37):
            plank('Leg', 'wood_dark', (0.06, 0.06, 0.83), (x, y, 0.415))


def fence():
    # 2 m picket section along Blender X (Godot X), from x=0 to x=2
    for i in range(10):
        x = 0.1 + i * 0.2
        h = 1.05 + (0.05 if i % 2 else 0)
        o = box('Picket%d' % i, 'fence', (0.15, 0.025, h), (x, 0, h / 2))
        bevel(o, 0.006, 2, 30)
        tip = cylinder('Tip%d' % i, 'fence', 0.106, 0.025, loc=(x, 0, h), rot=(math.pi / 2, 0, 0), segments=4)
        tip.rotation_euler = (math.pi / 2, math.pi / 4, 0)
    for z in (0.3, 0.8):
        o = box('Rail', 'wood_dark', (2.0, 0.035, 0.08), (1.0, 0.03, z))
        bevel(o, 0.008, 2, 30)
    o = box('Post', 'wood_dark', (0.09, 0.09, 1.2), (0.0, 0.03, 0.6))
    bevel(o, 0.01, 2, 30)


def blob_crown(name, material, r, loc, seed, lumps=6):
    rnd = random.Random(seed)
    sphere(name, material, r, loc=loc, segments=20, rings=10)
    for i in range(lumps):
        a = rnd.uniform(0, TAU)
        e = rnd.uniform(-0.3, 0.8)
        rr = r * rnd.uniform(0.45, 0.65)
        d = r * 0.75
        sphere(name + str(i), material if i % 2 else material + '_dark' if material == 'leaf' else material, rr,
               loc=(loc[0] + d * math.cos(a) * math.cos(e), loc[1] + d * math.sin(a) * math.cos(e), loc[2] + d * math.sin(e)),
               segments=16, rings=8)


def tree():
    lathe('Trunk', 'trunk', [(0.0, 0.0), (0.24, 0.0), (0.16, 0.15), (0.13, 1.2), (0.11, 2.0), (0.0, 2.05)], 14)
    for i, a in enumerate((0.5, 2.6, 4.4)):
        b = cylinder('Branch%d' % i, 'trunk', 0.05, 0.6, loc=(0.25 * math.cos(a), 0.25 * math.sin(a), 1.75),
                     rot=(0.9 * math.sin(a), -0.9 * math.cos(a), 0), segments=8, r2=0.03)
    blob_crown('Crown', 'leaf', 0.95, (0, 0, 2.55), 1)


def bush():
    blob_crown('Bush', 'leaf', 0.32, (0, 0, 0.25), 7, lumps=5)


def sunflower():
    lathe('Stem', 'leaf_dark', [(0.012, 0.0), (0.012, 1.3), (0.0, 1.31)], 8)
    for i, (z, a) in enumerate(((0.45, 0.3), (0.8, 3.3))):
        leaf = sphere('Leaf%d' % i, 'leaf', 0.09, loc=(0.09 * math.cos(a), 0.09 * math.sin(a), z), scale=(1.0, 0.45, 0.15), segments=12, rings=6)
        leaf.rotation_euler = (0.3, 0, a)
    head = Matrix.LocRotScale(Vector((0, 0.02, 1.33)), Euler((math.radians(-65), 0, 0)).to_quaternion(), Vector((1, 1, 1)))
    disk = lathe('Disk', 'trunk', [(0.0, 0.025), (0.07, 0.015), (0.075, 0.0)], 24)
    disk.data.transform(head)
    for i in range(14):
        a = TAU * i / 14
        p = sphere('Petal%d' % i, 'petal', 0.04, loc=(0.1, 0, 0), scale=(1.0, 0.45, 0.15), segments=10, rings=5)
        p.data.transform(Matrix.Rotation(a, 4, 'Z'))
        p.data.transform(head)


def garden_bed():
    # 1.4 x 0.6 raised bed with soil and four cabbages
    for i, (sx, sy, x, y) in enumerate([(1.44, 0.05, 0, 0.3), (1.44, 0.05, 0, -0.3), (0.05, 0.6, 0.7, 0), (0.05, 0.6, -0.7, 0)]):
        plank('Board%d' % i, 'wood', (sx, sy, 0.2), (x, y, 0.1), bev=0.006)
    plank('Soil', 'soil', (1.36, 0.56, 0.06), (0, 0, 0.16), bev=0.02)
    for i, x in enumerate((-0.5, -0.17, 0.17, 0.5)):
        rnd = random.Random(i)
        sphere('Head%d' % i, 'cabbage', 0.09, loc=(x, 0, 0.25), scale=(1, 1, 0.85), segments=16, rings=8)
        for k in range(6):
            a = TAU * k / 6 + rnd.uniform(0, 0.5)
            lf = sphere('Leaf%d_%d' % (i, k), 'leaf', 0.08, loc=(x + 0.08 * math.cos(a), 0.08 * math.sin(a), 0.22),
                        scale=(1.0, 0.7, 0.25), segments=12, rings=6)
            lf.rotation_euler = (0, -0.5, a)


def stone():
    o = sphere('Stone', 'stone', 0.18, scale=(1, 0.8, 0.22), segments=12, rings=6)
    rnd = random.Random(3)
    for v in o.data.vertices:
        v.co *= rnd.uniform(0.9, 1.08)


def window():
    # wall window facing Godot +X (Blender +X); centre at origin; 0.9 x 0.9
    for y in (-0.46, 0.46):
        plank('FrameV', 'window_frame', (0.06, 0.08, 1.0), (0.03, y, 0))
    for z in (-0.46, 0.46):
        plank('FrameH', 'window_frame', (0.06, 1.0, 0.08), (0.03, 0, z))
    plank('Glass', 'window', (0.02, 0.86, 0.86), (0.0, 0, 0), bev=0.002)
    plank('BarV', 'window_frame', (0.05, 0.04, 0.86), (0.03, 0, 0), bev=0.004)
    plank('BarH', 'window_frame', (0.05, 0.86, 0.04), (0.03, 0, 0), bev=0.004)
    for s in (-1, 1):
        plank('Shutter', 'shutter', (0.04, 0.42, 0.96), (0.05, s * 0.72, 0), bev=0.01)
        for k in range(5):
            plank('Slat', 'shutter_dark', (0.02, 0.36, 0.03), (0.075, s * 0.72, -0.36 + k * 0.18), bev=0.004)
    plank('Box', 'wood', (0.2, 1.0, 0.16), (0.12, 0, -0.56), bev=0.01)
    for i in range(7):
        sphere('Flower%d' % i, 'petal' if i % 2 else 'red', 0.05, loc=(0.14, -0.42 + i * 0.14, -0.43), segments=10, rings=6)


def door():
    plank('Door', 'shutter', (0.06, 0.95, 2.05), (0.03, 0, 1.02), bev=0.012)
    for z in (0.5, 1.5):
        plank('Panel', 'shutter_dark', (0.02, 0.7, 0.7), (0.065, 0, z), bev=0.01)
    sphere('Knob', 'brass', 0.035, loc=(0.09, -0.36, 1.0), segments=12, rings=6)
    plank('Step', 'stone', (0.4, 1.2, 0.12), (0.2, 0, 0.06), bev=0.02)


run_all({'workbench': workbench, 'crate': crate, 'fence': fence, 'tree': tree, 'bush': bush, 'sunflower': sunflower,
         'garden_bed': garden_bed, 'stone': stone, 'window': window, 'door': door})
