extends CanvasLayer

var _stage3_badge: Label
var _stage3_coat_btn: Button
var _stage3_weather_btn: Button


func _ready() -> void:
	call_deferred("_attach_stage3_controls")
	if typeof(GameManager) != TYPE_NIL and GameManager != null:
		if GameManager.has_signal("time_changed"):
			GameManager.time_changed.connect(_on_stage3_time_changed)
		if GameManager.has_signal("weather_changed"):
			GameManager.weather_changed.connect(_on_stage3_weather_changed)
		if GameManager.has_signal("raincoat_changed"):
			GameManager.raincoat_changed.connect(_on_stage3_raincoat_changed)
		if GameManager.has_signal("money_changed"):
			GameManager.money_changed.connect(func(_m: int) -> void: _refresh_stage3_ui())


func _attach_stage3_controls() -> void:
	var host: Control = get_node_or_null("SafeArea") as Control
	if host == null:
		for child in get_children():
			if child is Control and not (child.name.begins_with("CourierPhone") or child.name.begins_with("ActionPopup")):
				host = child
				break
	if host == null:
		return

	var bar := HBoxContainer.new()
	bar.name = "Stage3WeatherStrip"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_left = 1.0
	bar.anchor_right = 1.0
	bar.anchor_top = 0.0
	bar.anchor_bottom = 0.0
	bar.offset_left = -460.0
	bar.offset_right = -12.0
	bar.offset_top = 8.0
	bar.offset_bottom = 38.0
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation", 6)
	host.add_child(bar)

	_stage3_badge = Label.new()
	_stage3_badge.name = "Stage3ClockWeatherLabel"
	_stage3_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage3_badge.add_theme_font_size_override("font_size", 13)
	bar.add_child(_stage3_badge)

	_stage3_coat_btn = Button.new()
	_stage3_coat_btn.name = "Stage3RaincoatBtn"
	_stage3_coat_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage3_coat_btn.pressed.connect(_on_coat_pressed)
	bar.add_child(_stage3_coat_btn)

	_stage3_weather_btn = Button.new()
	_stage3_weather_btn.name = "Stage3WeatherBtn"
	_stage3_weather_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage3_weather_btn.pressed.connect(func() -> void:
		if typeof(GameManager) != TYPE_NIL and GameManager != null and GameManager.has_method("toggle_rain_weather"):
			GameManager.toggle_rain_weather()
	)
	bar.add_child(_stage3_weather_btn)

	_refresh_stage3_ui()


func _format_clock(hour_val: float) -> String:
	var wrapped := fmod(hour_val, 24.0)
	if wrapped < 0.0:
		wrapped += 24.0
	var hh := int(floor(wrapped))
	var mm := int(floor((wrapped - float(hh)) * 60.0))
	return "%02d:%02d" % [hh, mm]


func _refresh_stage3_ui() -> void:
	if typeof(GameManager) == TYPE_NIL or GameManager == null:
		return
	if _stage3_badge != null:
		var clk := _format_clock(float(GameManager.get("hour_float")))
		var period := str(GameManager.get("time_of_day")).capitalize()
		var raining := bool(GameManager.call("is_raining")) if GameManager.has_method("is_raining") else false
		var w_txt := "HUJAN +30%" if raining else "CERAH"
		_stage3_badge.text = "%s (%s) | %s" % [clk, period, w_txt]

	if _stage3_coat_btn != null:
		var owned := bool(GameManager.get("has_raincoat"))
		var wearing := bool(GameManager.get("is_wearing_raincoat"))
		var money_val := int(GameManager.get("money"))
		if not owned:
			_stage3_coat_btn.text = "Jas Hujan Rp18rb"
			_stage3_coat_btn.disabled = money_val < 18000
		else:
			_stage3_coat_btn.disabled = false
			_stage3_coat_btn.text = "Lepas Jas [R]" if wearing else "Pakai Jas [R]"

	if _stage3_weather_btn != null:
		var raining := bool(GameManager.call("is_raining")) if GameManager.has_method("is_raining") else false
		_stage3_weather_btn.text = "Hujan" if raining else "Cerah"


func _on_coat_pressed() -> void:
	if typeof(GameManager) == TYPE_NIL or GameManager == null:
		return
	if not bool(GameManager.get("has_raincoat")):
		if GameManager.has_method("buy_raincoat"):
			GameManager.call("buy_raincoat", 18000)
	elif GameManager.has_method("toggle_raincoat"):
		GameManager.call("toggle_raincoat")
	_refresh_stage3_ui()


func _on_stage3_time_changed(_period: String, _hour: float) -> void:
	_refresh_stage3_ui()


func _on_stage3_weather_changed(_weather: String, _mult: float) -> void:
	_refresh_stage3_ui()


func _on_stage3_raincoat_changed(_owned: bool, _wearing: bool) -> void:
	_refresh_stage3_ui()
