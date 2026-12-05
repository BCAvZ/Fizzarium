extends CanvasLayer
## Shown at night: the day's summary, the skill tree with a card for the
## picked upgrade, and the buttons to arrange trick toys, leap and sleep.
## Fades in a moment after dark so the player sees Zzz tuck in first.

const SHOW_DELAY := 2.5

@onready var root_panel: Control = $Panel
@onready var title: Label = %Title
@onready var summary: Label = %Summary
@onready var tree: SkillTree = %Tree
@onready var card_icon: TextureRect = %CardIcon
@onready var card_name: Label = %CardName
@onready var card_level: Label = %CardLevel
@onready var card_desc: Label = %CardDesc
@onready var buy_button: Button = %BuyButton
@onready var arrange_button: Button = %ArrangeButton
@onready var sleep_button: Button = %SleepButton
@onready var leap_button: Button = %LeapButton


func _ready() -> void:
	root_panel.visible = false
	GameState.phase_changed.connect(_on_phase_changed)
	sleep_button.pressed.connect(_on_sleep)
	leap_button.pressed.connect(_on_leap)
	buy_button.pressed.connect(_on_buy)
	arrange_button.pressed.connect(_on_arrange)
	tree.selected.connect(func(_up): _refresh_card())
	GameState.coins_changed.connect(func(_c): _refresh_card())
	GameState.upgrades_changed.connect(_refresh_card)
	if not GameState.is_day():
		_show(0.0)


func _on_phase_changed(is_day: bool) -> void:
	if is_day:
		var tween := create_tween()
		tween.tween_property(root_panel, "modulate:a", 0.0, 0.4)
		tween.tween_callback(func(): root_panel.visible = false)
	else:
		_show(SHOW_DELAY)


func _show(delay: float) -> void:
	title.text = "Night %d" % GameState.day_number
	summary.text = "The fish is fast asleep.\nToday you earned %d coins." % GameState.earned_today
	if GameState.goal.get("done", false):
		summary.text += "\nGoal done: %s" % GameState.goal.text
	summary.text += "\nMilestones: %d / %d" % [GameState.milestones_done.size(), GameState.MILESTONES.size()]
	leap_button.visible = GameState.can_leap() or GameState.can_finish()
	if GameState.can_finish():
		summary.text = "Your fish is the biggest in the ocean!\nToday you earned %d coins." % GameState.earned_today
		leap_button.text = "Celebrate with Fi and the fish"
	elif GameState.can_leap():
		summary.text = "Your fish has grown huge!\nToday you earned %d coins." % GameState.earned_today
		leap_button.text = "Leap to %s with Fi" % GameState.current_world().next_name
	tree.select_default()
	_refresh_card()
	root_panel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func(): root_panel.visible = true)
	tween.tween_property(root_panel, "modulate:a", 1.0, 0.6)


func _on_leap() -> void:
	Sfx.play(&"click", 0.0)
	root_panel.visible = false
	if GameState.can_finish():
		GameState.ending_requested.emit()
	else:
		GameState.leap_requested.emit()


func _on_sleep() -> void:
	Sfx.play(&"click", 0.0)
	GameState.start_next_day()


func _refresh_card() -> void:
	arrange_button.visible = _props() != null and not _props().props.is_empty()
	var up := tree.current
	if up == null:
		return
	var level := GameState.level_of(up.id)
	card_icon.texture = up.icon
	card_icon.modulate = SkillTree.BRANCH_COLORS[up.branch].lightened(0.3)
	card_name.text = up.display_name
	card_level.text = "Level %d / %d" % [level, up.max_level] if up.max_level > 1 else ("Owned" if level > 0 else "One-time unlock")
	card_desc.text = up.description
	if not GameState.is_available(up):
		buy_button.text = "Buy a neighbour first"
		buy_button.disabled = true
	elif level >= up.max_level:
		buy_button.text = "Maxed"
		buy_button.disabled = true
	else:
		var cost := GameState.upgrade_cost(up)
		buy_button.text = "Buy for %d" % cost
		buy_button.disabled = GameState.coins < cost


func _on_buy() -> void:
	if tree.current and GameState.buy_upgrade(tree.current):
		Sfx.play(&"buy", 0.0)


func _props() -> TrickProps:
	var world := get_parent().get_node_or_null("World")
	return world.props if world else null


## Hide the panel while the player drags trick toys around the tank.
func _on_arrange() -> void:
	Sfx.play(&"click", 0.0)
	var props := _props()
	root_panel.visible = false
	props.arranging = true
	await props.arranging_changed
	if not GameState.is_day():
		root_panel.visible = true
		_refresh_card()
