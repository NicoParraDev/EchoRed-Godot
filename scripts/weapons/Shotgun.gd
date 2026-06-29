extends WeaponBase
class_name Shotgun

@export var classic: bool = true
@export var pellets: int = 10
@export var spread: float = 0.06


func _ready() -> void:
	_apply_variant()
	super._ready()


func _apply_variant() -> void:
	if classic:
		weapon_name = "Remington 870"
		model_path = "res://assets/models/weapons/remington_870.glb"
	else:
		weapon_name = "SPAS-12"
		model_path = "res://assets/models/weapons/spas12.glb"
	damage = 40.0
	mag_size = 8
	reload_time = 2.2
	bullet_speed = 30.0
	recoil = 7.0
	shoot_cooldown = 0.85
	automatic = false


func shoot() -> bool:
	if not can_shoot():
		return false

	_last_shot_ms = Time.get_ticks_msec()
	ammo -= 1
	_sync_player_ammo()

	var camera := owner.get_node("Head/Camera3D") as Camera3D
	var origin := camera.global_position
	var forward := -camera.global_transform.basis.z.normalized()
	var right := camera.global_transform.basis.x
	var up := camera.global_transform.basis.y

	var pellet_damage := damage / float(pellets)
	var hit_confirmed := false

	for _i in pellets:
		var spread_x := randf_range(-spread, spread)
		var spread_y := randf_range(-spread, spread)
		var direction := (forward + right * spread_x + up * spread_y).normalized()
		if _fire_pellet(origin, direction, pellet_damage):
			hit_confirmed = true

	_apply_recoil()
	fired.emit()
	return true


func _apply_recoil() -> void:
	if owner == null:
		return
	var pivot := owner.weapon_pivot
	if pivot == null:
		return
	var kick := recoil * 0.015
	var base_y := pivot.position.y
	var tween := create_tween()
	tween.tween_property(pivot, "position:y", base_y - kick, 0.1)
	tween.tween_property(pivot, "position:y", base_y, 0.2)


func _fire_pellet(origin: Vector3, direction: Vector3, pellet_damage: float) -> bool:
	var hit := _raycast(origin, direction, max_range * 0.65)
	if hit.is_empty():
		return false
	var enemy := _resolve_enemy(hit.get("collider"))
	if enemy == null:
		return false
	var hit_type := _detect_hit_type(hit.position, enemy)
	var was_alive := _enemy_is_alive(enemy)
	_apply_damage_to_enemy(enemy, pellet_damage)
	_notify_hit(hit_type, pellet_damage)
	if was_alive and not _enemy_is_alive(enemy):
		_notify_hit("kill", pellet_damage)
	return true
