extends Control

signal closed

@onready var movie: VideoStreamPlayer = $Video
@onready var done: Button = $Continue
@onready var fade: ColorRect = $Fade
var _closing := false


func _ready() -> void:
	Localization.register_ui(self)
	done.pressed.connect(finish)
	movie.finished.connect(finish)
	visibility_changed.connect(_reset)


func play(stream: VideoStream) -> void:
	_closing = false
	show()
	fade.modulate.a = 1.0
	movie.stream = stream
	movie.volume_db = -22.0
	movie.play()
	MusicManager.fade_to_silence(0.75)
	var reveal := create_tween()
	reveal.tween_property(fade, "modulate:a", 0.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	create_tween().tween_property(movie, "volume_db", -10.0, 1.1)
	done.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if visible and not _closing and (event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER])):
		get_viewport().set_input_as_handled()
		finish()


func finish() -> void:
	if not visible or _closing:
		return
	_closing = true
	set_process_unhandled_input(false)
	var audio_fade := create_tween()
	audio_fade.tween_property(movie, "volume_db", -40.0, 0.36)
	var fade_out := create_tween()
	fade_out.tween_property(fade, "modulate:a", 1.0, 0.48).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await fade_out.finished
	movie.stop()
	hide()
	closed.emit()
	set_process_unhandled_input(true)


func _reset() -> void:
	if not visible:
		_closing = false
