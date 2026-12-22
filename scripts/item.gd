class_name Item
extends RigidBody3D

@export var kind := ""

var joint: LeakJoint = null
var held_by: Node3D = null
const TOOL_TILT := Basis(Vector3.RIGHT, -0.45)

var installed := false
var _layer := 0
var _snap: Tween
var _home_parent: Node
var _home: Transform3D
var _home_high := false


func _ready() -> void:
	add_to_group("items")
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 1
	body_entered.connect(func(_b: Node) -> void:
		if linear_velocity.length() > 0.6:
			Sfx.play_at("item_drop", global_position))
	_layer = collision_layer
	_home_parent = get_parent()
	_home = transform
	_home_high = global_position.y > 0.3


func grab_mode(hand: Node3D) -> int:
	if held_by == hand or (installed and joint and joint.nut):
		return 0
	return 1


func begin_hold(hand: Node3D) -> void:
	if held_by and held_by != hand:  # taken over from the other hand
		held_by.held = null
	if installed:
		level().uninstall(self)
	held_by = hand
	freeze = true
	collision_layer = 0
	reparent(hand)
	if kind == "wrench":  # tools snap into the fist by the handle, head out past the thumb, leaning forward
		_snap = create_tween()
		_snap.tween_property(self, "transform", Transform3D(hold_basis(hand), Vector3.ZERO), 0.12)


func hold_basis(_hand: Node3D) -> Basis:
	return TOOL_TILT


func end_hold() -> void:
	if _snap:
		_snap.kill()  # let go mid-snap: the tween would carry on in the level's space
	held_by = null
	collision_layer = _layer
	reparent(level().items_root)
	if not level().try_install(self):
		_lift_out()
		freeze = false


## A part let go inside the bench, the crate or another part is lifted out of it, not left for the solver
## to drop it through or kick it out.
func _lift_out() -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 3  # the bench and ground, and other parts: the solver would kick it out of them
	q.exclude = [get_rid()]
	for i in 40:
		var hit := false
		for s in find_children("*", "CollisionShape3D", false, false):
			q.shape = (s as CollisionShape3D).shape
			q.transform = (s as CollisionShape3D).global_transform
			if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				hit = true
				break
		if not hit:
			return
		global_position.y += 0.01


func level() -> Level:
	return get_tree().get_first_node_in_group("level")


var _lost_t := 0.0


func _physics_process(delta: float) -> void:
	if OS.is_debug_build() and not freeze and angular_velocity.length() > 12.0:
		print("GAIKIN tumble %s at %s v %.1f w %.1f" % [name, global_position, linear_velocity.length(), angular_velocity.length()])
	var on_ground := not freeze and global_position.y < 0.3 and linear_velocity.length() < 0.05 and _home_high
	_lost_t = _lost_t + delta if on_ground else 0.0
	if not freeze and (global_position.y < -3.0 or _lost_t > 1.5):
		_lost_t = 0.0
		var player: Player = get_tree().get_first_node_in_group("player")
		if player and _home_parent == player.bag_slot:
			player.stow(self)
			return
		reparent(_home_parent, false)
		transform = _home
		linear_velocity = Vector3.ZERO
		freeze = true
