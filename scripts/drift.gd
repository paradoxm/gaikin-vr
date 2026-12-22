extends Node3D

## Moves along X and wraps around: clouds.
@export var speed := 0.6
@export var span := 70.0


func _process(delta: float) -> void:
	position.x += speed * delta
	if position.x > span:
		position.x -= span * 2.0
