extends CharacterBody3D

@export_group("Movement")
@export var acceleration: float = 14.0
@export var friction: float = 16.0
@export var gravity: float = 20.0

@export_group("Textures Prototipe")
@export var tex_jalan_kaki: Texture2D
@export var tex_sepeda: Texture2D

var mobile_input_vector: Vector2 = Vector2.ZERO
var is_movement_locked: bool = false
var has_package: bool = false

@onready var virtual_joystick: Control = get_node_or_null("../HUD/SafeArea/VirtualJoystick")
@onready var sprite: Sprite3D = $Sprite3D
@onready var cargo_sprite: Sprite3D = $Sprite3D/CargoSprite
@onready var arrow_pivot: Node3D = $ArrowPivot
var current_compass_target: Node3D = null

var _facing_left: bool = false
var _distance_traveled: float = 0.0
var _cargo_tween: Tween
var current_zone: String = GameManager.current_zone_id
var _active_event_prop: Node3D = null

# --- Tahap 3: Visual Cuaca, Pencahayaan Waktu & Jas Hujan ---
var _rain_particles: GPUParticles3D
var _rain_light: DirectionalLight3D
var _raincoat_badge: MeshInstance3D


func _ready() -> void:
	GameManager.vehicle_changed.connect(_on_vehicle_changed)
	GameManager.weather_changed.connect(_on_weather_changed)
	GameManager.time_changed.connect(_on_time_changed)
	GameManager.raincoat_changed.connect(_on_raincoat_changed)
	EventManager.event_triggered.connect(_on_event_triggered)
	EventManager.event_resolved.connect(_on_event_resolved)
	GameManager.delivery_updated.connect(_on_delivery_updated)
	GameManager.cargo_picked_up.connect(_on_cargo_picked_up)
	GameManager.delivery_completed.connect(_on_delivery_completed)
	current_compass_target = GameManager.active_target_node

	if cargo_sprite:
		if cargo_sprite.get_parent() != self:
			cargo_sprite.reparent(self, false)
		cargo_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		cargo_sprite.pixel_size = 0.011
		cargo_sprite.visible = false

	_setup_weather_visuals()
	_setup_raincoat_visual()
	_update_vehicle_visual(GameManager.current_vehicle_id)
	_on_weather_changed(GameManager.weather, GameManager.get_payout_multiplier())
	_on_time_changed(GameManager.time_of_day, GameManager.hour_float)
	_on_raincoat_changed(GameManager.has_raincoat, GameManager.is_wearing_raincoat)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			GameManager.equip_vehicle("jalan_kaki")
		elif event.keycode == KEY_2:
			if not GameManager.is_vehicle_unlocked("sepeda"):
				GameManager.unlocked_vehicles.append("sepeda")
			GameManager.equip_vehicle("sepeda")
		elif event.keycode == KEY_R:
			if GameManager.has_raincoat:
				GameManager.toggle_raincoat()
		elif event.keycode == KEY_SPACE:
			play_pickup_animation("Minuman" if not has_package else "Makanan")


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if _rain_particles and _rain_particles.emitting:
		_rain_particles.global_position = global_position + Vector3(0.0, 7.5, 0.0)

	if is_movement_locked:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var input_dir := _get_combined_input()
	var move_dir := Vector3(input_dir.x, 0.0, input_dir.y)
	var current_speed: float = GameManager.get_current_speed()
	var is_moving: bool = move_dir.length_squared() > 0.001

	if is_moving:
		move_dir = move_dir.normalized()
		velocity.x = move_toward(velocity.x, move_dir.x * current_speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, move_dir.z * current_speed, acceleration * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)
		velocity.z = move_toward(velocity.z, 0.0, friction * delta)

	GameManager.consume_operational_cost(delta, is_moving)

	var target := current_compass_target if is_instance_valid(current_compass_target) else GameManager.active_target_node
	if arrow_pivot and is_instance_valid(target):
		var target_pos := target.global_position
		target_pos.y = arrow_pivot.global_position.y
		if arrow_pivot.global_position.distance_squared_to(target_pos) > 0.01:
			arrow_pivot.look_at(target_pos, Vector3.UP)

	if input_dir.x < -0.05 and not _facing_left:
		_facing_left = true
		_apply_facing_direction()
	elif input_dir.x > 0.05 and _facing_left:
		_facing_left = false
		_apply_facing_direction()

	var prev_pos := global_position
	move_and_slide()

	_distance_traveled += prev_pos.distance_to(global_position)
	if _distance_traveled >= 15.0:
		_distance_traveled = 0.0
		EventManager.try_trigger_random_event(current_zone, 0.35)


func _setup_weather_visuals() -> void:
	_rain_particles = GPUParticles3D.new()
	_rain_particles.amount = 220
	_rain_particles.lifetime = 0.85
	_rain_particles.emitting = false

	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(12.0, 0.4, 12.0)
	mat.direction = Vector3(-0.15, -1.0, 0.05)
	mat.spread = 4.0
	mat.initial_velocity_min = 16.0
	mat.initial_velocity_max = 22.0
	mat.gravity = Vector3(0.0, -24.0, 0.0)
	mat.scale_min = 0.35
	mat.scale_max = 0.65
	_rain_particles.process_material = mat

	var drop_mesh := BoxMesh.new()
	drop_mesh.size = Vector3(0.03, 0.45, 0.03)
	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(0.68, 0.84, 1.0, 0.75)
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mesh.material = drop_mat
	_rain_particles.draw_pass_1 = drop_mesh

	get_parent().call_deferred("add_child", _rain_particles)

	_rain_light = DirectionalLight3D.new()
	_rain_light.rotation_degrees = Vector3(-52.0, 28.0, 0.0)
	get_parent().call_deferred("add_child", _rain_light)


func _setup_raincoat_visual() -> void:
	if not sprite:
		return
	var poncho_mesh := BoxMesh.new()
	poncho_mesh.size = Vector3(0.75, 0.45, 0.12)
	var poncho_mat := StandardMaterial3D.new()
	poncho_mat.albedo_color = Color(1.0, 0.84, 0.12, 0.92)
	poncho_mesh.material = poncho_mat

	_raincoat_badge = MeshInstance3D.new()
	_raincoat_badge.mesh = poncho_mesh
	_raincoat_badge.position = Vector3(0.0, 0.15, 0.08)
	_raincoat_badge.visible = false
	sprite.add_child(_raincoat_badge)


func _on_weather_changed(new_weather: String, _surge_multiplier: float) -> void:
	var raining := (new_weather == "hujan")
	if _rain_particles:
		_rain_particles.emitting = raining
	if _rain_light:
		_rain_light.light_color = Color(0.58, 0.68, 0.85) if raining else Color(1.0, 0.96, 0.88)
		_rain_light.light_energy = 0.72 if raining else 1.15


func _on_time_changed(period: String, _hour: float) -> void:
	if not _rain_light:
		return
	match period:
		"pagi":
			_rain_light.light_color = Color(1.0, 0.92, 0.78)
			_rain_light.light_energy = 1.05
		"siang":
			_rain_light.light_color = Color(1.0, 0.98, 0.92) if not GameManager.is_raining() else Color(0.58, 0.68, 0.85)
			_rain_light.light_energy = 0.72 if GameManager.is_raining() else 1.25
		"sore":
			_rain_light.light_color = Color(1.0, 0.68, 0.45)
			_rain_light.light_energy = 0.92
		"malam":
			_rain_light.light_color = Color(0.32, 0.44, 0.78)
			_rain_light.light_energy = 0.45


func _on_raincoat_changed(_owned: bool, wearing: bool) -> void:
	if _raincoat_badge:
		_raincoat_badge.visible = wearing
	if sprite:
		sprite.modulate = Color(1.0, 0.95, 0.68) if wearing else Color(1.0, 1.0, 1.0)


func _apply_facing_direction() -> void:
	if sprite:
		sprite.flip_h = _facing_left
		var tween := create_tween()
		sprite.scale = Vector3(0.85, 1.08, 1.0)
		tween.tween_property(sprite, "scale", Vector3.ONE, 0.16)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func set_carrying_package(carrying: bool) -> void:
	has_package = carrying


func play_pickup_animation(category: String = "Paket") -> void:
	has_package = true
	if not cargo_sprite:
		return

	if _cargo_tween and _cargo_tween.is_valid():
		_cargo_tween.kill()

	cargo_sprite.texture = AssetCatalog.get_package_texture(category)
	cargo_sprite.visible = true
	cargo_sprite.scale = Vector3.ZERO
	cargo_sprite.rotation_degrees = Vector3.ZERO

	var chest_pos := Vector3(0.0, 1.45, 0.35)
	var overhead_pos := Vector3(0.0, 2.75, 0.35)
	var bag_side := 0.25 if _facing_left else -0.25
	var bag_pos := Vector3(bag_side, 1.55, -0.15)

	cargo_sprite.position = chest_pos

	_cargo_tween = create_tween()
	_cargo_tween.tween_property(cargo_sprite, "position", overhead_pos, 0.30)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_cargo_tween.parallel().tween_property(cargo_sprite, "scale", Vector3.ONE * 1.15, 0.28)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_cargo_tween.parallel().tween_property(cargo_sprite, "rotation_degrees:z", 12.0, 0.15)
	_cargo_tween.tween_property(cargo_sprite, "rotation_degrees:z", 0.0, 0.14)
	_cargo_tween.tween_interval(0.28)
	_cargo_tween.tween_property(cargo_sprite, "position", bag_pos, 0.26)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_cargo_tween.parallel().tween_property(cargo_sprite, "scale", Vector3.ZERO, 0.26)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_cargo_tween.tween_callback(func(): cargo_sprite.visible = false)


func play_dropoff_animation(category: String = "Paket") -> void:
	has_package = GameManager.has_any_picked_up_cargo()
	if not cargo_sprite:
		return

	if _cargo_tween and _cargo_tween.is_valid():
		_cargo_tween.kill()

	cargo_sprite.texture = AssetCatalog.get_package_texture(category)
	cargo_sprite.visible = true
	cargo_sprite.scale = Vector3.ZERO
	cargo_sprite.rotation_degrees = Vector3.ZERO

	var bag_side := 0.25 if _facing_left else -0.25
	var start_pos := Vector3(bag_side, 1.55, -0.1)
	var pop_pos := Vector3(0.0, 2.45, 0.45)
	var end_pos := Vector3(0.0, 1.65, 1.15)

	cargo_sprite.position = start_pos

	_cargo_tween = create_tween()
	_cargo_tween.tween_property(cargo_sprite, "position", pop_pos, 0.24)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_cargo_tween.parallel().tween_property(cargo_sprite, "scale", Vector3.ONE, 0.22)
	_cargo_tween.tween_property(cargo_sprite, "position", end_pos, 0.22)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_cargo_tween.parallel().tween_property(cargo_sprite, "scale", Vector3.ZERO, 0.22)
	_cargo_tween.tween_callback(func(): cargo_sprite.visible = false)


func _on_cargo_picked_up(order_data: Dictionary) -> void:
	play_pickup_animation(str(order_data.get("category", "Paket")))


func _on_delivery_completed(summary: Dictionary) -> void:
	play_dropoff_animation(str(summary.get("category", "Paket")))


func _on_vehicle_changed(vehicle_data: Dictionary) -> void:
	_update_vehicle_visual(str(vehicle_data.get("id", "jalan_kaki")))


func _update_vehicle_visual(vehicle_id: String) -> void:
	if not sprite:
		return

	match vehicle_id:
		"sepeda":
			sprite.texture = tex_sepeda
		_:
			sprite.texture = tex_jalan_kaki

	_apply_facing_direction()

	var tween := create_tween()
	sprite.scale = Vector3(1.15, 0.85, 1.0)
	tween.tween_property(sprite, "scale", Vector3.ONE, 0.25)\
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _get_combined_input() -> Vector2:
	if virtual_joystick and virtual_joystick.get("output") != null:
		var joy_out: Vector2 = virtual_joystick.output
		if joy_out.length_squared() > 0.001:
			return joy_out.limit_length(1.0)

	if mobile_input_vector.length_squared() > 0.001:
		return mobile_input_vector.limit_length(1.0)

	var keyboard_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var wasd_x := float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A))
	var wasd_y := float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
	return (keyboard_dir + Vector2(wasd_x, wasd_y)).limit_length(1.0)


func _on_event_triggered(event_data: Dictionary) -> void:
	is_movement_locked = true
	var prop_type := str(event_data.get("visual_prop", "none"))
	_spawn_event_prop(prop_type)


func _on_event_resolved(_event_id: String, _choice_id: String, _outcome_text: String) -> void:
	is_movement_locked = false
	_clear_event_prop()


func _spawn_event_prop(prop_type: String) -> void:
	_clear_event_prop()
	if prop_type == "none" or prop_type == "":
		return

	var root := Node3D.new()
	var side_dir := -1.0 if _facing_left else 1.0
	root.position = global_position + Vector3(side_dir * 3.2, 0.0, 0.6)
	get_parent().add_child(root)
	_active_event_prop = root

	match prop_type:
		"tenda_hajatan":
			var roof := _make_prop_box(Vector3(3.6, 0.25, 3.2), Color(0.18, 0.45, 0.92))
			roof.position = Vector3(0.0, 2.6, 0.0)
			root.add_child(roof)
			for px in [-1.6, 1.6]:
				for pz in [-1.4, 1.4]:
					var pole := _make_prop_box(Vector3(0.14, 2.6, 0.14), Color(0.92, 0.92, 0.95))
					pole.position = Vector3(px, 1.3, pz)
					root.add_child(pole)
			var speaker := _make_prop_box(Vector3(0.7, 1.3, 0.6), Color(0.15, 0.15, 0.18))
			speaker.position = Vector3(0.0, 0.65, -0.8)
			root.add_child(speaker)
		"preman":
			for idx in [-0.7, 0.7]:
				var body_mesh := _make_prop_box(Vector3(0.55, 1.45, 0.45), Color(0.22, 0.22, 0.26))
				body_mesh.position = Vector3(idx, 0.72, 0.0)
				root.add_child(body_mesh)
			var cone := _make_prop_box(Vector3(0.45, 0.65, 0.45), Color(0.96, 0.42, 0.1))
			cone.position = Vector3(0.0, 0.32, 0.7)
			root.add_child(cone)
		"emak_motor":
			var motor := _make_prop_box(Vector3(1.5, 0.95, 0.65), Color(0.88, 0.18, 0.22))
			motor.position = Vector3(0.0, 0.55, 0.0)
			motor.rotation_degrees.y = 28.0
			root.add_child(motor)
			var blinker := _make_prop_box(Vector3(0.22, 0.22, 0.22), Color(1.0, 0.85, 0.1))
			blinker.position = Vector3(-0.7, 0.95, 0.2)
			root.add_child(blinker)
		"kucing_oren":
			var cat_body := _make_prop_box(Vector3(0.45, 0.35, 0.3), Color(0.96, 0.55, 0.15))
			cat_body.position = Vector3(0.0, 0.18, 0.0)
			root.add_child(cat_body)
			var cat_head := _make_prop_box(Vector3(0.28, 0.28, 0.28), Color(0.98, 0.62, 0.2))
			cat_head.position = Vector3(-0.22 * side_dir, 0.42, 0.0)
			root.add_child(cat_head)

	root.scale = Vector3.ZERO
	var tw := create_tween()
	tw.tween_property(root, "scale", Vector3.ONE, 0.28)\
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _clear_event_prop() -> void:
	if is_instance_valid(_active_event_prop):
		_active_event_prop.queue_free()
	_active_event_prop = null


func _make_prop_box(sz: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	box.material = mat
	mi.mesh = box
	return mi


func _on_delivery_updated(_status_text: String, target_node: Node3D) -> void:
	current_compass_target = target_node
