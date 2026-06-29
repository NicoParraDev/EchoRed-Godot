extends WeaponBase
class_name LMG

@export var classic: bool = true


func _ready() -> void:
	_apply_variant()
	super._ready()


func _apply_variant() -> void:
	if classic:
		weapon_name = "M60"
		model_path = "res://assets/models/weapons/m60.glb"
	else:
		weapon_name = "PKM"
		model_path = "res://assets/models/weapons/pkm.glb"
	damage = 35.0
	mag_size = 100
	reload_time = 4.5
	bullet_speed = 32.0
	recoil = 6.0
	shoot_cooldown = 0.09
	automatic = true
