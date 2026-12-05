extends SceneTree
## Dev tool: seagull "Gull shot!", glass starfish "Starfish smack!", and the
## mega-trick fireworks.
## Run: xvfb-run godot --path . --rendering-driver opengl3 --script res://tools/gull_test.gd -- <out_dir>

var out := "/tmp"


func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	var gs := root.get_node("GameState")
	DirAccess.remove_absolute(gs.SAVE_PATH)
	gs.loaded_sections = {}
	gs.upgrade_levels = {}
	gs.tutorial_step = 99
	gs.balance.day_length_sec = 600.0
	load("res://scripts/ui/menu.gd").show_title = false
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _wait(0.3)
	var world = main.get_node("World")
	world.fish.set_process(false)
	world.fish.position = world.bowl_center + Vector2(0, 150)
	# Gull: start a pass and throw a fruit up into it.
	var gull = world.gull
	gull._start()
	gull._dir = 1.0
	gull.position.x = world.bowl_center.x - 100.0
	await _wait(0.1)
	var f = world._add_fruit(gull.position + Vector2(0, 40), gs.seed_list[0])
	f.flick(Vector2(0, -300))
	f.position = gull.position + Vector2(0, 40)
	for i in 20:
		await _wait(0.03)
		if f.tricks.has("Gull shot!"):
			break
	_shot("gull_1_hit")
	print("gull shot: ", f.tricks.has("Gull shot!"), " fruit vy after: ", f.velocity.y)
	await _wait(0.4)
	_shot("gull_2_shocked")
	# Glass starfish on the right wall.
	gs.upgrade_levels["glass_starfish"] = 2
	gs.upgrades_changed.emit()
	await _wait(0.1)
	var stars = world.props.wall_stars()
	print("wall stars: ", stars.size())
	var g = world._add_fruit(stars[0] + Vector2(-120, 0), gs.seed_list[0])
	g.flick(Vector2(900, 0))
	for i in 30:
		await _wait(0.03)
		if g.tricks.has("Starfish smack!"):
			break
	print("starfish smack: ", g.tricks.has("Starfish smack!"), " tricks: ", g.tricks)
	_shot("gull_3_wallstar")
	# Mega: 4 tricks into the fish.
	var c0: int = gs.coins
	world._on_fish_ate(world.fish.position, "Mega trick!", 4, 1.0, false)
	await _wait(0.9)
	_shot("gull_4_mega")
	print("mega coins: ", gs.coins - c0, " sparks: ", world._sparks.size())
	quit()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
