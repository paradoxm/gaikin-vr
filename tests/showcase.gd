extends Node

## Renders each model close up for a side-by-side check with art/ref. Run: godot --path . --xr-mode off -- --showcase
const OUT := "/tmp/gaikin-showcase"
# name, model rotation (deg), camera distance
const MODELS := [
	["pipe_straight", Vector3(0, 60, 0), 0.5], ["pipe_elbow", Vector3(0, -20, 0), 0.5], ["nut", Vector3(70, 0, 0), 0.3],
	["gasket", Vector3(60, 0, 0), 0.3], ["valve_wheel", Vector3(60, 0, 0), 0.4], ["valve_body", Vector3(0, 30, 0), 0.45],
	["wrench_open", Vector3(-90, 0, 0), 0.7], ["wrench_pipe", Vector3(-90, 0, 0), 0.8], ["barrel", Vector3(0, 0, 0), 1.6],
]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_run.call_deferred()


func _run() -> void:
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	var at := Vector3(0, 9, 0)
	for m in MODELS:
		var inst: Node3D = load("res://models/%s.glb" % m[0]).instantiate()
		add_child(inst)
		inst.rotation_degrees = m[1]
		var aabb := _aabb(inst)
		inst.global_position = at - (inst.global_transform * aabb.get_center() - inst.global_position)
		cam.global_position = at + Vector3(0, m[2] * 0.25, m[2])
		cam.look_at(at)
		cam.make_current()
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, m[0]])
		inst.queue_free()
	get_tree().quit()


func _aabb(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = c.transform * c.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box
