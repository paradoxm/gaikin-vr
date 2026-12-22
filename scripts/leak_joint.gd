class_name LeakJoint
extends Node3D

## A pipe joint between cell_a and its neighbour on `side` (E or S). Y axis runs along the pipe.

const PUDDLE_GROW := [0.0, 0.015, 0.05, 0.1]

var cell_a := Vector2i.ZERO
var side := 1
var gasket: Item = null
var nut: Nut = null
var level: Level

var _drip: CPUParticles3D
var _spray_drops: CPUParticles3D
var _gush_drops: CPUParticles3D
var _spray_fan: MeshInstance3D
var _gush_fan: MeshInstance3D
var _puddle: MeshInstance3D
var _puddle_r := 0.0
var _fan_t := 0.0


func setup(lv: Level, c: Vector2i, s: int, axis: Vector3, puddle_y: float) -> void:
	level = lv
	cell_a = c
	side = s
	global_basis = Basis(Quaternion(Vector3.UP, axis))
	var up := (global_basis.inverse() * Vector3.UP).normalized()
	_drip = _add_drops(Fx.drops(5, 0.55, Vector3.DOWN, 4.0, 0.0, 0.15, 0.011), Vector3(0, -0.06, 0))
	_spray_drops = _add_drops(Fx.drops(28, 0.55, Vector3.UP, 40.0, 1.0, 1.6, 0.012), Vector3.ZERO)
	_gush_drops = _add_drops(Fx.drops(50, 0.7, Vector3.UP, 70.0, 1.6, 2.6, 0.015), Vector3.ZERO)
	_spray_fan = _add_fan(Fx.fan_mesh(up, 1.4, 0.06, 0.2, 0.06))
	_gush_fan = _add_fan(Fx.fan_mesh(up, 2.6, 0.06, 0.38, 0.18))
	_puddle = MeshInstance3D.new()
	var m := PlaneMesh.new()
	m.size = Vector2(2, 2)
	m.material = Fx.pool_material(true, float(c.x * 7 + c.y * 3 + s))
	_puddle.mesh = m
	_puddle.top_level = true
	_puddle.visible = false
	add_child(_puddle)
	_puddle.global_position = Vector3(global_position.x, puddle_y, global_position.z)


func is_active() -> bool:
	return level.side_has_pipe(cell_a, side) and level.side_has_pipe(cell_a + Level.DIRS[side], (side + 2) % 4)


## 0 dry, 1 drips (no gasket), 2 sprays (nut not tightened with a wrench), 3 gushes (no nut).
func leak_level() -> int:
	if nut == null:
		return 3
	if not nut.is_tight():
		return 2
	if gasket == null:
		return 1
	return 0


## lvl < 0: no water here.
func show_leak(lvl: int, delta: float) -> void:
	_drip.emitting = lvl == 1
	_spray_drops.emitting = lvl == 2
	_gush_drops.emitting = lvl == 3
	Sfx.hold(self, "leak_spray", lvl == 2)
	Sfx.hold(self, "leak_gush", lvl == 3)
	if lvl == 1 and randf() < delta * 1.6:
		Sfx.play_at("leak_drip", _puddle.global_position, 0.15)
	_fan_t = minf(_fan_t + delta * 4.0, 1.0) if lvl >= 2 else 0.0
	_show_fan(_spray_fan, lvl == 2)
	_show_fan(_gush_fan, lvl == 3)
	if lvl > 0:
		_puddle_r = minf(_puddle_r + PUDDLE_GROW[lvl] * delta, 0.3)
	else:
		_puddle_r = maxf(_puddle_r - 0.01 * delta, 0.0)
	_puddle.visible = _puddle_r > 0.01
	_puddle.scale = Vector3(_puddle_r, 1, _puddle_r)


func _show_fan(fan: MeshInstance3D, on: bool) -> void:
	fan.visible = on
	if on:
		(fan.material_override as ShaderMaterial).set_shader_parameter("fill", _fan_t)


func _add_drops(p: CPUParticles3D, offset: Vector3) -> CPUParticles3D:
	add_child(p)
	p.global_position = global_position + offset
	return p


func _add_fan(mesh: ArrayMesh) -> MeshInstance3D:
	var f := MeshInstance3D.new()
	f.mesh = mesh
	f.material_override = Fx.stream_material(true)
	f.visible = false
	add_child(f)
	return f
