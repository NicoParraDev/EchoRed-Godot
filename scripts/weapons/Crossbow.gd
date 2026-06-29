extends WeaponBase
class_name Crossbow

@export var classic: bool = true

var _arrow_ready: bool = true
var _arrow_timer: float = 0.0
const ARROW_RELOAD_TIME := 1.8


func _ready() -> void:
	_apply_variant()
	super._ready()


func _apply_variant() -> void:
	weapon_name = "Ballesta" if classic else "Crossbow"
	model_path = "res://assets/models/weapons/ballesta.glb"
	damage = 55.0
	mag_size = 3
	reload_time = 2.5
	bullet_speed = 35.0
	recoil = 5.0
	shoot_cooldown = 0.05
	automatic = false
	requires_aim = false


func _process(delta: float) -> void:
	if not _arrow_ready:
		_arrow_timer -= delta
		if _arrow_timer <= 0.0:
			_arrow_ready = true


func can_shoot() -> bool:
	return _arrow_ready and super.can_shoot()


func shoot() -> bool:
	if not can_shoot():
		return false
	var fired_shot := super.shoot()
	if fired_shot:
		_arrow_ready = false
		_arrow_timer = ARROW_RELOAD_TIME
	return fired_shot
