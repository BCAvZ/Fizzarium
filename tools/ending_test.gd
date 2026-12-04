extends SceneTree
## Dev tool: leaps from the pond to the ocean, then plays the ending.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/ending_test.gd -- <out_dir>

var out := "/tmp"


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	DirAccess.remove_absolute(gs.SAVE_PATH)
	gs.loaded_sections = {}
	gs.upgrade_levels = {"more_spots": 5}
	gs.world_index = 1
	gs.zzz_growth = 0.0
	gs.finished = false
	gs.coins = 5000
	load("res://scripts/ui/menu.gd").show_title = false  # no title screen in tests
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _wait(0.5)
	gs.add_growth(gs.current_world().meals_to_leave)
	gs.day_time = gs.balance.day_length_sec
	await _wait(4.0)
	main.get_node("NightPanel")._on_leap()
	await _wait(10.0)
	print("world after leap: ", gs.world_index)
	var ocean = current_scene.get_node("World")
	for i in 6:
		ocean._try_plant(i)
	Engine.time_scale = 20.0
	await _wait(50.0)
	Engine.time_scale = 1.0
	gs.day_time = 0.0
	await _wait(0.5)
	_shot("1_ocean")
	print("ocean spots: ", ocean.plant_spot_positions().size(), " feed: ", gs.feed_coins())
	gs.add_growth(gs.current_world().meals_to_leave)
	gs.day_time = gs.balance.day_length_sec
	await _wait(4.0)
	_shot("2_ocean_night_celebrate")
	print("can_finish: ", gs.can_finish())
	current_scene.get_node("NightPanel")._on_leap()
	await _wait(3.0)
	_shot("3_ending")
	current_scene.get_node("Ending")._on_continue()
	await _wait(2.0)
	_shot("4_free_play")
	print("finished: ", gs.finished, " can_finish: ", gs.can_finish(), " is_day: ", gs.is_day())
	quit()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
