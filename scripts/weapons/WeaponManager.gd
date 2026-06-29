extends Node
class_name WeaponManager

## Gestiona el arsenal del jugador y el input de disparo/recarga.
## No hereda WeaponBase — evita conflictos con propiedades de Node y de armas.

@export var starting_weapon_index: int = 3  # Sniper por defecto en TestLevel

var weapon_owner: Player
var _weapons: Array[WeaponBase] = []
var _current_index: int = 0


func setup(player: Player) -> void:
	weapon_owner = player
	_weapons.clear()
	for child in get_children():
		if child is WeaponBase:
			var weapon := child as WeaponBase
			weapon.setup(player)
			weapon.attach_view_model(player.weapon_pivot)
			_weapons.append(weapon)

	var placeholder := player.weapon_pivot.get_node_or_null("WeaponMesh")
	if placeholder:
		placeholder.visible = false

	if _weapons.is_empty():
		push_warning("WeaponManager: no weapons found as children.")
		return
	_current_index = clampi(starting_weapon_index, 0, _weapons.size() - 1)
	_activate_weapon(_current_index)


func get_current_weapon() -> WeaponBase:
	if _weapons.is_empty():
		return null
	return _weapons[_current_index]


func process_fire(_delta: float) -> void:
	var weapon := get_current_weapon()
	if weapon == null or weapon_owner == null or weapon_owner.dead:
		return

	if Input.is_action_just_pressed("reload"):
		weapon.reload()

	if weapon.automatic:
		if Input.is_action_pressed("fire"):
			weapon.try_shoot()
	else:
		if Input.is_action_just_pressed("fire"):
			weapon.try_shoot()

	_handle_weapon_switch_input()


func _handle_weapon_switch_input() -> void:
	var switches := {
		"weapon_1": 0,
		"weapon_2": 1,
		"weapon_3": 2,
		"weapon_4": 3,
		"weapon_5": 4,
		"weapon_6": 5,
		"weapon_7": 6,
		"weapon_8": 7,
		"weapon_9": 8,
	}
	for action in switches:
		if Input.is_action_just_pressed(action):
			var idx: int = switches[action]
			if idx < _weapons.size():
				_activate_weapon(idx)


func switch_to_index(index: int) -> void:
	if index >= 0 and index < _weapons.size():
		_activate_weapon(index)


func _activate_weapon(index: int) -> void:
	_current_index = index
	for i in _weapons.size():
		_weapons[i].set_view_visible(i == index)
	if weapon_owner and weapon_owner.grenade_weapon:
		weapon_owner.grenade_weapon.set_view_visible(false)
	var weapon := _weapons[index]
	weapon._sync_player_ammo()
	if weapon_owner.aiming and not weapon.requires_aim:
		weapon_owner.aiming = false
		if weapon_owner.camera:
			weapon_owner.camera.fov = Player.DEFAULT_FOV


func on_respawn() -> void:
	for weapon in _weapons:
		weapon.ammo = weapon.mag_size
		weapon.reloading = false
		weapon._sync_player_ammo()
		weapon._sync_player_reload(false)
