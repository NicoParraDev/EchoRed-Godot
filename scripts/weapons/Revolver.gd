extends WeaponBase
class_name Revolver

@export var classic: bool = true


func _ready() -> void:
	_apply_variant()
	super._ready()


func _apply_variant() -> void:
	if classic:
		weapon_name = "Colt Python"
		model_path = "res://assets/models/weapons/colt_python.glb"
	else:
		weapon_name = "S&W 500"
		model_path = "res://assets/models/weapons/sw500.glb"
	damage = 45.0
	mag_size = 6
	reload_time = 2.1
	bullet_speed = 25.0
	recoil = 5.0
	shoot_cooldown = 0.45
	automatic = false
