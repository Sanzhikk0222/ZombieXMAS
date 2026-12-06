extends Node2D

signal step_printed

const STEP_LENGTH := 26.0
const LIFETIME := 4.8
const MAX_PRINTS := 48
const SOLE := Rect2(-6, -3, 12, 7)
const TOE := Rect2(4, -2, 4, 5)
const HEEL := Rect2(-5, -2, 3, 5)

class Print:
	var at: Vector2
	var angle: float
	var born: float

var prints: Array[Print] = []
var stride := 0.0
var left_step := true
var elapsed := 0.0


func _process(delta: float) -> void:
	if prints.is_empty():
		return
	elapsed += delta
	while not prints.is_empty() and elapsed - prints[0].born >= LIFETIME:
		prints.pop_front()
	queue_redraw()


func track_travel(from: Vector2, to: Vector2, snow: bool) -> void:
	var travel := to - from
	if not snow:
		stride = 0.0
		return
	if travel.is_zero_approx():
		return
	var distance := travel.length()
	var direction := travel / distance
	var step := STEP_LENGTH - stride
	while step <= distance:
		var print_mark := Print.new()
		var foot := 1.0 if left_step else -1.0
		print_mark.at = to_local(from + direction * step + direction.orthogonal() * (4.4 * foot))
		print_mark.angle = direction.angle() + foot * 0.095
		print_mark.born = elapsed
		prints.append(print_mark)
		if prints.size() > MAX_PRINTS:
			prints.pop_front()
		left_step = not left_step
		step_printed.emit()
		step += STEP_LENGTH
	stride = fposmod(stride + distance, STEP_LENGTH)


func clear() -> void:
	prints.clear()
	stride = 0.0
	left_step = true
	queue_redraw()


func _draw() -> void:
	for print_mark in prints:
		var alpha := 1.0 - smoothstep(0.35, LIFETIME, elapsed - print_mark.born)
		draw_set_transform(print_mark.at, print_mark.angle)
		draw_rect(Rect2(-6, -3, 14, 8), Color(0.78, 0.91, 0.99, alpha * 0.51))
		draw_rect(SOLE, Color(0.19, 0.37, 0.49, alpha * 0.68))
		draw_rect(TOE, Color(0.20, 0.39, 0.51, alpha * 0.68))
		draw_rect(HEEL, Color(0.72, 0.89, 0.96, alpha * 0.50))
	draw_set_transform(Vector2.ZERO)
