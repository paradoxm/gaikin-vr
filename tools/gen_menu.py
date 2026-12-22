# Generator for scenes/menu.tscn (level map). Reference: concepts/r1/12-map-ground.png; layout: art/menu_layout.json.
# Like gen_level01: after the first run the scene is edited in Godot; pass --force to overwrite.
import json, math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from tscn import *  # noqa
out = sys.argv[1]
assert not os.path.exists(out) or '--force' in sys.argv, out + ' exists; pass --force to overwrite'
L = json.load(open(os.path.join(os.path.dirname(__file__), '..', 'art', 'menu_layout.json')))

node('Menu', 'Node3D', None, script=res('Script', 'res://scripts/menu.gd'))
sky = sub('ProceduralSkyMaterial', sky_top_color='Color(0.32, 0.58, 0.95, 1)', sky_horizon_color='Color(0.78, 0.89, 1, 1)',
          ground_bottom_color='Color(0.3, 0.45, 0.25, 1)', ground_horizon_color='Color(0.7, 0.82, 0.7, 1)')
env = sub('Environment', background_mode=2, sky=sub('Sky', sky_material=sky), ambient_light_source=3,
          ambient_light_energy=0.7, tonemap_mode=2)
node('Env', 'WorldEnvironment', environment=env)
node('Sun', 'DirectionalLight3D', rotation=v3(-0.95, 0.55, 0), light_energy=1.1, light_color='Color(1, 0.96, 0.88, 1)')
node('Ground', 'StaticBody3D')
node('Shape', 'CollisionShape3D', 'Ground', position=v3(0, -0.5, 0), shape=sub('BoxShape3D', size=v3(120, 1, 120)))
node('Grass', 'MeshInstance3D', 'Ground', mesh=sub('PlaneMesh', size='Vector2(120, 120)'), **{'surface_material_override/0': mat('grass')})
node('Deck', 'StaticBody3D')
node('Shape', 'CollisionShape3D', 'Deck', position=v3(0, 0.15, 0), shape=sub('BoxShape3D', size=v3(3.2, 0.3, 2.0)))
node('Map', None, inst=res('PackedScene', M + 'menu_ground.glb'))
node('Start', None, inst=res('PackedScene', 'res://scenes/parts/teleport_point.tscn'), groups=['teleport_start'],
     position=v3(0, 0.3, 0.2), rotation=v3(0, 0, 0))
node('Hint', 'Label3D', position=v3(0, 1.25, -1.12), pixel_size=0.0012, font_size=44, outline_size=12,
     modulate='Color(1, 0.97, 0.88, 1)', outline_modulate='Color(0.18, 0.09, 0.03, 1)',
     text='"Наведи луч на табличку уровня\nи нажми курок, хват или сделай щипок"')
SIGN = res('PackedScene', M + 'sign.glb'); LOCK = res('PackedScene', M + 'padlock.glb')
BODY = res('PackedScene', M + 'valve_body.glb'); WHEEL = res('PackedScene', M + 'valve_wheel.glb')
STAR = res('Texture2D', 'res://textures/ui/star_off.png')
for i, (x, z) in enumerate(L['stops']):
    s = f'Stop{i}'
    face = math.atan2(-x, -z)  # sign faces the deck
    node(s, 'Area3D', position=v3(x, 0, z), rotation=v3(0, face, 0), script=res('Script', 'res://scripts/ui_button.gd'), size=3.0)
    node(f'At{i}', None, inst=res('PackedScene', 'res://scenes/parts/teleport_point.tscn'),
         position=v3(x + 2.2 * math.sin(face), 0, z + 2.2 * math.cos(face)), rotation=v3(0, face, 0))
    node('Valve', None, s, inst=BODY, position=v3(0, L['pipe_y'] - 0.1, 0), scale=v3(1.8, 1.8, 1.8))
    node('Wheel', None, s, inst=WHEEL, position=v3(0, L['pipe_y'] + 0.28, 0), scale=v3(1.8, 1.8, 1.8))
    node('Sign', 'Node3D', s, position=v3(0.8, 0, 0.35), scale=v3(1.5, 1.5, 1.5))
    node('Model', None, f'{s}/Sign', inst=SIGN)
    node('Number', 'Label3D', f'{s}/Sign', position=v3(0, 1.33, 0.035), pixel_size=0.004, font_size=64, outline_size=16,
         modulate='Color(1, 0.97, 0.88, 1)', outline_modulate='Color(0.25, 0.13, 0.05, 1)', text=f'"{i + 1}"')
    for k in range(3):
        node(f'Star{k}', 'Sprite3D', f'{s}/Sign', position=v3((k - 1) * 0.16, 1.1, 0.035), pixel_size=0.00072, texture=STAR,
             alpha_cut=2)
    node('Lock', None, f'{s}/Sign', inst=LOCK, position=v3(0.3, 0.98, 0.06))
# workbench and barrel by stop 1, beds, trees
x0, z0 = L['stops'][0]
node('Bench', None, inst=res('PackedScene', M + 'workbench.glb'), position=v3(x0 - 1.9, 0, z0 + 0.2), rotation=v3(0, 0.5, 0))
node('Barrel', None, inst=res('PackedScene', M + 'barrel.glb'), position=v3(x0 - 2.3, 0, z0 + 1.4))
BED = res('PackedScene', M + 'garden_bed.glb')
for i, (x, z, r) in enumerate([(5.5, -4.5, 0.2), (6.0, -6.0, 0.2), (-5.5, -5.5, -0.3), (-6.5, -12.5, 0.4)]):
    node(f'Bed{i}', None, inst=BED, position=v3(x, 0, z), rotation=v3(0, r, 0))
TREE = res('PackedScene', M + 'tree.glb'); BUSH = res('PackedScene', M + 'bush.glb'); SUN = res('PackedScene', M + 'sunflower.glb')
for i, (x, z, sc) in enumerate([(-6, -2, 1.4), (8, -11, 1.2), (-9, -16, 1.3), (6, -21, 1.1), (-4, -24, 1.2), (12, -3, 1.0)]):
    node(f'Tree{i}', None, inst=TREE, position=v3(x, 0, z), rotation=v3(0, i * 1.3, 0), scale=v3(sc, sc, sc))
for i, (x, z) in enumerate([(-3, 1.6), (3.2, 1.2), (-4.5, -8.6), (5.2, -9.5), (1.8, -15.5), (-3.5, -19)]):
    node(f'Bush{i}', None, inst=BUSH, position=v3(x, 0, z))
for i, x in enumerate((-2.6, -2.3, 2.4, 2.8)):
    node(f'Sunflower{i}', None, inst=SUN, position=v3(x, 0, 0.9), rotation=v3(0, 0.4 * i, 0))
FENCE = res('PackedScene', M + 'fence.glb')
for i, (x, z, r) in enumerate([(-8, -5, 0.15), (-6, -5.3, 0.15), (5, -15, -0.1), (7, -14.8, -0.1), (9, -14.6, -0.1)]):
    node(f'Fence{i}', None, inst=FENCE, position=v3(x, 0, z), rotation=v3(0, r, 0))
for i, (x, z, r, h) in enumerate([(-25, -50, 20, 7), (10, -60, 28, 10), (40, -40, 22, 7), (45, 10, 22, 6), (-45, 0, 20, 7)]):
    sphere(f'Hill{i}', '.', 1.0, (x, -1, z), 'leaf', (r, h, r))
for i, (x, y, z, sp) in enumerate([(-30, 20, -35, 0.6), (5, 24, -45, 0.45), (25, 18, -25, 0.7)]):
    node(f'Cloud{i}', 'Node3D', position=v3(x, y, z), script=res('Script', 'res://scripts/drift.gd'), speed=sp)
    for j, (dx, dy, r) in enumerate([(0, 0, 3), (3, -0.5, 2.2), (-3, -0.6, 2.4), (1, 1.4, 2)]):
        sphere(f'Puff{j}', f'Cloud{i}', r, (dx, dy, 0), 'cloud', (1, 0.75, 1))
write(out)
