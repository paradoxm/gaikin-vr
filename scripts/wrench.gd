class_name Wrench
extends Item


## The pipe wrench's jaw opens to one side: in the right hand it is turned over so the teeth face forward too.
@export var jaw_side := false


func hold_basis(hand: Node3D) -> Basis:
	var b := super(hand)
	return b * Basis(Vector3.BACK, PI) if jaw_side and (hand as XRController3D).tracker == &"right_hand" else b


func head_position() -> Vector3:
	return $Head.global_position
