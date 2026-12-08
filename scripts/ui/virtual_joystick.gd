extends Control

@export var max_radius: float = 55.0
@export var deadzone: float = 0.15

@onready var base: Panel = $Base
@onready var knob: Panel = $Base/Knob

var output: Vector2 = Vector2.ZERO
var is_pressed: bool = false
var touch_index: int = -1


func _ready() -> void:
	_reset_knob()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and touch_index == -1:
			touch_index = event.index
			is_pressed = true
			_update_joystick(event.position)
			accept_event()
		elif not event.pressed and event.index == touch_index:
			_reset_knob()
			accept_event()

	elif event is InputEventScreenDrag and event.index == touch_index:
		_update_joystick(event.position)
		accept_event()

	# Dukungan klik & tarik mouse untuk pengujian langsung di PC
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			is_pressed = true
			_update_joystick(event.position)
			accept_event()
		else:
			_reset_knob()
			accept_event()

	elif event is InputEventMouseMotion and is_pressed and touch_index == -1:
		_update_joystick(event.position)
		accept_event()


func _update_joystick(local_pos: Vector2) -> void:
	var center := size * 0.5
	var offset := local_pos - center
	var distance := offset.length()

	if distance > max_radius:
		offset = offset.normalized() * max_radius

	knob.position = center + offset - (knob.size * 0.5)

	var raw_vector := offset / max_radius
	if raw_vector.length() < deadzone:
		output = Vector2.ZERO
	else:
		output = raw_vector


func _reset_knob() -> void:
	is_pressed = false
	touch_index = -1
	output = Vector2.ZERO
	if knob:
		knob.position = (size * 0.5) - (knob.size * 0.5)
