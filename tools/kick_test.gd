extends SceneTree
## Dev tool: hold on a ripe plant, swipe, and check Fi kicks the fruit off.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/kick_test.gd -- <out_dir>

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
	world.fish.since_meal = -9999.0
	world.fish.set_process(false)
	world._try_plant(0)
	var plant = world.plants[0]
	plant.growth = 1.0
	plant.fruit_progress = 1.0
	await _wait(0.2)
	# Tap the ripe plant: Fi walks over and shakes it; the fruit drops.
	var fruit_at: Vector2 = plant.fruit_position()
	_mouse(fruit_at, true)
	_mouse(fruit_at, false)
	for i in 80:
		await _wait(0.05)
		if world.fruits_node.get_child_count() > 0 and world.avatar._kicking:
			break
	_shot("kick_1_shaking")
	await _wait(1.6)
	var dropped = world.fruits_node.get_child(0) if world.fruits_node.get_child_count() > 0 else null
	print("dropped: ", dropped != null, " plant ripe after shake: ", plant.is_ripe())
	print("fruit on sand: ", dropped.position.y, " floor ", world.floor_y(), " thrown ", dropped.thrown, " vel ", dropped.velocity)
	# Swipe the fruit on the sand: the big ground kick.
	var sand_at: Vector2 = dropped.position
	_mouse(sand_at, true)
	await _wait(0.05)
	_motion(sand_at + Vector2(-140, -100))
	await _wait(0.05)
	_mouse(sand_at + Vector2(-140, -100), false)
	for i in 80:
		await _wait(0.03)
		if dropped.thrown:
			break
	for i in 6:
		_shot("kick_2_seq_%d" % i)
		await _wait(0.05)
	print("kicked: ", dropped.thrown, " velocity: ", dropped.velocity)
	# A loose fruit: swiping it must not launch it by itself; Fi dashes
	# over and kicks it.
	await _wait(1.5)
	world.avatar.position = world.floor_point(world.bowl_center.x - 300.0)
	var loose = world._add_fruit(world.bowl_center + Vector2(150, 40), gs.seed_list[0])
	await _wait(0.1)
	var at: Vector2 = world.to_global(loose.position)
	_mouse(at, true)
	await _wait(0.1)
	_motion(at + Vector2(160, -60))
	await _wait(0.1)
	_mouse(at + Vector2(160, -60), false)
	await _wait(0.1)
	print("loose held right after swipe: ", loose.held, " thrown: ", loose.thrown)
	var kicked_by_fi := false
	for i in 80:
		await _wait(0.05)
		if world.avatar._kicking:
			kicked_by_fi = true
		if loose.thrown:
			break
	_shot("kick_3_loose")
	print("loose kicked by Fi: ", kicked_by_fi, " thrown: ", loose.thrown, " velocity: ", loose.velocity)
	quit()


func _mouse(at: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = _scr(at)
	e.global_position = _scr(at)
	Input.parse_input_event(e)


func _motion(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = _scr(at)
	e.global_position = _scr(at)
	Input.parse_input_event(e)


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])


## World point -> screen point (the 3D stage's camera decides where it shows).
func _scr(at: Vector2) -> Vector2:
	var w = current_scene.get_node_or_null("World") if current_scene else null
	return w.screen_point(at) if w else at
