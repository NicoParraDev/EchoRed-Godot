class_name ImpactFX
extends Object

const IMPACT_SCENE := preload("res://scenes/fx/BulletImpact.tscn")


static func spawn(world: Node, point: Vector3, normal: Vector3 = Vector3.UP) -> void:
	if world == null:
		return
	var fx := IMPACT_SCENE.instantiate() as GPUParticles3D
	if fx == null:
		return
	world.add_child(fx)
	fx.global_position = point
	if normal.length_squared() > 0.001:
		fx.look_at(point + normal.normalized(), Vector3.UP)
	fx.emitting = true
	fx.one_shot = true
	var timer := fx.get_tree().create_timer(fx.lifetime + 0.15)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(fx):
			fx.queue_free()
	)
