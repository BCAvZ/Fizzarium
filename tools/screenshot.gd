extends SceneTree
## Dev tool, not part of the game (excluded from exports). Loads the main
## scene, plays a scripted sequence of taps and saves screenshots, so changes
## can be checked without a person playing.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/screenshot.gd -- <out_dir>

var out := "/tmp"


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	# Start from a fresh game, not whatever was saved last.
	var gs := root.get_node("GameState")
	DirAccess.remove_absolute(gs.SAVE_PATH)
	gs.loaded_sections = {}
	gs.upgrade_levels = {}
	gs.coins = gs.balance.starting_coins
	load("res://scripts/ui/menu.gd").show_title = false  # no title screen in tests
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	gs.world_index = 0
	gs.zzz_growth = 0.0
	var world = main.get_node("World")
	# Real days are 30 s; stretch them so the scripted steps below fit in
	# one day. Restored for the day/night part.
	var real_day: float = gs.balance.day_length_sec
	gs.balance.day_length_sec = 600.0
	await _wait(0.5)
	_shot("1_start")
	var spots: PackedVector2Array = world.plant_spot_positions()
	world.fish.position = world.bowl_center + Vector2(200, -40)  # park the fish far right
	world.fish.since_meal = -9999.0  # full: only a direct hit gets eaten
	world.fish.set_process(false)  # hold still so the aim is predictable
	_tap(spots[0])           # plant a seed
	await _wait(2.0)
	_tap(spots[1])           # plant another
	await _wait(2.0)
	_shot("2_planted")
	Engine.time_scale = 20.0  # fast-forward ~50 s of growing
	await _wait(2.6 * 20.0)
	Engine.time_scale = 1.0
	_shot("3_ripe")
	# Fi wanders while idle; start beside the plant so timing doesn't depend on luck.
	world.avatar.position = world.floor_point(spots[0].x + 60.0)
	_tap(spots[0] + Vector2(0, -130))  # tap the fruit at the top of plant 0
	await _wait(2.5)
	_shot("4_harvested")
	var fruit: Node2D = world.fruits_node.get_child(0)
	var fish_pos: Vector2 = world.fish.position
	_press(fruit.position)
	_move(fruit.position + (fish_pos - fruit.position).normalized() * 160.0)
	await _wait(0.1)
	_shot("5_aiming")
	_release(fruit.position + (fish_pos - fruit.position).normalized() * 160.0)
	await _wait(0.01)
	world.fish.set_process(true)
	await _wait(0.6)
	_shot("6_flicked")
	await _wait(3.0)
	_shot("7_eaten_not_hungry")
	print("coins after direct hit (fish full): ", root.get_node("GameState").coins)
	world.fish.since_meal = -9999.0  # stays full so it won't snatch the next fruit
	# Trick shot: harvest plant 2, flick it hard at the left glass, then
	# move the fish onto the fruit once it has bounced.
	world.avatar.position = world.floor_point(spots[1].x + 60.0)
	_tap(spots[1] + Vector2(0, -130))
	await _wait(2.5)
	var f2: Node2D = world.fruits_node.get_child(0)
	# The 90% tank is wide: start the bank shot closer to the left glass.
	f2.position.x = world.bowl_center.x - world.data.bowl_radius + 300.0
	_press(f2.position)
	_move(f2.position + Vector2(-300, -20))
	_release(f2.position + Vector2(-300, -20))
	for i in 100:
		await _wait(0.05)
		if f2.trick_shot:
			break
	print("trick_shot flagged: ", f2.trick_shot)
	_shot("8_bounced")
	# Tricks only count when the fruit lands in the mouth, so line that up.
	world.fish.position += f2.position - world.fish.mouth_position()
	await _wait(0.3)
	_shot("9_trick_shot")
	print("coins at end: ", root.get_node("GameState").coins)
	# Day/night: jump to late afternoon, watch dusk, night, then morning.
	gs.balance.day_length_sec = real_day
	gs.day_time = gs.day_length() * 0.86
	await _wait(2.0)
	_shot("10_dusk_rain")
	await _wait(gs.day_length() * 0.14 + 1.0)
	print("is_day after sunset: ", gs.is_day())
	await _wait(6.0)
	_shot("11_night")
	gs.add_coins(200)
	await _wait(0.2)
	_shot("11b_shop_rich")
	for up in gs.upgrade_list:
		gs.buy_upgrade(up)
	gs.buy_upgrade(gs.upgrade_list[0])
	await _wait(0.3)
	_shot("11c_bought")
	for up in gs.upgrade_list:
		gs.upgrade_levels[String(up.id)] = up.max_level if up.max_level == 1 else maxi(gs.level_of(up.id), 2)
	gs.upgrades_changed.emit()
	await _wait(0.2)
	_shot("11d_shop_all")
	# The bubble wand would harvest the fruit this test taps by hand;
	# tools/wand_test.gd covers it instead.
	gs.upgrade_levels.erase("bubble_wand")
	gs.upgrade_levels.erase("bubble_speed")
	print("levels: ", gs.upgrade_levels, " spots: ", world.plant_spot_positions().size(), " feed: ", gs.feed_coins(), " coins: ", gs.coins)
	main.get_node("NightPanel")._on_sleep()
	await _wait(3.0)
	_shot("12_morning")
	gs.balance.day_length_sec = 600.0
	print("day after sleep: ", gs.day_number, " zzz hungry: ", world.fish.is_hungry())
	# Seeds: plant golden coral and bubble pod in the new spots.
	gs.add_coins(100)
	var spots2: PackedVector2Array = world.plant_spot_positions()
	gs.select_seed(gs.seed_list[2])
	_tap(spots2[2])
	await _wait(2.5)
	gs.select_seed(gs.seed_list[1])
	_tap(spots2[3])
	await _wait(2.5)
	_shot("13_seeds")
	Engine.time_scale = 20.0
	await _wait(40.0)
	Engine.time_scale = 1.0
	gs.day_time = 0.0
	world.fish.set_process(false)
	world.fish.position = world.bowl_center + Vector2(200, -40)
	_shot("14_seeds_ripe")
	# Shell basket: one tap harvests every ripe plant.
	for c in world.fruits_node.get_children():
		c.queue_free()
	await _wait(0.1)
	_tap(spots2[3] + Vector2(0, -130))
	await _wait(2.5)
	print("fruits after basket harvest: ", world.fruits_node.get_child_count())
	_shot("15_basket")
	# Kick boots: tap a fruit, it should fly to Zzz.
	world.fish.since_meal = -9999.0
	world.fish.set_process(true)
	var c0: int = gs.coins
	var kf: Node2D = world.fruits_node.get_child(0)
	_tap(kf.position)
	await _wait(2.0)
	print("kick boots coins gained: ", gs.coins - c0)
	# Splash shot: flick a fruit straight up out of the opening, then park
	# Zzz where it lands.
	var sf: Node2D = world.fruits_node.get_child(0)
	sf.position = world.bowl_center + Vector2(0, 60)
	sf.velocity = Vector2.ZERO
	world.fish.set_process(false)
	world.fish.position = world.bowl_center + Vector2(220, 0)
	await _wait(0.1)
	_press(sf.position)
	_move(sf.position + Vector2(0, -200))
	_release(sf.position + Vector2(0, -200))
	await _wait(0.35)
	_shot("16_airborne")
	print("fruit y in air: ", sf.position.y, " surface: ", world.water_surface_y())
	for i in 80:
		await _wait(0.05)
		if sf.trick_name != "":
			break
	print("splash trick: ", sf.trick_name)
	world.fish.position = sf.position
	world.fish.set_process(true)
	await _wait(0.3)
	_shot("17_splash_shot")
	quit()


func _wait(sec: float) -> void:
	# Timers count game time, so they speed up with Engine.time_scale.
	await create_timer(sec).timeout


func _tap(at: Vector2) -> void:
	_press(at)
	_release(at)


func _press(at: Vector2, pressed := true) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = _scr(at)
	ev.global_position = _scr(at)
	Input.parse_input_event(ev)


func _release(at: Vector2) -> void:
	_press(at, false)


func _move(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	ev.position = _scr(at)
	ev.global_position = _scr(at)
	Input.parse_input_event(ev)


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])


## World point -> screen point (the 3D stage's camera decides where it shows).
func _scr(at: Vector2) -> Vector2:
	var w = current_scene.get_node_or_null("World") if current_scene else null
	return w.screen_point(at) if w else at
