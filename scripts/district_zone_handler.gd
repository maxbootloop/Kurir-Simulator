extends Node

@export var player: CharacterBody3D

const ZONE_MAP: Dictionary = {
	"JalanRaya": "jalan_raya",
	"Pasar": "pasar",
	"GangSempit": "gang_sempit"
}


func _ready() -> void:
	if not player:
		player = get_tree().get_first_node_in_group("player") as CharacterBody3D
		if not player and get_parent():
			player = get_parent().get_node_or_null("Player")

	for sensor in get_tree().get_nodes_in_group("zona_sensor"):
		if sensor is Area3D:
			sensor.body_entered.connect(_on_zone_entered.bind(sensor))


func _on_zone_entered(body: Node3D, sensor: Area3D) -> void:
	if body != player:
		return

	var raw_zone: String = str(sensor.get_meta("zona", "GangSempit"))
	var mapped_zone: String = ZONE_MAP.get(raw_zone, raw_zone.to_snake_case())

	if "current_zone" in player:
		player.current_zone = mapped_zone
		print("Kurir memasuki zona: ", mapped_zone)
