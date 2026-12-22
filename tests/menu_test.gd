extends "res://tests/autotest.gd"

## The level map. Run: godot --path . --xr-mode off -- --menu


func _run() -> void:
	player = get_tree().get_first_node_in_group("player")
	hand = player.get_node("RightHand")
	hand.simulated = true
	player.get_node("LeftHand").simulated = true
	var menu := get_parent().get_child(0)
	cam = Camera3D.new()
	cam.near = 0.01
	menu.add_child(cam)
	await frames(60)
	var eye := player.global_position + Vector3(0, 1.6, 0)
	await shot("m1_from_deck", eye, eye + Vector3(0, -0.35, -1))
	await shot("m2_stop1", eye, menu.get_node("Stop0/Sign").global_position + Vector3(0, 1.1, 0))
	await shot("m3_stop2_locked", menu.get_node("Stop1").global_position + Vector3(-1.5, 1.6, 2.5),
		menu.get_node("Stop1/Sign").global_position + Vector3(0, 1.0, 0))
	var stop0: UiButton = menu.get_node("Stop0")
	var stop1: UiButton = menu.get_node("Stop1")
	check(stop0.enabled and not stop1.enabled, "level 1 is open, level 2 is locked")
	check(not menu.get_node("Stop0/Sign/Lock").visible and menu.get_node("Stop1/Sign/Lock").visible, "padlock only on locked levels")
	var target: Vector3 = menu.get_node("Stop0/Sign/Number").global_position
	var from := eye + Vector3(0.2, -0.4, 0)
	hand.global_transform = Transform3D(Basis.looking_at(target - from) * Basis(Vector3.RIGHT, PI / 2), from)
	await frames(3)
	check(hand._button == stop0, "pointing at the level 1 sign selects it")
	check(hand._laser.visible, "a laser shows where the hand points")
	await shot("m4_pointing", eye + Vector3(0.6, 0.3, 0.8), target)
	var hits := [0]
	stop0.pressed.disconnect(stop0.pressed.get_connections()[0].callable)
	stop0.pressed.connect(func() -> void: hits[0] += 1)
	hand.global_basis = hand.global_basis * Basis(Vector3.RIGHT, 0.12)  # a squeeze jerks the hand off the sign
	await frames(2)
	hand.sim_grip = true
	await frames(30)
	hand.sim_grip = false
	check(hits[0] == 1, "grip on level 1 presses it, even when the squeeze jerked the ray off")
	hand.global_transform = Transform3D(Basis.looking_at(target - from) * Basis(Vector3.RIGHT, PI / 2), from)
	await frames(3)
	hand.sim_trigger = true
	await frames(30)
	hand.sim_trigger = false
	check(hits[0] == 2, "trigger on level 1 presses it")
	var t1: Vector3 = stop1.get_node("Sign/Number").global_position
	hand.global_transform = Transform3D(Basis.looking_at(t1 - from) * Basis(Vector3.RIGHT, PI / 2), from)
	await frames(30)
	check(hand._button == null, "a locked level is not selectable")
	await shot("m5_star_close", target + Vector3(0.0, -0.1, 0.8).rotated(Vector3.UP, stop0.rotation.y), target + Vector3(0, -0.2, 0))
	var at0: Node3D = menu.get_node("At0")
	var at1: Node3D = menu.get_node("At1")
	player.teleport_to(at0, false)
	await frames(3)
	var from2 := player.camera.global_position + Vector3(0.2, -0.4, 0)
	var flat := (at1.global_position - from2) * Vector3(1, 0, 1)
	var reached := false
	for deg in range(0, 50, 3):
		var dir := flat.normalized().rotated(flat.normalized().cross(Vector3.UP), deg_to_rad(deg))
		if player.aim_teleport(from2, dir, hand) == at1:
			reached = true
			await shot("m6_arc_to_level2", player.camera.global_position + Vector3(0, 0.3, 0.8), at1.global_position)
			break
	player.aim_teleport(from2, Vector3.ZERO, hand)
	check(reached, "the arc reaches the next level's point")
	var loader := Loading.new()
	player.add_child(loader)
	var got := [null]
	loader.run(player.camera, Game.path(0), "Уровень 1", func(sc: PackedScene) -> void: got[0] = sc)
	await seconds(0.8)
	cam.global_transform = player.camera.global_transform
	await shot("m7_loading", player.camera.global_position, loader.global_position)
	await seconds(2.0)
	check(got[0] is PackedScene and (got[0] as PackedScene).resource_path == Game.path(0), "the loader loads level 1 and hands it over")
	print("AUTOTEST %s: %d failures" % ["PASS" if fails.is_empty() else "FAIL", fails.size()])
	get_tree().quit(0 if fails.is_empty() else 1)
