extends "res://tests/autotest.gd"

## Close-up views of the spots reported from the headset. Run: godot --path . -- --views


func _run() -> void:
	level = get_tree().get_first_node_in_group("level")
	player = get_tree().get_first_node_in_group("player")
	hand = player.get_node("RightHand")
	hand.simulated = true
	cam = Camera3D.new()
	cam.near = 0.01
	level.add_child(cam)
	await frames(30)
	var p1: Node3D = level.items_root.get_node("PipeStraight1")
	var e1: Node3D = level.items_root.get_node("PipeElbow1")
	await shot("v1_parts", p1.global_position + Vector3(0.1, 0.5, 0.5), p1.global_position)
	await shot("v2_pipe_end", p1.global_position + p1.global_basis.x * 0.35 + Vector3(0, 0.05, 0), p1.global_position)
	await shot("v3_elbow_end", e1.global_position + Vector3(0, 0.35, 0.05), e1.global_position)
	var gk: Node3D = level.items_root.get_node("Gasket1")
	await shot("v4_gaskets", gk.global_position + Vector3(0.2, 0.35, 0.35), gk.global_position)
	var bag: Node3D = player.get_node("Bag")
	await shot("v5_bag", bag.global_position + Vector3(-0.2, 0.72, 0.1), bag.global_position)
	var bb := bag.global_basis
	await shot("v5b_bag_close", bag.global_position + bb * Vector3(-0.15, 0.3, -0.3), bag.global_position + bb * Vector3(0, 0.1, 0))
	await shot("v5c_bag_back", bag.global_position + bb * Vector3(-0.1, 0.3, 0.3), bag.global_position + bb * Vector3(0, 0.1, 0))
	await shot("v6_bag_side", bag.global_position + Vector3(0.45, 0.1, 0.0), bag.global_position)
	await shot("v7_source_end", Vector3(-0.2, 1.05, 0.0), Vector3(-0.42, 0.9, -0.2))
	await shot("v7b_target_end", Vector3(0.2, 1.05, 0.4), Vector3(0.42, 0.9, 0.2))
	hand.global_transform = Transform3D(Basis(), Vector3(0, 1.5, 2.0))
	for g in [false, true]:
		hand.sim_grip = g
		await frames(30)
		var c := hand.global_position
		await shot("h%d_side" % int(g), c + Vector3(0.22, 0.0, 0.0), c)
		await shot("h%d_top" % int(g), c + Vector3(0.0, 0.22, 0.01), c)
		await shot("h%d_front" % int(g), c + Vector3(0.0, 0.02, -0.22), c)
	for n in ["PipeStraight2", "Gasket2", "PipeElbow2"]:
		var it: Item = level.items_root.get_node(n)
		it.begin_hold(hand)
		it.global_transform = Transform3D(Basis(), Vector3(0.1, 0.8, 0.3))
		it.end_hold()
		await frames(90)
		print("DROP %s y=%.3f" % [n, it.global_position.y])
	var wr: Item = player.bag_slot.get_child(0)
	hand.sim_grip = false
	await frames(5)
	hand.global_transform = Transform3D(Basis(), Vector3(0, 1.5, 2.0))
	wr.begin_hold(hand)
	hand.held = wr
	hand.sim_grip = true
	await frames(30)
	var hc := hand.global_position
	await shot("w1_wrench_side", hc + Vector3(0.45, 0.05, 0.0), hc + Vector3(0, 0, -0.15))
	await shot("w2_wrench_top", hc + Vector3(0.0, 0.5, 0.01), hc + Vector3(0, 0, -0.15))
	print("VIEWS DONE")
	get_tree().quit()
