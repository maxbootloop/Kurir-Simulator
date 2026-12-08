extends CanvasLayer

# --- Referensi Node TopBar ---
@onready var money_label: Label = $TopBar/MarginContainer/HBoxContainer/MoneyLabel
@onready var vehicle_label: Label = $TopBar/MarginContainer/HBoxContainer/VehicleLabel
@onready var stamina_bar: ProgressBar = $TopBar/MarginContainer/HBoxContainer/StaminaBar
@onready var stress_bar: ProgressBar = $TopBar/MarginContainer/HBoxContainer/StressBar
@onready var task_label: Label = $TopBar/MarginContainer/HBoxContainer/TaskLabel
# --- Referensi Node EventPopup ---
@onready var event_popup: PanelContainer = $EventPopup
@onready var title_label: Label = $EventPopup/MarginContainer/VBoxContainer/TitleLabel
@onready var desc_label: RichTextLabel = $EventPopup/MarginContainer/VBoxContainer/DescLabel
@onready var choices_box: VBoxContainer = $EventPopup/MarginContainer/VBoxContainer/ChoicesBox
@onready var outcome_label: Label = $EventPopup/MarginContainer/VBoxContainer/OutcomeLabel
@onready var close_button: Button = $EventPopup/MarginContainer/VBoxContainer/CloseButton

var _env_label: Label
var _raincoat_btn: Button
var _weather_btn: Button
var _pickup_btn: Button


func _ready() -> void:
	event_popup.visible = false
	close_button.pressed.connect(_on_close_button_pressed)
	_build_stage3_topbar_controls()

	if GameManager.has_signal("stats_changed"):
		GameManager.stats_changed.connect(_refresh_hud)
	if GameManager.has_signal("money_changed"):
		GameManager.money_changed.connect(func(_m: int) -> void: _refresh_hud())
	if GameManager.has_signal("stamina_changed"):
		GameManager.stamina_changed.connect(func(_s: float) -> void: _refresh_hud())
	if GameManager.has_signal("stress_changed"):
		GameManager.stress_changed.connect(func(_st: float) -> void: _refresh_hud())
	if GameManager.has_signal("vehicle_changed"):
		GameManager.vehicle_changed.connect(func(_data): _refresh_hud())
	if GameManager.has_signal("delivery_updated"):
		GameManager.delivery_updated.connect(func(status_text: String, _target: Node3D):
			if task_label:
				task_label.text = status_text
			_refresh_pickup_button()
		)
	if GameManager.has_signal("cargo_picked_up"):
		GameManager.cargo_picked_up.connect(func(_ord: Dictionary) -> void: _refresh_pickup_button())
	if GameManager.has_signal("delivery_completed"):
		GameManager.delivery_completed.connect(func(_sum: Dictionary) -> void: _refresh_pickup_button())
	if GameManager.has_signal("time_changed"):
		GameManager.time_changed.connect(func(_p: String, _h: float) -> void: _refresh_stage3_controls())
	if GameManager.has_signal("weather_changed"):
		GameManager.weather_changed.connect(_on_stage3_weather_changed)
	if GameManager.has_signal("raincoat_changed"):
		GameManager.raincoat_changed.connect(func(_has: bool, _wear: bool) -> void: _refresh_stage3_controls())

	if typeof(EventManager) != TYPE_NIL and EventManager != null and EventManager.has_signal("event_triggered"):
		EventManager.event_triggered.connect(_on_event_triggered)

	_refresh_hud()


func _build_stage3_topbar_controls() -> void:
	var hbox: Node = get_node_or_null("TopBar/MarginContainer/HBoxContainer")
	if hbox == null:
		return

	_pickup_btn = Button.new()
	_pickup_btn.name = "Stage3PickupDeliverBtn"
	_pickup_btn.pressed.connect(_on_pickup_deliver_pressed)
	hbox.add_child(_pickup_btn)

	_env_label = Label.new()
	_env_label.name = "Stage3EnvLabel"
	_env_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_env_label)

	_raincoat_btn = Button.new()
	_raincoat_btn.name = "Stage3RaincoatBtn"
	_raincoat_btn.pressed.connect(_on_raincoat_pressed)
	hbox.add_child(_raincoat_btn)

	_weather_btn = Button.new()
	_weather_btn.name = "Stage3WeatherBtn"
	_weather_btn.pressed.connect(func() -> void:
		if GameManager.has_method("toggle_rain_weather"):
			GameManager.toggle_rain_weather()
	)
	hbox.add_child(_weather_btn)

	_refresh_stage3_controls()
	_refresh_pickup_button()


func _refresh_pickup_button() -> void:
	if _pickup_btn == null:
		return
	var active_val: Variant = GameManager.get("active_orders")
	var has_orders := active_val is Array and (active_val as Array).size() > 0
	var picked := bool(GameManager.get("is_package_picked_up")) if GameManager.get("is_package_picked_up") != null else false
	if not has_orders:
		_pickup_btn.text = "Jemput/Antar"
		_pickup_btn.disabled = true
	else:
		_pickup_btn.disabled = false
		_pickup_btn.text = "Antar Paket" if picked else "Jemput Paket"


func _on_pickup_deliver_pressed() -> void:
	var msg := ""
	if GameManager.has_method("trigger_pickup_or_delivery"):
		msg = str(GameManager.call("trigger_pickup_or_delivery"))
	if task_label != null and msg != "":
		task_label.text = msg
	_refresh_hud()
	_refresh_pickup_button()


func _format_clock(hour_val: float) -> String:
	var wrapped := fmod(hour_val, 24.0)
	if wrapped < 0.0:
		wrapped += 24.0
	var hh := int(floor(wrapped))
	var mm := int(floor((wrapped - float(hh)) * 60.0))
	return "%02d:%02d" % [hh, mm]


func _refresh_stage3_controls() -> void:
	if _env_label != null:
		var clk := _format_clock(float(GameManager.get("hour_float"))) if GameManager.get("hour_float") != null else "10:00"
		var period := str(GameManager.get("time_of_day")).capitalize() if GameManager.get("time_of_day") != null else "Siang"
		var raining := bool(GameManager.call("is_raining")) if GameManager.has_method("is_raining") else false
		var w_txt := "HUJAN +30%" if raining else "CERAH"
		_env_label.text = " | %s (%s) | %s" % [clk, period, w_txt]

	if _raincoat_btn != null:
		var owned := bool(GameManager.get("has_raincoat")) if GameManager.get("has_raincoat") != null else false
		var wearing := bool(GameManager.get("is_wearing_raincoat")) if GameManager.get("is_wearing_raincoat") != null else false
		if not owned:
			_raincoat_btn.text = "Jas Hujan Rp18rb"
			_raincoat_btn.disabled = int(GameManager.money) < 18000
		else:
			_raincoat_btn.disabled = false
			_raincoat_btn.text = "Lepas Jas [R]" if wearing else "Pakai Jas [R]"

	if _weather_btn != null:
		var raining := bool(GameManager.call("is_raining")) if GameManager.has_method("is_raining") else false
		_weather_btn.text = "Hujan" if raining else "Cerah"


func _on_raincoat_pressed() -> void:
	var owned := bool(GameManager.get("has_raincoat")) if GameManager.get("has_raincoat") != null else false
	if not owned and GameManager.has_method("buy_raincoat"):
		GameManager.call("buy_raincoat", 18000)
	elif owned and GameManager.has_method("toggle_raincoat"):
		GameManager.call("toggle_raincoat")
	_refresh_stage3_controls()


func _on_stage3_weather_changed(weather: String, surge_multiplier: float) -> void:
	_refresh_stage3_controls()
	if task_label != null:
		if weather == "hujan":
			var pct := int(round((surge_multiplier - 1.0) * 100.0))
			task_label.text = "Cuaca Hujan! Tarif +%d%% aktif" % pct
		else:
			task_label.text = "Cuaca Cerah. Tarif normal"


func _refresh_hud() -> void:
	money_label.text = "Uang: Rp %d" % GameManager.money

	var veh_data: Dictionary = GameManager.vehicles.get(GameManager.current_vehicle_id, {})
	var veh_name: String = str(veh_data.get("name", "Jalan Kaki"))
	vehicle_label.text = "Mode: %s" % veh_name

	stamina_bar.max_value = GameManager.max_stamina
	stamina_bar.value = GameManager.stamina

	stress_bar.max_value = GameManager.max_stress
	stress_bar.value = GameManager.stress

	_refresh_stage3_controls()
	_refresh_pickup_button()


func _on_event_triggered(event_data: Dictionary) -> void:
	title_label.text = str(event_data.get("title", "Kejadian Jalanan!"))
	desc_label.text = str(event_data.get("description", ""))
	outcome_label.visible = false
	close_button.visible = false

	for child in choices_box.get_children():
		child.queue_free()

	var choices: Array = event_data.get("choices", [])
	for choice in choices:
		var btn := Button.new()
		var choice_id: String = str(choice.get("id", ""))
		var choice_text: String = str(choice.get("text", "Pilih"))

		var check := EventManager.can_select_choice(choice)
		if bool(check["allowed"]):
			btn.text = choice_text
			btn.disabled = false
			btn.pressed.connect(_on_choice_selected.bind(choice_id))
		else:
			btn.text = "%s [%s]" % [choice_text, str(check["reason"])]
			btn.disabled = true

		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		choices_box.add_child(btn)

	event_popup.visible = true


func _on_choice_selected(choice_id: String) -> void:
	var result := EventManager.select_choice(choice_id)
	if not bool(result.get("success", false)):
		return

	for child in choices_box.get_children():
		if child is Button:
			child.disabled = true

	outcome_label.text = str(result.get("outcome_text", "Kejadian selesai."))
	outcome_label.visible = true
	close_button.visible = true


func _on_close_button_pressed() -> void:
	event_popup.visible = false
