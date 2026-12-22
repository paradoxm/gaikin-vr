extends Node
## Levels, the one being played, and the best stars per level (saved on the headset).

const LEVELS: Array[String] = ["res://scenes/levels/level_01.tscn", "", "", "", ""]
const MENU := "res://scenes/menu.tscn"
const SAVE := "user://progress.cfg"

## -1: the map; otherwise an index into LEVELS.
var current := -1
## The scene loaded by the loader, kept so the reload finds it ready; true while the new scene fades in.
var _next: PackedScene
var arriving := false
var _loading := false
var _cfg := ConfigFile.new()


func _ready() -> void:
	_cfg.load(SAVE)
	if "--autotest" in OS.get_cmdline_user_args() or "--views" in OS.get_cmdline_user_args() \
			or "--showcase" in OS.get_cmdline_user_args():
		current = 0


func stars(i: int) -> int:
	return _cfg.get_value("stars", str(i), 0)


func unlocked(i: int) -> bool:
	return i < LEVELS.size() and LEVELS[i] != "" and (i == 0 or stars(i - 1) > 0)


func finish(i: int, got: int) -> void:
	if got > stars(i):
		_cfg.set_value("stars", str(i), got)
		_cfg.save(SAVE)


func path(i: int) -> String:
	return MENU if i < 0 else LEVELS[i]


func scene() -> PackedScene:
	return _next if _next else load(path(current))


func play(i: int) -> void:
	if _loading:
		return
	_loading = true
	var player: Player = get_tree().get_first_node_in_group("player")
	var loader := Loading.new()
	player.add_child(loader)
	await player.fade_to(1.0)
	player.fade_to(0.0)
	loader.run(player.camera, path(i), "Карта уровней" if i < 0 else "Уровень %d" % (i + 1), func(s: PackedScene) -> void:
		current = i
		_next = s
		arriving = true
		_loading = false
		get_tree().reload_current_scene())


func menu() -> void:
	play(-1)
