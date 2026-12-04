extends SceneTree
## Dev tool, not part of the game (excluded from exports). Loads the main
## scene, plays a scripted sequence of taps and saves screenshots, so changes
## can be checked without a person playing.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/screenshot.gd -- <out_dir>

var out := "/tmp"


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var world = main.get_node("World")
	await _wait(0.5)
	_shot("1_start")
	var spots: PackedVector2Array = world.plant_spot_positions()
	world.fish.position = world.bowl_center + Vector2(250, -60)  # park the fish far right
	world.fish.since_meal = -9999.0  # not hungry yet, so it won't eat before the flick
	_tap(spots[0])           # plant a seed
	await _wait(2.0)
	_tap(spots[2])           # plant another
	await _wait(2.0)
	_shot("2_planted")
	Engine.time_scale = 20.0  # fast-forward ~50 s of growing
	await _wait(2.6 * 20.0)
	Engine.time_scale = 1.0
	_shot("3_ripe")
	_tap(spots[0] + Vector2(0, -130))  # tap the fruit at the top of plant 0
	await _wait(2.5)
	_shot("4_harvested")
	var fruit: Node2D = world.fruits_node.get_child(0)
	var fish_pos: Vector2 = world.fish.position
	_press(fruit.position)
	_move(fruit.position + (fish_pos - fruit.position).normalized() * 90.0)
	await _wait(0.1)
	_shot("5_aiming")
	_release(fruit.position + (fish_pos - fruit.position).normalized() * 90.0)
	world.fish.since_meal = 999.0  # hungry now
	await _wait(0.6)
	_shot("6_flicked")
	await _wait(3.0)
	_shot("7_eaten")
	print("coins at end: ", root.get_node("GameState").coins)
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
	ev.position = at
	ev.global_position = at
	Input.parse_input_event(ev)


func _release(at: Vector2) -> void:
	_press(at, false)


func _move(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	ev.position = at
	ev.global_position = at
	Input.parse_input_event(ev)


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
