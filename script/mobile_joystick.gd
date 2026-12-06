extends Control

const RADIUS := 72.0
const DEAD_ZONE := 10.0

var touch_index := -1
var knob := Vector2.ZERO

func _ready() -> void:
	visible = MobileSettings.mobile_mode
	mouse_filter = Control.MOUSE_FILTER_STOP

func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, RADIUS, Color(0.035, 0.07, 0.10, 0.58))
	draw_arc(center, RADIUS, 0.0, TAU, 48, Color(0.75, 0.85, 0.91, 0.75), 3.0, true)
	draw_circle(center + knob, 31.0, Color(0.77, 0.86, 0.91, 0.82))
	draw_arc(center + knob, 31.0, 0.0, TAU, 32, Color(0.15, 0.28, 0.38, 0.9), 2.0, true)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and touch_index == -1 and get_global_rect().has_point(touch.position):
			touch_index = touch.index
			_update_knob(touch.position)
		elif not touch.pressed and touch.index == touch_index:
			touch_index = -1
			_reset_stick()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == touch_index:
			_update_knob(drag.position)

func _update_knob(screen_position: Vector2) -> void:
	var offset := screen_position - (global_position + size * 0.5)
	knob = offset.limit_length(RADIUS - 8.0)
	MobileSettings.movement = Vector2.ZERO if knob.length() < DEAD_ZONE else knob / (RADIUS - 8.0)
	queue_redraw()

func _reset_stick() -> void:
	knob = Vector2.ZERO
	MobileSettings.movement = Vector2.ZERO
	queue_redraw()

func _exit_tree() -> void:
	MobileSettings.movement = Vector2.ZERO
