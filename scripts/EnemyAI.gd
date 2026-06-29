extends CharacterBody3D
class_name EnemyAI

## IA enemiga migrada de enemies/enemy.py — FSM completa con cobertura, flanqueo y facciones.

enum State { PATROL, ALERT, COMBAT, SEARCH, IDLE }
enum SquadRole { NONE, LEADER, FLANKER, SUPPORT }

const MAX_ENEMIES_SHOOTING := 2
const ALLY_ALERT_RADIUS := 12.0
const BULLET_SPEED := 18.0
const COVER_STANDOFF := 1.1
const COVER_REACH_DIST := 0.45
const FLANK_DISTANCE := 4.0

static var _enemies_shooting: int = 0

@export var faction_id: String = "EWN"
@export var max_health: float = 100.0
@export var patrol_speed: float = 2.0
@export var combat_speed: float = 5.5
@export var vision_range: float = 12.0
@export var vision_angle_deg: float = 70.0
@export var optimal_distance: float = 4.0
@export var min_distance: float = 2.5
@export var max_distance: float = 7.0

var alive: bool = true
var health: float = 100.0
var state: State = State.PATROL
var squad_role: SquadRole = SquadRole.NONE
var in_cover: bool = false

var patrol_points: Array[Vector3] = []
var current_patrol_index: int = 0
var last_player_pos: Vector3
var alert_timer: float = 0.0
var search_timer: float = 0.0
var alerted: bool = false

var dmg_leg: float = 8.0
var dmg_torso: float = 12.0
var dmg_head: float = 20.0
var spread: float = 5.0
var cadence: float = 0.8
var burst_size: int = 3

var _player: Player
var _nav: NavigationAgent3D
var _visuals: Node3D
var _body_mesh: MeshInstance3D
var _head_mesh: MeshInstance3D
var _body_mat: StandardMaterial3D
var _cover_target: Node3D
var _reaction_timer: float = 0.0
var _ready_to_shoot: bool = false
var _burst_shots: int = 0
var _burst_cooldown: float = 0.0
var _melee_cooldown: float = 0.0
var _use_navigation: bool = true
var _anim_time: float = 0.0
var _visual_base_y: float = 0.0
var _head_base_rot_y: float = 0.0
var _combat_entered: bool = false


func _ready() -> void:
	add_to_group("enemies")
	health = max_health
	_nav = get_node_or_null("NavigationAgent3D") as NavigationAgent3D
	_visuals = get_node_or_null("Visuals") as Node3D
	_body_mesh = get_node_or_null("Visuals/Body") as MeshInstance3D
	_head_mesh = get_node_or_null("Visuals/Head") as MeshInstance3D
	if _visuals:
		_visual_base_y = _visuals.position.y
	if _head_mesh:
		_head_base_rot_y = _head_mesh.rotation.y
	_apply_difficulty_stats()
	_apply_faction_visuals()
	_generate_patrol_points()
	if _nav:
		_nav.path_desired_distance = 0.45
		_nav.target_desired_distance = 0.55
		_nav.avoidance_enabled = true
		_nav.target_position = global_position
	await get_tree().physics_frame
	call_deferred("_refresh_navigation")


func _refresh_navigation() -> void:
	_use_navigation = _nav != null and get_tree().get_first_node_in_group("navigation") != null
	_find_player()


func _physics_process(delta: float) -> void:
	if not alive:
		return

	if _player == null:
		_find_player()
		if _player == null:
			return

	if _player.dead:
		state = State.IDLE
		velocity = Vector3.ZERO
		_update_state_animation(delta)
		return

	_burst_cooldown = maxf(0.0, _burst_cooldown - delta)
	_melee_cooldown = maxf(0.0, _melee_cooldown - delta)
	_anim_time += delta

	match state:
		State.IDLE:
			velocity = Vector3.ZERO
		State.PATROL:
			_patrol(delta)
			if _can_see_player():
				_enter_combat()
		State.ALERT:
			alert_timer -= delta
			_face_player()
			if _can_see_player():
				_enter_combat()
			elif alert_timer <= 0.0:
				_begin_search()
		State.COMBAT:
			_combat(delta)
			if not _can_see_player():
				_begin_search()
		State.SEARCH:
			_search(delta)
			if _can_see_player():
				_enter_combat()
			elif search_timer <= 0.0:
				state = State.PATROL
				in_cover = false
				_cover_target = null

	move_and_slide()
	_update_state_animation(delta)


func _apply_difficulty_stats() -> void:
	var stats: Dictionary = GameState.get_enemy_difficulty_stats()
	dmg_leg = stats.get("leg", dmg_leg)
	dmg_torso = stats.get("torso", dmg_torso)
	dmg_head = stats.get("head", dmg_head)
	spread = stats.get("spread", spread)
	cadence = stats.get("cadence", cadence)
	burst_size = stats.get("burst", burst_size)


func _apply_faction_visuals() -> void:
	if _body_mesh == null:
		return
	var mat := _body_mesh.get_active_material(0) as StandardMaterial3D
	if mat == null:
		return
	_body_mat = mat.duplicate() as StandardMaterial3D
	_body_mat.albedo_color = FactionSystem.get_faction_color(faction_id)
	_body_mat.emission_enabled = true
	_body_mat.emission = FactionSystem.get_faction_accent(faction_id) * 0.15
	_body_mesh.set_surface_override_material(0, _body_mat)


func _generate_patrol_points() -> void:
	patrol_points.clear()
	var base := global_position
	for _i in 3:
		patrol_points.append(base + Vector3(randf_range(-5.0, 5.0), 0.0, randf_range(-5.0, 5.0)))
	current_patrol_index = 0


func _find_player() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		_player = players[0] as Player


func _get_eye_position() -> Vector3:
	if _head_mesh:
		return _head_mesh.global_position + Vector3(0.0, 0.1, 0.0)
	return global_position + Vector3(0.0, 1.15, 0.0)


func _get_forward() -> Vector3:
	return -global_transform.basis.z.normalized()


func _can_see_player() -> bool:
	if _player == null or _player.dead:
		return false
	var eye := _get_eye_position()
	var player_center := _player.global_position + Vector3(0.0, 0.9, 0.0)
	var to_player := player_center - eye
	var dist := to_player.length()
	if dist > vision_range:
		return false
	var forward := _get_forward()
	var angle := rad_to_deg(forward.angle_to(to_player.normalized()))
	if angle > vision_angle_deg * 0.5:
		return false
	return _line_of_sight_hit_player(eye, to_player.normalized(), dist)


func _line_of_sight_hit_player(origin: Vector3, direction: Vector3, distance: float) -> bool:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * distance)
	query.exclude = [get_rid()]
	query.collision_mask = 1 | 2
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return false
	var collider = hit.get("collider")
	var node: Node = collider as Node if collider is Node else null
	while node:
		if node.is_in_group("player"):
			return true
		node = node.get_parent()
	return false


func _patrol(delta: float) -> void:
	if patrol_points.is_empty():
		return
	var target: Vector3 = patrol_points[current_patrol_index]
	_move_towards(target, patrol_speed, delta)
	if global_position.distance_to(target) < 0.45:
		current_patrol_index = (current_patrol_index + 1) % patrol_points.size()


func _begin_search() -> void:
	state = State.SEARCH
	in_cover = false
	_cover_target = null
	if _player:
		last_player_pos = _player.global_position
	search_timer = 3.0


func _search(delta: float) -> void:
	if last_player_pos == Vector3.ZERO:
		state = State.PATROL
		return
	_move_towards(last_player_pos, patrol_speed, delta)
	search_timer -= delta
	if global_position.distance_to(last_player_pos) < 0.55:
		search_timer = 0.0


func _combat(delta: float) -> void:
	if _player == null or _player.dead:
		state = State.IDLE
		return

	_assign_squad_roles()

	if squad_role == SquadRole.SUPPORT:
		var support_cover := _find_cover_between_player()
		if support_cover == null:
			support_cover = _find_nearest_cover()
		if support_cover:
			_move_to_cover_position(support_cover, delta)
			_try_shoot_player(delta)
			return

	var allies := _get_allies_in_combat()
	var my_index := allies.find(self)
	var flank_offset: Vector3 = Vector3.ZERO
	var has_flank := false
	if allies.size() > 1 and my_index >= 0 and my_index % 2 == 1:
		var side := 1.0 if (my_index >> 1) % 2 == 0 else -1.0
		var player_right := _player.global_transform.basis.x.normalized()
		flank_offset = player_right * side * FLANK_DISTANCE
		has_flank = true

	var cover := _find_cover_between_player()
	if cover and not in_cover:
		_move_to_cover_position(cover, delta)
		if in_cover:
			_face_player()
			_try_shoot_player(delta)
	elif has_flank:
		var flank_pos := _player.global_position + flank_offset
		_move_towards(flank_pos, combat_speed, delta)
		_try_shoot_player(delta)
	else:
		_tactical_combat(delta)


func _tactical_combat(delta: float) -> void:
	var dist := global_position.distance_to(_player.global_position)
	if dist < min_distance:
		var retreat := (global_position - _player.global_position).normalized()
		retreat.y = 0.0
		velocity = retreat * combat_speed * 0.8
		if dist < 1.5:
			_melee_attack()
	elif dist > max_distance:
		_move_towards(_player.global_position, combat_speed, delta)
	else:
		velocity = Vector3.ZERO
		_face_player()
	_try_shoot_player(delta)


func _move_towards(target: Vector3, speed: float, _delta: float) -> void:
	var flat_target := Vector3(target.x, global_position.y, target.z)
	if _use_navigation and _nav:
		_nav.target_position = flat_target
		if _nav.is_navigation_finished():
			velocity = Vector3.ZERO
			return
		var next := _nav.get_next_path_position()
		var dir := next - global_position
		dir.y = 0.0
		if dir.length() < 0.05:
			velocity = Vector3.ZERO
			return
		dir = dir.normalized()
		velocity = dir * speed
		look_at(global_position + dir, Vector3.UP)
	else:
		var dir := flat_target - global_position
		dir.y = 0.0
		if dir.length() < 0.3:
			velocity = Vector3.ZERO
			return
		dir = dir.normalized()
		velocity = dir * speed
		look_at(global_position + dir, Vector3.UP)


func _face_player() -> void:
	if _player == null:
		return
	var target := _player.global_position
	target.y = global_position.y
	look_at(target, Vector3.UP)


func _enter_combat() -> void:
	var first_contact := state != State.COMBAT
	state = State.COMBAT
	if _player:
		last_player_pos = _player.global_position
	alerted = true
	if first_contact:
		_combat_entered = true
		FactionSystem.play_combat_voice(faction_id, "alert", global_position)
		VoiceSystem.play_enemy_voice("spotted", global_position)
		_alert_nearby_allies()
	_assign_squad_roles()


func _get_allies_in_combat() -> Array[EnemyAI]:
	var result: Array[EnemyAI] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyAI and node.alive and node.state == State.COMBAT:
			result.append(node)
	result.sort_custom(func(a: EnemyAI, b: EnemyAI) -> bool:
		return a.get_instance_id() < b.get_instance_id()
	)
	return result


func _assign_squad_roles() -> void:
	var allies := _get_allies_in_combat()
	for i in allies.size():
		var ally := allies[i]
		if i == 0:
			ally.squad_role = SquadRole.LEADER
		elif i % 2 == 1:
			ally.squad_role = SquadRole.FLANKER
		else:
			ally.squad_role = SquadRole.SUPPORT


func _get_cover_nodes() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group("cover"):
		if node is Node3D:
			result.append(node)
	return result


func _find_nearest_cover() -> Node3D:
	var covers := _get_cover_nodes()
	if covers.is_empty():
		return null
	covers.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position)
	)
	return covers[0]


func _find_cover_between_player() -> Node3D:
	if _player == null:
		return null
	var covers := _get_cover_nodes()
	if covers.is_empty():
		return null
	var player_pos := _player.global_position
	var between: Array[Node3D] = []
	for cover in covers:
		if _is_between(global_position, player_pos, cover.global_position):
			between.append(cover)
	if between.is_empty():
		return null
	between.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position)
	)
	return between[0]


func _is_between(a: Vector3, b: Vector3, c: Vector3, tolerance: float = 2.0) -> bool:
	var ab := (b - a).normalized()
	var ac := c - a
	var dist_ac := ac.length()
	var dist_ab := a.distance_to(b)
	if dist_ac < 0.01:
		return false
	return ab.dot(ac.normalized()) > 0.95 and dist_ac < dist_ab + tolerance


func _move_to_cover_position(cover: Node3D, _delta: float) -> void:
	_cover_target = cover
	var cover_center := cover.global_position
	var offset_dir := (global_position - cover_center)
	offset_dir.y = 0.0
	if offset_dir.length_squared() < 0.01:
		offset_dir = -_get_forward()
	else:
		offset_dir = offset_dir.normalized()
	var cover_pos := cover_center + offset_dir * COVER_STANDOFF
	cover_pos.y = global_position.y
	_move_towards(cover_pos, combat_speed, _delta)
	if global_position.distance_to(cover_pos) < COVER_REACH_DIST:
		in_cover = true
		_face_player()
	else:
		in_cover = false


func _try_shoot_player(delta: float) -> void:
	if _burst_cooldown > 0.0:
		return
	if not _can_see_player():
		_ready_to_shoot = false
		_reaction_timer = 0.0
		return
	if not _ready_to_shoot:
		_reaction_timer += delta
		if _reaction_timer >= cadence:
			_ready_to_shoot = true
		return
	if _enemies_shooting >= MAX_ENEMIES_SHOOTING:
		return
	_enemies_shooting += 1
	_shoot_at_player()
	_enemies_shooting -= 1
	_burst_shots += 1
	_ready_to_shoot = false
	_reaction_timer = 0.0
	if _burst_shots >= burst_size:
		_burst_cooldown = cadence * 2.0
		_burst_shots = 0
		if randf() < 0.35:
			FactionSystem.play_combat_voice(faction_id, "attack", global_position)
			VoiceSystem.play_enemy_voice("attack", global_position)


func _shoot_at_player() -> void:
	if _player == null:
		return
	var origin := _get_eye_position()
	var player_pos := _player.global_position + Vector3(0.0, 0.9, 0.0)
	var player_vel := _player.velocity
	var dist := origin.distance_to(player_pos)
	var time_to_reach := dist / BULLET_SPEED
	var predicted := player_pos + player_vel * time_to_reach
	var spread_radius := randf() * spread * 0.18
	var angle := randf() * TAU
	var offset := Vector3(cos(angle), 0.0, sin(angle)) * spread_radius
	var aim_point := predicted + offset
	var direction := (aim_point - origin).normalized()

	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * (dist + 2.0))
	query.exclude = [get_rid()]
	query.collision_mask = 1 | 2
	var hit := space.intersect_ray(query)

	_spawn_tracer(origin, origin + direction * dist)

	if hit.is_empty():
		return

	var collider = hit.get("collider")
	var node: Node = collider as Node if collider is Node else null
	var hit_player := false
	while node:
		if node.is_in_group("player"):
			hit_player = true
			break
		node = node.get_parent()
	if not hit_player:
		return

	var hit_point: Vector3 = hit.position
	var rel_y := hit_point.y - _player.global_position.y
	var dmg: float
	if rel_y > 1.2:
		dmg = dmg_head
	elif rel_y > 0.6:
		dmg = dmg_torso
	else:
		dmg = dmg_leg
	_player.take_damage(dmg, global_position)


func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var tracer := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.04, 0.04, from.distance_to(to))
	tracer.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = FactionSystem.get_faction_accent(faction_id)
	mat.emission_enabled = true
	mat.emission = FactionSystem.get_faction_accent(faction_id)
	mat.emission_energy_multiplier = 2.0
	tracer.material_override = mat
	get_parent().add_child(tracer)
	tracer.global_position = from.lerp(to, 0.5)
	tracer.look_at(to, Vector3.UP)
	get_tree().create_timer(0.18).timeout.connect(tracer.queue_free)


func _melee_attack() -> void:
	if _melee_cooldown > 0.0 or _player == null:
		return
	if global_position.distance_to(_player.global_position) >= 1.5:
		return
	var types := {"punch": 8.0, "kick": 12.0, "buttstock": 15.0}
	var keys := types.keys()
	var key: String = keys[randi() % keys.size()]
	_player.take_damage(types[key], global_position)
	_melee_cooldown = 1.5
	VoiceSystem.play_enemy_voice("attack", global_position, -2.0)


func take_damage(amount: float, attacker_position: Vector3 = Vector3.ZERO) -> void:
	if not alive:
		return
	health -= amount
	_flash_hit()
	VoiceSystem.play_enemy_voice("hurt", global_position, -4.0)
	if health <= 0.0:
		_die()
		return
	if _player == null and attacker_position != Vector3.ZERO:
		_find_player()
	state = State.COMBAT
	alerted = true
	if _player:
		last_player_pos = _player.global_position
	elif attacker_position != Vector3.ZERO:
		last_player_pos = attacker_position
	_alert_nearby_allies()


func _flash_hit() -> void:
	if _body_mat == null:
		return
	var original := _body_mat.albedo_color
	_body_mat.albedo_color = Color(1.0, 0.25, 0.25)
	get_tree().create_timer(0.15).timeout.connect(func() -> void:
		if is_instance_valid(_body_mat):
			_body_mat.albedo_color = original
	)


func _alert_nearby_allies() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		if node == self or not node is EnemyAI:
			continue
		var ally := node as EnemyAI
		if not ally.alive:
			continue
		if global_position.distance_to(ally.global_position) > ALLY_ALERT_RADIUS:
			continue
		if ally.state == State.COMBAT:
			continue
		ally.state = State.ALERT
		ally.alert_timer = 2.0
		ally.search_timer = 3.0
		ally.alerted = true
		if _player:
			ally.last_player_pos = _player.global_position
		elif last_player_pos != Vector3.ZERO:
			ally.last_player_pos = last_player_pos
		FactionSystem.play_alert_voice(ally.faction_id, ally.global_position)


func _die() -> void:
	alive = false
	velocity = Vector3.ZERO
	set_physics_process(false)
	FactionSystem.play_faction_voice(faction_id, "death", global_position)
	VoiceSystem.play_enemy_voice("death", global_position, 0.0, true)
	_alert_nearby_allies()
	visible = false


func _update_state_animation(_delta: float) -> void:
	if _visuals == null:
		return

	_visuals.scale = Vector3.ONE
	if _head_mesh:
		_head_mesh.rotation.y = _head_base_rot_y

	match state:
		State.PATROL:
			_visuals.position.y = _visual_base_y + sin(_anim_time * 2.0) * 0.035
		State.ALERT:
			_visuals.position.y = _visual_base_y
			_visuals.scale = Vector3(1.02, 1.0, 1.06)
			if _head_mesh:
				_head_mesh.rotation.y = _head_base_rot_y + sin(_anim_time * 4.0) * 0.12
		State.COMBAT:
			_visuals.position.y = _visual_base_y + sin(_anim_time * 6.0) * 0.02
			if _body_mat:
				var pulse := 0.2 + sin(_anim_time * 8.0) * 0.15
				_body_mat.emission = FactionSystem.get_faction_accent(faction_id) * pulse
			if in_cover:
				_visuals.scale = Vector3(0.95, 0.92, 1.0)
		State.SEARCH:
			_visuals.position.y = _visual_base_y + sin(_anim_time * 3.0) * 0.02
			if _head_mesh:
				_head_mesh.rotation.y = _head_base_rot_y + sin(_anim_time * 2.5) * 0.45
		State.IDLE:
			_visuals.position.y = _visual_base_y - 0.08
			_visuals.scale = Vector3(1.0, 0.92, 1.0)
