extends Node

signal money_changed(new_money: int)
signal stamina_changed(new_stamina: float)
signal stress_changed(new_stress: float)
signal fuel_changed(new_fuel: float)
signal vehicle_condition_changed(new_condition: float)
signal vehicle_changed(vehicle_data: Dictionary)
signal inventory_changed()
signal stats_changed()
signal order_offered(order_data: Dictionary)
signal delivery_updated(status_text: String, target_node: Node3D)
signal cargo_picked_up(order_data: Dictionary)
signal delivery_completed(summary: Dictionary)
signal time_changed(time_of_day: String, hour_float: float)
signal weather_changed(weather: String, surge_multiplier: float)
signal raincoat_changed(has_raincoat: bool, is_wearing: bool)

const RAIN_SURGE_MULTIPLIER: float = 1.30
const DAY_CYCLE_DURATION_SEC: float = 180.0

var money: int = 25000
var stamina: float = 100.0
var max_stamina: float = 100.0
var stress: float = 10.0
var max_stress: float = 100.0
var fuel: float = 100.0
var max_fuel: float = 100.0
var vehicle_condition: float = 100.0
var max_vehicle_condition: float = 100.0
var rating: float = 5.0
var completed_deliveries: int = 0

var current_zone_id: String = "pademangan"
var active_target_node: Node3D = null
var current_vehicle_id: String = "jalan_kaki"
var unlocked_vehicles: Array[String] = ["jalan_kaki"]
var inventory: Dictionary = {}

# --- Tahap 3: Waktu, Cuaca & Jas Hujan ---
var time_of_day: String = "siang"
var hour_float: float = 10.0
var weather: String = "cerah"
var has_raincoat: bool = false
var is_wearing_raincoat: bool = false

var _weather_timer: float = 25.0
var _rain_exposure_accum: float = 0.0
var has_picked_up_cargo_fallback: bool = false

# --- Kompatibilitas Order & HP Kurir ---
var pending_order: Dictionary = {}
var active_orders: Array[Dictionary] = []
var active_order: Dictionary = {}
var has_active_delivery: bool = false
var is_package_picked_up: bool = false
var order_time_left: float = 0.0
var order_max_time: float = 90.0
var cargo_integrity: float = 100.0
var owned_gears: Dictionary = {}

var gears: Dictionary = {
	"jas_hujan": {
		"name": "Jas Hujan Ponco",
		"desc": "Lindungi stamina & kecepatan saat hujan",
		"price": 18000
	},
	"thermal_bag": {
		"name": "Tas Thermal",
		"desc": "Jaga kehangatan makanan lebih lama",
		"price": 25000
	}
}

var vehicle_order: Array[String] = [
	"jalan_kaki",
	"sepeda",
	"motor_bebek",
	"motor_matic"
]

var vehicles: Dictionary = {
	"jalan_kaki": {
		"id": "jalan_kaki",
		"name": "Jalan Kaki",
		"speed": 6.2,
		"capacity": 1,
		"price": 0,
		"uses_fuel": false,
		"stamina_drain_move": 2.4,
		"stress_drain_move": 0.65,
		"fuel_drain_move": 0.0,
		"condition_drain_move": 0.0
	},
	"sepeda": {
		"id": "sepeda",
		"name": "Sepeda Onthel/Lipat",
		"speed": 10.5,
		"capacity": 2,
		"price": 35000,
		"uses_fuel": false,
		"stamina_drain_move": 1.6,
		"stress_drain_move": 0.5,
		"fuel_drain_move": 0.0,
		"condition_drain_move": 0.25
	},
	"motor_bebek": {
		"id": "motor_bebek",
		"name": "Motor Bebek",
		"speed": 14.5,
		"capacity": 3,
		"price": 90000,
		"uses_fuel": true,
		"stamina_drain_move": 0.55,
		"stress_drain_move": 0.7,
		"fuel_drain_move": 1.15,
		"condition_drain_move": 0.35
	},
	"motor_matic": {
		"id": "motor_matic",
		"name": "Motor Matic Kurir",
		"speed": 16.5,
		"capacity": 4,
		"price": 150000,
		"uses_fuel": true,
		"stamina_drain_move": 0.4,
		"stress_drain_move": 0.6,
		"fuel_drain_move": 1.0,
		"condition_drain_move": 0.3
	}
}


func _ready() -> void:
	cargo_picked_up.connect(func(_order_data: Dictionary) -> void:
		has_picked_up_cargo_fallback = true
		is_package_picked_up = true
	)
	delivery_completed.connect(func(_summary: Dictionary) -> void:
		has_picked_up_cargo_fallback = false
		completed_deliveries += 1
		_sync_order_state_from_dm()
	)
	_sync_time_period()
	_emit_all_stats()
	emit_signal("vehicle_changed", get_current_vehicle())
	emit_signal("inventory_changed")
	emit_signal("time_changed", time_of_day, hour_float)
	emit_signal("weather_changed", weather, get_payout_multiplier())
	emit_signal("raincoat_changed", has_raincoat, is_wearing_raincoat)
	call_deferred("_sync_order_state_from_dm")


func _emit_all_stats() -> void:
	emit_signal("money_changed", money)
	emit_signal("stamina_changed", stamina)
	emit_signal("stress_changed", stress)
	emit_signal("fuel_changed", fuel)
	emit_signal("vehicle_condition_changed", vehicle_condition)
	emit_signal("stats_changed")


func _process(delta: float) -> void:
	_update_day_night_cycle(delta)
	_update_weather_cycle(delta)
	_update_rain_effects(delta)
	if has_active_delivery and is_package_picked_up and order_time_left > 0.0:
		order_time_left = maxf(0.0, order_time_left - delta)


func _update_day_night_cycle(delta: float) -> void:
	var hours_per_sec: float = 24.0 / DAY_CYCLE_DURATION_SEC
	hour_float += delta * hours_per_sec
	if hour_float >= 24.0:
		hour_float -= 24.0
	_sync_time_period()
	emit_signal("time_changed", time_of_day, hour_float)


func _sync_time_period() -> void:
	var prev_period := time_of_day
	if hour_float >= 5.0 and hour_float < 11.0:
		time_of_day = "pagi"
	elif hour_float >= 11.0 and hour_float < 15.0:
		time_of_day = "siang"
	elif hour_float >= 15.0 and hour_float < 18.5:
		time_of_day = "sore"
	else:
		time_of_day = "malam"
	if prev_period != time_of_day:
		emit_signal("time_changed", time_of_day, hour_float)


func _update_weather_cycle(delta: float) -> void:
	_weather_timer -= delta
	if _weather_timer <= 0.0:
		if weather == "cerah":
			var rain_chance := 0.55 if time_of_day in ["sore", "malam"] else 0.35
			set_weather("hujan" if randf() < rain_chance else "cerah")
			_weather_timer = randf_range(22.0, 36.0) if weather == "hujan" else randf_range(28.0, 45.0)
		else:
			set_weather("cerah")
			_weather_timer = randf_range(30.0, 45.0)


func set_weather(new_weather: String) -> void:
	if new_weather != "cerah" and new_weather != "hujan":
		return
	if weather == new_weather:
		return
	weather = new_weather
	if weather == "hujan" and has_raincoat:
		is_wearing_raincoat = true
		emit_signal("raincoat_changed", has_raincoat, is_wearing_raincoat)
	elif weather == "cerah" and is_wearing_raincoat:
		is_wearing_raincoat = false
		emit_signal("raincoat_changed", has_raincoat, is_wearing_raincoat)
	emit_signal("weather_changed", weather, get_payout_multiplier())


func toggle_rain_weather() -> void:
	set_weather("hujan" if weather == "cerah" else "cerah")


func get_payout_multiplier() -> float:
	return RAIN_SURGE_MULTIPLIER if weather == "hujan" else 1.0


func is_raining() -> bool:
	return weather == "hujan"


func is_night() -> bool:
	return time_of_day == "malam"


func _update_rain_effects(delta: float) -> void:
	if not is_raining():
		_rain_exposure_accum = 0.0
		return

	var protection := 0.85 if is_wearing_raincoat else 0.0
	_rain_exposure_accum += delta * (1.0 - protection)
	if _rain_exposure_accum >= 1.0:
		var ticks := int(_rain_exposure_accum)
		_rain_exposure_accum -= float(ticks)
		modify_stamina(-1.1 * float(ticks))
		add_stress(0.9 * float(ticks))


func buy_raincoat(cost: int = 18000) -> bool:
	if has_raincoat:
		is_wearing_raincoat = true
		owned_gears["jas_hujan"] = true
		emit_signal("raincoat_changed", has_raincoat, is_wearing_raincoat)
		return true
	if not spend_money(cost):
		return false
	has_raincoat = true
	is_wearing_raincoat = is_raining()
	owned_gears["jas_hujan"] = true
	add_item("jas_hujan", 1)
	emit_signal("raincoat_changed", has_raincoat, is_wearing_raincoat)
	return true


func toggle_raincoat() -> bool:
	if not has_raincoat:
		return false
	is_wearing_raincoat = not is_wearing_raincoat
	emit_signal("raincoat_changed", has_raincoat, is_wearing_raincoat)
	return true


func buy_gear(gear_id: String) -> bool:
	if gear_id == "jas_hujan":
		return buy_raincoat(18000)
	if not gears.has(gear_id):
		return false
	if owned_gears.has(gear_id):
		return true
	var g: Dictionary = gears[gear_id]
	var price: int = int(g.get("price", 0))
	if not spend_money(price):
		return false
	owned_gears[gear_id] = true
	add_item(gear_id, 1)
	return true


func get_partner_tier() -> String:
	if completed_deliveries >= 15:
		return "Mitra Prioritas"
	elif completed_deliveries >= 5:
		return "Mitra Silver"
	return "Mitra Pemula"


func get_current_vehicle() -> Dictionary:
	return vehicles.get(current_vehicle_id, vehicles["jalan_kaki"])


func get_vehicle_capacity() -> int:
	return int(get_current_vehicle().get("capacity", 1))


func get_max_capacity() -> int:
	return get_vehicle_capacity()


func get_current_speed() -> float:
	var v: Dictionary = get_current_vehicle()
	var base_speed: float = float(v.get("speed", 6.2))
	var stamina_factor: float = clampf(0.55 + (stamina / max_stamina) * 0.45, 0.55, 1.0)
	var cond_factor: float = clampf(0.65 + (vehicle_condition / max_vehicle_condition) * 0.35, 0.65, 1.0)
	var rain_factor: float = 0.92 if (is_raining() and not is_wearing_raincoat) else 1.0
	if v.get("uses_fuel", false) and fuel <= 0.0:
		return base_speed * 0.35 * stamina_factor * rain_factor
	return base_speed * stamina_factor * cond_factor * rain_factor


func is_vehicle_unlocked(vehicle_id: String) -> bool:
	return vehicle_id in unlocked_vehicles


func equip_vehicle(vehicle_id: String) -> bool:
	if not vehicles.has(vehicle_id):
		return false
	if not is_vehicle_unlocked(vehicle_id):
		return false
	current_vehicle_id = vehicle_id
	emit_signal("vehicle_changed", get_current_vehicle())
	return true


func buy_or_equip_vehicle(vehicle_id: String) -> bool:
	if not vehicles.has(vehicle_id):
		return false
	if is_vehicle_unlocked(vehicle_id):
		return equip_vehicle(vehicle_id)
	var price: int = int(vehicles[vehicle_id].get("price", 0))
	if not spend_money(price):
		return false
	unlocked_vehicles.append(vehicle_id)
	if vehicles[vehicle_id].get("uses_fuel", false):
		fuel = max_fuel
		emit_signal("fuel_changed", fuel)
	vehicle_condition = max_vehicle_condition
	emit_signal("vehicle_condition_changed", vehicle_condition)
	return equip_vehicle(vehicle_id)


func consume_operational_cost(delta: float, is_moving: bool) -> void:
	var v: Dictionary = get_current_vehicle()
	if is_moving:
		var stam_drain: float = float(v.get("stamina_drain_move", 2.0)) * delta
		var stress_gain: float = float(v.get("stress_drain_move", 0.5)) * delta
		modify_stamina(-stam_drain)
		add_stress(stress_gain)

		if v.get("uses_fuel", false):
			var fuel_drain: float = float(v.get("fuel_drain_move", 1.0)) * delta
			consume_fuel(fuel_drain)

		var cond_drain: float = float(v.get("condition_drain_move", 0.0)) * delta
		if cond_drain > 0.0:
			modify_vehicle_condition(-cond_drain)
	else:
		modify_stamina(1.2 * delta)


func add_money(amount: int) -> void:
	money = maxi(0, money + amount)
	emit_signal("money_changed", money)
	emit_signal("stats_changed")


func spend_money(amount: int) -> bool:
	if amount <= 0:
		return true
	if money < amount:
		return false
	money -= amount
	emit_signal("money_changed", money)
	emit_signal("stats_changed")
	return true


func modify_stamina(delta_val: float) -> void:
	stamina = clampf(stamina + delta_val, 0.0, max_stamina)
	emit_signal("stamina_changed", stamina)
	emit_signal("stats_changed")


func restore_stamina(amount: float) -> void:
	modify_stamina(absf(amount))


func add_stress(amount: float) -> void:
	stress = clampf(stress + absf(amount), 0.0, max_stress)
	emit_signal("stress_changed", stress)
	emit_signal("stats_changed")


func reduce_stress(amount: float) -> void:
	stress = clampf(stress - absf(amount), 0.0, max_stress)
	emit_signal("stress_changed", stress)
	emit_signal("stats_changed")


func consume_fuel(amount: float) -> void:
	fuel = clampf(fuel - absf(amount), 0.0, max_fuel)
	emit_signal("fuel_changed", fuel)
	emit_signal("stats_changed")


func refill_fuel(amount: float = 100.0) -> void:
	fuel = clampf(fuel + absf(amount), 0.0, max_fuel)
	emit_signal("fuel_changed", fuel)
	emit_signal("stats_changed")


func modify_vehicle_condition(delta_val: float) -> void:
	vehicle_condition = clampf(vehicle_condition + delta_val, 0.0, max_vehicle_condition)
	emit_signal("vehicle_condition_changed", vehicle_condition)
	emit_signal("stats_changed")


func add_item(item_id: String, count: int = 1) -> void:
	if count <= 0:
		return
	inventory[item_id] = int(inventory.get(item_id, 0)) + count
	emit_signal("inventory_changed")


func remove_item(item_id: String, count: int = 1) -> bool:
	var current: int = int(inventory.get(item_id, 0))
	if current < count:
		return false
	var next_val: int = current - count
	if next_val <= 0:
		inventory.erase(item_id)
	else:
		inventory[item_id] = next_val
	emit_signal("inventory_changed")
	return true


func has_item(item_id: String, min_count: int = 1) -> bool:
	return int(inventory.get(item_id, 0)) >= min_count


func get_delivery_manager() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		var dm := tree.root.get_node_or_null("DeliveryManager")
		if dm != null:
			return dm
		if tree.current_scene:
			var found := tree.current_scene.find_child("DeliveryManager", true, false)
			if found != null:
				return found
	return null


func _format_order_for_ui(raw_order: Dictionary) -> Dictionary:
	var cat: String = str(raw_order.get("category", "Paket"))
	var sender: String = str(raw_order.get("sender", "Warung Sekitar"))
	var recipient: String = str(raw_order.get("recipient", "Pelanggan"))
	var base_pay: int = int(raw_order.get("base_pay", 8000))
	var tip: int = int(raw_order.get("tip", 0))
	var mult: float = get_payout_multiplier()
	var reward: int = int(round(float(base_pay) * mult)) + tip
	return {
		"id": str(raw_order.get("id", "ORD")),
		"category": cat,
		"merchant_name": sender,
		"customer_name": recipient,
		"item_name": "%s (%s)" % [cat, sender],
		"distance": randi_range(120, 650),
		"reward": reward,
		"picked_up": bool(raw_order.get("picked_up", false))
	}


func _sync_order_state_from_dm() -> void:
	var dm := get_delivery_manager()
	if dm == null:
		return

	var offers_val: Variant = dm.get("available_offers")
	if offers_val is Array and (offers_val as Array).size() > 0:
		var first_offer: Variant = (offers_val as Array)[0]
		if first_offer is Dictionary:
			pending_order = _format_order_for_ui(first_offer)
	else:
		pending_order = {}

	var active_val: Variant = dm.get("active_orders")
	var formatted_active: Array[Dictionary] = []
	var any_picked := false
	if active_val is Array:
		for item in active_val:
			if item is Dictionary:
				var d := _format_order_for_ui(item)
				formatted_active.append(d)
				if bool(item.get("picked_up", false)):
					any_picked = true

	active_orders = formatted_active
	has_active_delivery = active_orders.size() > 0
	is_package_picked_up = any_picked
	active_order = active_orders[0] if has_active_delivery else {}
	if has_active_delivery and is_package_picked_up and order_time_left <= 0.0:
		order_time_left = order_max_time


func accept_pending_order() -> bool:
	var dm := get_delivery_manager()
	if dm == null or pending_order.is_empty():
		return false
	var target_id: String = str(pending_order.get("id", ""))
	if target_id != "" and dm.has_method("accept_order"):
		var ok := bool(dm.call("accept_order", target_id))
		if ok:
			order_time_left = order_max_time
			cargo_integrity = 100.0
			_sync_order_state_from_dm()
			return true
	return false


func skip_pending_order() -> void:
	var dm := get_delivery_manager()
	if dm == null:
		pending_order = {}
		return
	var offers_val: Variant = dm.get("available_offers")
	if offers_val is Array and (offers_val as Array).size() > 1:
		var arr: Array = offers_val
		var skipped: Variant = arr.pop_front()
		if skipped is Dictionary:
			arr.append(skipped)
	elif dm.has_method("_add_random_offer"):
		offers_val = dm.get("available_offers")
		if offers_val is Array:
			(offers_val as Array).clear()
		dm.call("_add_random_offer")
		if dm.has_method("_emit_status"):
			dm.call("_emit_status")
	_sync_order_state_from_dm()
	if not pending_order.is_empty():
		emit_signal("order_offered", pending_order)


func trigger_pickup_or_delivery() -> String:
	var dm := get_delivery_manager()
	if dm != null and dm.has_method("interact_with_target"):
		var res := str(dm.call("interact_with_target"))
		_sync_order_state_from_dm()
		return res
	return "Manajer order tidak tersedia."


func has_any_picked_up_cargo() -> bool:
	var dm := get_delivery_manager()
	if dm != null and dm.has_method("has_any_picked_up_cargo"):
		return bool(dm.call("has_any_picked_up_cargo"))
	return has_picked_up_cargo_fallback
