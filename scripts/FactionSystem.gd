extends Node

## Facciones CDT vs EWN — migrado de systems/faction_system.py

const FACTIONS: Dictionary = {
	"CDT": {
		"name": "Task Force Echo",
		"full_name": "Coalition Delta Tactical",
		"motto": "Only the Echo Answers.",
		"type": "ally",
		"color": Color(0.2, 0.45, 0.95),
		"accent_color": Color(0.3, 0.85, 1.0),
		"voice_style": "professional",
		"base": "Project Silence",
	},
	"EWN": {
		"name": "The Resonant Order",
		"full_name": "Echo Warfare Network",
		"motto": "We are the Sound Beneath.",
		"type": "enemy",
		"color": Color(0.9, 0.15, 0.1),
		"accent_color": Color(1.0, 0.45, 0.1),
		"voice_style": "distorted",
		"base": "The Choir",
	},
}

var player_faction: String = "CDT"
var default_enemy_faction: String = "EWN"

var _voice_cache: Dictionary = {}


func _ready() -> void:
	player_faction = GameState.player_faction
	_scan_faction_audio()


func _scan_faction_audio() -> void:
	for faction_id in FACTIONS.keys():
		_voice_cache[faction_id] = []
		var dir_path := "res://assets/factions/%s/voices" % faction_id.to_lower()
		var dir := DirAccess.open(dir_path)
		if dir == null:
			continue
		dir.list_dir_begin()
		var file_name := dir.get_next()
		while file_name != "":
			if not dir.current_is_dir() and _is_audio_file(file_name):
				_voice_cache[faction_id].append(dir_path + "/" + file_name)
			file_name = dir.get_next()


func get_faction_info(faction_id: String) -> Dictionary:
	return FACTIONS.get(faction_id, {})


func get_faction_color(faction_id: String) -> Color:
	return FACTIONS.get(faction_id, {}).get("color", Color.WHITE)


func get_faction_accent(faction_id: String) -> Color:
	return FACTIONS.get(faction_id, {}).get("accent_color", Color.WHITE)


func is_enemy_faction(faction_id: String) -> bool:
	return FACTIONS.get(faction_id, {}).get("type", "") == "enemy"


func play_faction_voice(faction_id: String, voice_keyword: String, at_position: Vector3, volume_db: float = 0.0) -> void:
	var files: Array = _voice_cache.get(faction_id, [])
	if files.is_empty():
		VoiceSystem.play_enemy_voice(voice_keyword, at_position, volume_db)
		return
	var matches: Array[String] = []
	for path in files:
		var file_lower := String(path).get_file().to_lower()
		if voice_keyword.to_lower() in file_lower:
			matches.append(path)
	var chosen: String = matches[0] if not matches.is_empty() else files[randi() % files.size()]
	_play_stream_at(chosen, at_position, volume_db, faction_id == "EWN")


func play_combat_voice(faction_id: String, combat_type: String, at_position: Vector3) -> void:
	play_faction_voice(faction_id, "combat_%s" % combat_type, at_position)


func play_alert_voice(faction_id: String, at_position: Vector3) -> void:
	play_faction_voice(faction_id, "alert", at_position)


func _play_stream_at(path: String, at_position: Vector3, volume_db: float, distorted: bool) -> void:
	var stream := load(path) as AudioStream
	if stream == null:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.max_distance = 24.0
	if distorted:
		player.pitch_scale = randf_range(0.88, 0.96)
	var root := get_tree().current_scene
	if root == null:
		player.queue_free()
		return
	root.add_child(player)
	player.global_position = at_position
	player.play()
	player.finished.connect(player.queue_free)


func _is_audio_file(file_name: String) -> bool:
	var lower := file_name.to_lower()
	return lower.ends_with(".wav") or lower.ends_with(".ogg") or lower.ends_with(".mp3")
