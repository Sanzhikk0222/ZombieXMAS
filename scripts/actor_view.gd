extends Node2D

var frames: RefCounted
var actor := "hero"
var clip := "idle"
var frame_progress := 0.0
var sprite_size := 0.59
var direction := 1.0
const SNOWMAN := preload("res://art/animations/snowman.png")

var tint := Color.WHITE
var swap_dip := 0.0


func present(next_clip: String, progress: float, facing: float, color: Color) -> void:
	clip = next_clip
	frame_progress = progress
	direction = facing
	tint = color
	queue_redraw()


func _draw() -> void:
	if frames == null:
		return
	draw_set_transform(Vector2(0, 3), 0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, sprite_size * 39.0, Color(0.048, 0.15, 0.25, 0.36), true, -1, true)
	draw_set_transform(Vector2.ZERO)
	if actor == "snowman":
		draw_snowman()
		return
	var orientation := -1.0 if actor == "santa" else 1.0
	var pose := clip
	var offset := Vector2(direction * swap_dip * -4, swap_dip * 10)
	if actor == "santa":
		match clip:
			"comets":
				pose = "ice"
				offset.y = -sin(frame_progress * PI) * 5.0
			"gale", "shards":
				pose = "snowball"
				offset.x = -sin(frame_progress * TAU) * 8 * direction
			"summon":
				pose = "ice"
				offset.y = -sin(frame_progress * PI) * 12.0
				draw_summon_aura()
	frames.paint(self, actor, pose, offset, sprite_size * (1.0 - swap_dip * 0.04), direction * orientation, frame_progress, tint)


func draw_summon_aura() -> void:
	var at := Vector2(0, -82)
	var color := Color(0.85, 0.66, 1.0, sin(frame_progress * PI) * 0.66)
	draw_arc(at, 44, frame_progress * TAU, frame_progress * TAU + TAU * 0.78, 36, color, 2.0, true)
	for index in 6:
		var spark := Vector2.from_angle(index * TAU / 6.0 + frame_progress * TAU) * (44.0 + 7 * sin(index + frame_progress * TAU))
		draw_circle(at + spark, 3, color)


func draw_snowman() -> void:
	var angle := 0.0
	var bounce := 0.0
	var squash := Vector2.ONE
	var stance := sin(frame_progress * TAU)
	match clip:
		"idle":
			squash.y += stance * 0.018
		"walk":
			angle = 0.05 * stance * direction
			bounce = -absf(stance) * 4.5
		"rush":
			angle = (0.22 * smoothstep(0.27, 0.65, frame_progress) - 0.07) * direction
			squash = Vector2(1.07, 0.94)
		"stomp":
			bounce = -16.0 * sin(clampf(frame_progress / 0.69, 0, 1) * PI)
			squash.y += -0.16 * (smoothstep(0.67, 0.73, frame_progress) - smoothstep(0.74, 0.95, frame_progress))
		"shards":
			angle = 0.13 * stance * direction
			squash.y += absf(stance) * 0.04
	var size := Vector2(141, 133) * (sprite_size / 0.78)
	draw_set_transform(Vector2(0, bounce), angle, Vector2(direction * squash.x, squash.y))
	draw_texture_rect(SNOWMAN, Rect2(Vector2(-size.x * 0.53, -size.y + 5), size), false, tint)
	draw_set_transform(Vector2.ZERO)
