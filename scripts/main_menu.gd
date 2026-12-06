extends Control

const ARENA := preload("res://scenes/arena.tscn")

@onready var actions: Control = $Actions
@onready var options: ColorRect = $OptionsOverlay
@onready var controls: ColorRect = $ControlsOverlay
@onready var credits: ColorRect = $CreditsOverlay

var opened: ColorRect
var opener: Button
var transitioning := false


func _ready() -> void:
	$Actions/Start.grab_focus()
	var volume: HSlider = $OptionsOverlay/Panel/Content/Volume
	volume.set_value_no_signal(db_to_linear(AudioServer.get_bus_volume_db(0)))
	var fullscreen: CheckButton = $OptionsOverlay/Panel/Content/Fullscreen
	fullscreen.set_pressed_no_signal(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and opened != null:
		_on_back()
	elif event.is_action_pressed("ui_accept") and opened == null:
		_on_start()


func _on_start() -> void:
	start_arena(not GameSettings.tutorial_completed)


func _on_tutorial() -> void:
	start_arena(true)


func start_arena(show_training: bool) -> void:
	if transitioning:
		return
	transitioning = true
	open_arena.call_deferred(show_training)


func open_arena(show_training: bool) -> void:
	var tree := get_tree()
	var arena := ARENA.instantiate()
	arena.get_node("Game").start_in_training = show_training
	tree.root.add_child(arena)
	tree.current_scene = arena
	queue_free()


func show_panel(panel: ColorRect, button: Button, first_focus: Control) -> void:
	opener = button
	opened = panel
	for item in actions.get_children():
		if item is Button:
			item.focus_mode = Control.FOCUS_NONE
	opened.show()
	first_focus.grab_focus()


func _on_options() -> void:
	show_panel(options, $Actions/Options, $OptionsOverlay/Panel/Content/Volume)


func _on_controls() -> void:
	show_panel(controls, $Actions/Controls, $ControlsOverlay/Panel/Content/Back)


func _on_credits() -> void:
	show_panel(credits, $Actions/Credits, $CreditsOverlay/Panel/Back)


func _on_back() -> void:
	if opened == null:
		return
	opened.hide()
	opened = null
	for item in actions.get_children():
		if item is Button:
			item.focus_mode = Control.FOCUS_ALL
	opener.grab_focus()


func _on_exit() -> void:
	get_tree().quit()


func _on_volume(value: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, value)))


func _on_fullscreen(enabled: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED)

