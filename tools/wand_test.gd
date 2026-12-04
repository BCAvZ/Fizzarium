extends SceneTree
## Dev tool: checks the bubble wand delivers ripe fruit to Zzz on its own.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/wand_test.gd -- <out_dir>

var out := "/tmp"


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	DirAccess.remove_absolute(gs.SAVE_PATH)
	gs.loaded_sections = {}
	gs.upgrade_levels = {"more_spots": 3}
	gs.world_index = 0
	gs.coins = 1000
	gs.day_time = 0.0
	load("res://scripts/ui/menu.gd").show_title = false  # no title screen in tests
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _wait(0.3)
	var world = main.get_node("World")
	gs.coins = 1000
	var shop_rows_before: int = _shop_names(main).size()
	var wand: UpgradeData = gs.upgrade_list.filter(func(u): return u.id == &"bubble_wand")[0]
	var speed: UpgradeData = gs.upgrade_list.filter(func(u): return u.id == &"bubble_speed")[0]
	print("coins: ", gs.coins, " world: ", gs.current_world().display_name, " cost: ", gs.upgrade_cost(wand))
	print("speed buyable before wand: ", gs.buy_upgrade(speed))
	print("wand bought: ", gs.buy_upgrade(wand))
	await _wait(0.1)
	print("shop rows before/after wand: ", shop_rows_before, "/", _shop_names(main).size())
	for i in 3:
		world._try_plant(i)
		world.plants[i].growth = 1.0
		world.plants[i].fruit_progress = 1.0
	var coins_before: int = gs.coins
	world.fish.position = world.bowl_center + Vector2(230, -120)  # far away, so the bubble is visible
	await _wait(0.8)
	_shot("wand_1_bubble")
	var bubbled := 0
	for f in world.fruits_node.get_children():
		if f.bubbled:
			bubbled += 1
	print("bubbles in flight: ", bubbled)
	await _wait(12.0)
	_shot("wand_2_eaten")
	print("coins gained by wand: ", gs.coins - coins_before)
	quit()


func _shop_names(main: Node) -> Array:
	var names := []
	for row in main.find_children("*", "HBoxContainer", true, false):
		if row.get_parent() is VBoxContainer and row.get_parent().get_script() and row.get_parent().get_script().resource_path.ends_with("shop.gd"):
			names.append(row)
	return names


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
