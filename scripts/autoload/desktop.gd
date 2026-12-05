extends Node
## PC-only comforts: fullscreen toggle (F11 or Alt+Enter, remembered between
## runs), a sensible minimum window size, and Esc for the pause menu (menu.gd
## listens for the same key). Does nothing on phones and the web build.
##
## Mouse already works everywhere: the game reads mouse events, and touch on
## phones is turned into mouse events by Godot, so one code path serves both.

const SETTINGS_PATH := "user://settings.cfg"
const MIN_WINDOW := Vector2i(960, 540)

var fullscreen := false


static func is_desktop() -> bool:
	return OS.has_feature("pc") and not OS.has_feature("web")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not is_desktop():
		return
	get_window().min_size = MIN_WINDOW
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		fullscreen = cfg.get_value("display", "fullscreen", false)
	_apply()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_desktop() or not event.is_pressed() or event.is_echo():
		return
	var key := event as InputEventKey
	if key.keycode == KEY_F11 or (key.keycode == KEY_ENTER and key.alt_pressed):
		set_fullscreen(not fullscreen)
		get_viewport().set_input_as_handled()


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	_apply()
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)  # keep the audio settings stored beside it
	cfg.set_value("display", "fullscreen", on)
	cfg.save(SETTINGS_PATH)


func _apply() -> void:
	# Borderless fullscreen (not exclusive): instant Alt+Tab, no mode switch.
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
