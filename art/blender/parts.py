# Pipes, nut, gasket, valve wheel, wrenches, barrel. Reference: art/ref/*.png (concepts r1 sheet 3).
# Run: blender --background --factory-startup --python art/blender/parts.py [-- name ...]
import math
import sys
sys.path.insert(0, '/home/pxm/projects/games/gaikin-vr/art/blender')
from lib import *  # noqa
from lib import _obj

R = 0.045      # pipe outer radius
RI = 0.031     # pipe bore
CELL = 0.4
TAU = math.tau


def collar_profile(z0, z1, rc=0.058):
    """Brass coupling ring around the pipe end, rounded lips; z0 is the pipe end."""
    s = 1 if z1 > z0 else -1
    k = 0.006 * s
    return [(RI, z0), (rc - 0.006, z0), (rc, z0 + k), (rc, z1 - k * 2), (rc - 0.004, z1 - k * 0.5), (R, z1)]


def pipe_ends(length, body_mat):
    """Hollow pipe along Z from -length/2 to +length/2 with collars at both ends."""
    h = length / 2
    lathe('Body', body_mat, [(R, -h + 0.034), (R, h - 0.034)], 40)
    lathe('Bore', 'pipe_inner', [(RI, h - 0.001), (RI, -h + 0.001)], 40)
    lathe('Deep', 'pipe_deep', [(0.0, 0.0), (RI + 0.001, 0.0)], 24)
    lathe('CollarA', 'brass', collar_profile(h, h - 0.036)[::-1], 40)
    lathe('CollarB', 'brass', collar_profile(-h, -h + 0.036), 40)


def straight():
    pipe_ends(CELL, 'blue_paint')
    # lay along Godot X (= Blender X)
    for o in bpy.data.objects:
        o.data.transform(Matrix.Rotation(math.pi / 2, 4, 'Y'))


def elbow():
    # arms to Godot W (-X) and S (+Z) = Blender -X and -Y, bend radius 0.11 around the cell centre
    Rb = 0.11
    arm = CELL / 2 - Rb
    # bend: quarter torus centred at (-Rb, -Rb), from +X direction (point (0,-Rb)) to (-Rb, 0)
    t = torus('Bend', 'copper', Rb, R, loc=(-Rb, -Rb, 0), major=24, minor=32, arc=math.pi / 2)
    # straight stubs + collars at the cell edges
    for name, rot, loc in (('W', (0, math.pi / 2, 0), (-Rb - arm / 2, 0, 0)), ('S', (math.pi / 2, 0, 0), (0, -Rb - arm / 2, 0))):
        o = lathe('Arm' + name, 'copper', [(R, -arm / 2 - 0.001), (R, arm / 2 + 0.001)], 32)
        o.data.transform(Matrix.LocRotScale(Vector(loc), Euler(rot).to_quaternion(), Vector((1, 1, 1))))
        c = lathe('Collar' + name, 'brass', collar_profile(0, 0.036), 40)
        b = lathe('Bore' + name, 'pipe_inner', [(RI, 0.09), (RI, -0.001)], 40)
        d = lathe('Deep' + name, 'pipe_deep', [(0.0, 0.09), (RI + 0.001, 0.09)], 24)
        end = (-CELL / 2, 0, 0) if name == 'W' else (0, -CELL / 2, 0)
        # collar profile runs +Z from the pipe end inward: point +Z toward the cell centre
        q = (Euler((0, math.pi / 2, 0)) if name == 'W' else Euler((-math.pi / 2, 0, 0))).to_quaternion()
        for x in (c, b, d):
            x.data.transform(Matrix.LocRotScale(Vector(end), q, Vector((1, 1, 1))))


def nut():
    # hex along Z (Godot Y), across flats 0.118, height 0.06, chamfered, threaded bore
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.068, radius2=0.068, depth=0.06)
    o = bpy.data.objects.new('Hex', bpy.data.meshes.new('Hex'))
    bm.to_mesh(o.data)
    bm.free()
    bpy.context.collection.objects.link(o)
    o.data.materials.append(mat('brass'))
    bevel(o, 0.008, 3, 30)
    # bore drilled with a boolean
    hole = cylinder('Hole', 'brass', 0.047, 0.1, segments=32)
    b = o.modifiers.new('bore', 'BOOLEAN')
    b.object = hole
    b.operation = 'DIFFERENCE'
    bpy.context.view_layer.objects.active = o
    for m in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.data.objects.remove(hole)
    # thread rings inside
    for i in range(5):
        z = -0.024 + i * 0.012
        torus('Thread%d' % i, 'brass_dark', 0.0475, 0.0028, loc=(0, 0, z), major=32, minor=6)


def gasket():
    # flat rubber washer: inner 0.046, outer 0.064, 0.01 thick, rounded edges
    ri, ro, h, c = 0.046, 0.064, 0.005, 0.003
    lathe('Ring', 'rubber', [(ri + c, h), (ro - c, h), (ro, h - c), (ro, -h + c), (ro - c, -h), (ri + c, -h), (ri, -h + c), (ri, h - c), (ri + c, h)], 48)


def valve_wheel():
    # red wheel around Z (Godot Y): scalloped rim, 4 spokes, brass hub with a hex cap
    rim = torus('Rim', 'red', 0.11, 0.016, major=64, minor=14)
    for i in range(8):
        a = TAU * i / 8
        sphere('Bump%d' % i, 'red', 0.022, loc=(0.118 * math.cos(a), 0.118 * math.sin(a), 0), scale=(1, 1, 0.8), segments=16, rings=8)
    for i in range(4):
        a = TAU * i / 4 + math.pi / 4
        o = cylinder('Spoke%d' % i, 'red', 0.011, 0.1, segments=12)
        o.data.transform(Matrix.LocRotScale(Vector((0.055 * math.cos(a), 0.055 * math.sin(a), 0)),
                                            Euler((0, math.pi / 2, a)).to_quaternion(), Vector((1, 1, 1))))
    lathe('Hub', 'red', [(0, 0.022), (0.022, 0.02), (0.03, 0.0), (0.024, -0.02), (0, -0.022)], 32)
    lathe('Cap', 'brass', [(0, 0.04), (0.012, 0.039), (0.014, 0.022)], 6)


def valve_body():
    # brass gate valve sitting on the pipe; origin at the pipe axis; stem up along Z
    lathe('Body', 'brass', [(0.05, -0.07), (0.07, -0.06), (0.075, 0.0), (0.06, 0.05), (0.03, 0.07), (0.03, 0.09), (0, 0.095)], 32)
    lathe('Gland', 'brass_dark', [(0.025, 0.09), (0.034, 0.09), (0.034, 0.12), (0.02, 0.125)], 6)
    lathe('Stem', 'steel', [(0.009, 0.12), (0.009, 0.205), (0, 0.206)], 16)
    for side in (-1, 1):
        o = lathe('Flange%d' % side, 'brass', collar_profile(0, 0.03, 0.062), 32)
        o.data.transform(Matrix.LocRotScale(Vector((side * 0.075, 0, 0)), Euler((0, side * math.pi / 2, 0)).to_quaternion(), Vector((1, 1, 1))))


def _cut(o, cutter):
    b = o.modifiers.new('cut', 'BOOLEAN')
    b.object = cutter
    b.operation = 'DIFFERENCE'
    bpy.context.view_layer.objects.active = o
    for m in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.data.objects.remove(cutter)


def wrench_open():
    """Traced from the Gemini drawing art/ref/wrench_top.png (tools/trace_outline.py): jaw scaled to the nut
    (0.124 opening), handle shortened and slimmed to fit a hand. Origin at the grip centre, jaw centre at +Y."""
    import json
    d = json.load(open('/home/pxm/projects/games/gaikin-vr/art/ref/wrench_outline.json'))
    s = 0.124 / d['jaw_px']
    cx, fold, squeeze, origin = 375.0, 360.0, 0.22, 470.0

    def to_m(p):
        x, y = p
        yy = y if y <= fold else fold + (y - fold) * squeeze
        f = 1.0 if y <= 380 else (0.6 if y >= 530 else 1.0 - 0.4 * (y - 380) / 150)
        return ((x - cx) * s * f, (origin - yy) * s)

    def slab(name, material, loops, half):
        bm = bmesh.new()
        for z in (-half, half):
            for loop in loops:
                vs = [bm.verts.new((*to_m(p), z)) for p in loop]
                for i in range(len(vs)):
                    bm.edges.new((vs[i], vs[(i + 1) % len(vs)]))
            bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=[e for e in bm.edges if not e.link_faces and abs(e.verts[0].co.z - z) < 1e-6], normal=(0, 0, 1))
        bm.verts.ensure_lookup_table()
        k = 0
        per = [len(l) for l in loops]
        layer = sum(per)
        for n in per:
            for i in range(n):
                a0, a1 = bm.verts[k + i], bm.verts[k + (i + 1) % n]
                b0, b1 = bm.verts[layer + k + i], bm.verts[layer + k + (i + 1) % n]
                bm.faces.new((a0, a1, b1, b0))
            k += n
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return _obj(name, bm, material)

    steel = slab('Spanner', 'steel', [d['steel']], 0.011)
    bevel(steel, 0.004, 2, 30)
    grip = slab('Grip', 'yellow', [d['grip'], d['hole']], 0.017)
    bevel(grip, 0.01, 3, 30)
    print('JAW_CENTRE_Y', round(to_m((cx, 175))[1], 3), 'LENGTH', round(to_m((cx, 77))[1] - to_m((cx, 1265))[1], 3))


def wrench_pipe():
    # pipe wrench with a 0.13 gap between the jaws; Head at Blender (0.02, 0.30, 0)
    h = box('Handle', 'red', (0.046, 0.27, 0.026), loc=(0, -0.01, 0))
    bevel(h, 0.009, 3, 30)
    lathe('EndCap', 'red', [(0, -0.155), (0.021, -0.152), (0.025, -0.14), (0.021, -0.13)], 24).data.transform(
        Matrix.Rotation(-math.pi / 2, 4, 'X'))
    frame = box('Frame', 'steel', (0.08, 0.07, 0.034), loc=(0.005, 0.155, 0))
    bevel(frame, 0.008, 3, 30)
    heel = box('HeelJaw', 'steel', (0.06, 0.05, 0.036), loc=(0.025, 0.205, 0))
    bevel(heel, 0.006, 3, 30)
    shank = box('Shank', 'steel', (0.024, 0.22, 0.028), loc=(-0.032, 0.27, 0))
    bevel(shank, 0.006, 3, 30)
    hook = box('Hook', 'steel', (0.1, 0.034, 0.036), loc=(0.012, 0.372, 0))
    bevel(hook, 0.009, 3, 30)
    for i in range(4):
        box('ToothTop%d' % i, 'steel', (0.006, 0.01, 0.034), loc=(0.0 + 0.016 * i, 0.352, 0))
        box('ToothLow%d' % i, 'steel', (0.006, 0.01, 0.034), loc=(0.0 + 0.016 * i, 0.232, 0))
    knurl = lathe('Knurl', 'brass', [(0.013, -0.018), (0.025, -0.016), (0.027, 0.0), (0.025, 0.016), (0.013, 0.018)], 12)
    knurl.data.transform(Matrix.LocRotScale(Vector((-0.032, 0.195, 0)), Euler((math.pi / 2, 0, 0)).to_quaternion(), Vector((1, 1, 1))))


def barrel():
    # bulging staved barrel with two blue hoops; origin at the bottom centre; open top
    H, R0, R1 = 0.76, 0.3, 0.34
    prof = []
    for i in range(13):
        z = H * i / 12
        prof.append((R0 + (R1 - R0) * math.sin(math.pi * z / H), z))
    n = 22
    for k in range(n):
        a0, a1 = math.tau * k / n + 0.006, math.tau * (k + 1) / n - 0.006
        bm = bmesh.new()
        rows = []
        for i, (r, z) in enumerate(prof):
            row = []
            for j in range(4):
                a = a0 + (a1 - a0) * j / 3
                row.append(bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
            rows.append(row)
        for ra, rb in zip(rows, rows[1:]):
            for j in range(3):
                bm.faces.new((ra[j], ra[j + 1], rb[j + 1], rb[j]))
        o = _obj('Stave%d' % k, bm, 'barrel_wood' if k % 3 else 'barrel_wood2')
        sol = o.modifiers.new('thick', 'SOLIDIFY')
        sol.thickness = 0.022
        sol.offset = -1
    lathe('Bottom', 'barrel_inner', [(0, 0.02), (R0 - 0.01, 0.02)], 48)
    for z in (0.13, H - 0.13):
        rz = R0 + (R1 - R0) * math.sin(math.pi * z / H) + 0.004
        lathe('Hoop', 'hoop_blue', [(rz, z - 0.03), (rz + 0.012, z - 0.025), (rz + 0.012, z + 0.025), (rz, z + 0.03)], 48)
        for i in range(8):
            a = TAU * i / 8 + 0.2
            sphere('Rivet', 'steel', 0.007, loc=((rz + 0.012) * math.cos(a), (rz + 0.012) * math.sin(a), z), segments=8, rings=4)


run_all({'pipe_straight': straight, 'pipe_elbow': elbow, 'nut': nut, 'gasket': gasket,
         'valve_wheel': valve_wheel, 'valve_body': valve_body, 'wrench_open': wrench_open,
         'wrench_pipe': wrench_pipe, 'barrel': barrel})
