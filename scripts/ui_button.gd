class_name UiButton
extends Area3D
## A round button in the world: point at it and pull the trigger (or pinch), or poke it with the hand.

signal pressed

const LAYER := 16

@export var icon: Texture2D
@export var size := 0.16
@export var enabled := true:
	set(v):
		enabled = v
		if _sprite:
			_sprite.modulate = Color.WHITE if v else Color(0.45, 0.45, 0.45, 0.85)

## What grows on hover and press: the icon, or this node when there is none.
var visual: Node3D
var _sprite: Sprite3D
var _hover := false


func _ready() -> void:
	add_to_group("ui_buttons")
	collision_layer = LAYER
	collision_mask = 0
	var shape := CollisionShape3D.new()
	if icon:
		_sprite = Sprite3D.new()
		_sprite.texture = icon
		_sprite.pixel_size = size / icon.get_width()
		_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		add_child(_sprite)
		visual = _sprite
		var c := CylinderShape3D.new()
		c.radius = size * 0.5
		c.height = 0.04
		shape.shape = c
		shape.rotation.x = PI / 2
	else:
		var s := SphereShape3D.new()
		s.radius = size * 0.5
		shape.shape = s
		shape.position.y = size * 0.5
	add_child(shape)
	enabled = enabled


func hover(on: bool) -> void:
	if on == _hover:
		return
	_hover = on
	if visual:
		create_tween().tween_property(visual, "scale", Vector3.ONE * (1.15 if on and enabled else 1.0), 0.08)


func press() -> void:
	if not enabled:
		return
	Sfx.play_at("pipe_place", global_position, 0.0)
	if not visual:
		pressed.emit()
		return
	var tw := create_tween()
	tw.tween_property(visual, "scale", Vector3.ONE * 0.85, 0.06)
	tw.tween_property(visual, "scale", Vector3.ONE, 0.1)
	tw.tween_callback(pressed.emit)
