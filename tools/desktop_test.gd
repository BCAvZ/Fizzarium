extends SceneTree
## Dev tool: checks the PC comforts. Title text, Esc opens/closes the pause
## menu, the fullscreen toggle sticks, and the layout at other window shapes.
## Run: xvfb-run -s "-screen 0 1920x1200x24" godot --path . --rendering-driver opengl3 --script res://tools/desktop_test.gd -- <out_dir>

var out := "/tmp"


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _wait(1.0)
	print("desktop: ", root.get_node("Desktop").is_desktop())
	_shot("desktop_1_title")
	_key(KEY_ENTER)
	await _wait(0.8)
	print("paused after Enter: ", paused)
	_key(KEY_ESCAPE)
	await _wait(0.3)
	print("paused after Esc: ", paused)
	_shot("desktop_2_pause")
	_key(KEY_ESCAPE)
	await _wait(0.3)
	print("paused after 2nd Esc: ", paused)
	_key(KEY_F11)
	await _wait(0.5)
	print("fullscreen: ", root.get_node("Desktop").fullscreen, " mode ", DisplayServer.window_get_mode())
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	print("saved: ", cfg.get_value("display", "fullscreen", "missing"), " sfx kept: ", cfg.get_value("audio", "sfx", "missing"))
	root.get_node("Desktop").set_fullscreen(false)
	await _wait(0.5)
	for s in [Vector2i(1920, 1080), Vector2i(1280, 1024), Vector2i(2560, 1080)]:
		root.size = s
		await _wait(0.6)
		_shot("desktop_3_%dx%d" % [s.x, s.y])
	quit()


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	root.push_input(e)


func _wait(sec: float) -> void:
	await create_timer(sec, true).timeout


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
