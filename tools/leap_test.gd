extends SceneTree
## Dev tool: plays the leap from the fishbowl to the pond and screenshots it.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/leap_test.gd -- <out_dir>

var out := "/tmp"


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	DirAccess.remove_absolute(gs.SAVE_PATH)
	gs.loaded_sections = {}
	gs.upgrade_levels = {"more_spots": 3}
	gs.world_index = 0
	gs.coins = 500
	load("res://scripts/ui/menu.gd").show_title = false  # no title screen in tests
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main  # so reload_current_scene() works from a --script run
	await _wait(0.5)
	var world = main.get_node("World")
	gs.add_growth(gs.current_world().meals_to_leave * 0.5)
	await _wait(0.3)
	_shot("1_half_grown")
	gs.add_growth(gs.current_world().meals_to_leave)
	gs.day_time = gs.balance.day_length_sec
	await _wait(4.0)
	_shot("2_night_leap_button")
	print("can_leap: ", gs.can_leap())
	main.get_node("NightPanel")._on_leap()
	await _wait(2.2)
	_shot("3_fi_on_zzz")
	await _wait(2.4)
	_shot("4_leaping")
	await _wait(2.5)
	print("world index after leap: ", gs.world_index)
	await _wait(1.0)
	_shot("5_arrival")
	await _wait(2.5)
	_shot("6_pond")
	var w2 = current_scene.get_node("World")
	print("pond spots: ", w2.plant_spot_positions().size(), " feed: ", gs.feed_coins(), " kelp cost: ", gs.seed_cost(gs.seed_list[0]))
	var spots: PackedVector2Array = w2.plant_spot_positions()
	for i in 3:
		w2._try_plant(i)
	Engine.time_scale = 20.0
	await _wait(60.0)
	Engine.time_scale = 1.0
	gs.day_time = 0.0
	_shot("7_pond_grown")
	quit()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
