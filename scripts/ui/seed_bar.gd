extends HBoxContainer
## Seed picker at the bottom of the screen: which seed Fi plants next.
## Hidden until a second seed is unlocked, so the start stays simple.


func _ready() -> void:
	GameState.upgrades_changed.connect(_rebuild)
	GameState.seed_selected.connect(func(_s): _rebuild())
	_rebuild()


func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	var seeds := GameState.unlocked_seeds()
	visible = seeds.size() > 1
	for sd in seeds:
		var b := Button.new()
		b.text = "%s  %d" % [sd.display_name, GameState.seed_cost(sd)]
		b.custom_minimum_size = Vector2(0, 60)
		b.add_theme_font_size_override("font_size", 22)
		b.toggle_mode = true
		b.button_pressed = sd == GameState.selected_seed
		# Tint the button with the fruit colour so seeds are easy to tell apart.
		b.add_theme_color_override("font_color", sd.fruit_color.lightened(0.2))
		b.add_theme_color_override("font_pressed_color", sd.fruit_color.lightened(0.5))
		b.pressed.connect(GameState.select_seed.bind(sd))
		b.pressed.connect(Sfx.play.bind(&"click", 0.0))
		add_child(b)
