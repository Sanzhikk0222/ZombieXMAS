extends Node

const SETTINGS_PATH := "user://game_settings.cfg"

var tutorial_completed: bool = false


func _ready() -> void:
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) == OK:
		tutorial_completed = bool(settings.get_value("tutorial", "completed", false))


func set_tutorial_completed(value: bool) -> void:
	tutorial_completed = value
	var settings := ConfigFile.new()
	settings.load(SETTINGS_PATH)
	settings.set_value("tutorial", "completed", tutorial_completed)
	var error := settings.save(SETTINGS_PATH)
	if error != OK:
		push_warning("Could not save tutorial preference: %s" % error_string(error))
