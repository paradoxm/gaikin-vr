extends Node3D

@export var axis := Vector3.FORWARD
@export var speed := 1.5


func _process(delta: float) -> void:
	rotate_object_local(axis, speed * delta)
