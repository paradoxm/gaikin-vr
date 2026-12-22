class_name Player
extends XROrigin3D

const FADE_TIME := 0.12

var _lit: TeleportPoint = null
var _aimer: Node = null
var _at: Node3D = null
var _dots := MultiMeshInstance3D.new()
var _marker := MeshInstance3D.new()
var _dot_mat := StandardMaterial3D.new()

## The map sets a longer, looser arc: its stops are several metres apart.
var arc_speed := 5.5
const ARC_DT := 0.025
var arc_snap := 1.5
const DOTS := 48
const DOT_STEP := 0.14

@onready var camera: XRCamera3D = $Camera
@onready var bag: Node3D = $Bag
@onready var bag_slot: Marker3D = $Bag/Tilt/WrenchSlot
@onready var fade: MeshInstance3D = $Camera/Fade


func _ready() -> void:
	var xr := XRServer.find_interface("OpenXR")
	if xr and xr.has_signal("pose_recentered"):
		# holding the Meta button recenters the system; put the player back on their point, facing the bench
		xr.pose_recentered.connect(func() -> void:
			if _at:
				teleport_to(_at, false))
	_dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var dot := SphereMesh.new()
	dot.radius = 0.022
	dot.height = 0.044
	dot.radial_segments = 8
	dot.rings = 4
	dot.material = _dot_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dot
	mm.instance_count = DOTS
	_dots.multimesh = mm
	_dots.top_level = true
	_dots.visible = false
	add_child(_dots)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.16
	disc.bottom_radius = 0.16
	disc.height = 0.01
	_marker.mesh = disc
	_marker.top_level = true
	_marker.visible = false
	add_child(_marker)
	for it in bag_slot.get_children():
		stow.call_deferred(it)
	_go_to_start.call_deferred()


func _go_to_start() -> void:
	var start := get_tree().get_first_node_in_group("teleport_start")
	if Game.arriving:
		Game.arriving = false
		(fade.material_override as StandardMaterial3D).albedo_color.a = 1.0
		fade.visible = true
		get_tree().create_timer(0.3).timeout.connect(fade_to.bind(0.0))
	if start:
		teleport_to(start, false)
		get_tree().create_timer(0.6).timeout.connect(func() -> void: teleport_to(start, false))


func _process(_delta: float) -> void:
	var f := -camera.global_basis.z
	f.y = 0.0
	f = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
	var r := Vector3(-f.z, 0.0, f.x)
	bag.global_position = camera.global_position + Vector3(0, -0.72, 0) + f * 0.1 + r * 0.2
	bag.global_basis = Basis.looking_at(f)


## A part's turning axis (its Y) pointed away from the eyes: a positive turn about it looks clockwise.
## Seen from the side the end nearer the eyes is a coin toss, so the side flips only past a clear margin.
func away_axis(part: Node3D) -> Vector3:
	var ax := part.global_basis.y
	var to := (part.global_position - camera.global_position).normalized()
	var d := ax.dot(to)
	var sign: float = part.get_meta("away_sign", 1.0 if d >= 0.0 else -1.0)
	if absf(d) > 0.25:
		sign = signf(d)
	part.set_meta("away_sign", sign)
	return ax * sign


func stow(it: Item) -> void:
	it.freeze = true
	it.collision_layer = 8
	if it.kind == "wrench":
		it.reparent(bag_slot)
		it.transform = Transform3D.IDENTITY
		return
	var small := bag.get_node("Small")
	var taken := small.get_children().map(func(c: Node) -> int: return c.get_meta("slot", -1))
	var n := 0
	while n in taken:
		n += 1
	it.set_meta("slot", n)
	it.reparent(small)
	it.transform = Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(-0.06 + 0.04 * (n % 4), 0.01 + 0.02 * (n / 4), 0.0))


func snap_turn(angle: float) -> void:
	var pivot := camera.global_position
	var t := global_transform
	t.origin -= pivot
	t = t.rotated(Vector3.UP, angle)
	t.origin += pivot
	global_transform = t


func teleport_to(p: Node3D, with_fade := true) -> void:
	_at = p
	if OS.is_debug_build():
		print("GAIKIN teleport ", p.name)
	if with_fade:
		Sfx.play_at("teleport", p.global_position)
		await fade_to(1.0)
	rotation.y = p.global_rotation.y - camera.rotation.y
	var off := camera.global_position - global_position
	off.y = 0.0
	global_position = p.global_position - off
	if with_fade:
		await fade_to(0.0)


## Throws a dotted arc from the hand; where it lands, the nearest teleport ring within arc_snap lights up.
## dir = ZERO hides the arc (only for the hand that drew it).
func aim_teleport(from: Vector3, dir: Vector3, by: Node) -> TeleportPoint:
	if dir == Vector3.ZERO:
		if by == _aimer:
			_aimer = null
			_dots.visible = false
			_marker.visible = false
			_light(null)
		return null
	_aimer = by
	var pts: Array[Vector3] = [from]
	var v := dir.normalized() * arc_speed
	var p := from
	var land := Vector3.INF
	var space := get_world_3d().direct_space_state
	for i in 80:
		var np := p + v * ARC_DT
		v.y -= 9.8 * ARC_DT
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, np, 1))
		if hit:
			land = hit.position
			pts.append(land)
			break
		pts.append(np)
		p = np
	var target: TeleportPoint = null
	if land != Vector3.INF:
		var best := arc_snap
		var here := Vector2(camera.global_position.x, camera.global_position.z)
		for t: TeleportPoint in get_tree().get_nodes_in_group("teleport"):
			var tp := Vector2(t.global_position.x, t.global_position.z)
			var d := tp.distance_to(Vector2(land.x, land.z))
			if d < best and tp.distance_to(here) > 0.5:
				best = d
				target = t
	_draw_arc(pts, target, land)
	_light(target)
	return target


func _draw_arc(pts: Array[Vector3], target: TeleportPoint, land: Vector3) -> void:
	var n := 0
	var carry := 0.0
	for i in range(1, pts.size()):
		var a := pts[i - 1]
		var seg := pts[i] - a
		var length := seg.length()
		var d := carry
		while d < length and n < DOTS:
			_dots.multimesh.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * (1.0 - 0.5 * n / DOTS)), a + seg * (d / length)))
			n += 1
			d += DOT_STEP
		carry = d - length
	_dots.multimesh.visible_instance_count = n
	_dots.visible = true
	_dot_mat.albedo_color = Color(0.35, 0.95, 1.0) if target else Color(0.9, 0.9, 0.9, 0.6)
	_marker.visible = land != Vector3.INF
	if _marker.visible:
		_marker.global_position = (target.global_position if target else land) + Vector3(0, 0.03, 0)
		_marker.scale = Vector3.ONE * (1.0 + 0.15 * sin(Time.get_ticks_msec() / 120.0)) * (1.0 if target else 0.6)
		_marker.material_override = _dot_mat


func _light(hit: TeleportPoint) -> void:
	if hit != _lit:
		if _lit:
			_lit.highlight(false)
		if hit:
			hit.highlight(true)
		_lit = hit


func fade_to(alpha: float) -> void:
	var mat: StandardMaterial3D = fade.material_override
	fade.visible = true
	var tw := create_tween()
	tw.tween_property(mat, "albedo_color:a", alpha, FADE_TIME)
	await tw.finished
	fade.visible = alpha > 0.0
