extends Node

## Board shows only the current step; the parts it is about pulse.

const STEPS := [
	["Сложи трубу от крана до бочки", "Бери трубы из ящика и клади на верстак — встанут по клеткам."],
	["Прокладку — на каждый стык", "Без прокладки стык будет капать."],
	["Наживи гайку и крути рукой", "Сожми кулак на гайке и крути по часовой. Против часовой — открутить."],
	["Дотяни ключом", "Ключ в сумке на поясе. Надень зев на гайку и крути по часовой."],
	["Открой вентиль у дома", "Стик вперёд или щипок (большой + указательный) — дуга к кругу у дома, отпусти. Маховик — против часовой."],
	["Ни капли!", "Бочка полна! Наведи руку на кнопку у бочки и нажми курок или щипок."],
]
const LEAK := ["Течёт!", "Закрой вентиль и почини стык, откуда льёт."]
const HIGHLIGHT := preload("res://materials/highlight.gdshader")

@export var card_path: NodePath
@export var title_path: NodePath
@export var hint_path: NodePath
@export var count_path: NodePath

var _step := -1
var _leak := false
var _lit: Array[Node] = []
var _overlay := ShaderMaterial.new()
var _markers: Array[MeshInstance3D] = []
var _t := 0.0

@onready var level: Level = get_parent()
@onready var card: Sprite3D = get_node(card_path)
@onready var title: Label3D = get_node(title_path)
@onready var hint: Label3D = get_node(hint_path)
@onready var count: Label3D = get_node(count_path)


func _ready() -> void:
	_overlay.shader = HIGHLIGHT
	var ring := TorusMesh.new()
	ring.inner_radius = 0.07
	ring.outer_radius = 0.085
	ring.rings = 24
	ring.ring_segments = 6
	for i in 6:
		var m := MeshInstance3D.new()
		m.mesh = ring
		m.material_override = _overlay
		m.visible = false
		level.add_child.call_deferred(m)
		_markers.append(m)


func _process(delta: float) -> void:
	_t += delta
	if _t < 0.2:
		return
	_t = 0.0
	var step := _current_step()
	var leak: bool = level.valve.is_open() and not level.state.get("dry", true) and not level.won and step >= 4
	if step != _step or leak != _leak:
		_step = step
		_leak = leak
		_show()
	_highlight(step)


func _current_step() -> int:
	if level.won:
		return 5
	var tr := level._trace()
	if tr.target < 0 or not tr.ends.is_empty():
		return 0
	var js: Array = tr.joints.keys()
	if js.any(func(j: LeakJoint) -> bool: return j.gasket == null and j.nut == null):
		return 1
	if js.any(func(j: LeakJoint) -> bool: return j.nut == null or not j.nut.is_hand_tight()):
		return 2
	if js.any(func(j: LeakJoint) -> bool: return not j.nut.is_tight()):
		return 3
	return 4


func _show() -> void:
	var s: Array = LEAK if _leak else STEPS[_step]
	title.text = s[0]
	hint.text = s[1]
	count.text = "" if _step == 5 else "Шаг %d из 5" % (_step + 1)
	card.texture = load("res://textures/steps/step%d.png" % (_step + 1))
	card.scale = Vector3(0.2, 0.2, 0.2)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(card, "scale", Vector3.ONE, 0.4)


func _highlight(step: int) -> void:
	var want: Array[Node] = []
	var spots: Array[LeakJoint] = []
	var items := level.items_root.get_children()
	var tr := level._trace()
	match step:
		0:
			want.assign(items.filter(func(n: Node) -> bool: return n is Pipe and not n.installed))
		1:
			want.assign(items.filter(func(n: Node) -> bool: return n is Item and n.kind == "gasket" and not n.installed))
			for j: LeakJoint in tr.joints.keys():
				if j.gasket == null and j.nut == null:
					spots.append(j)
		2:
			want.assign(items.filter(func(n: Node) -> bool: return n is Nut and not n.installed))
			for j: LeakJoint in tr.joints.keys():
				if j.nut == null or not j.nut.is_hand_tight():
					spots.append(j)
		3:
			want.assign(get_tree().get_nodes_in_group("wrenches"))
			for j: LeakJoint in tr.joints.keys():
				if j.nut and not j.nut.is_tight():
					spots.append(j)
		4:
			want.append(level.valve)
			want.append(level.get_node("AtValve"))
	for n in _lit:
		if is_instance_valid(n) and not n in want:
			_set_overlay(n, null)
	for n in want:
		if not n in _lit:
			_set_overlay(n, _overlay)
	_lit = want
	for i in _markers.size():
		_markers[i].visible = i < spots.size()
		if i < spots.size():
			_markers[i].global_transform = spots[i].global_transform


func _set_overlay(n: Node, m: Material) -> void:
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).material_overlay = m
