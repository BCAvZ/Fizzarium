extends SceneTree
## Dev tool: checks the Tricks branch toys. A fruit flicked into a shell
## banks off it as a trick, a ring counts when flown through, the starfish
## speeds fruit up, arrange mode drags a toy, and positions survive a save.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/props_test.gd -- <out_dir>

var out := "/tmp"


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	DirAccess.remove_absolute(gs.SAVE_PATH)
	gs.loaded_sections = {}
	gs.upgrade_levels = {"trick_shells": 1, "trick_ring": 1, "trick_star": 1}
	gs.world_index = 0
	gs.day_time = 0.0
	gs.balance.day_length_sec = 600.0
	load("res://scripts/ui/menu.gd").show_title = false
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _wait(0.3)
	var world = main.get_node("World")
	var props = world.props
	world.fish.set_process(false)
	world.fish.position = world.bowl_center + Vector2(0, -400)  # out of the way
	print("props: ", props.props.size())
	var shell: Vector2 = props.pos_of(props.props[0])
	var ring: Vector2 = props.pos_of(props.props[1])
	var star: Vector2 = props.pos_of(props.props[2])
	# Shell: flick a fruit straight at it from the right.
	var f1 = world._add_fruit(shell + Vector2(160, 0), gs.seed_list[0])
	f1.flick(Vector2(-600, 0))
	await _wait(0.6)
	print("shell trick: ", f1.trick_name, " velocity x after: ", snappedf(f1.velocity.x, 1))
	# Ring: flick through the middle.
	var f2 = world._add_fruit(ring + Vector2(-160, 0), gs.seed_list[0])
	f2.flick(Vector2(700, 0))
	await _wait(0.5)
	print("ring trick: ", f2.trick_name)
	# Starfish: comes back faster than it went in.
	var f3 = world._add_fruit(star + Vector2(-150, 0), gs.seed_list[0])
	f3.flick(Vector2(500, 0))
	var peak := 0.0
	for i in 20:
		await _wait(0.03)
		if f3.velocity.x < 0.0:
			peak = maxf(peak, -f3.velocity.x)
	print("star trick: ", f3.trick_name, " bounced back at: ", snappedf(peak, 1))
	_shot("props_1_day")
	# Arrange: night, then drag the shell 200 px left.
	gs.day_time = gs.day_length()
	await _wait(4.0)
	main.get_node("NightPanel")._on_arrange()  # hides the panel, starts arranging
	await _wait(0.2)
	_shot("props_2_arrange")
	var before: Vector2 = props.pos_of(props.props[0])
	_mouse(before, true)
	_drag(before + Vector2(-200, -40))
	_mouse(before + Vector2(-200, -40), false)
	await _wait(0.2)
	var after: Vector2 = props.pos_of(props.props[0])
	print("dragged: ", before.distance_to(after) > 150.0)
	var saved: Dictionary = world.save_state()
	props.props[0].u = Vector2.ZERO
	props.load_state(saved["props"])
	print("restored: ", props.pos_of(props.props[0]).distance_to(after) < 1.0)
	props.arranging = false
	await _wait(0.5)
	_shot("props_3_tree")
	print("panel back: ", main.get_node("NightPanel").root_panel.visible)
	quit()


func _mouse(at: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = _scr(at)
	ev.global_position = _scr(at)
	Input.parse_input_event(ev)


func _drag(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	ev.position = _scr(at)
	ev.global_position = _scr(at)
	Input.parse_input_event(ev)


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])


## World point -> screen point (the 3D stage's camera decides where it shows).
func _scr(at: Vector2) -> Vector2:
	var w = current_scene.get_node_or_null("World") if current_scene else null
	return w.screen_point(at) if w else at
