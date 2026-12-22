extends Node

## Plays level 1 with a simulated hand: wrong moves first, then the fix, then the win.
## Run: godot --path . -- --autotest   (screenshots go to /tmp/gaikin-shots)

const SHOTS := "/tmp/gaikin-shots"

var level: Level
var player: Player
var hand: Hand
var cam: Camera3D
var fails: Array[String] = []


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SHOTS)
	_run.call_deferred()


func _run() -> void:
	level = get_tree().get_first_node_in_group("level")
	player = get_tree().get_first_node_in_group("player")
	hand = player.get_node("RightHand")
	hand.simulated = true
	player.get_node("LeftHand").simulated = true
	cam = Camera3D.new()
	level.add_child(cam)
	await frames(10)
	await shot("01_start", Vector3(-0.35, 1.65, 1.0), Vector3(-0.2, 0.9, -0.2))
	await shot("02_wide", Vector3(2.5, 2.6, 3.5), Vector3(-0.5, 0.8, -0.5))
	await shot("02b_board", Vector3(0.0, 1.5, 0.3), Vector3(0, 1.45, -1.0))
	gestures()
	await side_on_axis()
	await grabbing()
	await lost_wrench_returns()

	var items := level.items_root
	var plan := [["PipeStraight1", Vector2i(0, 0), 0], ["PipeElbow1", Vector2i(1, 0), 0], ["PipeElbow2", Vector2i(1, 1), 2]]
	for p in plan:
		var pipe: Pipe = items.get_node(p[0])
		await carry(pipe, Transform3D(Basis(Vector3.UP, -p[2] * PI / 2), level.cell_center(p[1]) + Vector3(0, 0.04, 0.03)))
		check(pipe.installed and level.cells.get(p[1]) == pipe, "%s snapped to %s" % [p[0], p[1]])
	await shot("03_pipes", Vector3(-0.35, 1.65, 1.0), Vector3(0, 0.9, 0))
	await seconds(0.5)
	await shot("03b_board_gasket", Vector3(-0.2, 1.6, 0.9), Vector3(-0.3, 1.0, -0.4))

	var js: Array[LeakJoint] = [
		level.joint_at(Vector2i(0, 0), 3), level.joint_at(Vector2i(0, 0), 1),
		level.joint_at(Vector2i(1, 0), 2), level.joint_at(Vector2i(1, 1), 1)]
	for j in js:
		check(j != null and j.is_active(), "joint %s active" % (j.name if j else "?"))

	# water with no nuts: must gush and not win
	await valve(true)
	await seconds(2.0)
	check(level.state.leaks == 4 and not level.won, "no nuts: 4 leaks, no win (%s)" % level.state)
	await shot("04_gush", Vector3(-0.3, 1.5, 1.1), Vector3(0, 0.9, 0))
	await valve(false)

	# gaskets on three joints only, nuts on all four, hand-tight
	for i in 3:
		await carry(items.get_node("Gasket%d" % (i + 1)), js[i].global_transform)
		check(js[i].gasket != null, "gasket on %s" % js[i].name)
	for i in 4:
		await carry(items.get_node("Nut%d" % (i + 1)), js[i].global_transform)
		check(js[i].nut != null, "nut on %s" % js[i].name)
		if i == 0:
			hand.global_position += Vector3(0, 0.4, 0.3)
			await frames(2)
			check(js[0].nut._hint.visible and js[0].nut._hint_text.text == "рукой", "a loose nut shows a clockwise arrow: by hand")
			await shot("05b_nut_arrow", player.camera.global_position, js[0].global_position)
			await shot("05c_nut_arrow_close", js[0].global_position + (player.camera.global_position - js[0].global_position).normalized() * 0.45, js[0].global_position)
			var mb: UiButton = level.get_node("Board/MenuButton")
			check(mb.enabled, "the board has a button back to the map")
		await hand_tighten(js[i])
		check(js[i].nut.is_hand_tight(), "%s hand-tight" % js[i].name)
	await valve(true)
	await seconds(2.0)
	check(level.state.leaks == 4 and js[0].leak_level() == 2, "hand-tight only: sprays (%s)" % level.state)
	await shot("05_spray", Vector3(-0.3, 1.5, 1.1), Vector3(0, 0.9, 0))
	await valve(false)

	# wrench from the bag
	var wrench: Wrench = player.bag_slot.get_child(0)
	await grab_at(wrench)
	for j in js:
		await wrench_tighten(j)
		check(j.nut.is_tight(), "%s tight with wrench" % j.name)
	await drop_at(player.bag_slot.global_transform)
	check(wrench.get_parent() == player.bag_slot, "wrench back in the bag")
	await valve(true)
	await seconds(2.5)
	check(js[3].leak_level() == 1 and level.state.leaks == 1 and not level.won, "missing gasket drips (%s)" % level.state)
	await shot("06_drip", Vector3(0.6, 1.2, 0.8), js[3].global_position)
	await valve(false)

	# fix: loosen with the wrench, unscrew by hand (both counter-clockwise), add the gasket, tighten again
	await grab_at(wrench)
	await put_wrench_on(js[3])
	await spin(js[3].global_position, cw(js[3].nut), -0.6)
	check(not js[3].nut.is_tight(), "counter-clockwise with the wrench loosens")
	await drop_at(player.bag_slot.global_transform)
	var nut := js[3].nut
	hover(js[3])
	await frames(2)
	hand.sim_grip = true
	await frames(2)
	for i in 6:
		if nut.hand_turns <= 0.0:
			break
		await spin(js[3].global_position, cw(nut), -1.0)
		if nut.hand_turns > 0.0:
			hand.sim_grip = false
			await frames(2)
			await spin(js[3].global_position, cw(nut), 1.0)
			hand.sim_grip = true
			await frames(2)
	check(hand.held == null and nut.hand_turns <= 0.0, "unscrewed nut stays on the pipe until pulled")
	await spin(js[3].global_position, cw(nut), 0.3)  # the wrist jerks a little clockwise on the pull
	hand.global_position += cw(nut) * -0.12
	await frames(3)
	check(hand.held == nut and js[3].nut == null, "pulling a fully unscrewed nut off takes it into the hand")
	await drop_at(Transform3D(Basis(), js[3].global_position + Vector3(0, 0.3, 0.35)))
	await carry(items.get_node("Gasket4"), js[3].global_transform)
	check(js[3].gasket != null, "gasket added")
	await seconds(1.0)
	await grab_at(nut)
	check(hand.held == nut, "picked the loose nut up again (%s at %s)" % [hand.held, nut.global_position])
	await drop_at(js[3].global_transform)
	await fresh_nut_stays(js[3])
	await hand_tighten(js[3])
	await fist_on_nut(js[3])
	await grab_at(wrench)
	await wrench_tighten(js[3])
	await drop_at(player.bag_slot.global_transform)

	await valve(true)
	await seconds(1.0)
	await shot("07_flowing", Vector3(1.0, 1.4, 1.6), Vector3(1.5, 0.7, 0.2))
	await seconds(4.0)
	check(level.won, "won after a dry pipeline (%s)" % level.state)
	check(level.stars() == clampi(3 - level.leaked.size(), 1, 3) and level.leaked.size() >= 2,
		"water got out in %d places on the way: %d stars" % [level.leaked.size(), level.stars()])
	check(Game.stars(0) >= level.stars(), "best stars saved")
	var panel := level.win_label
	check(panel.get_node("Replay").enabled and panel.get_node("Map").enabled and not panel.get_node("Next").enabled,
		"win panel: replay and map work, next is grey until level 2 exists")
	await seconds(1.0)
	await shot("08_win", Vector3(-0.35, 1.65, 1.0), Vector3(1.0, 1.1, -0.2))
	await shot("09_barrel", Vector3(1.9, 1.6, 1.0), Vector3(1.95, 0.6, 0.2))
	await shot("10_valve", Vector3(-2.6, 1.6, 0.6), Vector3(-2.6, 0.9, -0.2))

	print("AUTOTEST %s: %d failures" % ["PASS" if fails.is_empty() else "FAIL", fails.size()])
	for f in fails:
		print("  - ", f)
	get_tree().quit(fails.size())


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)


func frames(n := 2) -> void:
	for i in n:
		await get_tree().physics_frame


func seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Palm down, fingers away from the player.
const PALM_DOWN := Basis(Vector3.UP, Vector3(-1, 0, 0), Vector3(0, 0, 1))
const ABOVE := 0.075


## Hand hovers above the node, palm down, like a real player's hand.
func hover(node: Node3D) -> void:
	hand.global_transform = Transform3D(PALM_DOWN, node.global_position + Vector3.UP * ABOVE)


func grab_at(node: Node3D) -> void:
	hover(node)
	await frames(2)
	hand.sim_grip = true
	await frames(2)


## Moves the hand so that what it holds ends up at xf, then lets go.
func drop_at(xf: Transform3D) -> void:
	if hand.held:
		var rel := hand.global_transform.affine_inverse() * hand.held.global_transform
		hand.global_transform = xf * rel.affine_inverse()
	else:
		hand.global_transform = xf
	await frames(1)
	hand.sim_grip = false
	await frames(2)


func carry(node: Node3D, xf: Transform3D) -> void:
	await grab_at(node)
	await drop_at(xf)


## Looking at a nut from the side, a small head move must not swap which way is clockwise.
func side_on_axis() -> void:
	var part := Node3D.new()
	level.add_child(part)
	part.global_transform = Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(0, 1, 0))  # its Y along +X
	var cam := player.camera.global_transform
	player.camera.global_position = Vector3(0.05, 1.5, 0.5)
	var a1 := player.away_axis(part)
	player.camera.global_position = Vector3(-0.08, 1.5, 0.5)
	var a2 := player.away_axis(part)
	player.camera.global_position = Vector3(-0.6, 1.4, 0.3)
	var a3 := player.away_axis(part)
	check(a1.is_equal_approx(a2) and a3.is_equal_approx(-a1), "clockwise side holds through small head moves, swaps at the other end")
	player.camera.global_transform = cam
	part.queue_free()
	await frames(1)


## Fist and pinch from a fake joint tracker: open hand, fist, pinch, a pinch inside a fist.
func gestures() -> void:
	var ht := XRHandTracker.new()
	ht.has_tracking_data = true
	var pose := func(tip_d: float, thumb_index: float) -> void:
		ht.set_hand_joint_transform(XRHandTracker.HAND_JOINT_PALM, Transform3D())
		for j in Gestures.TIPS:
			ht.set_hand_joint_transform(j, Transform3D(Basis(), Vector3(0, 0, -tip_d)))
		var index := Vector3(0, 0, -tip_d)
		ht.set_hand_joint_transform(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP, Transform3D(Basis(), index))
		ht.set_hand_joint_transform(XRHandTracker.HAND_JOINT_THUMB_TIP, Transform3D(Basis(), index + Vector3(thumb_index, 0, 0)))
	pose.call(0.09, 0.06)
	check(Gestures.fist(ht) < 0.35 and not Gestures.pinch(ht, Gestures.fist(ht), false), "open hand: no fist, no pinch")
	pose.call(0.03, 0.01)
	check(Gestures.fist(ht) > 0.65, "fingertips at the palm: fist")
	check(not Gestures.pinch(ht, Gestures.fist(ht), false), "thumb on the index inside a fist is not a pinch")
	pose.call(0.09, 0.012)
	check(Gestures.pinch(ht, Gestures.fist(ht), false), "thumb and index tips together, other fingers open: pinch")
	pose.call(0.09, 0.035)
	check(Gestures.pinch(ht, Gestures.fist(ht), true), "a started pinch holds while the tips part a little")
	ht.has_tracking_data = false
	check(Gestures.fist(ht) == -1.0, "no joint data: fall back to the runtime's values")


## A nut just put on has zero turns; drifting away while turning it must not pull it off the pipe.
func fresh_nut_stays(j: LeakJoint) -> void:
	var nut := j.nut
	hover(j)
	await frames(2)
	hand.sim_grip = true
	await frames(2)
	hand.global_position += cw(nut) * -0.13
	await frames(3)
	check(hand.held == null and j.nut == nut, "a fresh nut stays on the pipe when the hand drifts off it")
	hand.global_position += cw(nut) * -0.2
	await frames(3)
	check(hand.held == nut and j.nut == null, "a long pull takes a nut that was never screwed on")
	await drop_at(j.global_transform)
	check(j.nut == nut, "and it goes back on")


## A wrench thrown far away comes back to the bag.
func lost_wrench_returns() -> void:
	var w: Item = player.bag_slot.get_child(0)
	w.begin_hold(hand)
	hand.held = w
	hand.global_position = player.global_position + Vector3(4.0, 0.3, 4.0)
	hand.release()
	await seconds(3.0)
	check(w.get_parent() == player.bag_slot and w.collision_layer == 8, "a wrench lost on the grass returns to the bag")


## A fist on a controller presses grip and trigger together: that must neither unscrew nor teleport.
func fist_on_nut(j: LeakJoint) -> void:
	var where := player.global_transform
	hover(j)
	await frames(2)
	hand.sim_grip = true
	await frames(1)
	hand.sim_trigger = true
	await frames(3)
	await spin(j.global_position, cw(j.nut), 0.4)
	hand.sim_trigger = false
	hand.sim_grip = false
	await frames(30)
	check(j.nut != null and hand.held == null, "fist (grip + trigger) on a nut keeps it on the pipe")
	check(player.global_transform.is_equal_approx(where), "fist (grip + trigger) does not teleport")


## Tracking noise around a still hand must not turn the valve back and forth.
func jitter_valve() -> void:
	var v: Valve = level.valve
	var start := v.amount
	hand.global_position = v.get_node("Handle").global_position
	hand.sim_grip = true
	await frames(2)
	var b := hand.global_basis
	for i in 60:
		hand.global_basis = b * Basis(Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized(), 0.03)
		await frames(1)
	hand.sim_grip = false
	await frames(2)
	check(absf(v.amount - start) < 0.1, "valve holds still under hand jitter (%.2f)" % (v.amount - start))




## Axis around which a positive spin looks clockwise to the player.
func cw(part: Node3D) -> Vector3:
	return player.away_axis(part)


func spin(pivot: Vector3, axis: Vector3, total: float) -> void:
	var step := 0.12 * signf(total)
	for i in ceili(absf(total) / 0.12):
		var t := hand.global_transform
		t.origin -= pivot
		t = t.rotated(axis, step)
		t.origin += pivot
		hand.global_transform = t
		await frames(1)


## Real-hand style: grip, twist 1.6 rad, twist back 0.8 while still gripping (must not count), release, return.
func hand_tighten(j: LeakJoint) -> void:
	hover(j)
	var cycles := 0
	while not j.nut.is_hand_tight() and cycles < 12:
		var before := j.nut.hand_turns
		hand.sim_grip = true
		await frames(2)
		await spin(j.global_position, cw(j.nut), 1.6)
		hand.sim_grip = false
		await frames(2)
		await spin(j.global_position, cw(j.nut), -1.6)
		if cycles == 0:
			check(j.nut.is_hand_tight(), "one or two wrist turns make the nut hand-tight (%.2f)" % (j.nut.hand_turns - before))
		cycles += 1


func put_wrench_on(j: LeakJoint) -> void:
	await frames(12)
	var w: Wrench = hand.held
	hand.global_position += j.global_position - w.head_position()
	await frames(2)


func wrench_tighten(j: LeakJoint) -> void:
	await put_wrench_on(j)
	await spin(j.global_position, cw(j.nut), Nut.WRENCH_MAX / Nut.WRENCH_GAIN + 0.3)


func grabbing() -> void:
	var nut: Item = level.items_root.get_node("Nut1")
	var g2: Item = level.items_root.get_node("Gasket2")
	var from := nut.global_position + Vector3(0, 0.2, 0)
	hand.global_transform = Transform3D(Basis(Quaternion(Vector3.DOWN, (g2.global_position - from).normalized())), from)
	await frames(3)
	hand.sim_grip = true
	await frames(3)
	check(hand._far == null and hand.held == g2, "the ringed gasket is taken, not the nut below the hand (%s)" % hand.held)
	await drop_at(Transform3D(Basis(), g2._home.origin + Vector3(0, 0.03, 0)))
	hover(nut)
	await frames(3)
	check(hand._reticle.visible and hand._reticle.global_position.is_equal_approx(nut.global_position),
		"with a part at the palm the ring is on that part")
	var w: Item = level.items_root.get_node("WrenchPipe")
	var p := w.global_position + Vector3(0, 1.0, 1.2)
	hand.global_transform = Transform3D(Basis(Quaternion(Vector3.DOWN, (w.global_position - p).normalized())), p)
	await frames(3)
	check(hand._far == w, "far grab aims at the pipe wrench on the grass")
	hand.global_basis = hand.global_basis * Basis(Vector3.RIGHT, 0.5)
	await frames(2)
	await shot("00_far_aim", p + Vector3(0.6, 0.4, 0.6), w.global_position)
	hand.sim_grip = true
	await frames(25)
	check(hand.held == w and w.position.length() < 0.01 and w.basis.is_equal_approx(w.hold_basis(hand)),
		"pipe wrench flies into the fist by the handle")
	var left: Hand = player.get_node("LeftHand")
	left.global_position = w.global_position + Vector3(0.05, 0, 0)
	left.sim_grip = true
	await frames(3)
	check(left.held == w and hand.held == null, "the other hand takes the wrench over")
	hand.sim_grip = false
	left.sim_grip = false
	await frames(3)
	check(w.held_by == null and not w.freeze, "both hands open: the wrench is let go")
	await frames(60)
	var gk: Item = level.items_root.get_node("Gasket4")
	var gk_home := gk.global_transform
	gk.begin_hold(hand)
	gk.global_position = player.bag.global_position + Vector3(0, 0.08, 0)
	hand.held = gk
	hand.release()
	await frames(3)
	check(gk.get_parent() == player.bag.get_node("Small"), "a gasket let go over the bag goes into the bag")
	var g3: Item = level.items_root.get_node("Gasket3")
	var g3_home := g3.global_transform
	g3.begin_hold(hand)
	g3.global_position = player.bag.global_position + Vector3(0, 0.08, 0)
	hand.held = g3
	hand.release()
	check(g3.position.distance_to(gk.position) > 0.03, "two parts in the bag do not sit in one place")
	g3.begin_hold(hand)
	g3.global_transform = g3_home
	g3.end_hold()
	gk.begin_hold(hand)
	gk.global_transform = gk_home
	gk.end_hold()
	await frames(30)
	var e: Pipe = level.items_root.get_node("PipeElbow2")
	for s in 4:
		var upright := level.grid.global_basis * Basis(Vector3.UP, -s * PI / 2)
		e.global_basis = upright * Basis(Vector3.RIGHT, PI)
		var flipped := level._pipe_steps(e)
		e.global_basis = upright
		var want: Array[int] = []
		for b in e.base_sides:
			want.append(level.DIRS.find(Vector2i(roundi((upright * Basis(Vector3.RIGHT, PI) * Vector3(level.DIRS[b].x, 0, level.DIRS[b].y)).x), roundi((upright * Basis(Vector3.RIGHT, PI) * Vector3(level.DIRS[b].x, 0, level.DIRS[b].y)).z))))
		var got := []
		for b in e.base_sides:
			got.append((b + flipped) % 4)
		want.sort()
		got.sort()
		check(got == want, "flipped elbow %d snaps with its ends where they point" % s)


func valve(open: bool) -> void:
	var back := player.global_transform
	var at: Node3D = level.get_node("AtValve")
	var from := player.camera.global_position + Vector3(0.2, -0.4, -0.2)
	var flat := at.global_position - from
	flat.y = 0.0
	var tgt := player.aim_teleport(from, flat.normalized() + Vector3(0, 0.15, 0), hand)
	check(tgt == at, "arc from the bench lands on the valve point")
	await shot("10_arc", from + Vector3(0.9, 0.6, 1.4), at.global_position)
	var miss := player.aim_teleport(from, Vector3(0, 0.3, 1).normalized(), hand)
	check(miss == null, "arc into empty grass picks no point")
	player.aim_teleport(from, Vector3.ZERO, hand)
	await player.teleport_to(level.get_node("AtValve"), false)
	if open:
		await jitter_valve()
	var v: Node3D = level.valve
	await grab_at(v.get_node("Handle"))
	await spin(v.global_position, cw(v), (-1.0 if open else 1.0) * (Valve.FULL + 0.3))
	hand.sim_grip = false
	await frames(2)
	check(v.is_open() == open, "valve %s" % ("open" if open else "closed"))
	player.global_transform = back


func shot(name: String, from: Vector3, at: Vector3) -> void:
	cam.global_position = from
	cam.look_at(at)
	cam.make_current()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [SHOTS, name])
