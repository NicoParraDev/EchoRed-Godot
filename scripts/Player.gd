extends CharacterBody3D
class_name Player

## EchoRed player — ported from Ursina player.py (OneDrive/EchoRed).
## Scene tree:
##   Player (CharacterBody3D)
##   ├── CollisionShape3D (CapsuleShape3D)
##   ├── Head (Node3D)           — pitch + killcam rise
##   │   ├── Camera3D
##   │   └── WeaponPivot (Node3D)
##   ├── HUD (CanvasLayer)          — scenes/HUD.tscn
##   ├── KillcamUI (CanvasLayer)  — scripts/KillcamUI.gd
##   └── ScopeOverlay (CanvasLayer) — scripts/ScopeOverlay.gd

enum Stance { STANDING, CROUCHED, PRONE }
enum MovementState { NORMAL, SLIDING, DIVING, PARKOUR, DEAD }
enum ParkourType { NONE, VAULT, CLIMB, HANG, AUTO_VAULT }
enum KillcamPhase { NONE, COUNTDOWN, FLASHBACK }

# --- Velocities (player.py) ---
const WALK_SPEED := 4.2
const SPRINT_SPEED := 5.8
const TACTICAL_SPRINT_SPEED := 8.0
const CROUCH_SPEED := 2.2
const TACTICAL_CROUCH_SPEED := 3.5
const GRAVITY := 15.5
const JUMP_VELOCITY := 1.8  # Ursina sets velocity.y directly, not jump height
const MOUSE_SENSITIVITY := 80.0
const ACCELERATION := 12.0
const DECELERATION := 18.0

# --- Stance heights (player.py) ---
const STAND_HEIGHT := 1.6
const CROUCH_HEIGHT := 1.0
const PRONE_HEIGHT := 0.4
const CAPSULE_RADIUS := 0.4
const STANDING_CAPSULE_H := 1.8
const CROUCH_CAPSULE_H := 1.0
const PRONE_CAPSULE_H := 0.5

# --- Tactical sprint (double-tap shift) ---
const TACTICAL_SPRINT_MAX := 8.0
const TACTICAL_SPRINT_COOLDOWN := 1.5
const DOUBLE_TAP_WINDOW := 0.35

# --- Slide (key C while sprinting) ---
const SLIDE_MAX_DURATION := 0.5
const SLIDE_BASE_SPEED := 7.5
const SLIDE_COOLDOWN := 0.4
const SLIDE_CARRY_DURATION := 0.15
const SLIDE_CARRY_SPEED_RATIO := 0.3

# --- Dive (Ctrl while sprinting) ---
const DIVE_VERTICAL_IMPULSE := 4.5
const DIVE_HORIZONTAL_SPEED := 5.6
const DIVE_GRAVITY_MULT := 0.55
const DIVE_COOLDOWN := 0.4

# --- Parkour wall height thresholds (entity scale.y in Ursina) ---
const WALL_VAULT_MAX := 2.5
const WALL_CLIMB_MAX := 3.5
const PARKOUR_DETECT_WALK := 1.2
const PARKOUR_DETECT_SPRINT := 1.8
const PARKOUR_DETECT_TACTICAL := 2.8
const AUTO_VAULT_DETECT_TACTICAL := 2.2
const AUTO_VAULT_DETECT_SPRINT := 1.4
const AUTO_VAULT_MIN_H := 0.5
const AUTO_VAULT_MAX_H := 2.0

# --- Killcam (COD MW2019 style — camera rises, 4s countdown, flashback) ---
const KILLCAM_DURATION := 4.0
const KILLCAM_CAMERA_RISE := 2.0
const FLASHBACK_DURATION := 0.3
const FLASHBACK_RESPAWN_DELAY := 0.5

# --- Sniper (mosin-nagant, barrett m82) ---
const SNIPER_WEAPONS: Array[String] = ["mosin-nagant", "barrett m82"]
const DEFAULT_FOV := 90.0
const SCOPE_FOV_MIN := 5
const SCOPE_FOV_MAX := 40
const SCOPE_FOV_INITIAL := 10
const SCOPE_FOV_STEP := 3
const MAX_BREATH_TIME := 5.0
const SWAY_SPEED := 0.3
const WEAPON_PIVOT_BASE := Vector3(0.15, -0.25, -0.5)

# --- Camera FOV dynamics (camera_system.py — non-sniper) ---
const FOV_WALK := 75.0
const FOV_SPRINT := 85.0
const FOV_CROUCH := 70.0
const FOV_ADS := 60.0
const FOV_TACTICAL_SPRINT := 90.0
const FOV_LERP_SPEED := 8.0

signal died
signal damage_taken(amount: float, attacker_position: Vector3)
signal killcam_countdown(count: int)
signal killcam_flashback_started
signal respawned
signal stance_changed(stance: Stance)
signal scoped_changed(is_scoped: bool, fov: float)

@export var spawn_point: Node3D
@export var max_health: float = 100.0
@export var current_weapon_name: String = "pistol"
@export var weapon_ammo: int = 5
@export var weapon_mag_size: int = 5

var weapon_reloading: bool = false

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var weapon_pivot: Node3D = $Head/Camera3D/WeaponPivot
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var weapon_manager: WeaponManager = $WeaponManager
@onready var grenade_weapon: GrenadeWeapon = $GrenadeWeapon

var stance: Stance = Stance.STANDING
var movement_state: MovementState = MovementState.NORMAL
var health: float = max_health
var dead: bool = false

var _mouse_delta := Vector2.ZERO
var _pitch := 0.0
var _spawn_position := Vector3.ZERO
var _current_speed := 0.0

# Sprint / tactical
var sprinting := false
var is_tactical_sprinting := false
var _tactical_sprint_timer := 0.0
var _tactical_sprint_on_cooldown := false
var _last_shift_time := 0.0
var _shift_tap_count := 0
var is_tactical_crouching := false

# Ctrl tap/hold
var _control_pressed_at := -1.0
var _control_tap_handled := false
const CONTROL_TAP_THRESHOLD := 0.22

# Slide
var _slide_timer := 0.0
var _slide_direction := Vector3.ZERO
var _slide_cooldown := 0.0
var _slide_carry_timer := 0.0
var _slide_carry_dir := Vector3.ZERO
var _slide_carry_speed := 0.0
var _slide_start_head_y := 0.0

# Dive
var _dive_cooldown := 0.0
var _dive_horizontal := false

# Parkour
var parkour_cooldown := 0.0
var is_climbing := false
var is_hanging := false
var _parkour_type := ParkourType.NONE
var _parkour_start := Vector3.ZERO
var _parkour_end := Vector3.ZERO
var _parkour_elapsed := 0.0
var _parkour_duration := 0.0
var _hang_point := Vector3.ZERO
var _parkour_curve := 0  # 0 linear, 1 out_quad, 2 out_expo, 3 in_out_quad

# Killcam
var _killcam_phase := KillcamPhase.NONE
var _death_timer := KILLCAM_DURATION
var _death_countdown_accum := 0.0
var _death_camera_start_y := 0.0
var _death_camera_anim_elapsed := 0.0
var _flashback_elapsed := 0.0
var _death_message_shown := false
var _auto_respawn_scheduled := false

# Sniper / scope
var aiming := false
var zoom_level := SCOPE_FOV_INITIAL
var holding_breath := false
var breath_timer := 0.0
var _sway_offset := Vector2.ZERO
var _sway_rotation_z := 0.0
var _sway_time := 0.0
var _camera_fov_current := DEFAULT_FOV

# Stance collision
var _capsule: CapsuleShape3D


func _ready() -> void:
	add_to_group("player")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_spawn_position = global_position
	if spawn_point:
		_spawn_position = spawn_point.global_position

	if camera:
		camera.fov = DEFAULT_FOV
		_camera_fov_current = DEFAULT_FOV

	_capsule = collision_shape.shape as CapsuleShape3D
	if _capsule == null:
		_capsule = CapsuleShape3D.new()
		_capsule.radius = CAPSULE_RADIUS
		_capsule.height = STANDING_CAPSULE_H
		collision_shape.shape = _capsule

	_apply_stance_collision()

	if weapon_pivot:
		weapon_pivot.position = WEAPON_PIVOT_BASE

	if weapon_manager:
		weapon_manager.starting_weapon_index = GameState.starting_weapon_index
		weapon_manager.setup(self)
	if grenade_weapon:
		grenade_weapon.setup(self)
		grenade_weapon.attach_view_model(weapon_pivot)


func _unhandled_input(event: InputEvent) -> void:
	if dead:
		if event.is_action_pressed("respawn_immediate"):
			_cancel_death_countdown()
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_delta = event.relative

	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED

	_handle_movement_input(event)
	_handle_sniper_input(event)


func _handle_movement_input(event: InputEvent) -> void:
	if movement_state == MovementState.DEAD:
		return

	# Jump
	if event.is_action_pressed("jump") and is_on_floor() and movement_state != MovementState.SLIDING and movement_state != MovementState.DIVING:
		velocity.y = JUMP_VELOCITY

	# Space while prone/crouched → stand up (player.py)
	if event.is_action_pressed("jump") and is_on_floor():
		if stance == Stance.PRONE:
			stance = Stance.CROUCHED
			_apply_stance_collision()
		elif stance == Stance.CROUCHED:
			stance = Stance.STANDING
			is_tactical_crouching = false
			_apply_stance_collision()

	# Ctrl — dive (sprint) or tap/hold stance
	if event.is_action_pressed("crouch"):
		_control_pressed_at = Time.get_ticks_msec() / 1000.0
		_control_tap_handled = false
		if _try_start_dive():
			return

	if event.is_action_released("crouch"):
		if _control_pressed_at >= 0.0 and not _control_tap_handled:
			var tap := (Time.get_ticks_msec() / 1000.0) - _control_pressed_at
			if tap < CONTROL_TAP_THRESHOLD and not sprinting and movement_state != MovementState.SLIDING and movement_state != MovementState.DIVING:
				_toggle_crouch_tap()
		_control_pressed_at = -1.0
		_control_tap_handled = false

	# Shift — sprint / tactical / hold breath handled separately
	if event.is_action_pressed("sprint"):
		_handle_shift_press()
	if event.is_action_released("sprint"):
		sprinting = false
		if is_tactical_sprinting:
			is_tactical_sprinting = false
		if aiming and _is_sniper_weapon():
			holding_breath = false

	# Slide — key C
	if event.is_action_pressed("slide"):
		_try_start_slide()

	# Parkour — E or Space
	if event.is_action_pressed("interact") or (event.is_action_pressed("jump") and is_on_floor()):
		if event.is_action_pressed("interact") or (event.is_action_pressed("jump") and not _control_tap_handled):
			_try_manual_parkour()

	if is_hanging and event.is_action_pressed("interact"):
		_mantle_from_hang()
	elif is_hanging and (event.is_action_pressed("move_back") or event.is_action_pressed("crouch")):
		_drop_from_hang()


func _handle_sniper_input(event: InputEvent) -> void:
	if not _is_sniper_weapon():
		return

	# Toggle scope on right mouse (Ursina: right mouse up)
	if event.is_action_pressed("aim"):
		if not aiming:
			aiming = true
			zoom_level = SCOPE_FOV_INITIAL
			if camera:
				camera.fov = float(zoom_level)
			scoped_changed.emit(true, float(zoom_level))
		else:
			_exit_scope()

	if event.is_action_pressed("sprint") and aiming:
		if breath_timer < MAX_BREATH_TIME:
			holding_breath = true

	if event.is_action_released("sprint"):
		holding_breath = false

	if aiming:
		if event.is_action_pressed("zoom_in"):
			zoom_level = maxi(SCOPE_FOV_MIN, zoom_level - SCOPE_FOV_STEP)
			if camera:
				camera.fov = float(zoom_level)
			scoped_changed.emit(true, float(zoom_level))
		elif event.is_action_pressed("zoom_out"):
			zoom_level = mini(SCOPE_FOV_MAX, zoom_level + SCOPE_FOV_STEP)
			if camera:
				camera.fov = float(zoom_level)
			scoped_changed.emit(true, float(zoom_level))


func _physics_process(delta: float) -> void:
	if dead:
		_process_killcam(delta)
		return

	_update_cooldowns(delta)
	_update_tactical_sprint(delta)
	_update_control_hold_prone(delta)
	_update_sprint_state()

	match movement_state:
		MovementState.SLIDING:
			_process_slide(delta)
		MovementState.DIVING:
			_process_dive(delta)
		MovementState.PARKOUR:
			_process_parkour_animation(delta)
		_:
			_process_normal_movement(delta)
			_try_auto_vault(delta)

	if not is_climbing and not is_hanging:
		_handle_look()
	_update_sniper_sway(delta)
	_update_camera_fov(delta)

	if weapon_manager:
		weapon_manager.process_fire(delta)
	if grenade_weapon:
		grenade_weapon.process_throw_input(delta)

	_mouse_delta = Vector2.ZERO


func _process_normal_movement(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		if Input.is_action_just_pressed("jump") and stance != Stance.PRONE and movement_state == MovementState.NORMAL:
			velocity.y = JUMP_VELOCITY

	# Slide carry momentum
	if _slide_carry_timer > 0.0:
		position += _slide_carry_dir * _slide_carry_speed * delta
		_slide_carry_timer -= delta

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y))
	if direction.length() > 0.001:
		direction = direction.normalized()
	else:
		direction = Vector3.ZERO

	var target_speed := _get_target_speed() if direction != Vector3.ZERO else 0.0

	if target_speed > _current_speed:
		_current_speed = minf(target_speed, _current_speed + ACCELERATION * delta)
	elif target_speed < _current_speed:
		_current_speed = maxf(target_speed, _current_speed - DECELERATION * delta)
	else:
		_current_speed = target_speed

	if direction != Vector3.ZERO:
		var move_vec := direction * _current_speed
		velocity.x = move_vec.x
		velocity.z = move_vec.z
	else:
		velocity.x = move_toward(velocity.x, 0.0, DECELERATION * delta)
		velocity.z = move_toward(velocity.z, 0.0, DECELERATION * delta)

	move_and_slide()
	_update_head_height(delta)


func _get_target_speed() -> float:
	match stance:
		Stance.CROUCHED:
			if is_tactical_crouching and _is_moving():
				return TACTICAL_CROUCH_SPEED
			return CROUCH_SPEED
		Stance.PRONE:
			return CROUCH_SPEED * 0.5

	if is_tactical_sprinting and _is_moving():
		return TACTICAL_SPRINT_SPEED
	if sprinting and _is_moving():
		return SPRINT_SPEED
	return WALK_SPEED


func _is_moving() -> bool:
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.1


func _handle_shift_press() -> void:
	if aiming and _is_sniper_weapon():
		return

	var now := Time.get_ticks_msec() / 1000.0

	if stance == Stance.CROUCHED:
		is_tactical_crouching = not is_tactical_crouching
	elif stance == Stance.PRONE:
		stance = Stance.CROUCHED
		is_tactical_crouching = true
		_apply_stance_collision()
	else:
		if _shift_tap_count == 0:
			_shift_tap_count = 1
			_last_shift_time = now
			sprinting = true
			is_tactical_sprinting = false
		elif _shift_tap_count == 1 and now - _last_shift_time < DOUBLE_TAP_WINDOW:
			_shift_tap_count = 0
			is_tactical_sprinting = true
			sprinting = false
			_tactical_sprint_timer = 0.0
		else:
			_shift_tap_count = 1
			_last_shift_time = now
			sprinting = true
			is_tactical_sprinting = false


func _update_sprint_state() -> void:
	var moving := _is_moving()
	sprinting = Input.is_action_pressed("sprint") and moving and movement_state != MovementState.SLIDING and movement_state != MovementState.DIVING
	if not Input.is_action_pressed("sprint"):
		if not is_tactical_crouching:
			pass  # sprinting cleared on release in input


func _update_tactical_sprint(delta: float) -> void:
	if is_tactical_sprinting:
		_tactical_sprint_timer += delta
		if _tactical_sprint_timer > TACTICAL_SPRINT_MAX:
			is_tactical_sprinting = false
			_tactical_sprint_on_cooldown = true
			_tactical_sprint_timer = 0.0
	elif _tactical_sprint_on_cooldown:
		_tactical_sprint_timer += delta
		if _tactical_sprint_timer > TACTICAL_SPRINT_COOLDOWN:
			_tactical_sprint_on_cooldown = false
			_tactical_sprint_timer = 0.0


func _update_control_hold_prone(_delta: float) -> void:
	if _control_pressed_at < 0.0:
		return
	if not Input.is_action_pressed("crouch"):
		return
	var held := (Time.get_ticks_msec() / 1000.0) - _control_pressed_at
	if held > CONTROL_TAP_THRESHOLD and stance != Stance.PRONE:
		if stance == Stance.STANDING or stance == Stance.CROUCHED:
			stance = Stance.PRONE
			_control_tap_handled = true
			_apply_stance_collision()


func _toggle_crouch_tap() -> void:
	match stance:
		Stance.STANDING:
			stance = Stance.CROUCHED
		Stance.CROUCHED:
			stance = Stance.STANDING
			is_tactical_crouching = false
		Stance.PRONE:
			stance = Stance.CROUCHED
	_apply_stance_collision()


func _apply_stance_collision() -> void:
	if _capsule == null:
		return

	var cap_h := STANDING_CAPSULE_H
	var head_y := STAND_HEIGHT

	match stance:
		Stance.CROUCHED:
			cap_h = CROUCH_CAPSULE_H
			head_y = CROUCH_HEIGHT
		Stance.PRONE:
			cap_h = PRONE_CAPSULE_H
			head_y = PRONE_HEIGHT

	_capsule.height = cap_h
	collision_shape.position.y = cap_h * 0.5
	if movement_state != MovementState.DEAD:
		head.position.y = head_y
	stance_changed.emit(stance)


func _update_head_height(delta: float) -> void:
	var target_h := STAND_HEIGHT
	match stance:
		Stance.CROUCHED:
			target_h = CROUCH_HEIGHT
		Stance.PRONE:
			target_h = PRONE_HEIGHT
	if movement_state != MovementState.DEAD and movement_state != MovementState.PARKOUR:
		head.position.y = lerpf(head.position.y, target_h, 8.0 * delta)


func _handle_look() -> void:
	if _mouse_delta == Vector2.ZERO:
		return
	var sens := MOUSE_SENSITIVITY * 0.001
	rotate_y(-_mouse_delta.x * sens)
	_pitch = clampf(_pitch - _mouse_delta.y * sens, deg_to_rad(-90.0), deg_to_rad(90.0))
	head.rotation.x = _pitch


# --- Slide ---

func _try_start_slide() -> bool:
	if movement_state != MovementState.NORMAL or _slide_cooldown > 0.0:
		return false
	if not (sprinting or is_tactical_sprinting):
		return false

	var move_dir := _get_move_direction()
	if move_dir.length() < 0.01:
		move_dir = -global_transform.basis.z

	movement_state = MovementState.SLIDING
	_slide_timer = SLIDE_MAX_DURATION
	_slide_direction = move_dir.normalized() * _direction_speed_factor(move_dir)
	_slide_start_head_y = head.position.y
	stance = Stance.CROUCHED
	_apply_stance_collision()
	return true


func _process_slide(delta: float) -> void:
	if _slide_timer <= 0.0:
		_end_slide()
		return

	var speed := SLIDE_BASE_SPEED * (_slide_timer / SLIDE_MAX_DURATION)
	position += _slide_direction * speed * delta
	_slide_timer -= delta

	head.position.y = lerpf(head.position.y, _slide_start_head_y - 0.7, 0.1)

	if Input.is_action_pressed("aim") or Input.is_action_pressed("jump"):
		_end_slide()


func _end_slide() -> void:
	_slide_carry_dir = _slide_direction
	_slide_carry_speed = SLIDE_BASE_SPEED * SLIDE_CARRY_SPEED_RATIO
	_slide_carry_timer = SLIDE_CARRY_DURATION
	movement_state = MovementState.NORMAL
	stance = Stance.CROUCHED
	_apply_stance_collision()
	_slide_cooldown = SLIDE_COOLDOWN
	_slide_timer = 0.0
	head.position.y = _slide_start_head_y


# --- Dive ---

func _try_start_dive() -> bool:
	if movement_state != MovementState.NORMAL or _dive_cooldown > 0.0:
		return false
	if not (sprinting or is_tactical_sprinting):
		return false

	var move_dir := _get_move_direction()
	if move_dir.length() < 0.01:
		move_dir = -global_transform.basis.z

	movement_state = MovementState.DIVING
	stance = Stance.PRONE
	_apply_stance_collision()

	velocity.y = DIVE_VERTICAL_IMPULSE
	var horiz := move_dir.normalized() * _direction_speed_factor(move_dir) * DIVE_HORIZONTAL_SPEED
	velocity.x = horiz.x
	velocity.z = horiz.z
	_dive_horizontal = true
	return true


func _process_dive(delta: float) -> void:
	if _dive_horizontal:
		velocity.x = velocity.x  # maintain horizontal from start
		velocity.z = velocity.z
	velocity.y -= GRAVITY * DIVE_GRAVITY_MULT * delta
	move_and_slide()

	if is_on_floor():
		movement_state = MovementState.NORMAL
		stance = Stance.PRONE
		_apply_stance_collision()
		_dive_horizontal = false
		_dive_cooldown = DIVE_COOLDOWN
		velocity = Vector3.ZERO


func _get_move_direction() -> Vector3:
	var dir := Vector3.ZERO
	if Input.is_action_pressed("move_forward"):
		dir -= global_transform.basis.z
	if Input.is_action_pressed("move_back"):
		dir += global_transform.basis.z
	if Input.is_action_pressed("move_left"):
		dir -= global_transform.basis.x
	if Input.is_action_pressed("move_right"):
		dir += global_transform.basis.x
	dir.y = 0.0
	return dir


func _direction_speed_factor(dir: Vector3) -> float:
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var d := dir.normalized().dot(forward)
	if d > 0.7:
		return 1.0
	elif d < -0.7:
		return 0.6
	return 0.8


# --- Parkour (player.py: wall scale.y thresholds) ---

func _try_manual_parkour() -> void:
	if is_climbing or is_hanging or parkour_cooldown > 0.0:
		return

	var detect := PARKOUR_DETECT_WALK
	if is_tactical_sprinting:
		detect = PARKOUR_DETECT_TACTICAL
	elif sprinting:
		detect = PARKOUR_DETECT_SPRINT

	var hit := _parkour_ray(detect)
	if hit.is_empty():
		return

	var wall_h := _wall_height_from_hit(hit)
	_start_parkour_for_height(wall_h, hit, false)


func _try_auto_vault(_delta: float) -> void:
	if not (sprinting or is_tactical_sprinting):
		return
	if is_climbing or is_hanging or parkour_cooldown > 0.0 or movement_state == MovementState.PARKOUR:
		return

	var detect := AUTO_VAULT_DETECT_SPRINT if sprinting else AUTO_VAULT_DETECT_TACTICAL
	var hit := _parkour_ray(detect)
	if hit.is_empty():
		return

	var wall_h := _wall_height_from_hit(hit)
	if wall_h <= AUTO_VAULT_MIN_H or wall_h >= AUTO_VAULT_MAX_H:
		return

	var speed_mult := 2.5 if is_tactical_sprinting else 1.6
	var duration := 0.22 if is_tactical_sprinting else 0.3
	var boost := 6.5 if is_tactical_sprinting else 5.0
	var curve := 2 if is_tactical_sprinting else 1

	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var target: Vector3 = hit.position + Vector3(0.0, wall_h * 0.5 + 0.2, 0.0) + forward * (1.0 * speed_mult)

	velocity.y = boost
	_begin_parkour_tween(target, duration, ParkourType.AUTO_VAULT, curve)
	parkour_cooldown = 0.4


func _start_parkour_for_height(wall_h: float, hit: Dictionary, _auto: bool) -> void:
	var speed_mult := 1.0
	var duration_mult := 1.0
	var vertical_boost := 3.0
	var curve := 0

	if is_tactical_sprinting:
		speed_mult = 2.2
		duration_mult = 0.4
		vertical_boost = 6.0
		curve = 2
	elif sprinting:
		speed_mult = 1.4
		duration_mult = 0.7
		vertical_boost = 4.5
		curve = 1

	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()

	if wall_h < WALL_VAULT_MAX:
		var target: Vector3 = hit.position + Vector3(0.0, wall_h * 0.5 + 0.2, 0.0) + forward * (1.0 * speed_mult)
		velocity.y = vertical_boost
		_begin_parkour_tween(target, 0.4 * duration_mult, ParkourType.VAULT, curve)
		parkour_cooldown = 0.5 * duration_mult
	elif wall_h < WALL_CLIMB_MAX:
		var target: Vector3 = hit.position + Vector3(0.0, wall_h * 0.5 + 0.7, 0.0) + forward * (0.6 * speed_mult)
		var vy := vertical_boost * (0.8 if is_tactical_sprinting else 1.0)
		velocity.y = vy
		var climb_curve := 3 if is_tactical_sprinting else curve
		_begin_parkour_tween(target, 0.6 * duration_mult, ParkourType.CLIMB, climb_curve)
		parkour_cooldown = 0.8 * duration_mult
	else:
		var hang_pt: Vector3 = hit.position + Vector3(0.0, wall_h * 0.5 + 0.2, 0.0) + forward * (0.3 * speed_mult)
		var vy := vertical_boost * (1.25 if is_tactical_sprinting else 1.3)
		velocity.y = vy
		_hang_point = hang_pt
		is_hanging = true
		_begin_parkour_tween(hang_pt, 0.5 * duration_mult, ParkourType.HANG, 1 if is_tactical_sprinting else 3)
		parkour_cooldown = 0.6 * duration_mult


func _begin_parkour_tween(target: Vector3, duration: float, ptype: ParkourType, curve_id: int) -> void:
	movement_state = MovementState.PARKOUR
	is_climbing = ptype != ParkourType.HANG
	_parkour_type = ptype
	_parkour_start = global_position
	_parkour_end = target
	_parkour_elapsed = 0.0
	_parkour_duration = maxf(duration, 0.05)
	_parkour_curve = curve_id
	velocity = Vector3.ZERO


func _process_parkour_animation(delta: float) -> void:
	_parkour_elapsed += delta
	var t := clampf(_parkour_elapsed / _parkour_duration, 0.0, 1.0)
	var eased := _ease_curve(t, _parkour_curve)
	global_position = _parkour_start.lerp(_parkour_end, eased)

	if t >= 1.0:
		_finish_parkour()


func _finish_parkour() -> void:
	if _parkour_type == ParkourType.HANG:
		is_hanging = true
		is_climbing = false
	else:
		is_climbing = false
		is_hanging = false
		_hang_point = Vector3.ZERO
	movement_state = MovementState.NORMAL
	_parkour_type = ParkourType.NONE


func _mantle_from_hang() -> void:
	if not is_hanging:
		return
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var up_point := _hang_point + Vector3(0.0, 1.0, 0.0) + forward * 0.5
	is_hanging = false
	_begin_parkour_tween(up_point, 0.5, ParkourType.CLIMB, 0)


func _drop_from_hang() -> void:
	if not is_hanging:
		return
	var down_point := _hang_point - Vector3(0.0, 0.5, 0.0)
	is_hanging = false
	_begin_parkour_tween(down_point, 0.3, ParkourType.HANG, 0)


func _parkour_ray(distance: float) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var origin := global_position + Vector3(0.0, 0.5, 0.0)
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var query := PhysicsRayQueryParameters3D.create(origin, origin + forward * distance)
	query.exclude = [get_rid()]
	return space.intersect_ray(query)


func _wall_height_from_hit(hit: Dictionary) -> float:
	var collider = hit.get("collider")
	if collider is Node3D:
		# Approximate Ursina entity.scale.y via collision AABB
		if collider is CollisionObject3D:
			var aabb := _aabb_from_collision(collider as CollisionObject3D)
			if aabb.size.y > 0.01:
				return aabb.size.y
	return 2.0  # fallback if no collider bounds


func _aabb_from_collision(obj: CollisionObject3D) -> AABB:
	var combined := AABB()
	var first := true
	for child in obj.get_children():
		if child is CollisionShape3D and child.shape:
			var mesh: Mesh = child.shape.get_debug_mesh()
			var local_aabb: AABB = mesh.get_aabb() if mesh else AABB()
			var xf_aabb: AABB = local_aabb * child.transform
			if first:
				combined = xf_aabb
				first = false
			else:
				combined = combined.merge(xf_aabb)
	return combined if not first else AABB(Vector3.ZERO, Vector3(2.0, 2.0, 0.5))


func _ease_curve(t: float, curve_id: int) -> float:
	match curve_id:
		1:  # out_quad
			return 1.0 - (1.0 - t) * (1.0 - t)
		2:  # out_expo approx
			return 1.0 if t >= 1.0 else 1.0 - pow(2.0, -10.0 * t)
		3:  # in_out_quad
			if t < 0.5:
				return 2.0 * t * t
			return 1.0 - pow(-2.0 * t + 2.0, 2.0) / 2.0
	return t


# --- Killcam (player.py show_dead_message — NOT killer follow-cam) ---

func take_damage(amount: float, attacker_position: Vector3 = Vector3.ZERO) -> void:
	if dead:
		return

	health -= amount
	damage_taken.emit(amount, attacker_position)
	if health <= 0.0:
		health = 0.0
		_show_dead_message()
		return


func _show_dead_message() -> void:
	if _death_message_shown:
		return

	dead = true
	movement_state = MovementState.DEAD
	_killcam_phase = KillcamPhase.COUNTDOWN
	_death_timer = KILLCAM_DURATION
	_death_countdown_accum = 0.0
	_death_message_shown = true
	velocity = Vector3.ZERO

	_death_camera_start_y = head.position.y
	_death_camera_anim_elapsed = 0.0

	killcam_countdown.emit(int(ceil(_death_timer)))
	died.emit()


func _process_killcam(delta: float) -> void:
	# Camera rises +2 over 4 seconds (player.py _start_death_camera_animation)
	_death_camera_anim_elapsed += delta
	var cam_t := clampf(_death_camera_anim_elapsed / KILLCAM_DURATION, 0.0, 1.0)
	var eased_cam := 1.0 - pow(1.0 - cam_t, 2.0)  # out_expo approx
	head.position.y = lerpf(_death_camera_start_y, _death_camera_start_y + KILLCAM_CAMERA_RISE, eased_cam)

	if _killcam_phase == KillcamPhase.COUNTDOWN:
		_death_countdown_accum += delta
		if _death_countdown_accum >= 1.0:
			_death_countdown_accum = 0.0
			_death_timer -= 1.0
			var count := int(ceil(_death_timer))
			if count > 0:
				killcam_countdown.emit(count)
			else:
				_trigger_flashback_and_respawn()

	elif _killcam_phase == KillcamPhase.FLASHBACK:
		_flashback_elapsed += delta
		if _auto_respawn_scheduled and _flashback_elapsed >= FLASHBACK_RESPAWN_DELAY:
			_auto_respawn()
			_auto_respawn_scheduled = false


func _trigger_flashback_and_respawn() -> void:
	_killcam_phase = KillcamPhase.FLASHBACK
	_flashback_elapsed = 0.0
	_auto_respawn_scheduled = true
	killcam_flashback_started.emit()


func _auto_respawn() -> void:
	if not dead:
		return
	respawn(_spawn_position if spawn_point == null else spawn_point.global_position)


func _cancel_death_countdown() -> void:
	if not dead:
		return
	respawn(_spawn_position if spawn_point == null else spawn_point.global_position)


func respawn(spawn_position: Vector3) -> void:
	_hide_death_screen()

	dead = false
	health = max_health
	movement_state = MovementState.NORMAL
	global_position = spawn_position
	velocity = Vector3.ZERO
	_current_speed = 0.0
	_pitch = 0.0
	head.rotation.x = 0.0
	head.position.y = STAND_HEIGHT

	stance = Stance.STANDING
	sprinting = false
	is_tactical_sprinting = false
	is_tactical_crouching = false
	is_climbing = false
	is_hanging = false
	_killcam_phase = KillcamPhase.NONE
	_death_message_shown = false
	_auto_respawn_scheduled = false

	_exit_scope()
	_apply_stance_collision()

	if camera:
		camera.fov = DEFAULT_FOV
		_camera_fov_current = DEFAULT_FOV

	respawned.emit()

	if weapon_manager:
		weapon_manager.on_respawn()


func _hide_death_screen() -> void:
	_killcam_phase = KillcamPhase.NONE
	_death_timer = KILLCAM_DURATION


# --- Sniper sway (player.py lines 1521-1602) ---

func _is_sniper_weapon() -> bool:
	if weapon_manager and weapon_manager.get_current_weapon():
		return weapon_manager.get_current_weapon().requires_aim
	return current_weapon_name.to_lower() in SNIPER_WEAPONS


func _exit_scope() -> void:
	aiming = false
	holding_breath = false
	breath_timer = 0.0
	_sway_offset = Vector2.ZERO
	if camera:
		camera.fov = DEFAULT_FOV
		_camera_fov_current = DEFAULT_FOV
	scoped_changed.emit(false, DEFAULT_FOV)


func _update_sniper_sway(delta: float) -> void:
	if not aiming or not _is_sniper_weapon() or weapon_pivot == null or camera == null:
		_reset_sway()
		return

	if holding_breath:
		breath_timer += delta
		if breath_timer >= MAX_BREATH_TIME:
			holding_breath = false
	else:
		breath_timer = maxf(0.0, breath_timer - delta * 0.5)

	_sway_time += delta
	var st := Time.get_ticks_msec() / 1000.0 * SWAY_SPEED

	if not holding_breath:
		var sway_x := sin(st * 1.2) * 0.012 + sin(st * 3.5) * 0.008 + sin(st * 7.2) * 0.004
		var sway_y := cos(st * 1.5) * 0.010 + cos(st * 4.2) * 0.007 + cos(st * 8.5) * 0.003
		_sway_rotation_z = sin(st * 0.8) * 1.8 + sin(st * 2.5) * 1.2 + sin(st * 6.0) * 0.6
		_sway_offset = Vector2(sway_x, sway_y)
	else:
		var hst := st * 0.15
		_sway_offset = Vector2(
			sin(hst * 1.2) * 0.002 + sin(hst * 5.0) * 0.001,
			cos(hst * 1.5) * 0.0015 + cos(hst * 6.0) * 0.0008
		)
		_sway_rotation_z = sin(hst * 0.8) * 0.25 + sin(hst * 3.0) * 0.15

	camera.position.x = _sway_offset.x
	camera.position.y = _sway_offset.y
	weapon_pivot.rotation.z = deg_to_rad(_sway_rotation_z)
	weapon_pivot.position.x = WEAPON_PIVOT_BASE.x + _sway_offset.x * 1.5
	weapon_pivot.position.y = WEAPON_PIVOT_BASE.y + _sway_offset.y * 1.5
	weapon_pivot.position.z = WEAPON_PIVOT_BASE.z


func _reset_sway() -> void:
	_sway_offset = Vector2.ZERO
	_sway_rotation_z = 0.0
	if camera:
		camera.position.x = 0.0
		camera.position.y = 0.0
	if weapon_pivot:
		weapon_pivot.rotation.z = 0.0
		weapon_pivot.position = WEAPON_PIVOT_BASE


func _update_camera_fov(delta: float) -> void:
	if camera == null:
		return

	# Sniper manages its own FOV while scoped (camera_system skips snipers)
	if aiming and _is_sniper_weapon():
		return

	var target := DEFAULT_FOV
	if Input.is_action_pressed("aim") and not _is_sniper_weapon():
		target = FOV_ADS
	elif is_tactical_sprinting and _is_moving():
		target = FOV_TACTICAL_SPRINT
	elif sprinting and _is_moving():
		target = FOV_SPRINT
	elif Input.is_action_pressed("crouch"):
		target = FOV_CROUCH
	elif _is_moving():
		target = FOV_WALK

	_camera_fov_current = lerpf(_camera_fov_current, target, FOV_LERP_SPEED * delta)
	camera.fov = _camera_fov_current


func _update_cooldowns(delta: float) -> void:
	if _slide_cooldown > 0.0:
		_slide_cooldown -= delta
	if _dive_cooldown > 0.0:
		_dive_cooldown -= delta
	if parkour_cooldown > 0.0:
		parkour_cooldown -= delta


func get_stance() -> Stance:
	return stance


func get_breath_stamina() -> float:
	return (1.0 - breath_timer / MAX_BREATH_TIME) * 100.0


func is_holding_breath() -> bool:
	return holding_breath


func get_scope_fov() -> float:
	return float(zoom_level) if aiming else DEFAULT_FOV
