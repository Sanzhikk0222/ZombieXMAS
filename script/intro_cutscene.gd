extends Control

const ARENA_SCENE: PackedScene = preload("res://scenes/arena.tscn")

@export var training_mode := false

@onready var video: VideoStreamPlayer = $OverlayLayer/Frame/Video
@onready var backdrop: ColorRect = $OverlayLayer/Frame/Backdrop
@onready var fade: ColorRect = $OverlayLayer/Frame/Fade
@onready var skip_button: Button = $OverlayLayer/Frame/Skip

var _leaving := false


func _ready() -> void:
	Localization.register_ui(self)
	video.finished.connect(_finish)
	skip_button.pressed.connect(_finish)
	video.volume_db = -23.0
	video.play()
	var reveal := create_tween()
	reveal.tween_property(fade, "modulate:a", 0.0, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	create_tween().tween_property(video, "volume_db", -10.0, 1.1)


func _unhandled_input(event: InputEvent) -> void:
	if _leaving:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER]):
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _leaving:
		return
	_leaving = true
	set_process_unhandled_input(false)
	var fade_tween := create_tween()
	fade_tween.tween_property(fade, "modulate:a", 1.0, 0.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	var audio_tween := create_tween()
	audio_tween.tween_property(video, "volume_db", -40.0, 0.36)
	await fade_tween.finished
	video.stop()
	video.hide()
	backdrop.hide()
	skip_button.hide()
	var tree := get_tree()
	var arena := ARENA_SCENE.instantiate()
	arena.get_node("Game").start_in_training = training_mode
	tree.root.add_child(arena)
	tree.current_scene = arena
	tree.root.move_child(self, tree.root.get_child_count() - 1)
	MusicManager.play_arena(1.35)
	var uncover := create_tween()
	uncover.tween_property(fade, "modulate:a", 0.0, 0.70).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await uncover.finished
	queue_free()
