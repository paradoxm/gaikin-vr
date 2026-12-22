class_name Level
extends Node3D

## Grid of pipe cells on the bench. Sides: 0 N (-Z), 1 E (+X), 2 S (+Z), 3 W (-X).
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
## Seconds for water to pass one pipe.
const STEP_TIME := 0.35
## Seconds the pipeline must stay dry to win.
const WIN_HOLD := 3.0
const MAX_OPEN_ENDS := 6

@export var cols := 2
@export var rows := 2
@export var cell := 0.4
@export var source_cell := Vector2i(0, 0)
@export_enum("N", "E", "S", "W") var source_side := 3
@export var target_cell := Vector2i(1, 1)
@export_enum("N", "E", "S", "W") var target_side := 1
## Height of the surface where puddles form.
@export var puddle_y := 0.852

var cells := {}
var joints := {}
var won := false
var flow_t := 0.0
## Last trace, read by tests: {"leaks": int, "reached": bool, "dry": bool, "ends": int}.
var state := {}

## Places where water got out while the valve was open: each costs a star.
var leaked := {}
var _dry_t := 0.0
var _fill := 0.0
var _ends: Array[MeshInstance3D] = []
var _end_keys: Array[String] = []
var _pour: MeshInstance3D
var _confetti: CPUParticles3D

@onready var grid: Marker3D = $Grid
@onready var items_root: Node3D = $Items
@onready var valve: Node3D = $Valve
@onready var outlet: Marker3D = $Outlet
@onready var barrel_water: MeshInstance3D = $Barrel/Water
@onready var win_label: Node3D = $WinLabel


func _ready() -> void:
	add_to_group("level")
	Sfx.hold(self, "garden_ambience", true, true)
	for y in rows:
		for x in cols:
			var c := Vector2i(x, y)
			for s in 4:
				var n := c + DIRS[s]
				var k := _key(c, s)
				if (_in_grid(n) or n == _outer(source_cell, source_side) or n == _outer(target_cell, target_side)) and not joints.has(k):
					var j := LeakJoint.new()
					j.name = "Joint_%d_%d_%d" % [k.x, k.y, k.z]
					add_child(j)
					j.global_position = _edge(Vector2i(k.x, k.y), k.z)
					j.setup(self, Vector2i(k.x, k.y), k.z, dir3(k.z), puddle_y)
					joints[k] = j
	for i in MAX_OPEN_ENDS:
		_ends.append(_stream_node())
		_end_keys.append("")
	_pour = _stream_node()
	_pour.mesh = Fx.stream_mesh(Vector3(0, -0.4, 0), 0.026, $Barrel.global_position.y + 0.1 - outlet.global_position.y)
	_pour.global_position = outlet.global_position
	var pool := PlaneMesh.new()
	pool.size = Vector2(0.58, 0.58)
	pool.material = Fx.pool_material(false)
	barrel_water.mesh = pool
	_confetti = Fx.confetti()
	add_child(_confetti)
	_confetti.position = $Barrel.position + Vector3(0, 0.9, 0)
	win_label.visible = false
	$Board/MenuButton.pressed.connect(Game.menu)


func cell_center(c: Vector2i) -> Vector3:
	return grid.global_transform * Vector3(c.x * cell, 0, c.y * cell)


func dir3(s: int) -> Vector3:
	return grid.global_basis * Vector3(DIRS[s].x, 0, DIRS[s].y)


func joint_at(c: Vector2i, s: int) -> LeakJoint:
	return joints.get(_key(c, s))


func side_has_pipe(c: Vector2i, s: int) -> bool:
	if c == _outer(source_cell, source_side):
		return s == (source_side + 2) % 4
	if c == _outer(target_cell, target_side):
		return s == (target_side + 2) % 4
	var p: Pipe = cells.get(c)
	return p != null and s in p.sides()


func pipe_locked(p: Pipe) -> bool:
	for s in p.sides():
		var j := joint_at(p.cell, s)
		if j and (j.gasket or j.nut):
			return true
	return false


func nearest_installed_nut(pos: Vector3, radius: float) -> Nut:
	var j := _nearest_joint(pos, radius, func(j: LeakJoint) -> bool: return j.nut != null)
	return j.nut if j else null


func try_install(it: Item) -> bool:
	if not _try_install(it):
		return false
	var sound: String = {"pipe": "pipe_place", "gasket": "gasket_on", "nut": "nut_thread"}.get(it.kind, "")
	if sound:
		Sfx.play_at(sound, it.global_position)
	return true


func _try_install(it: Item) -> bool:
	match it.kind:
		"pipe":
			return _install_pipe(it)
		"gasket":
			var j := _nearest_joint(it.global_position, 0.12, func(j: LeakJoint) -> bool:
				return j.is_active() and j.gasket == null and j.nut == null)
			if j:
				j.gasket = it
				_attach(it, j)
				return true
		"nut":
			var j := _nearest_joint(it.global_position, 0.12, func(j: LeakJoint) -> bool:
				return j.is_active() and j.nut == null)
			if j:
				j.nut = it
				_attach(it, j)
				return true
	if it.kind in ["wrench", "nut", "gasket"]:
		var player: Player = get_tree().get_first_node_in_group("player")
		if player and it.global_position.distance_to(player.bag.global_position) < 0.25:
			player.stow(it)
			return true
	return false


func uninstall(it: Item) -> void:
	it.installed = false
	match it.kind:
		"pipe":
			cells.erase((it as Pipe).cell)
		"gasket":
			it.joint.gasket = null
		"nut":
			it.joint.nut = null
			(it as Nut).reset_turns()
	it.joint = null


func _physics_process(delta: float) -> void:
	flow_t = flow_t + delta if valve.is_open() else 0.0
	var front := flow_t / STEP_TIME if flow_t > 0.0 else -1.0
	var tr := _trace()
	var leaks := 0
	for j: LeakJoint in joints.values():
		var lvl := -1
		if tr.joints.has(j) and front >= tr.joints[j]:
			lvl = j.leak_level()
			if lvl > 0:
				leaks += 1
				leaked[j] = true
		j.show_leak(lvl, delta)
	var ends := 0
	for e in tr.ends:
		if front >= e.step and ends < _ends.size():
			_show_stream(ends, e.pos, e.dir, delta)
			leaked[_end_keys[ends]] = true
			Sfx.hold(_ends[ends], "water_stream", true)
			ends += 1
	for i in range(ends, _ends.size()):
		_ends[i].visible = false
		Sfx.hold(_ends[i], "water_stream", false)
		_end_keys[i] = ""
	var reached: bool = tr.target >= 0 and front >= tr.target
	_grow(_pour, reached, delta)
	Sfx.hold(_pour, "barrel_fill", reached)
	if reached:
		_fill = minf(_fill + delta / 8.0, 1.0)
	barrel_water.visible = _fill > 0.0
	barrel_water.position.y = lerpf(0.06, 0.74, _fill)
	var dry := leaks == 0 and ends == 0
	state = {"leaks": leaks, "reached": reached, "dry": dry, "ends": ends}
	if reached and dry and not won:
		_dry_t += delta
		if _dry_t >= WIN_HOLD:
			_win()
	else:
		_dry_t = 0.0


## Follows water from the source: which joints it reaches and at what step, open ends, the target step.
func _trace() -> Dictionary:
	var res := {"joints": {}, "ends": [], "target": -1}
	var p: Pipe = cells.get(source_cell)
	if p == null or not (source_side in p.sides()):
		res.ends.append({"pos": _edge(source_cell, source_side), "dir": dir3((source_side + 2) % 4), "step": 0})
		return res
	res.joints[joint_at(source_cell, source_side)] = 0
	var seen := {source_cell: true}
	var queue := [[source_cell, 1]]
	while not queue.is_empty():
		var it: Array = queue.pop_front()
		var c: Vector2i = it[0]
		var step: int = it[1]
		for s in cells[c].sides():
			if c == source_cell and s == source_side:
				continue
			var j := joint_at(c, s)
			if c == target_cell and s == target_side:
				res.joints[j] = step
				res.target = step
				continue
			var n := c + DIRS[s]
			var np: Pipe = cells.get(n)
			if np and ((s + 2) % 4) in np.sides():
				if not res.joints.has(j):
					res.joints[j] = step
				if not seen.has(n):
					seen[n] = true
					queue.append([n, step + 1])
			else:
				res.ends.append({"pos": _edge(c, s), "dir": dir3(s), "step": step})
	return res


func _stream_node() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.top_level = true
	m.visible = false
	m.material_override = Fx.stream_material()
	m.set_meta("fill", 0.0)
	add_child(m)
	return m


func _show_stream(i: int, pos: Vector3, dir: Vector3, delta: float) -> void:
	var key := "%s%s" % [pos.snapped(Vector3.ONE * 0.01), dir.snapped(Vector3.ONE * 0.01)]
	if _end_keys[i] != key:
		_end_keys[i] = key
		_ends[i].mesh = Fx.stream_mesh(dir * 1.5, 0.03, -pos.y)
		_ends[i].global_position = pos
		_ends[i].set_meta("fill", 0.0)
	_grow(_ends[i], true, delta)


func _grow(m: MeshInstance3D, on: bool, delta: float) -> void:
	var f: float = minf(m.get_meta("fill") + delta * 3.0, 1.0) if on else 0.0
	m.set_meta("fill", f)
	m.visible = on
	(m.material_override as ShaderMaterial).set_shader_parameter("fill", f)


func _install_pipe(p: Pipe) -> bool:
	var local := grid.global_transform.affine_inverse() * p.global_position
	var c := Vector2i(roundi(local.x / cell), roundi(local.z / cell))
	if not _in_grid(c) or cells.has(c):
		return false
	if Vector2(local.x - c.x * cell, local.z - c.y * cell).length() > cell * 0.6 or absf(local.y) > 0.3:
		return false
	p.steps = _pipe_steps(p)
	p.cell = c
	cells[c] = p
	p.freeze = true
	p.installed = true
	p.global_transform = Transform3D(grid.global_basis * Basis(Vector3.UP, -p.steps * PI / 2), cell_center(c))
	return true


## Grid rotation whose open ends match where the held pipe's ends really point (a flipped elbow too);
## falls back to the yaw of its X axis when the ends point up or down.
func _pipe_steps(p: Pipe) -> int:
	var seen: Array[int] = []
	for b in p.base_sides:
		var d := grid.global_basis.inverse() * (p.global_basis * Vector3(DIRS[b].x, 0, DIRS[b].y))
		if Vector2(d.x, d.z).length() < 0.6:
			seen.clear()
			break
		var best := 0
		for k in 4:
			if Vector2(DIRS[k]).dot(Vector2(d.x, d.z)) > Vector2(DIRS[best]).dot(Vector2(d.x, d.z)):
				best = k
		seen.append(best)
	seen.sort()
	for s in 4:
		var r: Array[int] = []
		for b in p.base_sides:
			r.append((b + s) % 4)
		r.sort()
		if r == seen:
			return s
	var x := grid.global_basis.inverse() * p.global_basis.x
	return posmod(-roundi(atan2(-x.z, x.x) / (PI / 2)), 4)


func _attach(it: Item, j: LeakJoint) -> void:
	it.freeze = true
	it.installed = true
	it.joint = j
	it.global_transform = j.global_transform


func _nearest_joint(pos: Vector3, radius: float, ok: Callable) -> LeakJoint:
	var best: LeakJoint = null
	var best_d := radius
	for j: LeakJoint in joints.values():
		var d := pos.distance_to(j.global_position)
		if d < best_d and ok.call(j):
			best = j
			best_d = d
	return best


func stars() -> int:
	return clampi(3 - leaked.size(), 1, 3)


func _win() -> void:
	won = true
	Game.finish(Game.current, stars())
	win_label.show_result(stars())
	win_label.visible = true
	win_label.scale = Vector3.ONE * 0.05
	var tw := create_tween()
	tw.tween_property(win_label, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var bob := create_tween().set_loops()
	var y := win_label.position.y
	bob.tween_property(win_label, "position:y", y + 0.05, 1.2).set_trans(Tween.TRANS_SINE)
	bob.tween_property(win_label, "position:y", y, 1.2).set_trans(Tween.TRANS_SINE)
	_confetti.restart()
	Sfx.play_at("win", win_label.global_position, 0.0)
	for h in get_tree().get_nodes_in_group("hands"):
		h.pulse(1.0, 0.4)


func _in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < cols and c.y < rows


func _outer(c: Vector2i, s: int) -> Vector2i:
	return c + DIRS[s]


func _edge(c: Vector2i, s: int) -> Vector3:
	return cell_center(c) + dir3(s) * cell * 0.5


## Every edge is stored once: as the E or S side of its left/top cell.
func _key(c: Vector2i, s: int) -> Vector3i:
	if s == 0:
		return Vector3i(c.x, c.y - 1, 2)
	if s == 3:
		return Vector3i(c.x - 1, c.y, 1)
	return Vector3i(c.x, c.y, s)
