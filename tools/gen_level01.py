# One-off generator for scenes/levels/level_01.tscn. After the first run the scene is edited in Godot;
# do not re-run it over an edited scene (it would overwrite the edits).
import math, sys, os
out = sys.argv[1]
assert not os.path.exists(out) or '--force' in sys.argv, out + ' exists; pass --force to overwrite'

sys.path.insert(0, os.path.dirname(__file__))
from tscn import *  # noqa
RZ = (0, 0, math.pi / 2); RX = (math.pi / 2, 0, 0)

node('Level01', 'Node3D', None, script=res('Script', 'res://scripts/level.gd'))
# sky, light
sky = sub('ProceduralSkyMaterial', sky_top_color='Color(0.32, 0.58, 0.95, 1)', sky_horizon_color='Color(0.78, 0.89, 1, 1)',
          ground_bottom_color='Color(0.3, 0.45, 0.25, 1)', ground_horizon_color='Color(0.7, 0.82, 0.7, 1)')
env = sub('Environment', background_mode=2, sky=sub('Sky', sky_material=sky), ambient_light_source=3,
          ambient_light_energy=0.7, tonemap_mode=2)
node('Env', 'WorldEnvironment', environment=env)
node('Sun', 'DirectionalLight3D', rotation=v3(-0.95, 0.55, 0), light_energy=1.1, light_color='Color(1, 0.96, 0.88, 1)')
# ground
node('Ground', 'StaticBody3D')
node('Shape', 'CollisionShape3D', 'Ground', position=v3(0, -0.5, 0), shape=sub('BoxShape3D', size=v3(80, 1, 80)))
node('Grass', 'MeshInstance3D', 'Ground', mesh=sub('PlaneMesh', size='Vector2(80, 80)'), **{'surface_material_override/0': mat('grass')})
# bench (pipes are built on it)
node('Bench', 'StaticBody3D')
node('Shape', 'CollisionShape3D', 'Bench', position=v3(0, 0.75, 0), shape=sub('BoxShape3D', size=v3(1.2, 0.2, 1.0)))
node('Model', None, 'Bench', inst=res('PackedScene', M + 'workbench.glb'))
# parts table
node('PartsTable', 'StaticBody3D', position=v3(-1.05, 0, 0.6))
node('Shape', 'CollisionShape3D', 'PartsTable', position=v3(0, 0.675, 0), shape=sub('BoxShape3D', size=v3(0.8, 0.05, 0.8)))
node('Model', None, 'PartsTable', inst=res('PackedScene', M + 'crate.glb'))
for i, (sx, sz, x, z) in enumerate([(0.82, 0.04, 0, 0.39), (0.82, 0.04, 0, -0.39), (0.04, 0.82, 0.39, 0), (0.04, 0.82, -0.39, 0)]):
    node(f'Wall{i}', 'CollisionShape3D', 'PartsTable', position=v3(x, 0.76, z), shape=sub('BoxShape3D', size=v3(sx, 0.16, sz)))
# grid: centre of cell (0, 0) at pipe height
node('Grid', 'Marker3D', position=v3(-0.2, 0.9, -0.2))
# items
node('Items', 'Node3D')
P = 'res://scenes/parts/'
for n, f, pos, rot in [
    ('PipeStraight1', 'pipe_straight', (-1.2, 0.765, 0.3), None), ('PipeStraight2', 'pipe_straight', (-1.2, 0.765, 0.44), None),
    ('PipeElbow1', 'pipe_elbow', (-1.18, 0.765, 0.56), None), ('PipeElbow2', 'pipe_elbow', (-0.93, 0.765, 0.56), None),
    ('WrenchPipe', 'wrench_pipe', (0.5, 0.03, 0.85), (0, 0.6, 0)),
] + [(f'Nut{i+1}', 'nut', (-0.76, 0.735, 0.3 + 0.15 * i), None) for i in range(5)] \
  + [(f'Gasket{i+1}', 'gasket', (-1.3 + 0.13 * i, 0.715, 0.86), None) for i in range(4)]:
    props = {'position': v3(*pos)}
    if rot: props['rotation'] = v3(*rot)
    node(n, None, 'Items', inst=res('PackedScene', P + f + '.tscn'), **props)
# source: pipe from the house wall to the bench, with the valve
node('Source', 'Node3D')
cyl('Pipe', 'Source', 0.045, 2.6, (-1.72, 0.9, -0.2), 'copper', RZ)
cyl('Collar', 'Source', 0.054, 0.04, (-0.44, 0.9, -0.2), 'brass', RZ)
cyl('Bore', 'Source', 0.034, 0.004, (-0.4215, 0.9, -0.2), 'pipe_deep', RZ)
for i, x in enumerate([-1.3, -2.2]):
    box_mesh(f'Post{i}', 'Source', (0.06, 0.86, 0.06), (x, 0.43, -0.2), 'wood_dark')
node('Valve', 'Node3D', position=v3(-2.6, 0.9, -0.2), script=res('Script', 'res://scripts/valve.gd'))
node('BodyModel', None, 'Valve', inst=res('PackedScene', M + 'valve_body.glb'))
node('Wheel', 'Node3D', 'Valve', position=v3(0, 0.21, 0))
node('WheelModel', None, 'Valve/Wheel', inst=res('PackedScene', M + 'valve_wheel.glb'))
node('Handle', 'Area3D', 'Valve', position=v3(0, 0.21, 0), collision_layer=8, collision_mask=0, monitoring='false')
node('Shape', 'CollisionShape3D', 'Valve/Handle', shape=sub('CylinderShape3D', radius=0.15, height=0.1))
# house
node('House', 'Node3D')
box_mesh('Wall', 'House', (0.3, 3.0, 9.0), (-3.35, 1.5, 0), 'wall')
box_mesh('Roof', 'House', (0.9, 0.25, 9.4), (-3.3, 3.1, 0), 'roof')
for i, z in enumerate((-1.7, 2.4)):
    node(f'Window{i}', None, 'House', inst=res('PackedScene', M + 'window.glb'), position=v3(-3.2, 1.75, z))
node('Door', None, 'House', inst=res('PackedScene', M + 'door.glb'), position=v3(-3.2, 0, 0.9))
box_mesh('Base', 'House', (0.36, 0.35, 9.0), (-3.35, 0.175, 0), 'stone')
# target: pipe from the bench to the barrel
node('Target', 'Node3D')
cyl('Pipe', 'Target', 0.045, 1.55, (1.175, 0.9, 0.2), 'copper', RZ)
cyl('Collar', 'Target', 0.054, 0.04, (0.44, 0.9, 0.2), 'brass', RZ)
cyl('Bore', 'Target', 0.034, 0.004, (0.3985, 0.9, 0.2), 'pipe_deep', RZ)
sphere('Knee', 'Target', 0.047, (1.95, 0.9, 0.2), 'copper')
cyl('Down', 'Target', 0.045, 0.1, (1.95, 0.85, 0.2), 'copper')
box_mesh('Post', 'Target', (0.06, 0.86, 0.06), (1.2, 0.43, 0.2), 'wood_dark')
node('Outlet', 'Marker3D', position=v3(1.95, 0.79, 0.2))
node('Barrel', 'StaticBody3D', position=v3(1.95, 0, 0.2))
node('Shape', 'CollisionShape3D', 'Barrel', position=v3(0, 0.38, 0), shape=sub('CylinderShape3D', radius=0.33, height=0.76))
node('Model', None, 'Barrel', inst=res('PackedScene', M + 'barrel.glb'))
node('Water', 'MeshInstance3D', 'Barrel', position=v3(0, 0.06, 0), visible='false')
node('TargetPivot', 'Node3D', 'Barrel', rotation=v3(0, math.atan2(-2.3, 0.75), 0))
node('Target', 'Decal', 'Barrel/TargetPivot', position=v3(0, 0.4, 0.25), rotation=v3(math.pi / 2, 0, 0),
     size=v3(0.34, 0.25, 0.34), texture_albedo=res('Texture2D', 'res://textures/target.png'))
# teleport points
TP = res('PackedScene', P + 'teleport_point.tscn')
node('AtBench', None, inst=TP, groups=['teleport_start'], position=v3(-0.35, 0, 0.95))
node('AtValve', None, inst=TP, position=v3(-2.6, 0, 0.6))
# board with logo and hints
node('Board', 'Node3D', position=v3(0, 0, -1.0))
box_mesh('Plank', 'Board', (1.5, 0.7, 0.04), (0, 1.4, 0), 'fence')
box_mesh('PostL', 'Board', (0.07, 1.8, 0.07), (-0.7, 0.9, -0.03), 'wood_dark')
box_mesh('PostR', 'Board', (0.07, 1.8, 0.07), (0.7, 0.9, -0.03), 'wood_dark')
node('Logo', 'Sprite3D', 'Board', position=v3(0, 2.2, 0.03), pixel_size=0.0022, texture=res('Texture2D', 'res://materials/logo.png'))
node('Card', 'Sprite3D', 'Board', position=v3(-0.4, 1.4, 0.03), pixel_size=0.0017)
node('Count', 'Label3D', 'Board', position=v3(0.32, 1.71, 0.03), pixel_size=0.0012, font_size=36, outline_size=8, outline_modulate='Color(0.18, 0.09, 0.03, 1)',
     modulate='Color(1, 0.85, 0.45, 1)', text='""')
node('Title', 'Label3D', 'Board', position=v3(0.32, 1.66, 0.03), pixel_size=0.0013, font_size=60, outline_size=14, outline_modulate='Color(0.18, 0.09, 0.03, 1)', vertical_alignment=0,
     modulate='Color(1, 0.97, 0.88, 1)', width=560.0, autowrap_mode=3, text='""')
node('Hint', 'Label3D', 'Board', position=v3(0.32, 1.38, 0.03), pixel_size=0.0012, font_size=40, outline_size=10, outline_modulate='Color(0.18, 0.09, 0.03, 1)', vertical_alignment=0,
     modulate='Color(1, 0.93, 0.78, 1)', width=600.0, autowrap_mode=3, text='""')
node('MenuButton', 'Area3D', 'Board', position=v3(0.92, 1.55, 0.03), script=res('Script', 'res://scripts/ui_button.gd'),
     icon=res('Texture2D', 'res://textures/ui/home.png'), size=0.2)
node('Label', 'Label3D', 'Board/MenuButton', position=v3(0, -0.15, 0), pixel_size=0.0012, font_size=40, outline_size=10,
     modulate='Color(1, 0.97, 0.88, 1)', outline_modulate='Color(0.18, 0.09, 0.03, 1)', text='"В меню"')
node('Tutorial', 'Node', script=res('Script', 'res://scripts/tutorial.gd'), card_path='NodePath("../Board/Card")',
     title_path='NodePath("../Board/Title")', hint_path='NodePath("../Board/Hint")', count_path='NodePath("../Board/Count")')
node('WinLabel', 'Node3D', position=v3(1.95, 1.75, 0.2), script=res('Script', 'res://scripts/win_panel.gd'),
     **{k: res('Texture2D', f'res://textures/ui/{f}.png') for k, f in
        [('star_on', 'star_on'), ('star_off', 'star_off'), ('replay_icon', 'replay'), ('map_icon', 'home'), ('next_icon', 'next')]})
node('Banner', 'Sprite3D', 'WinLabel', pixel_size=0.0013, alpha_cut=0, texture=res('Texture2D', 'res://textures/win.png'))
# fence: 2 m sections
FENCE = res('PackedScene', M + 'fence.glb')
k = 0
for (x0, z0, x1, z1) in [(-3.2, -4, 4, -4), (4, -4, 4, 4), (4, 4, -3.2, 4)]:
    L = math.hypot(x1 - x0, z1 - z0); ang = math.atan2(-(z1 - z0), x1 - x0)
    n = round(L / 2)
    for i in range(n):
        t = i / n
        node(f'Fence{k}', None, inst=FENCE, position=v3(x0 + (x1 - x0) * t, 0, z0 + (z1 - z0) * t), rotation=v3(0, ang, 0),
             scale=v3(L / n / 2, 1, 1)); k += 1
# whirligig on the fence
node('Whirligig', 'Node3D', position=v3(3.9, 1.45, -2.0), rotation=v3(0, -math.pi / 2, 0))
box_mesh('Stick', 'Whirligig', (0.04, 0.5, 0.04), (0, -0.2, 0), 'wood_dark')
node('Blades', 'Node3D', 'Whirligig', position=v3(0, 0.05, 0.05), script=res('Script', 'res://scripts/spin.gd'))
box_mesh('B1', 'Whirligig/Blades', (0.5, 0.08, 0.01), (0, 0, 0), 'red', (0.3, 0, 0))
box_mesh('B2', 'Whirligig/Blades', (0.08, 0.5, 0.01), (0, 0, 0), 'yellow', (0, 0.3, 0))
# trees, bushes, garden
TREE = res('PackedScene', M + 'tree.glb'); BUSH = res('PackedScene', M + 'bush.glb'); SUN = res('PackedScene', M + 'sunflower.glb')
for i, (x, z, sc, ry) in enumerate([(6, -6, 1.2, 0.3), (2, -7, 1.0, 1.5), (-1.5, -7.5, 1.3, 2.2), (7, 1.5, 1.1, 0.9), (5.5, 6, 0.9, 2.8)]):
    node(f'Tree{i}', None, inst=TREE, position=v3(x, 0, z), rotation=v3(0, ry, 0), scale=v3(sc, sc, sc))
for i, (x, z, sc) in enumerate([(3.5, -3.5, 1.2), (2.7, -3.6, 0.9), (-2.8, -3.5, 1.1), (3.5, 3.4, 1.0), (-2.7, 3.5, 1.3), (0.6, 3.6, 0.8)]):
    node(f'Bush{i}', None, inst=BUSH, position=v3(x, 0, z), scale=v3(sc, sc, sc))
node('GardenBed', None, inst=res('PackedScene', M + 'garden_bed.glb'), position=v3(1.2, 0, -3.3))
node('GardenBed2', None, inst=res('PackedScene', M + 'garden_bed.glb'), position=v3(-0.6, 0, -3.3))
for i, x in enumerate((2.3, 2.6, 2.9, -1.7, -2.0)):
    node(f'Sunflower{i}', None, inst=SUN, position=v3(x, 0, -3.7), rotation=v3(0, 0.3 * i, 0), scale=v3(1, 1 + 0.08 * i, 1))
STONE = res('PackedScene', M + 'stone.glb')
for i, (x, z, r) in enumerate([(-2.7, 0.9, 0.2), (-2.1, 1.1, 1.0), (-1.5, 1.3, 0.4), (-0.95, 1.5, 1.6)]):
    node(f'Stone{i}', None, inst=STONE, position=v3(x, 0.0, z), rotation=v3(0, r, 0))
# far hills: real 3D, parallax for free
for i, (x, z, r, h) in enumerate([(-20, -45, 18, 6), (10, -55, 25, 9), (40, -35, 20, 7), (45, 10, 22, 6), (-10, 50, 25, 8), (-45, 0, 20, 7)]):
    sphere(f'Hill{i}', '.', 1.0, (x, -1, z), 'leaf', (r, h, r))
# clouds
for i, (x, y, z, sp) in enumerate([(-30, 20, -35, 0.6), (5, 24, -45, 0.45), (25, 18, -25, 0.7), (-15, 22, 30, 0.5), (35, 26, 20, 0.4)]):
    node(f'Cloud{i}', 'Node3D', position=v3(x, y, z), script=res('Script', 'res://scripts/drift.gd'), speed=sp)
    for j, (dx, dy, r) in enumerate([(0, 0, 3), (3, -0.5, 2.2), (-3, -0.6, 2.4), (1, 1.4, 2)]):
        sphere(f'Puff{j}', f'Cloud{i}', r, (dx, dy, 0), 'cloud', (1, 0.75, 1))

write(out)
