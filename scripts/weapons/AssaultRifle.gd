extends WeaponBase
class_name AssaultRifle

@export var classic: bool = true


func _ready() -> void:
	_apply_variant()
	super._ready()


func _apply_variant() -> void:
	if classic:
		weapon_name = "AK-47"
		model_path = "res://assets/models/weapons/ak47.glb"
		damage = 30.0
		mag_size = 30
	else:
		weapon_name = "M4A1"
		model_path = "res://assets/models/weapons/m4a1.glb"
		damage = 30.0
		mag_size = 30
	reload_time = 3.0
	bullet_speed = 35.0
	recoil = 4.0
	shoot_cooldown = 0.1
	automatic = true
