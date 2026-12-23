extends Control
## Right-side touch drag pad for smooth first-person camera look.

signal look_dragged(delta_px: Vector2)

var _active_touch: int = -1
var _mouse_dragging: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS

func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _active_touch == -1:
			_active_touch = t.index
		elif not t.pressed and t.index == _active_touch:
			_active_touch = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _active_touch:
			emit_signal("look_dragged", d.relative)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse_dragging = mb.pressed
	elif event is InputEventMouseMotion and _mouse_dragging:
		emit_signal("look_dragged", (event as InputEventMouseMotion).relative)
