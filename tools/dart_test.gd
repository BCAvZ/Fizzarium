extends SceneTree
## Dev tool: checks Zzz's readable hunt (aim, dart, rest) and trick combos.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/dart_test.gd -- <out_dir>

var out := "/tmp"


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	DirAccess.remove_absolute(gs.SAVE_PATH)
	gs.loaded_sections = {}
	gs.upgrade_levels = {}
	gs.world_index = 0
	gs.day_time = 0.0
	gs.balance.day_length_sec = 600.0
	load("res://scripts/ui/menu.gd").show_title = false
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _wait(0.3)
	var world = main.get_node("World")
	var fish = world.fish
	fish.position = world.bowl_center + Vector2(-250, 0)
	fish.since_meal = 999.0
	world._add_fruit(world.bowl_center + Vector2(50, 40), gs.seed_list[0])
	var states := []
	for i in 60:
		await _wait(0.05)
		if states.is_empty() or states[-1] != fish.hunt:
			states.append(fish.hunt)
		if i == 5:
			_shot("dart_1_aim")
	print("hunt states seen (0 none,1 aim,2 dart,3 rest): ", states)
	print("fruit eaten: ", world.fruits_node.get_child_count() == 0)
	# Combos: two trick meals then a plain one.
	gs.coins = 0
	var base: int = gs.feed_coins()
	world._on_fish_ate(world.bowl_center, "Bank shot!", 1, 1.0, false)
	var after1: int = gs.coins
	world._on_fish_ate(world.bowl_center, "Bank shot!", 1, 1.0, false)
	var after2: int = gs.coins - after1
	world._on_fish_ate(world.bowl_center, "", 0, 1.0, true)
	var combo_after_bubble: int = world.combo
	world._on_fish_ate(world.bowl_center, "", 0, 1.0, false)
	await _wait(0.3)
	_shot("dart_2_combo")
	print("base %d, trick1 %d (x2), trick2 %d (x3), combo after bubble %d, after plain %d" % [base, after1, after2, combo_after_bubble, world.combo])
	quit()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
