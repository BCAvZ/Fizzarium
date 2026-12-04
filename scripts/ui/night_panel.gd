extends CanvasLayer
## Shown at night: the day's summary, the shop (step 8) and the button to
## sleep until morning. Fades in a moment after dark so the player sees Zzz
## tuck in first.

const SHOW_DELAY := 2.5

@onready var root_panel: Control = $Panel
@onready var title: Label = %Title
@onready var summary: Label = %Summary
@onready var shop_box: VBoxContainer = %ShopBox
@onready var sleep_button: Button = %SleepButton
@onready var leap_button: Button = %LeapButton


func _ready() -> void:
	root_panel.visible = false
	GameState.phase_changed.connect(_on_phase_changed)
	sleep_button.pressed.connect(_on_sleep)
	leap_button.pressed.connect(_on_leap)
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
	summary.text = "Zzz is fast asleep.\nToday you earned %d coins." % GameState.earned_today
	leap_button.visible = GameState.can_leap() or GameState.can_finish()
	if GameState.can_finish():
		summary.text = "Zzz is the biggest fish in the ocean!\nToday you earned %d coins." % GameState.earned_today
		leap_button.text = "Celebrate with Zzz and Fi"
	elif GameState.can_leap():
		summary.text = "Zzz has grown huge!\nToday you earned %d coins." % GameState.earned_today
		leap_button.text = "Leap to %s with Fi" % GameState.current_world().next_name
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
