extends Node

signal language_changed(locale: String)

const SAVE_PATH := "user://language.cfg"
const LANGUAGES := ["ru", "kk", "en"]
const UI_TEXT_PROPERTIES := ["text", "tooltip_text", "placeholder_text", "accessibility_name"]

var current_locale := "ru"
var _ui_roots: Array[WeakRef] = []


func _ready() -> void:
	var settings := ConfigFile.new()
	if settings.load(SAVE_PATH) == OK:
		var saved: String = settings.get_value("settings", "language", "ru")
		if saved in LANGUAGES:
			current_locale = saved
	TranslationServer.set_locale(current_locale)


func set_language(locale: String) -> void:
	if locale not in LANGUAGES:
		return
	current_locale = locale
	TranslationServer.set_locale(locale)
	var settings := ConfigFile.new()
	settings.set_value("settings", "language", locale)
	var result := settings.save(SAVE_PATH)
	if result != OK:
		push_warning("Could not save selected language: %s" % error_string(result))
	_retranslate_registered_ui()
	language_changed.emit(locale)


func register_ui(root: Control) -> void:
	for reference in _ui_roots:
		if reference.get_ref() == root:
			return
	_ui_roots.append(weakref(root))
	_translate_tree(root)


func _retranslate_registered_ui() -> void:
	var active_roots: Array[WeakRef] = []
	for reference in _ui_roots:
		var root: Control = reference.get_ref() as Control
		if is_instance_valid(root):
			_translate_tree(root)
			active_roots.append(reference)
	_ui_roots = active_roots


func _translate_tree(root: Control) -> void:
	var controls: Array[Control] = [root]
	for node in root.find_children("*", "Control", true, false):
		controls.append(node as Control)
	for control in controls:
		var available: Dictionary = {}
		for property_info: Dictionary in control.get_property_list():
			available[str(property_info["name"])] = true
		for property_name in UI_TEXT_PROPERTIES:
			if not available.has(property_name):
				continue
			var value: Variant = control.get(property_name)
			if typeof(value) != TYPE_STRING or str(value).is_empty():
				continue
			var source_meta: String = "localization_source_" + property_name
			if not control.has_meta(source_meta):
				control.set_meta(source_meta, str(value))
			var source: String = str(control.get_meta(source_meta))
			control.set(property_name, TranslationServer.translate(source))
