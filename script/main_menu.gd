extends Control

const INTRO := preload("res://scenes/intro_cutscene.tscn")

@onready var actions: Control = $Actions
@onready var options: ColorRect = $OptionsOverlay
@onready var controls: ColorRect = $ControlsOverlay
@onready var credits: ColorRect = $CreditsOverlay
@onready var story: Label = $CreditsOverlay/Panel/Story

var opened: ColorRect
var opener: Button
var transitioning := false

func _ready() -> void:
	Localization.language_changed.connect(_update_about_text)
	Localization.register_ui(self)
	MusicManager.play_menu(0.9)
	_update_about_text(Localization.current_locale)
	var volume: HSlider = $OptionsOverlay/Panel/Content/Volume
	volume.set_value_no_signal(db_to_linear(AudioServer.get_bus_volume_db(0)))
	var fullscreen: CheckButton = $OptionsOverlay/Panel/Content/Fullscreen
	fullscreen.set_pressed_no_signal(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
	var language: OptionButton = $OptionsOverlay/Panel/Content/LanguageRow/Language
	language.add_item("Русский")
	language.set_item_metadata(0, "ru")
	language.add_item("Қазақша")
	language.set_item_metadata(1, "kk")
	language.add_item("English")
	language.set_item_metadata(2, "en")
	language.select(Localization.LANGUAGES.find(Localization.current_locale))
	language.item_selected.connect(_on_language_selected)
	_show_device_picker()


func _show_device_picker() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.015, 0.025, 0.045, 0.84)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(shade)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-220, -115)
	panel.size = Vector2(440, 230)
	panel.theme = theme
	shade.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	var locale := Localization.current_locale
	var title := Label.new()
	title.text = {"ru": "Выбери устройство", "kk": "Құрылғыны таңдаңыз", "en": "Choose your device"}.get(locale, "Выбери устройство")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	column.add_child(title)
	var computer := Button.new()
	computer.text = {"ru": "Компьютер", "kk": "Компьютер", "en": "Computer"}.get(locale, "Компьютер")
	computer.custom_minimum_size.y = 56
	computer.pressed.connect(func() -> void: _select_device(false, layer))
	column.add_child(computer)
	var mobile := Button.new()
	mobile.text = {"ru": "Мобильное устройство", "kk": "Мобильді құрылғы", "en": "Mobile device"}.get(locale, "Мобильное устройство")
	mobile.custom_minimum_size.y = 56
	mobile.pressed.connect(func() -> void: _select_device(true, layer))
	column.add_child(mobile)


func _select_device(is_mobile: bool, picker: CanvasLayer) -> void:
	MobileSettings.mobile_mode = is_mobile
	picker.queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and opened != null:
		_on_back()
	elif event.is_action_pressed("ui_accept") and opened == null:
		_on_start()


func _on_start() -> void:
	start_arena(false)


func _on_tutorial() -> void:
	start_arena(true)


func start_arena(show_training: bool) -> void:
	if transitioning:
		return
	transitioning = true
	MusicManager.fade_to_silence(0.95)
	open_arena.call_deferred(show_training)


func open_arena(show_training: bool) -> void:
	var tree := get_tree()
	var intro := INTRO.instantiate()
	intro.training_mode = show_training
	tree.root.add_child(intro)
	tree.current_scene = intro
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


func _on_language_selected(index: int) -> void:
	var language: OptionButton = $OptionsOverlay/Panel/Content/LanguageRow/Language
	Localization.set_language(str(language.get_item_metadata(index)))


func _update_about_text(locale: String) -> void:
	story.text = "В рождественскую ночь деревню окружили зомби. Продержись 12 раундов, собирай припасы и улучшай оружие между боями.\n\nМузыка: «Snowy Village» — Louswan (CC BY 3.0)." if locale == "ru" else tr("ABOUT_STORY")
