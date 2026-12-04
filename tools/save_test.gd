extends SceneTree
## Dev tool: checks save/load round-trips. Run twice:
##   godot --headless --path . --script res://tools/save_test.gd -- write
##   godot --headless --path . --script res://tools/save_test.gd -- read

func _initialize() -> void:
	var mode: String = OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	if mode == "write":
		DirAccess.remove_absolute(gs.SAVE_PATH)
		gs.loaded_sections = {}
		gs.coins = 25
	load("res://scripts/ui/menu.gd").show_title = false  # no title screen in tests
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var world = main.get_node("World")
	await create_timer(0.2).timeout
	if mode == "write":
		world._try_plant(1)
		world._try_plant(0)
		world.plants[0].growth = 1.0
		world.plants[0].fruit_progress = 0.5
		world._add_fruit(world.bowl_center + Vector2(40, 100), gs.seed_list[0])
		gs.save_game()
		print("WROTE coins=%d plants=%s fruits=%d" % [gs.coins, world.plants.keys(), world.fruits_node.get_child_count()])
	else:
		print("READ coins=%d plants=%s fruits=%d p3=%.2f/%.2f" % [gs.coins, world.plants.keys(), world.fruits_node.get_child_count(), world.plants[0].growth, world.plants[0].fruit_progress])
	quit()
