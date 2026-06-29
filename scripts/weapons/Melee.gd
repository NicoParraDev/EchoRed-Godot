extends WeaponBase
class_name Melee

@export var classic: bool = true
const MELEE_RANGE := 2.2


func _ready() -> void:
	_apply_variant()
	super._ready()


func _apply_variant() -> void:
	weapon_name = "Cuchillo" if classic else "Hacha"
	model_path = "res://assets/models/weapons/knife.glb" if classic else "res://assets/models/weapons/hacha.glb"
	damage = 55.0
	mag_size = 1
	reload_time = 0.7
	bullet_speed = 0.0
	recoil = 0.0
	shoot_cooldown = 0.55
	automatic = false


func shoot() -> bool:
	if not can_shoot():
		return false

	_last_shot_ms = Time.get_ticks_msec()
	ammo -= 1
	_sync_player_ammo()

	var camera := weapon_owner.get_node("Head/Camera3D") as Camera3D
	var origin := camera.global_position
	var direction := -camera.global_transform.basis.z.normalized()

	var best_enemy: Node = null
	var best_dist := MELEE_RANGE
	for node in get_tree().get_nodes_in_group("enemies"):
		if not _enemy_is_alive(node):
			continue
		var to_enemy: Vector3 = (node as Node3D).global_position + Vector3(0.0, 0.9, 0.0) - origin
		var dist: float = to_enemy.length()
		if dist > MELEE_RANGE:
			continue
		if direction.dot(to_enemy.normalized()) < 0.5:
			continue
		if dist < best_dist:
			best_dist = dist
			best_enemy = node

	if best_enemy:
		var hit_point: Vector3 = (best_enemy as Node3D).global_position + Vector3(0.0, 0.9, 0.0)
		var hit_type := _detect_hit_type(hit_point, best_enemy)
		var was_alive := _enemy_is_alive(best_enemy)
		_apply_damage_to_enemy(best_enemy, damage)
		_notify_hit(hit_type, damage)
		if was_alive and not _enemy_is_alive(best_enemy):
			_notify_hit("kill", damage)

	fired.emit()
	return best_enemy != null


func reload() -> void:
	ammo = mag_size
	_sync_player_ammo()
