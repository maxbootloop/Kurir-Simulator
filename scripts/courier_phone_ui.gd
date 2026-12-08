extends Control

var player: Node3D
var warkop_zone: Node3D
var shop_zone: Node3D
var is_expanded: bool = false
var current_tab: String = "GPS" # "GPS", "ORDER", "GEAR"
var _anim_time: float = 0.0

const MAP_WORLD_SIZE: float = 150.0
var _btn_rects: Dictionary = {}

var _map_buildings: Array[Rect2] = [
	Rect2(-62, -52, 24, 9),
	Rect2(-28, -52, 24, 9),
	Rect2(6, -52, 24, 9),
	Rect2(40, -52, 24, 9),
	Rect2(-58, -32, 20, 14),
	Rect2(-30, -32, 22, 14),
	Rect2(2, -32, 22, 14),
	Rect2(34, -32, 24, 14),
	Rect2(-58, -10, 22, 14),
	Rect2(-26, -10, 20, 14),
	Rect2(6, -10, 20, 14),
	Rect2(36, -10, 22, 14),
	Rect2(-64, 14, 16, 16),
	Rect2(-40, 14, 16, 16),
	Rect2(-14, 14, 16, 16),
	Rect2(12, 14, 16, 16),
	Rect2(38, 14, 18, 16),
	Rect2(-64, 38, 18, 18),
	Rect2(-38, 38, 18, 18),
	Rect2(-10, 38, 18, 18),
	Rect2(18, 38, 18, 18),
	Rect2(44, 38, 18, 18)
]


func _ready() -> void:
	var main_world := get_tree().current_scene
	if main_world:
		player = main_world.get_node_or_null("Player")
		warkop_zone = main_world.get_node_or_null("WarkopZone")
		shop_zone = main_world.get_node_or_null("ShopZone")

	if GameManager.has_signal("order_offered"):
		GameManager.order_offered.connect(_on_order_offered)
	if GameManager.has_signal("delivery_updated"):
		GameManager.delivery_updated.connect(func(_txt: String, _n: Node3D) -> void:
			if GameManager.has_method("_sync_order_state_from_dm"):
				GameManager.call("_sync_order_state_from_dm")
			queue_redraw()
		)

	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_apply_phone_bounds(false)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if GameManager.has_method("_sync_order_state_from_dm"):
		GameManager.call_deferred("_sync_order_state_from_dm")


func _on_order_offered(_order_data: Dictionary) -> void:
	current_tab = "ORDER"
	if not is_expanded:
		_toggle_phone_size(true)
	queue_redraw()


func _apply_phone_bounds(expanded: bool) -> void:
	is_expanded = expanded
	var tween := create_tween()
	if is_expanded:
		tween.tween_property(self, "offset_left", -350.0, 0.18)
		tween.parallel().tween_property(self, "offset_top", 78.0, 0.18)
		tween.parallel().tween_property(self, "offset_right", -14.0, 0.18)
		tween.parallel().tween_property(self, "offset_bottom", 475.0, 0.18)
	else:
		tween.tween_property(self, "offset_left", -176.0, 0.18)
		tween.parallel().tween_property(self, "offset_top", 78.0, 0.18)
		tween.parallel().tween_property(self, "offset_right", -14.0, 0.18)
		tween.parallel().tween_property(self, "offset_bottom", 260.0, 0.18)


func _toggle_phone_size(force_state: Variant = null) -> void:
	var next_state: bool = !is_expanded if force_state == null else bool(force_state)
	_apply_phone_bounds(next_state)


func _gui_input(event: InputEvent) -> void:
	var click_pos := Vector2.ZERO
	var is_click := false

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		click_pos = event.position
		is_click = true
	elif event is InputEventScreenTouch and event.pressed:
		click_pos = event.position
		is_click = true

	if not is_click:
		return

	if not is_expanded:
		_toggle_phone_size(true)
		return

	for key in _btn_rects.keys():
		var r: Rect2 = _btn_rects[key]
		if r.has_point(click_pos):
			_handle_button_press(str(key))
			return


func _handle_button_press(btn_id: String) -> void:
	match btn_id:
		"CLOSE":
			_toggle_phone_size(false)
		"TAB_GPS":
			current_tab = "GPS"
		"TAB_ORDER":
			if GameManager.has_method("_sync_order_state_from_dm"):
				GameManager.call("_sync_order_state_from_dm")
			current_tab = "ORDER"
		"TAB_GEAR":
			current_tab = "GEAR"
		"ACCEPT_ORDER":
			if GameManager.has_method("accept_pending_order"):
				GameManager.call("accept_pending_order")
			current_tab = "GPS"
		"SKIP_ORDER":
			if GameManager.has_method("skip_pending_order"):
				GameManager.call("skip_pending_order")
		"DO_PICKUP_DELIVER":
			if GameManager.has_method("trigger_pickup_or_delivery"):
				GameManager.call("trigger_pickup_or_delivery")
		_:
			if btn_id.begins_with("BUY_"):
				var gear_id := btn_id.trim_prefix("BUY_")
				if GameManager.has_method("buy_gear"):
					GameManager.call("buy_gear", gear_id)
	queue_redraw()


func _process(delta: float) -> void:
	_anim_time += delta * 4.5
	queue_redraw()


func _get_pending_order_safe() -> Dictionary:
	var val: Variant = GameManager.get("pending_order")
	if val is Dictionary and not (val as Dictionary).is_empty():
		return val
	if GameManager.has_method("_sync_order_state_from_dm"):
		GameManager.call("_sync_order_state_from_dm")
	val = GameManager.get("pending_order")
	return val if val is Dictionary else {}


func _get_active_orders_safe() -> Array:
	var val: Variant = GameManager.get("active_orders")
	return val if val is Array else []


func _get_active_order_safe() -> Dictionary:
	var val: Variant = GameManager.get("active_order")
	return val if val is Dictionary else {}


func _has_active_delivery_safe() -> bool:
	var val: Variant = GameManager.get("has_active_delivery")
	if val != null:
		return bool(val)
	return _get_active_orders_safe().size() > 0


func _is_package_picked_up_safe() -> bool:
	var val: Variant = GameManager.get("is_package_picked_up")
	return bool(val) if val != null else false


func _get_rating_safe() -> float:
	var val: Variant = GameManager.get("rating")
	return float(val) if val != null else 5.0


func _get_max_capacity_safe() -> int:
	if GameManager.has_method("get_max_capacity"):
		return int(GameManager.call("get_max_capacity"))
	if GameManager.has_method("get_vehicle_capacity"):
		return int(GameManager.call("get_vehicle_capacity"))
	return 1


func _draw() -> void:
	_btn_rects.clear()
	var font := ThemeDB.fallback_font
	var rect := Rect2(Vector2.ZERO, size)
	var pending: Dictionary = _get_pending_order_safe()

	draw_rect(rect, Color(0.06, 0.07, 0.09, 0.96), true)
	draw_rect(rect, Color(0.32, 0.37, 0.45, 1.0), false, 3.0)

	var header_rect := Rect2(4, 4, size.x - 8, 26)
	draw_rect(header_rect, Color(0.05, 0.46, 0.25, 1.0), true)
	var rain_tag := " • HUJAN +30%" if (GameManager.has_method("is_raining") and bool(GameManager.call("is_raining"))) else ""
	draw_string(font, Vector2(10, 22), "KurirGo • %.1f★%s" % [_get_rating_safe(), rain_tag], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)

	if not pending.is_empty():
		draw_circle(Vector2(size.x - 36, 17), 5.0, Color(1.0, 0.22, 0.22, 1.0))

	if not is_expanded:
		var mini_map := Rect2(8, 34, size.x - 16, size.y - 54)
		_draw_district_gps_map(mini_map, font, false)
		draw_string(font, Vector2(14, size.y - 6), "Tap HP: Peta & Order", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.78, 0.84, 0.90))
		return

	var close_rect := Rect2(size.x - 30, 6, 22, 22)
	draw_rect(close_rect, Color(0.75, 0.2, 0.2, 1.0), true)
	draw_string(font, Vector2(close_rect.position.x + 6, 22), "X", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	_btn_rects["CLOSE"] = close_rect

	var tabs := ["GPS", "ORDER", "GEAR"]
	var tab_w := (size.x - 16.0) / 3.0
	for i in range(tabs.size()):
		var t_name: String = tabs[i]
		var t_rect := Rect2(8.0 + i * tab_w, 34.0, tab_w - 2.0, 26.0)
		var is_sel := current_tab == t_name
		draw_rect(t_rect, Color(0.14, 0.56, 0.32) if is_sel else Color(0.15, 0.17, 0.21), true)
		var label_txt := "ORDER (!)" if (t_name == "ORDER" and not pending.is_empty()) else t_name
		draw_string(font, Vector2(t_rect.position.x + 10, 52), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
		_btn_rects["TAB_" + t_name] = t_rect

	var body_rect := Rect2(8, 66, size.x - 16, size.y - 84)

	if current_tab == "GPS":
		_draw_district_gps_map(body_rect, font, true)
	elif current_tab == "ORDER":
		_draw_order_tab(body_rect, font)
	elif current_tab == "GEAR":
		_draw_gear_tab(body_rect, font)


func _draw_district_gps_map(map_rect: Rect2, font: Font, detailed: bool) -> void:
	var raining: bool = GameManager.has_method("is_raining") and bool(GameManager.call("is_raining"))
	var night: bool = GameManager.has_method("is_night") and bool(GameManager.call("is_night"))
	var bg_col := Color(0.09, 0.12, 0.16, 1.0) if (raining or night) else Color(0.14, 0.17, 0.16, 1.0)
	draw_rect(map_rect, bg_col, true)

	var h_utara := map_rect.size.y * (40.0 / MAP_WORLD_SIZE)
	var h_pasar := map_rect.size.y * (50.0 / MAP_WORLD_SIZE)
	draw_rect(Rect2(map_rect.position.x, map_rect.position.y, map_rect.size.x, h_utara), Color(0.17, 0.20, 0.24, 1.0), true)
	draw_rect(Rect2(map_rect.position.x, map_rect.position.y + h_utara, map_rect.size.x, h_pasar), Color(0.22, 0.20, 0.17, 1.0), true)

	var road_col := Color(0.32, 0.36, 0.42, 1.0)
	var alley_col := Color(0.26, 0.29, 0.33, 1.0)

	for z_road in [-56.0, -14.0, 34.0]:
		var y_r := _world_z_to_map(z_road, map_rect)
		var thickness := 7.0 if detailed else 4.0
		draw_line(Vector2(map_rect.position.x + 2, y_r), Vector2(map_rect.end.x - 2, y_r), road_col, thickness)

	for x_road in [-34.0, 0.0, 30.0]:
		var x_r := _world_x_to_map(x_road, map_rect)
		var thickness := 5.0 if detailed else 3.0
		draw_line(Vector2(x_r, map_rect.position.y + 12), Vector2(x_r, map_rect.end.y - 4), alley_col, thickness)

	var y_rail := _world_z_to_map(-66.0, map_rect)
	draw_line(Vector2(map_rect.position.x, y_rail), Vector2(map_rect.end.x, y_rail), Color(0.55, 0.45, 0.35, 1.0), 2.5)
	var step := 10.0 if detailed else 8.0
	var rx := map_rect.position.x + 4.0
	while rx < map_rect.end.x - 4.0:
		draw_line(Vector2(rx, y_rail - 3.0), Vector2(rx, y_rail + 3.0), Color(0.65, 0.55, 0.45, 0.9), 1.5)
		rx += step

	for b in _map_buildings:
		var top_left := _world_to_minimap(Vector3(b.position.x, 0.0, b.position.y), map_rect)
		var bot_right := _world_to_minimap(Vector3(b.end.x, 0.0, b.end.y), map_rect)
		var b_rect := Rect2(top_left, bot_right - top_left)
		draw_rect(b_rect, Color(0.28, 0.31, 0.36, 0.95), true)
		if detailed:
			draw_rect(b_rect, Color(0.38, 0.42, 0.48, 0.8), false, 1.0)

	if detailed:
		draw_string(font, Vector2(map_rect.position.x + 8, _world_z_to_map(-68.0, map_rect)), "REL KERETA UTARA", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.85, 0.72, 0.55))
		draw_string(font, Vector2(map_rect.position.x + 8, _world_z_to_map(-37.0, map_rect)), "KAWASAN PASAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.95, 0.82, 0.55))
		draw_string(font, Vector2(map_rect.position.x + 8, _world_z_to_map(10.0, map_rect)), "GANG SEMPIT SELATAN", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.72, 0.85, 0.78))

	var poi_list: Array[Dictionary] = [
		{"pos": Vector3(-6.0, 0, -56.5), "col": Color(0.2, 0.6, 1.0), "tag": "Gudang"},
		{"pos": Vector3(20.0, 0, -53.5), "col": Color(0.1, 0.85, 0.75), "tag": "Boba"},
		{"pos": Vector3(-16.0, 0, -15.0), "col": Color(1.0, 0.5, 0.15), "tag": "Geprek"},
		{"pos": Vector3(12.0, 0, -12.0), "col": Color(0.95, 0.82, 0.2), "tag": "Pasar"}
	]
	if is_instance_valid(warkop_zone):
		poi_list.append({"pos": warkop_zone.global_position, "col": Color(0.72, 0.45, 0.22), "tag": "Warkop"})
	if is_instance_valid(shop_zone):
		poi_list.append({"pos": shop_zone.global_position, "col": Color(0.75, 0.35, 0.95), "tag": "Dealer"})

	for poi in poi_list:
		var pt := _world_to_minimap(poi["pos"], map_rect)
		var r_dot := 4.2 if detailed else 3.0
		draw_circle(pt, r_dot, poi["col"])
		if detailed:
			draw_string(font, pt + Vector2(6, 4), poi["tag"], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)

	var p_player := Vector2.ZERO
	if is_instance_valid(player):
		p_player = _world_to_minimap(player.global_position, map_rect)

	var target_val: Variant = GameManager.get("active_target_node")
	if target_val is Node3D and is_instance_valid(target_val) and is_instance_valid(player):
		var p_target := _world_to_minimap((target_val as Node3D).global_position, map_rect)
		draw_line(p_player, p_target, Color(1.0, 0.75, 0.1, 0.35), 6.0)
		draw_line(p_player, p_target, Color(1.0, 0.92, 0.25, 0.95), 2.5)
		var pulse_r := (6.5 if detailed else 5.0) + sin(_anim_time) * 1.5
		var t_col := Color(0.2, 0.95, 0.4) if _is_package_picked_up_safe() else Color(0.25, 0.7, 1.0)
		draw_circle(p_target, pulse_r, t_col)

	if is_instance_valid(player):
		draw_circle(p_player, 5.5, Color(1.0, 0.22, 0.22, 1.0))
		draw_circle(p_player, 2.8, Color.WHITE)

	if _has_active_delivery_safe() and _is_package_picked_up_safe():
		var active_ord := _get_active_order_safe()
		var cat: String = str(active_ord.get("category", "Paket"))
		var bar_bg := Rect2(map_rect.position.x + 6, map_rect.position.y + 6, map_rect.size.x - 12, 16)
		draw_rect(bar_bg, Color(0.08, 0.09, 0.11, 0.90), true)

		var time_left_val: Variant = GameManager.get("order_time_left")
		var max_time_val: Variant = GameManager.get("order_max_time")
		var integrity_val: Variant = GameManager.get("cargo_integrity")

		if cat == "Makanan" and max_time_val != null and float(max_time_val) > 0.0 and time_left_val != null:
			var ratio := clampf(float(time_left_val) / float(max_time_val), 0.0, 1.0)
			var bar_col := Color(0.2, 0.85, 0.35) if ratio > 0.4 else Color(0.95, 0.25, 0.2)
			draw_rect(Rect2(bar_bg.position.x + 2, bar_bg.position.y + 2, (bar_bg.size.x - 4) * ratio, 12), bar_col, true)
			draw_string(font, Vector2(bar_bg.position.x + 6, bar_bg.position.y + 12), "Hangat: %ds" % int(ceil(float(time_left_val))), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
		elif cat == "Minuman" and integrity_val != null:
			var ratio := clampf(float(integrity_val) / 100.0, 0.0, 1.0)
			var bar_col := Color(0.15, 0.85, 0.8) if ratio > 0.6 else Color(0.95, 0.3, 0.2)
			draw_rect(Rect2(bar_bg.position.x + 2, bar_bg.position.y + 2, (bar_bg.size.x - 4) * ratio, 12), bar_col, true)
			draw_string(font, Vector2(bar_bg.position.x + 6, bar_bg.position.y + 12), "Minuman: %d%%" % int(float(integrity_val)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
		else:
			draw_rect(Rect2(bar_bg.position.x + 2, bar_bg.position.y + 2, bar_bg.size.x - 4, 12), Color(0.2, 0.55, 0.9), true)
			draw_string(font, Vector2(bar_bg.position.x + 6, bar_bg.position.y + 12), "Muatan: %s" % cat, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)

	if detailed:
		var leg_y := map_rect.end.y - 8
		draw_rect(Rect2(map_rect.position.x, map_rect.end.y - 22, map_rect.size.x, 22), Color(0.08, 0.10, 0.12, 0.85), true)
		draw_string(font, Vector2(map_rect.position.x + 8, leg_y), "Merah: Kurir | Biru/Oranye: Jemput | Hijau: Antar", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.82, 0.86, 0.9))

	draw_rect(map_rect, Color(0.32, 0.38, 0.45, 1.0), false, 1.5)


func _draw_order_tab(area: Rect2, font: Font) -> void:
	draw_rect(area, Color(0.12, 0.14, 0.17, 1.0), true)
	var x := area.position.x + 10
	var y := area.position.y + 22
	var active_list: Array = _get_active_orders_safe()
	var pending: Dictionary = _get_pending_order_safe()

	if _has_active_delivery_safe():
		var cap: int = _get_max_capacity_safe()
		var cnt: int = active_list.size()
		draw_string(font, Vector2(x, y), "MUATAN AKTIF (%d/%d SLOT)" % [cnt, cap], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.3, 0.95, 0.5))
		y += 22
		for idx in range(cnt):
			if active_list[idx] is Dictionary:
				var ord: Dictionary = active_list[idx]
				var status_tag := "[ANTAR]" if ord.get("picked_up", false) else "[JEMPUT]"
				draw_string(font, Vector2(x, y), "%d. %s %s -> %s" % [idx + 1, status_tag, str(ord.get("merchant_name", "")), str(ord.get("customer_name", ""))], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
				y += 16
				draw_string(font, Vector2(x + 12, y), "%s (Rp %d)" % [str(ord.get("item_name", "")), int(ord.get("reward", 0))], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.8, 0.9, 0.75))
				y += 20

		var act_rect := Rect2(x, area.end.y - 44, area.size.x - 20, 34)
		var act_label := "ANTAR PAKET SEKARANG" if _is_package_picked_up_safe() else "JEMPUT PAKET SEKARANG"
		draw_rect(act_rect, Color(0.12, 0.58, 0.32, 1.0), true)
		draw_string(font, Vector2(act_rect.position.x + 18, act_rect.position.y + 21), act_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
		_btn_rects["DO_PICKUP_DELIVER"] = act_rect
		return

	if pending.is_empty():
		draw_string(font, Vector2(x, y + 20), "Mencari orderan di sekitar...", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.7, 0.75, 0.8))
		return

	draw_string(font, Vector2(x, y), "ORDER MASUK! [%s]" % str(pending.get("category", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.8, 0.2))
	y += 24
	draw_string(font, Vector2(x, y), "Jemput: " + str(pending.get("merchant_name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	y += 20
	draw_string(font, Vector2(x, y), "Barang: " + str(pending.get("item_name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.85, 0.85, 0.85))
	y += 20
	draw_string(font, Vector2(x, y), "Antar: %s (%dm)" % [str(pending.get("customer_name", "")), int(pending.get("distance", 0))], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	y += 24
	draw_string(font, Vector2(x, y), "Ongkos: Rp %d" % int(pending.get("reward", 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.35, 0.95, 0.45))

	var btn_y := area.end.y - 44
	var half_w := (area.size.x - 28) * 0.5
	var skip_rect := Rect2(x, btn_y, half_w, 34)
	var acc_rect := Rect2(x + half_w + 8, btn_y, half_w, 34)

	draw_rect(skip_rect, Color(0.55, 0.2, 0.2, 1.0), true)
	draw_string(font, Vector2(skip_rect.position.x + 28, btn_y + 22), "LEWATI", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	_btn_rects["SKIP_ORDER"] = skip_rect

	draw_rect(acc_rect, Color(0.1, 0.62, 0.3, 1.0), true)
	draw_string(font, Vector2(acc_rect.position.x + 26, btn_y + 22), "TERIMA", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	_btn_rects["ACCEPT_ORDER"] = acc_rect


func _draw_gear_tab(area: Rect2, font: Font) -> void:
	draw_rect(area, Color(0.12, 0.14, 0.17, 1.0), true)
	var x := area.position.x + 8
	var y := area.position.y + 18

	var tier_txt := str(GameManager.call("get_partner_tier")) if GameManager.has_method("get_partner_tier") else "Mitra Kurir"
	var done_cnt := int(GameManager.get("completed_deliveries")) if GameManager.get("completed_deliveries") != null else 0
	draw_string(font, Vector2(x, y), "%s (%d Order)" % [tier_txt, done_cnt], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.85, 0.3))
	y += 14

	var gears_val: Variant = GameManager.get("gears")
	var owned_val: Variant = GameManager.get("owned_gears")
	if gears_val is Dictionary:
		var gears_dict: Dictionary = gears_val
		var owned_dict: Dictionary = owned_val if owned_val is Dictionary else {}
		for gear_id in gears_dict.keys():
			var g: Dictionary = gears_dict[gear_id]
			var card := Rect2(x, y, area.size.x - 16, 54)
			draw_rect(card, Color(0.18, 0.21, 0.26, 1.0), true)

			draw_string(font, Vector2(x + 6, y + 18), str(g.get("name", gear_id)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
			draw_string(font, Vector2(x + 6, y + 36), str(g.get("desc", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.7, 0.85, 0.75))

			var owned := owned_dict.has(gear_id)
			var btn_r := Rect2(card.end.x - 76, y + 10, 70, 34)
			if owned:
				draw_rect(btn_r, Color(0.25, 0.3, 0.35, 1.0), true)
				draw_string(font, Vector2(btn_r.position.x + 12, y + 31), "DIPAKAI", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.5, 0.9, 0.6))
			else:
				var price_val: int = int(g.get("price", 0))
				var can_buy := int(GameManager.money) >= price_val
				draw_rect(btn_r, Color(0.12, 0.55, 0.28) if can_buy else Color(0.35, 0.22, 0.22), true)
				draw_string(font, Vector2(btn_r.position.x + 8, y + 31), "Rp %dk" % int(price_val / 1000), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
				_btn_rects["BUY_" + str(gear_id)] = btn_r

			y += 60


func _world_x_to_map(wx: float, map_rect: Rect2) -> float:
	var nx := clampf((wx + 75.0) / MAP_WORLD_SIZE, 0.0, 1.0)
	return map_rect.position.x + nx * map_rect.size.x


func _world_z_to_map(wz: float, map_rect: Rect2) -> float:
	var nz := clampf((wz + 75.0) / MAP_WORLD_SIZE, 0.0, 1.0)
	return map_rect.position.y + nz * map_rect.size.y


func _world_to_minimap(world_pos: Vector3, map_rect: Rect2) -> Vector2:
	return Vector2(
		_world_x_to_map(world_pos.x, map_rect),
		_world_z_to_map(world_pos.z, map_rect)
	)
