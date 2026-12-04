extends SceneTree
## Dev tool, not part of the game. Loads the main scene, simulates taps and
## saves screenshots, so changes can be checked without a person playing.
## Run: xvfb-run godot --path . --script res://tools/screenshot.gd -- <out_dir>

func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	_shot(out + "/1_start.png")
	_tap(Vector2(380, 300))  # top-left of the bowl: should clamp to the water
	await create_timer(1.5).timeout
	_shot(out + "/2_after_tap.png")
	_tap(Vector2(900, 620))  # outside the bowl, lower right: clamps inside
	await create_timer(1.5).timeout
	_shot(out + "/3_after_tap2.png")
	quit()


func _tap(at: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = at
	ev.global_position = at
	Input.parse_input_event(ev)


func _shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
