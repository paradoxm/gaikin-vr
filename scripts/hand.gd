class_name Hand
extends XRController3D

## Tracks rotation of the hand around an axis between frames.
class Twist:
	## Signed wrist turn, clockwise as the player sees it is positive. The first ~8 degrees of a grab decide
	## the reference once: the part's axis (pointing away from the player) or the forearm, whichever the turn
	## is mostly about. Each step is the turn's component along it, so tracking noise cannot flip the sign.
	var prev := Basis()
	var acc := Vector3.ZERO
	var by_forearm := -1

	func start(b: Basis) -> void:
		prev = b
		acc = Vector3.ZERO
		by_forearm = -1

	func step(b: Basis, away: Vector3, fore: Vector3) -> float:
		var q := Quaternion((b * prev.inverse()).orthonormalized())
		prev = b
		var a := q.get_angle()
		var rv := q.get_axis() * a if a > 0.0001 else Vector3.ZERO
		if by_forearm < 0:
			acc += rv
			if acc.length() < 0.15:
				return 0.0
			by_forearm = 1 if absf(acc.dot(fore)) > absf(acc.dot(away)) else 0
			rv = acc
		return rv.dot(fore if by_forearm == 1 else away)


## Thumb directions in the model (fingers -Z, index side +Y, palm -X): spread out when open, over the index when gripping.
var THUMB_OPEN := Quaternion(Basis.looking_at(Vector3(-0.45, 0.45, -0.75)))
var THUMB_GRIP := Quaternion(Basis.looking_at(Vector3(-0.5, -0.1, -0.85)))
var held: Item = null
var twisting: Node3D = null
## Set by tests: input comes from sim_* instead of the controller.
var simulated := false
var sim_grip := false
var sim_trigger := false

var _grip := false
var _trigger := false
var _twist := Twist.new()
var _wtwist := Twist.new()
var _wrench_nut: Nut = null
var _aiming := false
var _button: UiButton = null
var _button_t := 0.0
var _poked: UiButton = null
var _laser := MeshInstance3D.new()
var _laser_mat := StandardMaterial3D.new()
var _twist_reach := 0.25
var _pinch_aim := false
var _far: Item = null
var _far_last: Item = null
var _far_t := 0.0
var _reticle := MeshInstance3D.new()
var _prev_pos := Vector3.ZERO
var _vel := Vector3.ZERO

const FAR_REACH := 2.5
const FAR_CONE := 0.97  # cos 14 deg
## Squeezing a controller tilts it; the part last marked stays the target this long.
const FAR_GRACE := 0.4
var _turned := false

@onready var grab_area: Area3D = $GrabArea
@onready var grab_shape: CollisionShape3D = $GrabArea/Shape
@onready var fingers: Array[Node3D] = [$Model/F0, $Model/F1, $Model/F2, $Model/F3]
@onready var thumb: Node3D = $Model/Thumb


func _ready() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.07
	ring.outer_radius = 0.085
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(0.35, 0.95, 1.0)
	rm.no_depth_test = true
	ring.material = rm
	_reticle.mesh = ring
	_reticle.top_level = true
	_reticle.visible = false
	add_child(_reticle)
	var beam := BoxMesh.new()
	beam.size = Vector3(0.006, 0.006, 1.0)
	_laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.material = _laser_mat
	_laser.mesh = beam
	_laser.top_level = true
	_laser.visible = false
	add_child(_laser)


func _physics_process(_delta: float) -> void:
	_vel = _vel.lerp((global_position - _prev_pos) / maxf(_delta, 0.001), 0.5)
	_prev_pos = global_position
	var tracked := not simulated and is_tracked_hand()
	var joints := Gestures.tracker_for(tracker) if tracked else null
	var fist := Gestures.fist(joints)
	var g: bool
	if simulated:
		g = sim_grip
	elif fist >= 0.0:
		g = fist > (0.35 if _grip else 0.65)
	else:
		g = get_float("grip") > (0.35 if _grip else 0.65)
	if g != _grip and OS.is_debug_build():
		print("GAIKIN %s %s fist %.2f grasp %.2f" % [tracker, "close" if g else "open", fist, get_float("grip")])
	_update_far()
	_update_button()
	if g != _grip:
		_grip = g
		if g:
			grab()
		else:
			release()
	var t: bool
	if simulated:
		t = sim_trigger
	elif fist >= 0.0:
		t = Gestures.pinch(joints, fist, _trigger)
	else:
		t = get_float("trigger") > (0.35 if _trigger else 0.65)
	if t != _trigger:
		_trigger = t
		if t and _button and not held:
			_press_button()
		elif t and not _grip and not held and not twisting:
			_pinch_aim = true
		elif _pinch_aim:
			_pinch_aim = false
			var player: Player = get_parent()
			var target := player.aim_teleport(aim().origin, -aim().basis.z, self)
			player.aim_teleport(global_position, Vector3.ZERO, self)
			if target:
				player.teleport_to(target)
	var curl := 1.0 if held or twisting else (float(_grip) if simulated else (fist if fist >= 0.0 else get_float("grip")))
	for f in fingers:
		f.rotation.y = lerpf(f.rotation.y, curl * 1.25, 0.4)
	thumb.quaternion = thumb.quaternion.slerp(THUMB_OPEN.slerp(THUMB_GRIP, curl), 0.4)
	var nut := twisting as Nut
	if nut and (nut.came_off or nut.hand_turns < 0.35) and global_position.distance_to(nut.global_position) > \
			_twist_reach - (0.09 if nut.came_off else 0.01):
		take(nut)  # unscrewed (or barely started) and pulled off the pipe; a fresh one needs a longer pull
	if twisting and global_position.distance_to(twisting.global_position) > _twist_reach:
		twisting = null
	if twisting:
		twisting.add_twist(_twist.step(transform.basis, _away(twisting), _fore()), self)
	_update_wrench()
	if _pinch_aim and _grip:
		_pinch_aim = false
		(get_parent() as Player).aim_teleport(global_position, Vector3.ZERO, self)
	if _pinch_aim:
		(get_parent() as Player).aim_teleport(aim().origin, -aim().basis.z, self)
	elif not simulated and not is_tracked_hand():
		_update_stick()


func grab() -> void:
	if _button and not held:
		_press_button()
		return
	var near := _near()
	var best: Node3D = near[0]
	var mode: int = near[1]
	var far := _far if _far else (_far_last if _far_t < FAR_GRACE and is_instance_valid(_far_last) and _far_last.grab_mode(self) == 1 else null)
	if best == null and far:
		best = far
		mode = 1
		_pull(far)
	if OS.is_debug_build():
		print("GAIKIN grab ", best.name if best else "nothing", " mode ", mode, " tracked ", is_tracked_hand())
	if best == null:
		return
	if mode == 1:
		held = best
		held.begin_hold(self)
	else:
		twisting = best
		_twist_reach = global_position.distance_to(best.global_position) + 0.15
		_twist.start(transform.basis)
	pulse(0.4, 0.04)


## [part, mode] the palm is on: a nut on the pipe or the valve (mode 2) beats loose parts, the other hand's part
## can be taken over; [null, 0] when nothing is in reach.
func _near() -> Array:
	# a direct query: Jolt does not report frozen bodies to a moving Area3D
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = grab_shape.shape
	q.transform = grab_shape.global_transform
	q.collision_mask = grab_area.collision_mask
	q.collide_with_areas = true
	var best: Node3D = null
	var best_d := INF
	var mode := 0
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 16):
		var o: Node = hit.collider
		var n: Node = o if o.has_method("grab_mode") else o.get_parent()
		if not n.has_method("grab_mode"):
			continue
		var m: int = n.grab_mode(self)
		var d := global_position.distance_to(n.global_position)
		if m == 2:
			d -= 1.0
		if m != 0 and d < best_d:
			best = n
			best_d = d
			mode = m
	for h in get_tree().get_nodes_in_group("hands"):
		if h != self and h.held and global_position.distance_to(h.held.global_position) < 0.2:
			var d2 := global_position.distance_to(h.held.global_position)
			if d2 < best_d:
				best = h.held
				best_d = d2
				mode = 1
	return [best, mode]


## Free hand pointing at a loose part within FAR_REACH: a ring marks it, a grip pulls it into the hand.
## The ring always marks what a grip takes: the loose part at the palm, else the one pointed at.
func _update_far() -> void:
	_far = null
	var ring: Node3D = null
	if not held and not twisting and not _grip:
		var near := _near()
		if near[1] == 1:
			ring = near[0]
	if not held and not twisting and not _grip and ring == null:
		var dir := -aim().basis.z
		var best := FAR_CONE
		for n in get_tree().get_nodes_in_group("items"):
			var it := n as Item
			if it == null or it.held_by or it.grab_mode(self) != 1:
				continue
			var to := it.global_position - global_position
			var d := to.length()
			if d < 0.15 or d > FAR_REACH:
				continue
			var c := to.dot(dir) / d
			if c > best:
				best = c
				_far = it
	_far_t += get_physics_process_delta_time()
	if _far:
		_far_last = _far
		_far_t = 0.0
	if _far:
		ring = _far
	_reticle.visible = ring != null
	if ring and not ring.global_position.is_equal_approx(global_position):
		_reticle.global_position = ring.global_position
		_reticle.global_basis = Basis.looking_at(global_position - ring.global_position) * Basis(Vector3.RIGHT, PI / 2)


func _in_level() -> bool:
	return get_tree().get_first_node_in_group("level") != null


func _press_button() -> void:
	if OS.is_debug_build():
		print("GAIKIN press ", _button.get_parent().name, "/", _button.name)
	_button.press()
	pulse(0.5, 0.05)


## The button the free hand points at, with a laser to it (always shown on the map), and a poke: the palm touching
## a button presses it. A button stays selected for a moment after the ray slips off, so a squeeze that jerks
## the hand still presses it.
func _update_button() -> void:
	var b: UiButton = null
	var a := aim()
	var end := a.origin - a.basis.z * 30.0
	if not held and not twisting and not _pinch_aim:
		var q := PhysicsRayQueryParameters3D.create(a.origin, end, UiButton.LAYER | 1)
		q.collide_with_areas = true
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			end = hit.position
			var ub := hit.collider as UiButton
			b = ub if ub and ub.enabled else null
		if b:
			_far = null
	_button_t = 0.0 if b else _button_t + get_physics_process_delta_time()
	if b == null and _button_t < 0.35 and _button and is_instance_valid(_button) and not held:
		b = _button
	_laser.visible = (b != null or not _in_level()) and not held and not _pinch_aim and not _aiming
	if _laser.visible:
		var len := a.origin.distance_to(end)
		_laser.global_transform = Transform3D(a.basis.scaled_local(Vector3(1, 1, len)), a.origin - a.basis.z * len * 0.5)
		_laser_mat.albedo_color = Color(1.0, 0.85, 0.2, 0.9) if b else Color(1, 1, 1, 0.35)
	if b != _button:
		if _button and is_instance_valid(_button):
			_button.hover(false)
		_button = b
		if b:
			b.hover(true)
			pulse(0.15, 0.02)
	var touch: UiButton = null
	for n in get_tree().get_nodes_in_group("ui_buttons"):
		if global_position.distance_to(n.global_position) < 0.07:
			touch = n
	if touch and touch != _poked and not held:
		touch.press()
		pulse(0.4, 0.04)
	_poked = touch


## Flies a far part into the palm once it is held.
func _pull(it: Item) -> void:
	await get_tree().physics_frame
	if held != it or it.kind == "wrench":
		return
	it._snap = it.create_tween()
	it._snap.tween_property(it, "position", Vector3(0, -0.04, -0.06), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	pulse(0.3, 0.05)


func release() -> void:
	twisting = null
	if held:
		var h := held
		held = null
		h.end_hold()
		if h is RigidBody3D and not h.freeze:
			(h as RigidBody3D).linear_velocity = _vel


## A nut unscrewed off its thread stays in the hand.
func take(nut: Nut) -> void:
	twisting = null
	held = nut
	nut.begin_hold(self)
	pulse(0.6, 0.06)


## Pointing ray in world space: the runtime's aim pose (what the system menus use), or the grip's -Y in tests.
func aim() -> Transform3D:
	var t := XRServer.get_tracker(tracker) as XRPositionalTracker
	var p := t.get_pose(&"aim") if t and not simulated else null
	if p and p.has_tracking_data:
		return get_parent().global_transform * p.get_adjusted_transform()
	return Transform3D(global_basis * Basis(Vector3.RIGHT, -PI / 2), global_position)


## Forearm direction (along the pointing ray) in origin space, for judging wrist roll.
func _fore() -> Vector3:
	return (get_parent().global_basis.inverse() * -aim().basis.z).normalized()


## The part's turning axis in origin space, pointing away from the player's eyes.
func _away(part: Node3D) -> Vector3:
	return get_parent().global_basis.inverse() * (get_parent() as Player).away_axis(part)


func pulse(amp: float, sec: float) -> void:
	if not simulated:
		trigger_haptic_pulse("haptic", 0.0, amp, sec, 0.0)


func _update_wrench() -> void:
	var nut: Nut = null
	if held is Wrench:
		nut = held.level().nearest_installed_nut((held as Wrench).head_position(), 0.12)
	if nut != _wrench_nut:
		_wrench_nut = nut
		if nut:
			_wtwist.start(transform.basis)
			pulse(0.3, 0.03)
	elif nut:
		nut.add_wrench(_wtwist.step(transform.basis, _away(nut), _fore()), self)


## True when this hand is followed by hand tracking (no controller in it).
func is_tracked_hand() -> bool:
	var t := XRServer.get_tracker(tracker) as XRPositionalTracker
	return t != null and "hand_interaction" in t.profile


func _update_stick() -> void:
	var v := get_vector2("primary")
	var player: Player = get_parent()
	if v.y > 0.6:
		_aiming = true
	if _aiming:
		var target := player.aim_teleport(aim().origin, -aim().basis.z, self)
		if v.length() < 0.3:
			_aiming = false
			player.aim_teleport(global_position, Vector3.ZERO, self)
			if target:
				player.teleport_to(target)
	elif absf(v.x) > 0.7 and not _turned:
		_turned = true
		player.snap_turn(-signf(v.x) * PI / 4)
	elif absf(v.x) < 0.3:
		_turned = false
