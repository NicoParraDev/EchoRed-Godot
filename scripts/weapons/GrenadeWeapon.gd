extends WeaponBase
class_name GrenadeWeapon

## Granada — lanzamiento con G (grenade.py simplificado).

const THROW_SPEED := 10.0
const FUSE_TIME := 2.5
const EXPLOSION_RADIUS := 8.5
const FIRE_RADIUS := 3.2
const FIRE_DAMAGE_PER_SEC := 18.0

var _primed: bool = false
var _hold_time: float = 0.0


func _ready() -> void:
	weapon_name = "Granada"
	model_path = "res://assets/models/weapons/granade.glb"
	damage = 120.0
	mag_size = 999
	reload_time = 2.5
	bullet_speed = 10.0
	recoil = 0.0
	shoot_cooldown = 0.5
	automatic = false
	super._ready()
	ammo = 999


func process_throw_input(delta: float) -> void:
	if weapon_owner == null or weapon_owner.dead:
		return
	if Input.is_action_just_pressed("grenade"):
		_primed = true
		_hold_time = 0.0
		_sync_grenade_view()
	if _primed:
		_hold_time += delta
		if _hold_time > 2.5:
			_explode_in_hand()
			_primed = false
			_restore_weapon_view()
	if Input.is_action_just_released("grenade") and _primed:
		_primed = false
		_throw_grenade()
		_restore_weapon_view()


func _throw_grenade() -> void:
	var camera := weapon_owner.get_node("Head/Camera3D") as Camera3D
	var origin := camera.global_position + camera.global_transform.basis.z * -0.7
	var direction := -camera.global_transform.basis.z.normalized()
	var velocity := direction * THROW_SPEED + Vector3(0.0, 6.0, 0.0)
	_spawn_grenade_projectile(origin, velocity)


func _spawn_grenade_projectile(origin: Vector3, velocity: Vector3) -> void:
	var grenade := RigidBody3D.new()
	grenade.gravity_scale = 1.8
	grenade.mass = 0.8
	grenade.position = origin
	grenade.linear_velocity = velocity

	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.09
	mesh.mesh = sphere
	grenade.add_child(mesh)

	var shape := CollisionShape3D.new()
	var col := SphereShape3D.new()
	col.radius = 0.09
	shape.shape = col
	grenade.add_child(shape)

	weapon_owner.get_parent().add_child(grenade)
	get_tree().create_timer(FUSE_TIME).timeout.connect(func(): _explode_at(grenade.global_position, false); grenade.queue_free())


func _explode_in_hand() -> void:
	var camera := weapon_owner.get_node("Head/Camera3D") as Camera3D
	var point := camera.global_position + camera.global_transform.basis.z * -0.7
	_explode_at(point, true)


func _explode_at(point: Vector3, in_hand: bool) -> void:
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
		if in_hand:
			weapon_owner.take_damage(weapon_owner.max_health * 0.6, point)
		elif weapon_owner.global_position.distance_to(point) <= EXPLOSION_RADIUS:
			weapon_owner.take_damage(damage * 0.35, point)

	_spawn_fire_zone(point)


func _spawn_fire_zone(point: Vector3) -> void:
	var timer := Timer.new()
	timer.wait_time = 0.2
	timer.one_shot = false
	weapon_owner.add_child(timer)
	var ticks := 0
	timer.timeout.connect(func() -> void:
		ticks += 1
		for node in get_tree().get_nodes_in_group("enemies"):
			if _enemy_is_alive(node) and node.global_position.distance_to(point) <= FIRE_RADIUS:
				_apply_damage_to_enemy(node, FIRE_DAMAGE_PER_SEC * 0.2)
		if weapon_owner and weapon_owner.global_position.distance_to(point) <= FIRE_RADIUS:
			weapon_owner.take_damage(FIRE_DAMAGE_PER_SEC * 0.2, point)
		if ticks >= 12:
			timer.stop()
			timer.queue_free()
	)
	timer.start()


func _sync_grenade_view() -> void:
	set_view_visible(true)
	if weapon_owner and weapon_owner.weapon_manager:
		var weapon := weapon_owner.weapon_manager.get_current_weapon()
		if weapon:
			weapon.set_view_visible(false)


func _restore_weapon_view() -> void:
	set_view_visible(false)
	if weapon_owner and weapon_owner.weapon_manager:
		var weapon := weapon_owner.weapon_manager.get_current_weapon()
		if weapon:
			weapon.set_view_visible(true)
