extends Node3D
## The level map: each stop shows its best stars; locked stops are greyed with a padlock.

const STAR_ON := preload("res://textures/ui/star_on.png")


func _ready() -> void:
	Sfx.hold(self, "garden_ambience", true, true)
	var player: Player = get_tree().get_first_node_in_group("player")
	if player:
		player.arc_speed = 8.5
		player.arc_snap = 2.5
	var grey := StandardMaterial3D.new()
	grey.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grey.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grey.albedo_color = Color(0.5, 0.5, 0.5, 0.6)
	for i in Game.LEVELS.size():
		var stop: UiButton = get_node("Stop%d" % i)
		var open := Game.unlocked(i)
		stop.enabled = open
		stop.visual = stop.get_node("Sign")
		stop.get_node("Sign/Lock").visible = not open
		for k in Game.stars(i):
			(stop.get_node("Sign/Star%d" % k) as Sprite3D).texture = STAR_ON
		if not open:
			for m in stop.find_children("*", "MeshInstance3D", true, false):
				(m as MeshInstance3D).material_overlay = grey
			(stop.get_node("Sign/Number") as Label3D).modulate = Color(0.7, 0.7, 0.7)
		stop.pressed.connect(Game.play.bind(i))
