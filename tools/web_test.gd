extends SceneTree
## Dev tool: the skill web starts with 2 nodes and opens up as you buy.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/web_test.gd -- <out_dir>

var out := "/tmp"


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	DirAccess.remove_absolute(gs.SAVE_PATH)
	gs.loaded_sections = {}
	gs.upgrade_levels = {}
	gs.tutorial_step = 99
	load("res://scripts/ui/menu.gd").show_title = false
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _wait(0.3)
	gs.day_time = gs.day_length() + 1.0
	await _wait(5.0)
	print("revealed at start: ", _count(gs, "is_revealed"), " teased: ", _count(gs, "is_teased"))
	_shot("web_0_start")
	gs.add_coins(100000)
	gs.buy_upgrade(gs.upgrade_by_id(&"more_spots"))
	await _wait(0.6)
	print("revealed after 1 buy: ", _count(gs, "is_revealed"))
	_shot("web_1_first_buy")
	for i in 3:
		for up in gs.upgrade_list.duplicate():
			if gs.is_available(up) and not gs.has(up.id) and up.stat != &"":
				gs.buy_upgrade(up)
	await _wait(1.5)
	print("revealed mid: ", _count(gs, "is_revealed"))
	_shot("web_2_mid")
	for up in gs.upgrade_list:
		gs.upgrade_levels[String(up.id)] = 1
	gs.upgrades_changed.emit()
	await _wait(1.5)
	print("revealed all: ", _count(gs, "is_revealed"), " of ", gs.upgrade_list.size())
	print("stats: growth ", gs.stat(&"growth"), " value ", gs.stat(&"value"), " golden ", gs.stat(&"golden"))
	_shot("web_3_all")
	quit()


func _count(gs, f: String) -> int:
	var n := 0
	for up in gs.upgrade_list:
		if gs.call(f, up):
			n += 1
	return n


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
