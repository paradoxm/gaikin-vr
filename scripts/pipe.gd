class_name Pipe
extends Item

## Open ends at zero rotation: 0 N (-Z), 1 E (+X), 2 S (+Z), 3 W (-X).
@export var base_sides := PackedInt32Array()

var steps := 0
var cell := Vector2i.ZERO


func sides() -> Array[int]:
	var r: Array[int] = []
	for s in base_sides:
		r.append((s + steps) % 4)
	return r


func grab_mode(hand: Node3D) -> int:
	if installed and level().pipe_locked(self):
		return 0
	return super(hand)
