extends Camera3D

@export var target: Node3D
@export var use_initial_offset: bool = false
@export var offset: Vector3 = Vector3(0.0, 14.0, 12.0)
@export var smooth_speed: float = 8.0


func _ready() -> void:
	if not target and get_parent():
		target = get_parent().get_node_or_null("Player")
	if not target:
		return

	if use_initial_offset:
		offset = global_position - target.global_position
	else:
		global_position = target.global_position + offset
		look_at(target.global_position, Vector3.UP)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		return

	var desired_pos := target.global_position + offset
	global_position = global_position.lerp(desired_pos, clampf(smooth_speed * delta, 0.0, 1.0))
