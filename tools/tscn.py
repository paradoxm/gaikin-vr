# Tiny .tscn writer shared by the scene generators.
import math

ext, subs, nodes = [], [], []
def res(kind, path):
    for i, (k, p) in enumerate(ext):
        if p == path: return f'ExtResource("{i+1}")'
    ext.append((kind, path)); return f'ExtResource("{len(ext)}")'
def mat(n): return res('Material', f'res://materials/{n}.tres')
def sub(kind, **props):
    sid = f'{kind}_{len(subs)}'; subs.append((kind, sid, props)); return f'SubResource("{sid}")'
def v3(x, y, z): return f'Vector3({x:g}, {y:g}, {z:g})'
def node(name, typ, parent='.', inst=None, groups=None, **props):
    nodes.append((name, typ, parent, inst, groups, props))
def box_mesh(name, parent, size, pos, m, rot=None, shape=False):
    node(name, 'MeshInstance3D', parent, position=v3(*pos), **({'rotation': v3(*rot)} if rot else {}),
         mesh=sub('BoxMesh', size=v3(*size)), **{'surface_material_override/0': mat(m)})
def cyl(name, parent, r, h, pos, m, rot=None, seg=16, **extra):
    node(name, 'MeshInstance3D', parent, position=v3(*pos), **({'rotation': v3(*rot)} if rot else {}),
         mesh=sub('CylinderMesh', top_radius=r, bottom_radius=r, height=h, radial_segments=seg, rings=1, **extra),
         **{'surface_material_override/0': mat(m)})
def sphere(name, parent, r, pos, m, scale=None):
    props = dict(position=v3(*pos), mesh=sub('SphereMesh', radius=r, height=2*r, radial_segments=16, rings=8))
    props['surface_material_override/0'] = mat(m)
    if scale: props['scale'] = v3(*scale)
    node(name, 'MeshInstance3D', parent, **props)
M = 'res://models/'


def write(out):
    def val(v): return v if isinstance(v, str) else (f'{v:g}' if isinstance(v, float) else str(v).lower() if isinstance(v, bool) else str(v))
    o = ['[gd_scene format=3]', '']
    for i, (k_, p) in enumerate(ext):
        o += [f'[ext_resource type="{k_}" path="{p}" id="{i+1}"]']
    o.append('')
    for kind, sid, props in subs:
        o.append(f'[sub_resource type="{kind}" id="{sid}"]')
        o += [f'{k_} = {val(v)}' for k_, v in props.items()]
        o.append('')
    for name, typ, parent, inst, groups, props in nodes:
        h = f'[node name="{name}"' + (f' type="{typ}"' if typ else '') + (f' parent="{parent}"' if parent else '')
        if inst: h += f' instance={inst}'
        if groups: h += ' groups=[' + ', '.join(f'"{g}"' for g in groups) + ']'
        o.append(h + ']')
        o += [f'{k_} = {val(v)}' for k_, v in props.items()]
        o.append('')
    open(out, 'w').write('\n'.join(o))
    print('nodes', len(nodes), 'subs', len(subs))
