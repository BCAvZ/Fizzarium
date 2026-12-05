extends SceneTree
## Dev tool: daily goals and golden fruit. A "tricks" goal completes after
## enough trick meals and pays its reward once; a golden fruit pays 4x
## only as a trick; each day picks a new goal.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/goal_test.gd -- <out_dir>

var out := "/tmp"


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	DirAccess.remove_absolute(gs.SAVE_PATH)
	gs.loaded_sections = {}
	gs.upgrade_levels = {}
	gs.world_index = 0
	gs.day_number = 1
	gs.day_time = 0.0
	gs.balance.day_length_sec = 600.0
	load("res://scripts/ui/menu.gd").show_title = false
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _wait(0.3)
	var world = main.get_node("World")
	gs.new_goal()
	print("day 1 goal: ", gs.goal_text())
	gs.goal = {"kind": "tricks", "target": 2, "progress": 0, "done": false, "text": "Land 2 trick shots"}
	gs.goal_changed.emit()
	gs.coins = 0
	world._on_fish_ate(world.bowl_center, "Bank shot!", 1, 1.0, false)
	print("after 1 trick: ", gs.goal_text(), " coins ", gs.coins)
	world._on_fish_ate(world.bowl_center, "Bank shot!", 1, 1.0, false)
	print("after 2 tricks: ", gs.goal_text(), " coins ", gs.coins)
	var c: int = gs.coins
	world._on_fish_ate(world.bowl_center, "Bank shot!", 1, 1.0, false)
	print("no second reward: ", gs.coins - c < gs.feed_coins() * 10)
	await _wait(0.5)
	_shot("goal_1_done")
	# Golden fruit straight into the mouth: plain pay, then as a trick.
	var fish = world.fish
	fish.set_process(false)
	var seen := []
	fish.ate.connect(func(_at, trick, _n, value, _b): seen.append([trick, value]))
	for trick in [false, true]:
		var f = world._add_fruit(fish.mouth_position(), gs.seed_list[0])
		f.golden = true
		f.thrown = true
		if trick:
			f.add_trick("Bank shot!")
		fish._eat(f)
	print("golden plain / trick: ", seen)
	for d in 4:
		gs.start_next_day()
		print("day ", gs.day_number, " goal: ", gs.goal_text())
	# Lifetime milestones: 10 meals gives +5% fruit value, once.
	gs.lifetime = {}
	gs.milestones_done = []
	var got := []
	gs.milestone_reached.connect(func(t): got.append(t))
	var before: int = gs.feed_coins()
	for i in 12:
		gs.goal_event("meals")
	print("milestones: ", got, " value stat: ", gs.stat(&"value"), " feed ", before, " -> ", gs.feed_coins())
	await create_timer(1.0).timeout
	quit()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
