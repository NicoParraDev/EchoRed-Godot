extends WeaponBase
class_name Pistol

@export var classic: bool = true


func _ready() -> void:
	_apply_variant()
	super._ready()


func _apply_variant() -> void:
	if classic:
		weapon_name = "Glock 17"
		model_path = "res://assets/models/weapons/glock17.glb"
		damage = 22.0
		mag_size = 17
		reload_time = 1.3
		bullet_speed = 22.0
		recoil = 2.2
	else:
		weapon_name = "Colt 1911"
		model_path = "res://assets/models/weapons/colt1911.glb"
		damage = 22.0
		mag_size = 8
		reload_time = 1.3
		bullet_speed = 22.0
		recoil = 2.2
	shoot_cooldown = 0.25
	automatic = false


func play_reload_animation() -> void:
	if weapon_owner and weapon_owner.head:
		var tween := create_tween()
		var y := weapon_owner.head.position.y
		tween.tween_property(weapon_owner.head, "position:y", y - 0.3, 0.12)
		tween.tween_property(weapon_owner.head, "position:y", y, 0.12)
