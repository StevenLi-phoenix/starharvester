class_name Settings
extends RefCounted
## Player preferences, kept apart from save games.

const PATH := "user://settings.cfg"

static var language: String = ""
static var sound: float = 0.8
static var music: float = 0.6
static var fullscreen: bool = false
static var reduce_motion: bool = false


static func load_file() -> void:
	var file := ConfigFile.new()
	file.load(PATH)
	language = file.get_value("game", "language", "")
	sound = clampf(file.get_value("audio", "sound", 0.8), 0.0, 1.0)
	music = clampf(file.get_value("audio", "music", 0.6), 0.0, 1.0)
	fullscreen = file.get_value("video", "fullscreen", false)
	reduce_motion = file.get_value("video", "reduce_motion", false)
	if language == "":
		language = "zh" if OS.get_locale_language() == "zh" else "en"


static func save_file() -> void:
	var file := ConfigFile.new()
	file.set_value("game", "language", language)
	file.set_value("audio", "sound", sound)
	file.set_value("audio", "music", music)
	file.set_value("video", "fullscreen", fullscreen)
	file.set_value("video", "reduce_motion", reduce_motion)
	file.save(PATH)


static func apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var wanted := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	var current := DisplayServer.window_get_mode()
	if fullscreen != (current == DisplayServer.WINDOW_MODE_FULLSCREEN or current == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN):
		DisplayServer.window_set_mode(wanted)


static func install_strings() -> void:
	var table: Dictionary = (load("res://data/strings.json") as JSON).data
	for code: String in ["zh", "en"]:
		var translation := Translation.new()
		translation.locale = code
		for key: String in table:
			translation.add_message(key, table[key].get(code, key))
		TranslationServer.add_translation(translation)
	TranslationServer.set_locale(language)
