extends Node

## Voces de personajes — migrado de systems/voice_system.py

const VOICE_MAP: Dictionary = {
	"enemy": {
		"spotted": ["enemy_spotted_1"],
		"attack": ["enemy_attack_1"],
		"death": ["enemy_death_1"],
		"hurt": ["enemy_hurt_1"],
		"taunt": ["enemy_attack_1"],
	},
	"player": {
		"hurt": ["player_hurt_1"],
		"death": ["player_hurt_1"],
		"reload": ["player_hurt_1"],
	},
}

const COOLDOWN_SEC := 2.0

var _cooldowns: Dictionary = {}


func play_enemy_voice(voice_type: String, at_position: Vector3, volume_db: float = 0.0, force: bool = false) -> void:
	play_character_voice("enemy", voice_type, at_position, volume_db, force)


func play_player_voice(voice_type: String, at_position: Vector3, volume_db: float = 0.0, force: bool = false) -> void:
	play_character_voice("player", voice_type, at_position, volume_db, force)


func play_character_voice(character: String, voice_type: String, at_position: Vector3, volume_db: float = 0.0, force: bool = false) -> void:
	var key := "%s_%s" % [character, voice_type]
	if not force and _is_on_cooldown(key):
		return
	var names: Array = VOICE_MAP.get(character, {}).get(voice_type, [])
	if names.is_empty():
		return
	var file_name: String = names[randi() % names.size()]
	var path := "res://assets/audio/voices/%s.wav" % file_name
	if not ResourceLoader.exists(path):
		path = "res://assets/audio/effects/test_sound.wav"
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.max_distance = 22.0
	var root := get_tree().current_scene
	if root == null:
		player.queue_free()
		return
	root.add_child(player)
	player.global_position = at_position
	player.play()
	player.finished.connect(player.queue_free)
	_cooldowns[key] = Time.get_ticks_msec() / 1000.0


func _is_on_cooldown(key: String) -> bool:
	if not _cooldowns.has(key):
		return false
	return (Time.get_ticks_msec() / 1000.0) - float(_cooldowns[key]) < COOLDOWN_SEC
