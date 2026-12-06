extends Node2D

var frames: RefCounted
var actor := "hero"
var clip := "idle"
var sprite_size := 0.59
var direction := 1.0
var tint := Color.WHITE
var animated_sprite: AnimatedSprite2D


func _ready() -> void:
	animated_sprite = AnimatedSprite2D.new()
	animated_sprite.name = "AnimatedSprite2D"
	animated_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	animated_sprite.offset = Vector2(0, -76)
	add_child(animated_sprite)
	_sync_animation()


func present(next_clip: String, duration: float, facing: float, color: Color, reverse: bool = false) -> void:
	var changed := clip != next_clip
	clip = next_clip
	direction = facing
	tint = color
	if frames != null and (animated_sprite.sprite_frames == null or not animated_sprite.sprite_frames.has_animation(StringName(clip))):
		animated_sprite.sprite_frames = frames.sprite_frames_for(actor)
		changed = true
	if changed:
		animated_sprite.speed_scale = 1.0 / maxf(duration, 0.04)
		if reverse:
			animated_sprite.play_backwards(StringName(clip))
		else:
			animated_sprite.play(StringName(clip))
	animated_sprite.flip_h = direction * (-1.0 if actor == "santa" else 1.0) < 0.0
	animated_sprite.scale = Vector2.ONE * sprite_size
	animated_sprite.modulate = tint
	queue_redraw()


func _draw() -> void:
	if frames == null:
		return
	draw_set_transform(Vector2(0, 3), 0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, sprite_size * 39.0, Color(0.048, 0.15, 0.25, 0.36), true, -1, true)
	draw_set_transform(Vector2.ZERO)


func _sync_animation() -> void:
	if frames == null or animated_sprite == null:
		return
	animated_sprite.sprite_frames = frames.sprite_frames_for(actor)
	animated_sprite.play(StringName(clip))
