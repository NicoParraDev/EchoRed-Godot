extends WeaponBase
class_name SniperRifle

@export var classic: bool = true

var _bolt_ready: bool = true
var _bolt_timer: float = 0.0
const BOLT_ACTION_TIME := 1.2


func _ready() -> void:
	_apply_variant()
	super._ready()


func _apply_variant() -> void:
	if classic:
		weapon_name = "Mosin-Nagant"
		model_path = "res://assets/models/weapons/mosin.glb"
	else:
		weapon_name = "Barrett M82"
		model_path = "res://assets/models/weapons/barrett_m82.glb"
	damage = 55.0
	mag_size = 5
	reload_time = 3.5
	bullet_speed = 60.0
	recoil = 12.0
	shoot_cooldown = 0.05
	automatic = false
	requires_aim = true


func _process(delta: float) -> void:
	if not _bolt_ready:
		_bolt_timer -= delta
		if _bolt_timer <= 0.0:
			_bolt_ready = true


func can_shoot() -> bool:
	return _bolt_ready and super.can_shoot()


func shoot() -> bool:
	if not can_shoot():
		return false
	var fired_shot := super.shoot()
	if fired_shot:
		_bolt_ready = false
		_bolt_timer = BOLT_ACTION_TIME
	return fired_shot
