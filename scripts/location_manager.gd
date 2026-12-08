extends Node

@onready var warkop_zone: Area3D = $"../WarkopZone"
@onready var shop_zone: Area3D = $"../ShopZone"
@onready var player: CharacterBody3D = $"../Player"

var _popup_layer: CanvasLayer
var _panel: PanelContainer
var _title_lbl: Label
var _desc_lbl: Label
var _list_box: VBoxContainer


func _ready() -> void:
	_build_location_ui()

	if warkop_zone and not warkop_zone.body_entered.is_connected(_on_warkop_entered):
		warkop_zone.body_entered.connect(_on_warkop_entered)
	if shop_zone and not shop_zone.body_entered.is_connected(_on_shop_entered):
		shop_zone.body_entered.connect(_on_shop_entered)


func _build_location_ui() -> void:
	_popup_layer = CanvasLayer.new()
	_popup_layer.layer = 20
	add_child(_popup_layer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_layer.add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(360, 0)
	_panel.visible = false
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	_panel.add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	margin.add_child(root_vbox)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_vbox.add_child(_title_lbl)

	_desc_lbl = Label.new()
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_vbox.add_child(_desc_lbl)

	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 6)
	root_vbox.add_child(_list_box)

	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.pressed.connect(func(): _panel.visible = false)
	root_vbox.add_child(close_btn)


func _clear_list() -> void:
	for child in _list_box.get_children():
		child.queue_free()


func _on_warkop_entered(body: Node3D) -> void:
	if body != player:
		return
	_open_warkop_menu()


func _on_shop_entered(body: Node3D) -> void:
	if body != player:
		return
	_open_shop_menu()


func _open_warkop_menu() -> void:
	_clear_list()
	_title_lbl.text = "Warkop Bang Jali"
	_desc_lbl.text = "Istirahat sejenak, pulihkan stamina dan redakan stres jalanan."

	var items: Array[Dictionary] = [
		{"name": "Es Teh Manis (Rp 3.000)", "cost": 3000, "stam": 25.0, "stress": 10.0},
		{"name": "Kopi Hitam & Gorengan (Rp 6.000)", "cost": 6000, "stam": 50.0, "stress": 20.0},
		{"name": "Indomie Telur Kornet (Rp 12.000)", "cost": 12000, "stam": 100.0, "stress": 40.0}
	]

	for item in items:
		var btn := Button.new()
		btn.text = "%s\n+%.0f Stamina | -%.0f Stres" % [item["name"], item["stam"], item["stress"]]
		btn.disabled = GameManager.money < int(item["cost"])
		btn.pressed.connect(func():
			if GameManager.spend_money(int(item["cost"])):
				GameManager.restore_stamina(float(item["stam"]))
				GameManager.reduce_stress(float(item["stress"]))
				_open_warkop_menu()
		)
		_list_box.add_child(btn)

	_panel.visible = true


func _open_shop_menu() -> void:
	_clear_list()
	_title_lbl.text = "Dealer & Bengkel Pademangan"
	var coat_status := "Dipakai" if GameManager.is_wearing_raincoat else ("Dimiliki" if GameManager.has_raincoat else "Belum Punya")
	_desc_lbl.text = "Saldo: Rp %d | Kondisi: %d%% | Jas Hujan: %s" % [
		GameManager.money, int(GameManager.vehicle_condition), coat_status
	]

	# 1. Layanan Bengkel (Bensin & Servis)
	var current_v: Dictionary = GameManager.vehicles.get(GameManager.current_vehicle_id, {})
	if current_v.get("uses_fuel", false):
		var fuel_btn := Button.new()
		fuel_btn.text = "Isi Bensin Penuh (Rp 15.000) — Bensin: %d%%" % int(GameManager.fuel)
		fuel_btn.disabled = GameManager.money < 15000 or GameManager.fuel >= 99.0
		fuel_btn.pressed.connect(func():
			if GameManager.spend_money(15000):
				GameManager.refill_fuel(100.0)
				_open_shop_menu()
		)
		_list_box.add_child(fuel_btn)

	if GameManager.current_vehicle_id != "jalan_kaki":
		var repair_btn := Button.new()
		repair_btn.text = "Servis & Tambal Ban (Rp 20.000) — Kondisi: %d%%" % int(GameManager.vehicle_condition)
		repair_btn.disabled = GameManager.money < 20000 or GameManager.vehicle_condition >= 99.0
		repair_btn.pressed.connect(func():
			if GameManager.spend_money(20000):
				GameManager.modify_vehicle_condition(100.0)
				_open_shop_menu()
		)
		_list_box.add_child(repair_btn)

	# 2. Jas Hujan Ponco (Tahap 3)
	var raincoat_btn := Button.new()
	if not GameManager.has_raincoat:
		raincoat_btn.text = "Beli Jas Hujan Ponco (Rp 18.000)"
		raincoat_btn.disabled = GameManager.money < 18000
		raincoat_btn.pressed.connect(func():
			if GameManager.buy_raincoat(18000):
				_open_shop_menu()
		)
	else:
		var wear_label := "Lepas Jas Hujan" if GameManager.is_wearing_raincoat else "Pakai Jas Hujan"
		raincoat_btn.text = "Jas Hujan Ponco — %s" % wear_label
		raincoat_btn.pressed.connect(func():
			GameManager.toggle_raincoat()
			_open_shop_menu()
		)
	_list_box.add_child(raincoat_btn)

	# 3. Item Keamanan Kendaraan (Gembok Anti-Maling)
	var lock_owned := GameManager.has_item("gembok")
	var lock_btn := Button.new()
	lock_btn.text = "Gembok Cakram Anti-Maling [TERPASANG]" if lock_owned else "Beli Gembok Cakram (Rp 45.000)"
	lock_btn.disabled = lock_owned or GameManager.money < 45000
	lock_btn.pressed.connect(func():
		if GameManager.spend_money(45000):
			GameManager.add_item("gembok", 1)
			_open_shop_menu()
	)
	_list_box.add_child(lock_btn)

	# 4. Daftar Kendaraan Kurir
	for v_id in GameManager.vehicle_order:
		if not GameManager.vehicles.has(v_id):
			continue
		var v: Dictionary = GameManager.vehicles[v_id]
		var unlocked := GameManager.is_vehicle_unlocked(v_id)
		var equipped := GameManager.current_vehicle_id == v_id
		var cap: int = int(v.get("capacity", 1))

		var btn := Button.new()
		if equipped:
			btn.text = "%s (%d Slot) — [SEDANG DIPAKAI]" % [v["name"], cap]
			btn.disabled = true
		elif unlocked:
			btn.text = "%s (%d Slot) — Pakai Kendaraan" % [v["name"], cap]
			btn.pressed.connect(func():
				GameManager.equip_vehicle(v_id)
				_open_shop_menu()
			)
		else:
			var price: int = int(v["price"])
			btn.text = "Beli %s (%d Slot) — Rp %d" % [v["name"], cap, price]
			btn.disabled = GameManager.money < price
			btn.pressed.connect(func():
				if GameManager.buy_or_equip_vehicle(v_id):
					_open_shop_menu()
			)
		_list_box.add_child(btn)

	_panel.visible = true
