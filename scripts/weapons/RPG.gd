extends WeaponBase
class_name RPG

@export var classic: bool = true
const EXPLOSION_RADIUS := 6.0


func _ready() -> void:
	_apply_variant()
	super._ready()


func _apply_variant() -> void:
	weapon_name = "RPG-7" if classic else "AT4"
	model_path = "res://assets/models/weapons/rpg7.glb" if classic else "res://assets/models/weapons/at4.glb"
	damage = 120.0
	mag_size = 1
	reload_time = 3.8
	bullet_speed = 15.0
	recoil = 12.0
	shoot_cooldown = 1.2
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
	var hit := _raycast(origin, direction, max_range)

	var explosion_point: Vector3 = hit.position if not hit.is_empty() else origin + direction * max_range
	_explode_at(explosion_point)
	_apply_recoil()
	fired.emit()
	return true


func _explode_at(point: Vector3) -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		if not _enemy_is_alive(node):
			continue
		if node.global_position.distance_to(point) <= EXPLOSION_RADIUS:
			var was_alive := _enemy_is_alive(node)
			_apply_damage_to_enemy(node, damage)
			_notify_hit("torso", damage)
			if was_alive and not _enemy_is_alive(node):
				_notify_hit("kill", damage)

	if weapon_owner:
		var dist := weapon_owner.global_position.distance_to(point)
		if dist <= EXPLOSION_RADIUS:
			weapon_owner.take_damage(damage * 0.25, point)
