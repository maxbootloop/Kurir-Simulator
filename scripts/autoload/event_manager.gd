extends Node

signal event_triggered(event_data: Dictionary)
signal event_resolved(event_id: String, choice_id: String, outcome_text: String)

const EVENTS_DATA_PATH := "res://data/events.json"

var all_events: Array[Dictionary] = []
var active_event: Dictionary = {}
var event_cooldown: float = 0.0
var event_history: Array[String] = []
var story_flags: Dictionary = {}


func _ready() -> void:
	load_events_database()


func _process(delta: float) -> void:
	if event_cooldown > 0.0 and active_event.is_empty():
		event_cooldown = maxf(0.0, event_cooldown - delta)


func load_events_database() -> void:
	if not FileAccess.file_exists(EVENTS_DATA_PATH):
		push_error("[EventManager] File events.json tidak ditemukan di: " + EVENTS_DATA_PATH)
		return

	var file := FileAccess.open(EVENTS_DATA_PATH, FileAccess.READ)
	var content := file.get_as_text()
	file.close()

	var parsed = JSON.parse_string(content)
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("events"):
		push_error("[EventManager] Format JSON events.json tidak valid!")
		return

	all_events.clear()
	for ev in parsed["events"]:
		if typeof(ev) == TYPE_DICTIONARY:
			all_events.append(ev)


func set_flag(flag_name: String, value: bool = true) -> void:
	if value:
		story_flags[flag_name] = true
	else:
		story_flags.erase(flag_name)


func has_flag(flag_name: String) -> bool:
	return bool(story_flags.get(flag_name, false))


func try_trigger_random_event(zone_id: String = "", chance: float = 0.35, trigger_type: String = "on_road") -> bool:
	if not active_event.is_empty():
		return false
	if trigger_type == "on_road" and event_cooldown > 0.0:
		return false
	if randf() > chance:
		return false

	var target_zone := zone_id if zone_id != "" else GameManager.current_zone_id
	var candidates := _get_eligible_events(target_zone, trigger_type)
	if candidates.is_empty():
		return false

	var selected := _pick_weighted_event(candidates)
	if selected.is_empty():
		return false

	active_event = selected
	if trigger_type == "on_road":
		event_cooldown = 18.0
	event_history.append(selected.get("id", ""))
	event_triggered.emit(active_event)
	return true


func _get_eligible_events(zone_id: String, trigger_type: String) -> Array[Dictionary]:
	var eligible: Array[Dictionary] = []

	for ev in all_events:
		var ev_trigger: String = str(ev.get("trigger_type", "on_road"))
		if ev_trigger != trigger_type:
			continue

		var zones: Array = ev.get("zones", [])
		if not zones.is_empty() and not zones.has(zone_id):
			continue

		var allowed_vehicles: Array = ev.get("allowed_vehicles", [])
		if not allowed_vehicles.is_empty() and not allowed_vehicles.has(GameManager.current_vehicle_id):
			continue

		var conditions: Dictionary = ev.get("conditions", {})
		if not _check_event_conditions(conditions):
			continue

		eligible.append(ev)

	return eligible


func _check_event_conditions(conditions: Dictionary) -> bool:
	if conditions.has("missing_item"):
		if GameManager.has_item(str(conditions["missing_item"])):
			return false
	if conditions.has("has_item"):
		if not GameManager.has_item(str(conditions["has_item"])):
			return false
	if conditions.has("min_karma"):
		if GameManager.karma < int(conditions["min_karma"]):
			return false
	if conditions.has("required_flag"):
		if not has_flag(str(conditions["required_flag"])):
			return false
	return true


func _pick_weighted_event(candidates: Array[Dictionary]) -> Dictionary:
	var total_weight: float = 0.0
	for ev in candidates:
		total_weight += float(ev.get("weight", 1.0))

	var roll: float = randf() * total_weight
	var cumulative: float = 0.0
	for ev in candidates:
		cumulative += float(ev.get("weight", 1.0))
		if roll <= cumulative:
			return ev

	return candidates.back()


func can_select_choice(choice: Dictionary) -> Dictionary:
	var req: Dictionary = choice.get("requirements", {})
	if req.has("min_money") and GameManager.money < int(req["min_money"]):
		return {"allowed": false, "reason": "Butuh Rp %d" % int(req["min_money"])}
	if req.has("min_karma") and GameManager.karma < int(req["min_karma"]):
		return {"allowed": false, "reason": "Butuh Karma %d" % int(req["min_karma"])}
	if req.has("has_item") and not GameManager.has_item(str(req["has_item"])):
		return {"allowed": false, "reason": "Butuh %s" % str(req["has_item"]).capitalize()}
	return {"allowed": true, "reason": ""}


func select_choice(choice_id: String) -> Dictionary:
	if active_event.is_empty():
		return {"success": false}

	var choices: Array = active_event.get("choices", [])
	var chosen_choice: Dictionary = {}
	for c in choices:
		if str(c.get("id", "")) == choice_id:
			chosen_choice = c
			break

	if chosen_choice.is_empty():
		return {"success": false}

	var check := can_select_choice(chosen_choice)
	if not check["allowed"]:
		return {"success": false, "reason": check["reason"]}

	var effects: Dictionary = chosen_choice.get("effects", {})
	_apply_effects(effects)

	if chosen_choice.has("set_flag"):
		set_flag(str(chosen_choice["set_flag"]), true)
	if chosen_choice.has("clear_flag"):
		set_flag(str(chosen_choice["clear_flag"]), false)

	var event_id: String = str(active_event.get("id", ""))
	var outcome_text: String = str(chosen_choice.get("outcome_text", ""))
	var sticker_id: String = str(chosen_choice.get("sticker", "ev_happy"))
	active_event = {}

	event_resolved.emit(event_id, choice_id, outcome_text)
	return {
		"success": true,
		"event_id": event_id,
		"choice_id": choice_id,
		"outcome_text": outcome_text,
		"sticker": sticker_id
	}


func _apply_effects(effects: Dictionary) -> void:
	if effects.has("money"):
		var delta_money := int(effects["money"])
		if delta_money < 0:
			GameManager.spend_money(absi(delta_money))
		else:
			GameManager.add_money(delta_money)

	if effects.has("stamina"):
		var delta_stam := float(effects["stamina"])
		if delta_stam < 0.0:
			GameManager.consume_stamina(absf(delta_stam))
		else:
			GameManager.restore_stamina(delta_stam)

	if effects.has("stress"):
		var delta_stress := float(effects["stress"])
		if delta_stress < 0.0:
			GameManager.reduce_stress(absf(delta_stress))
		else:
			GameManager.add_stress(delta_stress)

	if effects.has("karma"):
		GameManager.modify_karma(int(effects["karma"]))

	if effects.has("vehicle_condition"):
		GameManager.modify_vehicle_condition(float(effects["vehicle_condition"]))

	if effects.has("fuel"):
		var delta_fuel := float(effects["fuel"])
		if delta_fuel < 0.0:
			GameManager.fuel = clampf(GameManager.fuel + delta_fuel, 0.0, GameManager.max_fuel)
		else:
			GameManager.refill_fuel(delta_fuel)

	if effects.has("remove_vehicle"):
		GameManager.lose_vehicle(str(effects["remove_vehicle"]))
