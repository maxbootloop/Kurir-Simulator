extends Node

@export var player: Node3D
@export var camera: Camera3D

var _faded_meshes: Dictionary = {}


func _ready() -> void:
	if not player:
		player = get_tree().get_first_node_in_group("player") as Node3D
		if not player and get_parent():
			player = get_parent().get_node_or_null("Player")
	if not camera:
		camera = get_viewport().get_camera_3d()


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(player):
		return
	if not is_instance_valid(camera):
		camera = get_viewport().get_camera_3d()
		if not is_instance_valid(camera):
			return

	# Kembalikan bangunan yang sebelumnya transparan ke kondisi solid normal
	for mesh in _faded_meshes.keys():
		if is_instance_valid(mesh):
			mesh.transparency = 0.0
			mesh.material_override = null
	_faded_meshes.clear()

	# Cek 3 titik di tubuh kurir (kiri, tengah, kanan) agar tepi badan pun terdeteksi
	var space_state := player.get_world_3d().direct_space_state
	var check_offsets: Array[Vector3] = [
		Vector3(0.0, 1.0, 0.0),
		Vector3(-0.6, 1.0, 0.0),
		Vector3(0.6, 1.0, 0.0)
	]

	for off in check_offsets:
		var query := PhysicsRayQueryParameters3D.create(
			camera.global_position,
			player.global_position + off
		)
		query.exclude = [player]

		var result := space_state.intersect_ray(query)
		if result and result.collider is StaticBody3D:
			var body: StaticBody3D = result.collider
			if body.name == "Ground":
				continue
			_make_building_transparent(body)


func _make_building_transparent(body: StaticBody3D) -> void:
	for child in body.get_children():
		if child is MeshInstance3D and not _faded_meshes.has(child):
			child.transparency = 0.65

			# Buat duplikat material alpha agar tetap transparan di OpenGL ES / Mobile
			var base_mat: Material = child.get_active_material(0)
			if base_mat is StandardMaterial3D:
				var alpha_mat := base_mat.duplicate() as StandardMaterial3D
				alpha_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				alpha_mat.albedo_color.a = 0.35
				child.material_override = alpha_mat

			_faded_meshes[child] = true
