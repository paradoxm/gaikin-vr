class_name TeleportPoint
extends Node3D


func _ready() -> void:
	add_to_group("teleport")


func highlight(on: bool) -> void:
	$Ring.scale = Vector3.ONE * (1.25 if on else 1.0)
	$Ring.transparency = 0.0 if on else 0.4
