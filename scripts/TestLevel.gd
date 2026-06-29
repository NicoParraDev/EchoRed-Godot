extends Node3D

## Genera NavMesh, coberturas y enemigos (como main.py legacy).

const ENEMY_SCENE := preload("res://scenes/Enemy.tscn")

const COVER_POSITIONS: Array[Vector3] = [
	Vector3(4.0, 0.5, 4.0),
	Vector3(7.0, 0.5, 7.0),
	Vector3(2.0, 0.5, 8.0),
	Vector3(-4.0, 0.5, 4.0),
	Vector3(-7.0, 0.5, -7.0),
	Vector3(0.0, 0.5, -8.0),
]

const ENEMY_POSITIONS: Array[Vector3] = [
	Vector3(5.0, 0.0, 5.0),
	Vector3(-5.0, 0.0, 5.0),
	Vector3(0.0, 0.0, -5.0),
	Vector3(8.0, 0.0, 0.0),
	Vector3(-8.0, 0.0, 0.0),
]


func _ready() -> void:
	add_to_group("navigation")
	call_deferred("_setup_level")


func _setup_level() -> void:
	_setup_navmesh()
	_spawn_cover_boxes()
	_spawn_enemies()


func _setup_navmesh() -> void:
	var region := get_node_or_null("NavigationRegion3D") as NavigationRegion3D
	if region == null:
		return

	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = 0.4
	nav_mesh.agent_height = 1.6
	nav_mesh.cell_size = 0.35
	nav_mesh.cell_height = 0.2

	var half := 23.0
	nav_mesh.vertices = PackedVector3Array([
		Vector3(-half, 0.05, -half),
		Vector3(half, 0.05, -half),
		Vector3(half, 0.05, half),
		Vector3(-half, 0.05, half),
	])
	nav_mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))

	region.navigation_mesh = nav_mesh


func _spawn_cover_boxes() -> void:
	var covers_root := get_node_or_null("CoverPoints")
	if covers_root == null:
		covers_root = Node3D.new()
		covers_root.name = "CoverPoints"
		add_child(covers_root)

	for pos in COVER_POSITIONS:
		var cover := StaticBody3D.new()
		cover.name = "Cover_%d_%d" % [int(pos.x), int(pos.z)]
		cover.collision_layer = 2
		cover.collision_mask = 0
		cover.add_to_group("cover")
		covers_root.add_child(cover)
		cover.position = pos

		var mesh_inst := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(2.0, 1.0, 0.7)
		mesh_inst.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.45, 0.32, 0.22)
		mesh_inst.material_override = mat
		cover.add_child(mesh_inst)

		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.0, 1.0, 0.7)
		shape.shape = box
		cover.add_child(shape)


func _spawn_enemies() -> void:
	var enemies_root := get_node_or_null("Enemies")
	if enemies_root == null:
		enemies_root = Node3D.new()
		enemies_root.name = "Enemies"
		add_child(enemies_root)

	var legacy_enemy := get_node_or_null("Enemy")
	if legacy_enemy:
		legacy_enemy.queue_free()

	for pos in ENEMY_POSITIONS:
		var enemy := ENEMY_SCENE.instantiate()
		if enemy is EnemyAI:
			enemy.faction_id = "EWN"
		enemies_root.add_child(enemy)
		enemy.global_position = pos
