extends SceneTree
## Dev tool: screenshots every world by day, at dusk and at night, so art
## changes can be reviewed side by side.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/art_shots.gd -- <out_dir>

var out := "/tmp"


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	DirAccess.remove_absolute(gs.SAVE_PATH)
	load("res://scripts/ui/menu.gd").show_title = false
	for w in 3:
		gs.loaded_sections = {}
		gs.upgrade_levels = {"more_spots": 3}
		gs.world_index = w
		gs.day_time = 0.0
		var main: Node = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
		await _wait(0.3)
		var world = main.get_node("World")
		for i in mini(4, world.plant_spot_positions().size()):
			var p = world._add_plant(i, gs.seed_list[0])
			p.growth = 1.0
			p.fruit_progress = 1.0
		gs.day_time = gs.day_length() * 0.3
		await _wait(1.5)
		_shot("w%d_day" % w)
		gs.day_time = gs.day_length() * 0.88
		await _wait(3.0)
		_shot("w%d_dusk" % w)
		gs.day_time = gs.day_length()
		await _wait(5.0)
		main.get_node("NightPanel").hide()
		await _wait(0.2)
		_shot("w%d_night" % w)
		main.queue_free()
		gs.start_next_day()
		await _wait(0.2)
	quit()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
