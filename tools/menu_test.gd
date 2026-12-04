extends SceneTree
## Dev tool: screenshots the title screen, pause menu and credits.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/menu_test.gd -- <out_dir>

var out := "/tmp"


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _wait(1.0)
	_shot("menu_1_title")
	print("paused on title: ", paused)
	var menu = main.get_node("Menu")
	menu._start()
	await _wait(0.8)
	print("paused after start: ", paused)
	menu._open_pause()
	await _wait(0.3)
	_shot("menu_2_pause")
	menu._pause.visible = false
	menu._credits.visible = true
	await _wait(0.3)
	_shot("menu_3_credits")
	menu._close_pause()
	await _wait(0.2)
	print("paused after close: ", paused)
	quit()


func _wait(sec: float) -> void:
	await create_timer(sec, true).timeout


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
