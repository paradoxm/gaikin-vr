class_name Loading
extends Node3D
## Between scenes: a dark dome around the player, the logo, and a copper pipe that a running drop fills
## with water while the next scene loads in the background.

const MIN_TIME := 1.6
const TIPS := ["Гайку по часовой — закрутить, против — открутить.",
	"Рукой гайку только наживляют, дотягивают ключом.",
	"Без прокладки стык капает.",
	"Деталь можно взять издалека: наведи руку и сожми.",
	"Сумка на поясе: туда кладут ключи, гайки и прокладки.",
	"Вентиль против часовой — открыть, по часовой — закрыть."]
const PIPE := 0.9

var _water: MeshInstance3D
var _drop: MeshInstance3D
var _t := 0.0


static func _mat(c: Color, prio: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.render_priority = prio
	m.albedo_color = c
	return m


func _mesh(mesh: PrimitiveMesh, c: Color, prio: int, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	mesh.material = _mat(c, prio)
	m.mesh = mesh
	m.position = pos
	m.rotation = rot
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


func _cyl(r: float, h: float, c: Color, prio: int, x: float) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	return _mesh(m, c, prio, Vector3(x, -0.12, 0), Vector3(0, 0, PI / 2))


func _build(title: String) -> void:
	top_level = true
	var dome := SphereMesh.new()
	dome.radius = 4.0
	dome.height = 8.0
	dome.flip_faces = true
	var d := _mesh(dome, Color(0.06, 0.09, 0.16), 100, Vector3.ZERO)
	d.top_level = true
	d.global_position = global_position
	var logo := Sprite3D.new()
	logo.texture = preload("res://materials/logo.png")
	logo.pixel_size = 0.9 / logo.texture.get_width()
	logo.position = Vector3(0, 0.3, 0)
	logo.no_depth_test = true
	logo.render_priority = 110
	logo.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	add_child(logo)
	_cyl(0.05, PIPE, Color(0.86, 0.5, 0.3), 110, 0.0)
	_water = _cyl(0.038, PIPE, Color(0.45, 0.78, 1.0), 112, 0.0)
	for x in [-PIPE / 2, PIPE / 2]:
		_cyl(0.062, 0.06, Color(0.95, 0.72, 0.25), 114, x)
	var drop := SphereMesh.new()
	drop.radius = 0.035
	drop.height = 0.1
	_drop = _mesh(drop, Color(0.55, 0.85, 1.0), 116, Vector3(0, 0, 0))
	var label := Label3D.new()
	label.text = title
	label.font_size = 64
	label.pixel_size = 0.0012
	label.outline_size = 14
	label.outline_modulate = Color(0.1, 0.06, 0.03)
	label.modulate = Color(1, 0.95, 0.8)
	label.position = Vector3(0, -0.3, 0)
	label.no_depth_test = true
	label.render_priority = 118
	label.outline_render_priority = 117
	add_child(label)
	var tip: Label3D = label.duplicate()
	tip.text = "Совет: " + TIPS.pick_random()
	tip.font_size = 40
	tip.outline_size = 10
	tip.modulate = Color(0.75, 0.88, 1.0)
	tip.position = Vector3(0, -0.42, 0)
	add_child(tip)
	_show(0.0)


## 0..1: water up to that point of the pipe, the drop running ahead of it and hopping.
func _show(p: float) -> void:
	_water.scale = Vector3(1, maxf(p, 0.001), 1)
	_water.position.x = -PIPE / 2 + PIPE * p / 2
	var x := -PIPE / 2 + PIPE * fposmod(_t * 0.7, 1.0)
	_drop.position = Vector3(maxf(x, -PIPE / 2 + PIPE * p), -0.12 + 0.07 + absf(sin(_t * 9.0)) * 0.05, 0)


## Puts the loader in front of the eyes, loads `path`, then calls `done` with the scene.
func run(cam: Node3D, path: String, title: String, done: Callable) -> void:
	var f := -cam.global_basis.z
	f.y = 0.0
	f = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
	global_transform = Transform3D(Basis.looking_at(f), cam.global_position + f * 1.4 + Vector3(0, -0.1, 0))
	_build(title)
	ResourceLoader.load_threaded_request(path)
	var progress := []
	while true:
		var st := ResourceLoader.load_threaded_get_status(path, progress)
		var p := minf(progress[0] if progress else 0.0, _t / MIN_TIME)
		_show(p)
		if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS and _t >= MIN_TIME:
			break
		await get_tree().process_frame
		_t += get_process_delta_time()
	_show(1.0)
	await get_tree().create_timer(0.25).timeout
	done.call(ResourceLoader.load_threaded_get(path))
