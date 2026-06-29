extends Node
class_name WeaponBase

## Base de weapons/weapon.py — disparo hitscan con raycast, hitmarker y daño por zona.

signal ammo_changed(ammo: int, mag_size: int)
signal reloading_changed(is_reloading: bool)
signal fired

@export var weapon_name: String = "Weapon"
@export var damage: float = 10.0
@export var mag_size: int = 10
@export var reload_time: float = 1.5
@export var bullet_speed: float = 20.0
@export var recoil: float = 3.0
@export var shoot_cooldown: float = 0.2
@export var automatic: bool = false
@export var requires_aim: bool = false
@export var max_range: float = 120.0
@export_file("*.glb") var model_path: String = ""
@export var model_scale: float = 0.3
@export var model_offset: Vector3 = Vector3(0.0, 0.0, -0.15)
@export var model_rotation_deg: Vector3 = Vector3(0.0, -90.0, 0.0)

var ammo: int = 0
var reloading: bool = false

var weapon_owner: Player
var weapon_hud: HUD
var _last_shot_ms: float = 0.0
var _model_root: Node3D


func _ready() -> void:
	ammo = mag_size


func setup(player: Player) -> void:
	weapon_owner = player
	weapon_hud = player.get_node_or_null("HUD") as HUD
	_sync_player_ammo()


func attach_view_model(pivot: Node3D) -> void:
	detach_view_model()
	if model_path.is_empty():
		return
	var scene: PackedScene = load(model_path) as PackedScene
	if scene == null:
		push_warning("%s: no se pudo cargar modelo %s" % [weapon_name, model_path])
		return
	var instance := scene.instantiate()
	if instance is Node3D:
		_model_root = instance as Node3D
	else:
		_model_root = Node3D.new()
		_model_root.name = "%sModel" % weapon_name
		_model_root.add_child(instance)
	pivot.add_child(_model_root)
	_model_root.position = model_offset
	_model_root.rotation_degrees = model_rotation_deg
	_model_root.scale = Vector3.ONE * model_scale
	_model_root.visible = false


func set_view_visible(is_visible: bool) -> void:
	if _model_root:
		_model_root.visible = is_visible


func detach_view_model() -> void:
	if _model_root:
		_model_root.queue_free()
		_model_root = null


func get_display_name() -> String:
	return weapon_name


func can_shoot() -> bool:
	if weapon_owner == null or weapon_owner.dead:
		return false
	if reloading or ammo <= 0:
		return false
	if requires_aim and not weapon_owner.aiming:
		return false
	return _time_since_last_shot() >= shoot_cooldown


func try_shoot() -> bool:
	if not can_shoot():
		return false
	return shoot()


func shoot() -> bool:
	if not can_shoot():
		return false

	_last_shot_ms = Time.get_ticks_msec()
	ammo -= 1
	_sync_player_ammo()

	var camera := weapon_owner.get_node("Head/Camera3D") as Camera3D
	var origin := camera.global_position
	var direction := -camera.global_transform.basis.z.normalized()

	_fire_hitscan(origin, direction)
	_apply_recoil()
	fired.emit()
	return true


func reload() -> void:
	if reloading or ammo >= mag_size or weapon_owner == null or weapon_owner.dead:
		return
	reloading = true
	_sync_player_reload(true)
	play_reload_animation()
	await get_tree().create_timer(reload_time).timeout
	_finish_reload()


func play_reload_animation() -> void:
	pass


func _finish_reload() -> void:
	ammo = mag_size
	reloading = false
	_sync_player_ammo()
	_sync_player_reload(false)


func _fire_hitscan(origin: Vector3, direction: Vector3) -> void:
	var hit := _raycast(origin, direction, max_range)
	if hit.is_empty():
		return

	var hit_point: Vector3 = hit.position
	var hit_normal: Vector3 = hit.get("normal", Vector3.UP)
	_spawn_impact_fx(hit_point, hit_normal)

	var collider = hit.get("collider")
	var enemy := _resolve_enemy(collider)
	if enemy == null:
		return

	var hit_type := _detect_hit_type(hit_point, enemy)
	var final_damage := _calculate_damage(hit_type)
	var was_alive := _enemy_is_alive(enemy)

	_apply_damage_to_enemy(enemy, final_damage)
	_notify_hit(hit_type, final_damage)

	if was_alive and not _enemy_is_alive(enemy):
		_notify_hit("kill", final_damage)


func _fire_pellet(origin: Vector3, direction: Vector3, pellet_damage: float) -> bool:
	var hit := _raycast(origin, direction, max_range * 0.65)
	if hit.is_empty():
		return false
	_spawn_impact_fx(hit.position, hit.get("normal", Vector3.UP))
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


func _raycast(origin: Vector3, direction: Vector3, distance: float) -> Dictionary:
	var space := weapon_owner.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * distance)
	query.exclude = [weapon_owner.get_rid()]
	query.collision_mask = 6  # world (2) + enemies (4)
	return space.intersect_ray(query)


func _resolve_enemy(collider: Variant) -> Node:
	if collider == null:
		return null
	var node: Node = collider as Node if collider is Node else null
	while node:
		if node.is_in_group("enemies"):
			return node
		node = node.get_parent()
	return null


func _detect_hit_type(hit_point: Vector3, enemy: Node) -> String:
	var base_y: float = enemy.global_position.y
	var relative_height := hit_point.y - base_y
	if relative_height > 1.0:
		return "head"
	if relative_height > 0.4:
		return "torso"
	return "leg"


func _calculate_damage(hit_type: String) -> float:
	var name_lower := weapon_name.to_lower()
	if name_lower in ["mosin-nagant", "barrett m82", "ballesta", "crossbow"]:
		var mult := {"head": 2.0, "torso": 1.5, "leg": 1.0}
		return damage * mult.get(hit_type, 1.0)
	return damage


func _enemy_is_alive(enemy: Node) -> bool:
	if enemy is EnemyAI:
		return (enemy as EnemyAI).alive
	if enemy is EnemyPlaceholder:
		return (enemy as EnemyPlaceholder).alive
	return enemy.get("alive") != false


func _apply_damage_to_enemy(enemy: Node, amount: float) -> void:
	if enemy.has_method("take_damage"):
		var attacker_pos := weapon_owner.global_position if weapon_owner else Vector3.ZERO
		enemy.take_damage(amount, attacker_pos)


func _spawn_impact_fx(point: Vector3, normal: Vector3) -> void:
	if weapon_owner == null:
		return
	var world := weapon_owner.get_parent()
	if world:
		ImpactFX.spawn(world, point, normal)


func _notify_hit(hit_type: String, amount: float) -> void:
	if weapon_hud:
		weapon_hud.show_hit(hit_type, amount)


func _apply_recoil() -> void:
	if weapon_owner == null:
		return
	var pivot := weapon_owner.weapon_pivot
	if pivot == null:
		return
	var kick := recoil * 0.01
	var tween := create_tween()
	tween.tween_property(pivot, "position:y", pivot.position.y - kick, 0.08)
	tween.tween_property(pivot, "position:y", pivot.position.y, 0.15)


func _time_since_last_shot() -> float:
	return (Time.get_ticks_msec() - _last_shot_ms) / 1000.0


func _sync_player_ammo() -> void:
	if weapon_owner == null:
		return
	weapon_owner.weapon_ammo = ammo
	weapon_owner.weapon_mag_size = mag_size
	weapon_owner.current_weapon_name = weapon_name
	ammo_changed.emit(ammo, mag_size)


func _sync_player_reload(is_reloading: bool) -> void:
	if weapon_owner:
		weapon_owner.weapon_reloading = is_reloading
	reloading_changed.emit(is_reloading)
