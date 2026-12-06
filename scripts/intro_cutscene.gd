extends Control

@onready var video: VideoStreamPlayer = $Video
@onready var fade: ColorRect = $Fade

var transition_started: bool = false


func _ready() -> void:
	video.finished.connect(_on_video_finished)
	video.play()
	var intro_fade := create_tween()
	intro_fade.tween_property(fade, "color:a", 0.0, 0.75)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	var enter_pressed: bool = event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER]
	if event.is_action_pressed("ui_accept") or enter_pressed:
		finish_intro()


func _on_video_finished() -> void:
	finish_intro()


func finish_intro() -> void:
	if transition_started:
		return
	transition_started = true
	video.stop()
	var outro_fade := create_tween()
	outro_fade.tween_property(fade, "color:a", 1.0, 0.55)
	await outro_fade.finished
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
