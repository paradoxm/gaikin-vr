extends Node3D


func _ready() -> void:
	var stage := Game.scene().instantiate()
	add_child(stage)
	move_child(stage, 0)
	var xr := XRServer.find_interface("OpenXR")
	if xr and xr.is_initialized():
		get_viewport().use_xr = true
		get_viewport().vrs_mode = Viewport.VRS_XR
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	elif "--autotest" in OS.get_cmdline_user_args():
		add_child(load("res://tests/autotest.gd").new())
	elif "--views" in OS.get_cmdline_user_args():
		add_child(load("res://tests/views.gd").new())
	elif "--showcase" in OS.get_cmdline_user_args():
		add_child(load("res://tests/showcase.gd").new())
	elif "--menu" in OS.get_cmdline_user_args():
		add_child(load("res://tests/menu_test.gd").new())
