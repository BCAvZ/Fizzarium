extends CanvasLayer
## Dev-only panel for fast playtests: game speed and free coins.
## Only exists in debug builds (the editor and our CI APKs); a release
## export removes it, so players never see it.

const SPEEDS := [1.0, 5.0, 20.0]

var _panel: VBoxContainer
var _speed_button: Button
var _speed_index := 0


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	layer = 10
	var toggle := _make_button("DEV", _on_toggle)
	toggle.anchor_left = 1.0
	toggle.anchor_right = 1.0
	toggle.offset_left = -110
	toggle.offset_right = -16
	toggle.offset_top = 84
	toggle.offset_bottom = 140
	toggle.modulate.a = 0.5
	add_child(toggle)

	_panel = VBoxContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -230
	_panel.offset_right = -16
	_panel.offset_top = 150
	_panel.visible = false
	add_child(_panel)
	_speed_button = _make_button("Speed x1", _on_speed)
	_panel.add_child(_speed_button)
	_panel.add_child(_make_button("+100 coins", func(): GameState.add_coins(100)))
	_panel.add_child(_make_button("Reset save", func():
		Engine.time_scale = 1.0
		GameState.reset_game()))


func _make_button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	# Big enough for a thumb.
	b.custom_minimum_size = Vector2(94, 56)
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(on_press)
	return b


func _on_toggle() -> void:
	_panel.visible = not _panel.visible


func _on_speed() -> void:
	_speed_index = (_speed_index + 1) % SPEEDS.size()
	# time_scale speeds up every timer, tween and delta in the game at once.
	Engine.time_scale = SPEEDS[_speed_index]
	_speed_button.text = "Speed x%d" % SPEEDS[_speed_index]
