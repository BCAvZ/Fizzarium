extends Node2D
## Root scene: the current world plus the HUD on top.

@onready var coin_label: Label = %CoinLabel
@onready var day_label: Label = %DayLabel
@onready var growth_bar: ProgressBar = %GrowthBar
var goal_label: Label


## Draw the world through the 3D stage (only the beach tank so far; the
## pond and ocean still draw in 2D). Tests can turn it off.
static var use_3d := true
var stage: Stage3D


func _ready() -> void:
	var world: Node2D = $World
	if use_3d and world.data.is_tank:
		stage = Stage3D.new()
		add_child(stage)
		stage.setup(world)
	GameState.coins_changed.connect(_on_coins_changed)
	_on_coins_changed(GameState.coins)
	GameState.phase_changed.connect(func(_d): _update_day_label())
	_update_day_label()
	GameState.growth_changed.connect(func(f): growth_bar.value = f)
	growth_bar.value = GameState.growth_fraction()
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("7ee0a0")
	fill.set_corner_radius_all(6)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.25)
	bg.set_corner_radius_all(6)
	growth_bar.add_theme_stylebox_override("fill", fill)
	growth_bar.add_theme_stylebox_override("background", bg)
	# A soft outline keeps HUD text readable over clouds and the sun.
	for l in [coin_label, day_label, $HUD/GrowthLabel]:
		l.add_theme_color_override("font_outline_color", Color(0.05, 0.1, 0.2, 0.55))
		l.add_theme_constant_override("outline_size", 6)
	goal_label = Label.new()
	goal_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	goal_label.offset_top = 22.0
	goal_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal_label.add_theme_font_size_override("font_size", 24)
	goal_label.add_theme_color_override("font_outline_color", Color(0.05, 0.1, 0.2, 0.6))
	goal_label.add_theme_constant_override("outline_size", 7)
	$HUD.add_child(goal_label)
	GameState.goal_changed.connect(_update_goal)
	GameState.goal_completed.connect(_on_goal_completed)
	GameState.milestone_reached.connect(_on_milestone)
	GameState.phase_changed.connect(func(_d): _update_goal())
	_update_goal()
	_build_hint()


## First-game hint: a soft pill under the goal that gently breathes.
var _hint: Label
func _build_hint() -> void:
	_hint = Label.new()
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_hint.offset_top = 64.0
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 26)
	_hint.add_theme_color_override("font_color", Color("fff3c4"))
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color(0.05, 0.1, 0.2, 0.55)
	pill.set_corner_radius_all(22)
	pill.content_margin_left = 22
	pill.content_margin_right = 22
	pill.content_margin_top = 8
	pill.content_margin_bottom = 8
	_hint.add_theme_stylebox_override("normal", pill)
	$HUD.add_child(_hint)
	GameState.tutorial_changed.connect(_update_hint)
	GameState.phase_changed.connect(func(_d): _update_hint())
	_update_hint()
	var tween := create_tween().set_loops()
	tween.tween_property(_hint, "modulate:a", 0.7, 1.1)
	tween.tween_property(_hint, "modulate:a", 1.0, 1.1)


func _update_hint() -> void:
	_hint.text = GameState.tutorial_text()
	if Desktop.is_desktop():
		# Same hints, PC words: you click and drag with a mouse.
		_hint.text = _hint.text.replace("Tap ", "Click ").replace("Hold the ripe fruit, swipe", "Click and hold the ripe fruit, drag")
	_hint.visible = _hint.text != "" and GameState.is_day()
	_hint.pivot_offset = _hint.size / 2.0


func _update_goal() -> void:
	goal_label.text = GameState.goal_text()
	goal_label.visible = GameState.is_day()
	goal_label.add_theme_color_override("font_color", Color("9dffb0") if GameState.goal.get("done", false) else Color.WHITE)


func _on_goal_completed(reward: int) -> void:
	Sfx.play(&"trick", 0.0, 0.0, 1.25)
	var at := get_viewport_rect().size * Vector2(0.5, 0.3) - Vector2(140, 0)
	FloatingText.spawn($World, at, "Goal done!  +%d" % reward, Color("9dffb0"), 1.6, 60.0, 44)
	var tween := create_tween()
	tween.tween_property(goal_label, "scale", Vector2(1.15, 1.15), 0.12)
	tween.tween_property(goal_label, "scale", Vector2.ONE, 0.3)


func _on_milestone(text: String) -> void:
	Sfx.play(&"buy", 0.0)
	var at := get_viewport_rect().size * Vector2(0.5, 0.42) - Vector2(220, 0)
	FloatingText.spawn($World, at, "Milestone! " + text, Color("ffe27a"), 2.4, 70.0, 34)


func _update_day_label() -> void:
	day_label.text = ("Day %d" if GameState.is_day() else "Night %d") % GameState.day_number


func _on_coins_changed(total: int) -> void:
	coin_label.text = "Coins: %d" % total
