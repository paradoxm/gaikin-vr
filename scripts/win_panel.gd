extends Node3D
## The banner after a win: stars earned, then replay, map and next.

@export var star_on: Texture2D
@export var star_off: Texture2D
@export var replay_icon: Texture2D
@export var map_icon: Texture2D
@export var next_icon: Texture2D


func show_result(got: int) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		var to := cam.global_position - global_position
		to.y = 0.0
		if to.length() > 0.01:
			global_basis = Basis.looking_at(-to)
	for i in 3:
		var s := Sprite3D.new()
		s.texture = star_on if i < got else star_off
		s.pixel_size = 0.2 / maxf(s.texture.get_width(), 1)
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		s.position = Vector3((i - 1) * 0.22, -0.4 + (0.04 if i == 1 else 0.0), 0.01)
		s.scale = Vector3.ZERO
		add_child(s)
		create_tween().tween_property(s, "scale", Vector3.ONE, 0.35).set_delay(0.5 + i * 0.25) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var next := Game.current + 1
	var buttons := [[replay_icon, func() -> void: Game.play(Game.current), true],
		[map_icon, Game.menu, true],
		[next_icon, func() -> void: Game.play(next), Game.unlocked(next)]]
	for i in buttons.size():
		var b := UiButton.new()
		b.name = ["Replay", "Map", "Next"][i]
		b.icon = buttons[i][0]
		b.enabled = buttons[i][2]
		b.size = 0.26
		b.position = Vector3((i - 1) * 0.34, -0.72, 0.02)
		b.pressed.connect(buttons[i][1])
		add_child(b)
