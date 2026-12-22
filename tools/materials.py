# Writes res://materials/*.tres. Soft painted look: wrapped diffuse, rim light, ink outline.
# name: (rgb, metallic, roughness, outline_width or 0)
MATS = {
 'copper': ((0.88, 0.5, 0.3), 0.55, 0.32, 0.003), 'blue_paint': ((0.2, 0.5, 0.92), 0.0, 0.38, 0.003),
 'brass': ((0.9, 0.62, 0.2), 0.7, 0.28, 0.003), 'brass_dark': ((0.62, 0.45, 0.18), 0.5, 0.5, 0),
 'pipe_inner': ((0.55, 0.33, 0.2), 0.3, 0.6, 0), 'pipe_deep': ((0.04, 0.03, 0.03), 0.0, 1.0, 0), 'rubber': ((0.1, 0.1, 0.11), 0.0, 0.55, 0.002),
 'steel': ((0.78, 0.8, 0.84), 0.7, 0.25, 0.002), 'red': ((0.88, 0.16, 0.12), 0.0, 0.35, 0.003),
 'yellow': ((0.99, 0.78, 0.15), 0.0, 0.4, 0.003), 'yellow_dark': ((0.85, 0.6, 0.1), 0.0, 0.5, 0), 'hoop_blue': ((0.25, 0.45, 0.7), 0.5, 0.32, 0.003),
 'barrel_wood': ((0.66, 0.42, 0.22), 0.0, 0.7, 0.004), 'barrel_wood2': ((0.6, 0.37, 0.19), 0.0, 0.7, 0.004), 'barrel_inner': ((0.36, 0.22, 0.12), 0.0, 0.9, 0),
 'leather': ((0.66, 0.36, 0.17), 0.0, 0.55, 0.003), 'leather_dark': ((0.3, 0.16, 0.08), 0.0, 0.8, 0), 'stitch': ((0.95, 0.82, 0.58), 0.0, 0.7, 0),
 'wood': ((0.7, 0.48, 0.27), 0.0, 0.75, 0.004), 'wood_dark': ((0.45, 0.28, 0.15), 0.0, 0.8, 0.004),
 'fence': ((0.8, 0.6, 0.36), 0.0, 0.8, 0.004), 'wall': ((0.96, 0.9, 0.76), 0.0, 0.85, 0.005),
 'roof': ((0.76, 0.3, 0.22), 0.0, 0.7, 0.005), 'window': ((0.55, 0.8, 0.95), 0.2, 0.15, 0.004),
 'skin': ((0.98, 0.74, 0.6), 0.0, 0.55, 0.002), 'glove': ((0.86, 0.62, 0.38), 0.0, 0.6, 0.002), 'glove_cuff': ((0.3, 0.45, 0.75), 0.0, 0.6, 0.002),
 'leaf': ((0.33, 0.66, 0.27), 0.0, 0.7, 0.006), 'leaf_dark': ((0.22, 0.5, 0.2), 0.0, 0.7, 0.005),
 'trunk': ((0.5, 0.33, 0.19), 0.0, 0.85, 0.005), 'stone': ((0.68, 0.66, 0.62), 0.0, 0.85, 0.004),
 'soil': ((0.42, 0.27, 0.16), 0.0, 0.95, 0.003), 'brick': ((0.72, 0.33, 0.24), 0.0, 0.85, 0.004),
 'petal': ((1.0, 0.82, 0.1), 0.0, 0.6, 0.003), 'cabbage': ((0.55, 0.8, 0.35), 0.0, 0.6, 0.003),
 'window_frame': ((0.97, 0.97, 0.95), 0.0, 0.6, 0.004), 'shutter': ((0.3, 0.6, 0.55), 0.0, 0.6, 0.004), 'shutter_dark': ((0.22, 0.48, 0.44), 0.0, 0.6, 0.003),
 'grass': ((0.47, 0.76, 0.32), 0.0, 0.9, 0), 'cloud': ((1, 1, 1), 0.0, 1.0, 0),
}
TEXTURED = {'grass', 'wood', 'fence', 'wall', 'soil', 'wood_dark'}  # written by hand, see textures/
for n, (c, met, rough, ol) in MATS.items():
    if n in TEXTURED:
        continue
    head = '[gd_resource type="StandardMaterial3D" load_steps=3 format=3]\n\n[ext_resource type="Shader" path="res://materials/outline.gdshader" id="1"]\n\n[sub_resource type="ShaderMaterial" id="outline"]\nrender_priority = 0\nshader = ExtResource("1")\nshader_parameter/width = %g\n\n' % ol if ol else '[gd_resource type="StandardMaterial3D" format=3]\n\n'
    body = '[resource]\n' + ('next_pass = SubResource("outline")\n' if ol else '')
    body += ('cull_mode = 2\n' if n in ('pipe_inner', 'pipe_deep') else '')
    body += 'albedo_color = Color(%g, %g, %g, 1)\nmetallic = %g\nroughness = %g\ndiffuse_mode = 2\nrim_enabled = true\nrim = 0.1\nrim_tint = 0.6\n' % (*c, met, rough)
    open('materials/%s.tres' % n, 'w').write(head + body)
print(len(MATS))
