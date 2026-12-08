extends Node

@export var max_active_orders: int = 3
@export var offer_refresh_interval: float = 12.0

var available_offers: Array[Dictionary] = []
var active_orders: Array[Dictionary] = []

var _offer_timer: float = 0.0
var _order_counter: int = 1
var _pickup_nodes: Array[Node3D] = []
var _dropoff_nodes: Array[Node3D] = []

var _sender_names: Array[String] = [
	"Warung Nasi Uduk Mak Leha",
	"Toko Kelontong Sumber Rejeki",
	"Kopi Kenangan Gang Buntu",
	"Apotek Sehat Sentosa",
	"Laundry Kilat Pademangan",
	"Bakmi Jawa Mas Adit"
]

var _recipient_names: Array[String] = [
	"Pak RT Budi",
	"Mbak Sari (Ruko Depan)",
	"Bang Ucok",
	"Bu Ratna",
	"Mas Dimas (Kos Blok C)",
	"Cici Mei"
]

var _categories: Array[Dictionary] = [
	{"category": "Makanan", "base_pay": 9000, "tip": 2500},
	{"category": "Minuman", "base_pay": 7500, "tip": 2000},
	{"category": "Paket", "base_pay": 11000, "tip": 3500},
	{"category": "Dokumen", "base_pay": 10000, "tip": 3000}
]


func _ready() -> void:
	call_deferred("_discover_delivery_nodes")
	_populate_initial_offers()
	_emit_status()


func _process(delta: float) -> void:
	if available_offers.size() < 3:
		_offer_timer += delta
		if _offer_timer >= offer_refresh_interval:
			_offer_timer = 0.0
			_add_random_offer()


func _discover_delivery_nodes() -> void:
	_pickup_nodes.clear()
	_dropoff_nodes.clear()

	var root := get_tree().current_scene
	if root == null:
		return

	for node in root.find_children("*", "Node3D", true, false):
		var n_name := String(node.name).to_lower()
		if n_name.begins_with("pickup") or node.is_in_group("pickup_point"):
			_pickup_nodes.append(node)
		elif n_name.begins_with("dropoff") or node.is_in_group("dropoff_point"):
			_dropoff_nodes.append(node)

	_refresh_active_target()


func _populate_initial_offers() -> void:
	available_offers.clear()
	for i in range(3):
		_add_random_offer()


func _add_random_offer() -> void:
	var cat_info: Dictionary = _categories[randi() % _categories.size()]
	var sender: String = _sender_names[randi() % _sender_names.size()]
	var recipient: String = _recipient_names[randi() % _recipient_names.size()]

	var pickup_node: Node3D = null
	var dropoff_node: Node3D = null
	if _pickup_nodes.size() > 0:
		pickup_node = _pickup_nodes[randi() % _pickup_nodes.size()]
	if _dropoff_nodes.size() > 0:
		dropoff_node = _dropoff_nodes[randi() % _dropoff_nodes.size()]
		if pickup_node == dropoff_node and _dropoff_nodes.size() > 1:
			dropoff_node = _dropoff_nodes[(_dropoff_nodes.find(dropoff_node) + 1) % _dropoff_nodes.size()]

	var base_pay: int = int(cat_info["base_pay"]) + (randi() % 3) * 1000
	var tip: int = int(cat_info["tip"])
	var surge_mult: float = GameManager.get_payout_multiplier()
	var surge_bonus: int = int(round(float(base_pay) * (surge_mult - 1.0)))

	var order := {
		"id": "ORD-%03d" % _order_counter,
		"category": str(cat_info["category"]),
		"sender": sender,
		"recipient": recipient,
		"base_pay": base_pay,
		"surge_bonus": surge_bonus,
		"rain_surge_applied": surge_mult > 1.0,
		"tip": tip,
		"picked_up": false,
		"pickup_node": pickup_node,
		"dropoff_node": dropoff_node
	}
	_order_counter += 1
	available_offers.append(order)


func get_estimated_payout(order: Dictionary) -> int:
	var base_pay: int = int(order.get("base_pay", 8000))
	var tip: int = int(order.get("tip", 0))
	var mult: float = GameManager.get_payout_multiplier()
	return int(round(float(base_pay) * mult)) + tip


func accept_order(order_id: String) -> bool:
	var cap: int = GameManager.get_vehicle_capacity()
	if active_orders.size() >= maxi(cap, max_active_orders):
		return false

	for i in range(available_offers.size()):
		var offer: Dictionary = available_offers[i]
		if str(offer.get("id", "")) == order_id:
			available_offers.remove_at(i)
			offer["picked_up"] = false
			active_orders.append(offer)
			_add_random_offer()
			_refresh_active_target()
			_emit_status()
			return true
	return false


func interact_with_target() -> String:
	if active_orders.is_empty():
		return "Belum ada order aktif. Ambil order lewat tab ORDER di HP Kurir."

	for order in active_orders:
		if not bool(order.get("picked_up", false)):
			order["picked_up"] = true
			GameManager.emit_signal("cargo_picked_up", order)
			_refresh_active_target()
			_emit_status()
			return "Paket %s dari %s berhasil dijemput!" % [
				str(order.get("category", "Paket")),
				str(order.get("sender", "Pengirim"))
			]

	var first_order: Dictionary = active_orders[0]
	return complete_order(str(first_order.get("id", "")))


func complete_order(order_id: String) -> String:
	for i in range(active_orders.size()):
		var order: Dictionary = active_orders[i]
		if str(order.get("id", "")) == order_id:
			if not bool(order.get("picked_up", false)):
				order["picked_up"] = true
				GameManager.emit_signal("cargo_picked_up", order)
				_refresh_active_target()
				_emit_status()
				return "Paket %s dijemput dulu sebelum diantar!" % str(order.get("category", "Paket"))

			active_orders.remove_at(i)
			var base_pay: int = int(order.get("base_pay", 8000))
			var tip: int = int(order.get("tip", 0))
			var surge_mult: float = GameManager.get_payout_multiplier()
			var surged_base: int = int(round(float(base_pay) * surge_mult))
			var surge_diff: int = surged_base - base_pay
			var total_earned: int = surged_base + tip

			GameManager.add_money(total_earned)
			GameManager.add_stress(3.5 if surge_mult > 1.0 else 2.0)

			var summary := {
				"id": str(order.get("id", "")),
				"category": str(order.get("category", "Paket")),
				"recipient": str(order.get("recipient", "Penerima")),
				"base_pay": base_pay,
				"surge_bonus": surge_diff,
				"rain_surge": surge_mult > 1.0,
				"tip": tip,
				"total": total_earned
			}
			GameManager.emit_signal("delivery_completed", summary)
			_refresh_active_target()
			_emit_status()

			if surge_diff > 0:
				return "Terkirim ke %s! +Rp %d (Tarif Hujan +30%%: +Rp %d + Tip Rp %d)" % [
					summary["recipient"], total_earned, surge_diff, tip
				]
			return "Terkirim ke %s! +Rp %d (Dasar Rp %d + Tip Rp %d)" % [
				summary["recipient"], total_earned, base_pay, tip
			]

	return "Order tidak ditemukan."


func has_any_picked_up_cargo() -> bool:
	for order in active_orders:
		if bool(order.get("picked_up", false)):
			return true
	return false


func _refresh_active_target() -> void:
	var target: Node3D = null
	for order in active_orders:
		if not bool(order.get("picked_up", false)):
			var p_node: Variant = order.get("pickup_node", null)
			if p_node is Node3D and is_instance_valid(p_node):
				target = p_node
				break
	if target == null:
		for order in active_orders:
			if bool(order.get("picked_up", false)):
				var d_node: Variant = order.get("dropoff_node", null)
				if d_node is Node3D and is_instance_valid(d_node):
					target = d_node
					break

	GameManager.active_target_node = target


func _emit_status() -> void:
	var surge_tag := " [HUJAN +30%]" if GameManager.is_raining() else ""
	if active_orders.is_empty():
		var msg := "Siap ambil order%s (%d tersedia)" % [surge_tag, available_offers.size()]
		GameManager.emit_signal("delivery_updated", msg, GameManager.active_target_node)
		return

	var pending_pickup := 0
	var ready_dropoff := 0
	for order in active_orders:
		if bool(order.get("picked_up", false)):
			ready_dropoff += 1
		else:
			pending_pickup += 1

	var status_txt := "Order Aktif: %d (Jemput: %d | Antar: %d)%s" % [
		active_orders.size(), pending_pickup, ready_dropoff, surge_tag
	]
	GameManager.emit_signal("delivery_updated", status_txt, GameManager.active_target_node)
