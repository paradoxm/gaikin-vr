# Autoload "Sfx": game sounds by event name from DIR/<event>_<n>.ogg (game-audio-guide format), placed in 3D for VR.
# play_at: one-shot at a point, random variant, slight pitch change. hold: a looping sound attached to a node.
extends Node

const DIR := "res://assets/audio/"
const VOICES := 16
const MAX_SAME := 3
const MIN_GAP := 0.04
const VOLUME_DB := {}

var _variants := {}
var _loops := {}
var _players: Array[AudioStreamPlayer3D] = []
var _last := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 3.0
		add_child(p)
		_players.append(p)


func play_at(event: String, pos: Vector3, pitch_spread := 0.08) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(event, -1.0)) < MIN_GAP or _playing(event) >= MAX_SAME:
		return
	var streams := _streams(event)
	if streams.is_empty():
		return
	var p := _free_player()
	p.stream = streams[randi() % streams.size()]
	p.global_position = pos
	p.volume_db = float(VOLUME_DB.get(event, 0.0))
	p.pitch_scale = 1.0 + randf_range(-pitch_spread, pitch_spread)
	p.set_meta("event", event)
	p.set_meta("started", now)
	p.play()
	if OS.get_environment("SFXLOG") != "":
		print("SFX ", event)
	_last[event] = now


## Starts or stops a looping event on owner; everywhere = heard the same all over (ambience).
func hold(owner: Node3D, event: String, on: bool, everywhere := false) -> void:
	var p: AudioStreamPlayer3D = owner.get_node_or_null(NodePath("Sfx_" + event))
	if not on:
		if p and p.playing:
			p.stop()
		return
	if p == null:
		var streams := _streams(event)
		if streams.is_empty():
			return
		if not _loops.has(event):
			_loops[event] = streams.map(func(s: AudioStream) -> AudioStream:
				var l := s.duplicate()
				l.loop = true
				return l)
		p = AudioStreamPlayer3D.new()
		p.name = "Sfx_" + event
		p.stream = _loops[event][randi() % _loops[event].size()]
		p.unit_size = 3.0
		p.volume_db = float(VOLUME_DB.get(event, 0.0))
		if everywhere:
			p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
			p.panning_strength = 0.0
		owner.add_child(p)
	if not p.playing:
		p.play(randf() * p.stream.get_length())
		if OS.get_environment("SFXLOG") != "":
			print("SFX loop ", event)


func _streams(event: String) -> Array:
	if not _variants.has(event):
		var list := []
		var i := 0
		while ResourceLoader.exists(DIR + "%s_%d.ogg" % [event, i]):
			list.append(load(DIR + "%s_%d.ogg" % [event, i]))
			i += 1
		_variants[event] = list
	return _variants[event]


func _playing(event: String) -> int:
	var n := 0
	for p in _players:
		if p.playing and p.get_meta("event", "") == event:
			n += 1
	return n


func _free_player() -> AudioStreamPlayer3D:
	var oldest := _players[0]
	for p in _players:
		if not p.playing:
			return p
		if float(p.get_meta("started", 0.0)) < float(oldest.get_meta("started", 0.0)):
			oldest = p
	return oldest
