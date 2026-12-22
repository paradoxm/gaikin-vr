class_name Nut
extends Item

const HAND_MAX := PI
const WRENCH_MAX := PI
## Wrist angle is geared up so a nut goes hand-tight in one or two wrist turns.
const HAND_GAIN := 2.0
const WRENCH_GAIN := 1.5

var hand_turns := 0.0
## Set when a counter-clockwise turn ran the nut off its thread; only then can a pull take it off.
var came_off := false
var wrench_turns := 0.0
var _tick := 0.0
var _hint := MeshInstance3D.new()
var _hint_text := Label3D.new()
var _hint_t := 0.0


func _ready() -> void:
	super()
	_hint.mesh = _arrow_mesh()
	_hint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hint.top_level = true
	_hint.visible = false
	add_child(_hint)
	_hint_text.font_size = 40
	_hint_text.pixel_size = 0.001
	_hint_text.outline_size = 10
	_hint_text.outline_modulate = Color(0.15, 0.08, 0.02)
	_hint_text.modulate = Color(1, 0.9, 0.5)
	_hint_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hint_text.no_depth_test = true
	_hint_text.render_priority = 21
	_hint_text.top_level = true
	add_child(_hint_text)


## On a nut that is on but not tightened, near the player: a clockwise arrow (as the player sees it) that slowly turns,
## captioned with what tightens it now: the hand, then the wrench.
func _process(delta: float) -> void:
	var player: Player = get_tree().get_first_node_in_group("player")
	_hint.visible = installed and not is_tight() and player != null and \
		player.camera.global_position.distance_to(global_position) < 2.0
	_hint_text.visible = _hint.visible
	if not _hint.visible:
		return
	_hint_t += delta
	var away := player.away_axis(self)
	_hint.global_transform = Transform3D(Basis(away, _hint_t * 1.5) * Basis(Quaternion(Vector3.UP, away)), global_position)
	_hint.scale = Vector3.ONE * (1.0 + 0.06 * sin(_hint_t * 5.0))
	_hint_text.global_position = global_position + Vector3(0, 0.17, 0)
	_hint_text.text = "ключом" if is_hand_tight() else "рукой"


## A yellow 3/4 ring around the nut's Y with an arrow head, running the positive (tightening) way about +Y.
static func _arrow_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var R := 0.11
	var tube := 0.012
	var seg := 8
	var rings: Array = []
	var n := 28
	var span := TAU * 0.72
	for i in n + 1:
		var a := span * i / n
		var c := Vector3(R * cos(a), 0, -R * sin(a))
		var out := c.normalized()
		var r := tube
		if i > n - 5:
			r = tube * 2.6 * (n - i) / 4.0  # the head: wide at its base, a point at the tip
		var ring: Array = []
		for j in seg:
			var b := TAU * j / seg
			ring.append(c + (out * cos(b) + Vector3.UP * sin(b)) * r)
		rings.append(ring)
	for i in n:
		for j in seg:
			var a0: Vector3 = rings[i][j]
			var a1: Vector3 = rings[i][(j + 1) % seg]
			var b0: Vector3 = rings[i + 1][j]
			var b1: Vector3 = rings[i + 1][(j + 1) % seg]
			for v in [a0, b0, a1, a1, b0, b1]:
				st.add_vertex(v)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.82, 0.2)
	m.emission_enabled = true
	m.emission = Color(0.6, 0.4, 0.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	return st.commit()


func is_hand_tight() -> bool:
	return hand_turns >= HAND_MAX


func is_tight() -> bool:
	return wrench_turns >= WRENCH_MAX


func grab_mode(hand: Node3D) -> int:
	if installed:
		return 0 if is_tight() else 2
	return super(hand)


## delta > 0 clockwise (tightens), < 0 counter-clockwise (unscrews once the wrench broke it loose;
## a fully unscrewed nut comes off only when the hand pulls it away, see Hand).
func add_twist(delta: float, hand: Hand) -> void:
	if not installed or delta == 0.0:
		return
	var d := delta * HAND_GAIN
	if d > 0.0:
		if is_hand_tight():
			return
		hand_turns = minf(hand_turns + d, HAND_MAX)
		came_off = came_off and hand_turns < HAND_MAX * 0.5  # wrist jitter while pulling must not re-thread it
		_turn(d, hand, "nut_thread")
		if is_hand_tight():
			hand.pulse(0.7, 0.08)
	else:
		if is_tight():
			return  # fully tightened: only the wrench breaks it loose
		if wrench_turns > 0.0:
			wrench_turns = maxf(wrench_turns + d, 0.0)
		else:
			hand_turns = maxf(hand_turns + d, 0.0)
			came_off = hand_turns <= 0.0
		_turn(d, hand, "nut_thread")


## The wrench runs the nut down to hand-tight first, then tightens it; backwards it loosens, then unscrews.
func add_wrench(delta: float, hand: Hand) -> void:
	if not installed or delta == 0.0:
		return
	var d := delta * WRENCH_GAIN
	if d > 0.0:
		if not is_hand_tight():
			hand_turns = minf(hand_turns + d, HAND_MAX)
		elif not is_tight():
			wrench_turns = minf(wrench_turns + d, WRENCH_MAX)
			if is_tight():
				hand.pulse(1.0, 0.2)
				Sfx.play_at("nut_tight", global_position)
		else:
			return
	elif wrench_turns > 0.0:
		wrench_turns = maxf(wrench_turns + d, 0.0)
	elif hand_turns > 0.0:
		hand_turns = maxf(hand_turns + d, 0.0)
	else:
		return
	_turn(d, hand, "wrench_tighten")


func reset_turns() -> void:
	hand_turns = 0.0
	wrench_turns = 0.0
	came_off = false


func _turn(angle: float, hand: Hand, sound: String) -> void:
	$Mesh.rotate_y(angle if (hand.get_parent() as Player).away_axis(self).dot(global_basis.y) > 0.0 else -angle)
	_tick += absf(angle)
	if _tick > PI / 6:
		_tick = 0.0
		hand.pulse(0.3, 0.02)
		Sfx.play_at(sound, global_position)
		if OS.is_debug_build():
			print("GAIKIN nut %s hand %.2f wrench %.2f" % [name, hand_turns, wrench_turns])
