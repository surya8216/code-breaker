extends Control
## Left-side mobile virtual joystick with adjustable scale and custom ring rendering.

signal joystick_moved(direction: Vector2)

@export var max_radius: float = 72.0

var _touch_index: int = -1
var _center: Vector2 = Vector2.ZERO
var _knob_offset: Vector2 = Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_recompute_center()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_recompute_center()

func _recompute_center() -> void:
	_center = size * 0.5

func apply_size_scale(scale_val: float) -> void:
	var base := 160.0 * clampf(scale_val, 0.75, 1.5)
	custom_minimum_size = Vector2(base, base)
	max_radius = base * 0.42
	_recompute_center()
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _touch_index == -1:
			_touch_index = touch.index
			_update_knob(touch.position)
		elif not touch.pressed and touch.index == _touch_index:
			_reset_knob()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			_update_knob(drag.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_touch_index = 99
				_update_knob(mb.position)
			elif _touch_index == 99:
				_reset_knob()
	elif event is InputEventMouseMotion and _touch_index == 99:
		_update_knob((event as InputEventMouseMotion).position)

func _update_knob(local_pos: Vector2) -> void:
	var delta := local_pos - _center
	if delta.length() > max_radius:
		delta = delta.normalized() * max_radius
	_knob_offset = delta
	var norm := delta / maxf(max_radius, 1.0)
	emit_signal("joystick_moved", norm)
	queue_redraw()

func _reset_knob() -> void:
	_touch_index = -1
	_knob_offset = Vector2.ZERO
	emit_signal("joystick_moved", Vector2.ZERO)
	queue_redraw()

func _draw() -> void:
	var c := _center
	draw_circle(c, max_radius, Color(0.10, 0.16, 0.28, 0.45))
	draw_arc(c, max_radius, 0.0, TAU, 40, Color(0.22, 0.74, 0.97, 0.75), 3.0)
	draw_circle(c + _knob_offset, max_radius * 0.40, Color(0.22, 0.74, 0.97, 0.85))
