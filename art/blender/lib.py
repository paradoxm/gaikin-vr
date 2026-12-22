# Shared helpers for the model scripts. Blender is Z-up; glTF export turns it into Godot's Y-up:
# Godot (x, y, z) = Blender (x, z, -y).
import math
import os
import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = ROOT + '/models/'


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name):
    # Only the name matters: Godot maps it onto res://materials/<name>.tres at import.
    return bpy.data.materials.get(name) or bpy.data.materials.new(name)


def _obj(name, bm, material):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    me.materials.append(mat(material))
    return o


def lathe(name, material, profile, segments=32, matrix=None):
    """Spins a profile [(radius, z), ...] (open polyline, inner to outer as drawn) around Z."""
    bm = bmesh.new()
    vs = [bm.verts.new((r, 0, z)) for r, z in profile]
    for a, b in zip(vs, vs[1:]):
        bm.edges.new((a, b))
    bmesh.ops.spin(bm, geom=bm.verts[:] + bm.edges[:], cent=(0, 0, 0), axis=(0, 0, 1),
                   angle=math.tau, steps=segments, use_merge=True)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if matrix:
        bm.transform(matrix)
    return _obj(name, bm, material)


def box(name, material, size, loc=(0, 0, 0), rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bm.transform(Matrix.LocRotScale(Vector(loc), _euler(rot), Vector(size)))
    return _obj(name, bm, material)


def cylinder(name, material, r, depth, loc=(0, 0, 0), rot=(0, 0, 0), segments=32, r2=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=r, radius2=r if r2 is None else r2, depth=depth)
    bm.transform(Matrix.LocRotScale(Vector(loc), _euler(rot), Vector((1, 1, 1))))
    return _obj(name, bm, material)


def sphere(name, material, r, loc=(0, 0, 0), scale=(1, 1, 1), segments=24, rings=12):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=r)
    bm.transform(Matrix.LocRotScale(Vector(loc), None, Vector(scale)))
    return _obj(name, bm, material)


def torus(name, material, R, r, loc=(0, 0, 0), rot=(0, 0, 0), major=48, minor=12, arc=math.tau):
    """Ring around Z; arc < tau gives a bent tube starting at +X going counter-clockwise."""
    bm = bmesh.new()
    closed = arc >= math.tau - 1e-6
    n = major if closed else major + 1
    rings = []
    for i in range(n):
        a = arc * i / major
        c = Vector((R * math.cos(a), R * math.sin(a), 0))
        out = Vector((math.cos(a), math.sin(a), 0))
        ring = []
        for j in range(minor):
            b = math.tau * j / minor
            ring.append(bm.verts.new(c + out * (r * math.cos(b)) + Vector((0, 0, r * math.sin(b)))))
        rings.append(ring)
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for a, b in pairs:
        for j in range(minor):
            bm.faces.new((a[j], a[(j + 1) % minor], b[(j + 1) % minor], b[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.transform(Matrix.LocRotScale(Vector(loc), _euler(rot), Vector((1, 1, 1))))
    return _obj(name, bm, material)


def bevel(o, width, segments=3, angle=35):
    m = o.modifiers.new('bevel', 'BEVEL')
    m.width = width
    m.segments = segments
    m.limit_method = 'ANGLE'
    m.angle_limit = math.radians(angle)
    m.harden_normals = False
    return o


def _euler(rot):
    from mathutils import Euler
    return Euler(rot).to_quaternion()


def finish_all(angle=35):
    for o in list(bpy.data.objects):
        if o.type != 'MESH':
            continue
        bpy.ops.object.select_all(action='DESELECT')
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle))


def merge_by_material():
    groups = {}
    for o in list(bpy.data.objects):
        if o.type == 'MESH' and o.data.materials:
            groups.setdefault(o.data.materials[0].name, []).append(o)
    for mname, objs in groups.items():
        if len(objs) < 2:
            continue
        bpy.ops.object.select_all(action='DESELECT')
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join()
        bpy.context.active_object.name = mname


def export(name, merge=True):
    finish_all()
    if merge:
        merge_by_material()
    bpy.ops.export_scene.gltf(filepath=OUT + name + '.glb', export_format='GLB', export_apply=True,
                              export_yup=True, export_materials='EXPORT')
    print('EXPORTED', name)


def run_all(builders, keep_parts=()):
    """builders: {name: fn}; each fn builds into an empty scene."""
    import sys
    only = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    for name, fn in builders.items():
        if only and name not in only:
            continue
        reset()
        fn()
        export(name, merge=name not in keep_parts)
