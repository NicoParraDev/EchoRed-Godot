extends WeaponBase
class_name SMG

@export var classic: bool = true


func _ready() -> void:
	_apply_variant()
	super._ready()


func _apply_variant() -> void:
	if classic:
		weapon_name = "Uzi"
		model_path = "res://assets/models/weapons/uzi.glb"
	else:
		weapon_name = "MP5"
		model_path = "res://assets/models/weapons/mp5.glb"
	damage = 18.0
	mag_size = 32
	reload_time = 1.8
	bullet_speed = 28.0
	recoil = 2.5
	shoot_cooldown = 0.08
	automatic = true
