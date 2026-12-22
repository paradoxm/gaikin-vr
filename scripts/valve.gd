class_name Valve
extends Node3D

## Wrist angle that opens the valve fully; the wheel spins WHEEL_TURNS full turns meanwhile (1:1 with the hand).
const FULL := TAU
const WHEEL_TURNS := 1.0

var amount := 0.0
var _turning := 0.0


func grab_mode(_hand: Node3D) -> int:
	return 2


func is_open() -> bool:
	return amount > 0.5


func add_twist(delta: float, hand: Hand) -> void:
	var was_open := is_open()
	var old := amount
	amount = clampf(amount - delta / FULL, 0.0, 1.0)  # counter-clockwise opens
	$Wheel.rotate_y((amount - old) * WHEEL_TURNS * TAU)
	if not is_equal_approx(amount, old):
		_turning = 0.15
		Sfx.hold(self, "valve_turn", true)
	if is_open() != was_open:
		if OS.is_debug_build():
			print("GAIKIN valve ", "open" if is_open() else "closed")
		hand.pulse(0.8, 0.12)


func _process(delta: float) -> void:
	if _turning > 0.0:
		_turning -= delta
		if _turning <= 0.0:
			Sfx.hold(self, "valve_turn", false)
