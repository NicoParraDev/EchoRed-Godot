extends Node3D
class_name EnemyPlaceholder

## Placeholder basado en enemies/enemy.py — humanoide simple que dispara al jugador.

@export var health: float = 100.0
@export var shoot_range: float = 12.0
@export var shoot_cooldown: float = 2.5
@export var damage_torso: float = 12.0
@export var damage_head: float = 20.0

var alive: bool = true

var _player: Player
var _cooldown: float = 0.0
var _reaction_timer: float = 0.0
var _ready_to_shoot: bool = false


func _ready() -> void:
	add_to_group("enemies")
	_find_player()


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if _player == null:
		_find_player()
		return
	if _player.dead:
		return

	_look_at_player()
	_try_shoot(delta)


func _find_player() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		_player = players[0] as Player


func _look_at_player() -> void:
	if _player == null:
		return
	var target := _player.global_position
	target.y = global_position.y
	look_at(target, Vector3.UP)


func _try_shoot(delta: float) -> void:
	var dist := global_position.distance_to(_player.global_position)
	if dist > shoot_range:
		_ready_to_shoot = false
		_reaction_timer = 0.0
		return

	if _cooldown > 0.0:
		_cooldown -= delta
		return

	if not _ready_to_shoot:
		_reaction_timer += delta
		if _reaction_timer >= 0.8:
			_ready_to_shoot = true
		return

	_shoot_at_player()
	_ready_to_shoot = false
	_reaction_timer = 0.0
	_cooldown = shoot_cooldown


func _shoot_at_player() -> void:
	if _player == null:
		return
	_player.take_damage(damage_torso, global_position)


func take_damage(amount: float, _attacker_position: Vector3 = Vector3.ZERO) -> void:
	if not alive:
		return
	health -= amount
	if health <= 0.0:
		_die()


func _die() -> void:
	alive = false
	visible = false
	set_physics_process(false)
