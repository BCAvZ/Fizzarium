extends CanvasLayer
## Title screen, pause menu (settings) and credits. Built in code so the
## layout lives in one readable file instead of a long .tscn.
##
## The game pauses (get_tree().paused) while any of these are open; this
## layer and Sfx keep running because their process_mode is ALWAYS.

const INK := Color(0.05, 0.07, 0.18, 0.86)
const FI_COLOR := Color("ff9f40")
const ZZZ_COLOR := Color("8fd3f4")

var _title: Control
var _zzz: Array[Label] = []
var _pause: Control
var _credits: Control
var _reset_button: Button
var _reset_armed := false
var _time := 0.0
## The title shows once per app launch; tests can turn it off.
static var show_title := true


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var menu_button := _button("Menu", _open_pause, 24)
	menu_button.custom_minimum_size = Vector2(110, 56)
	menu_button.anchor_left = 1.0
	menu_button.anchor_right = 1.0
	menu_button.offset_left = -126
	menu_button.offset_right = -16
	menu_button.offset_top = 16
	menu_button.offset_bottom = 72
	menu_button.modulate.a = 0.75
	add_child(menu_button)
	_build_title()
	_build_pause()
	_build_credits()
	if show_title:
		show_title = false
		_title.visible = true
		get_tree().paused = true


func _process(delta: float) -> void:
	_time += delta
	if _title.visible:
		# The z's float up and down like the bubbles Zzz snores at night.
		for i in _zzz.size():
			_zzz[i].position.y = sin(_time * 2.2 + i * 0.9) * 10.0 - i * 10.0


## Android back button: close the top panel, or open the menu.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()


## Esc on PC does what the back button does on Android; on the title
## screen, Enter or Space starts like a click.
func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var key := (event as InputEventKey).keycode
	if key == KEY_ESCAPE:
		_back()
		get_viewport().set_input_as_handled()
	elif _title.visible and key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not (event as InputEventKey).alt_pressed:
		_start()
		get_viewport().set_input_as_handled()


func _back() -> void:
	if _credits.visible:
		_credits.visible = false
		_pause.visible = true
	elif _pause.visible:
		_close_pause()
	elif not _title.visible:
		_open_pause()


# --- Title -------------------------------------------------------------------

func _build_title() -> void:
	_title = _overlay()
	var box := _center_box(_title)
	# The logo: "Fi" (the kid) + "zzz" (the sleepy fish) + "arium".
	var logo := HBoxContainer.new()
	logo.alignment = BoxContainer.ALIGNMENT_CENTER
	logo.add_theme_constant_override("separation", 0)
	logo.add_child(_label("Fi", 110, FI_COLOR))
	for ch in "zzz":
		# Each z sits in its own fixed-size box so it can bob without
		# shifting the rest of the word.
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(56, 150)
		var z := _label(ch, 96, ZZZ_COLOR)
		z.size = Vector2(56, 150)
		holder.add_child(z)
		_zzz.append(z)
		logo.add_child(holder)
	logo.add_child(_label("arium", 110, Color.WHITE))
	box.add_child(logo)
	box.add_child(_label("Fi and a hungry fish, from a beach aquarium to the ocean", 28, Color(1, 1, 1, 0.8)))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 40)
	box.add_child(spacer)
	var play := _button("Click to play" if Desktop.is_desktop() else "Tap to play", _start, 34)
	play.custom_minimum_size = Vector2(320, 80)
	play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(play)
	# A tap anywhere also starts: nobody should have to aim at a button.
	_title.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed or e is InputEventScreenTouch and e.pressed:
			_start())


func _start() -> void:
	if not _title.visible:
		return
	Sfx.play(&"click", 0.0)
	var tw := create_tween()
	tw.tween_property(_title, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		_title.visible = false
		_title.modulate.a = 1.0
		get_tree().paused = false)


# --- Pause / settings --------------------------------------------------------

func _build_pause() -> void:
	_pause = _overlay()
	var box := _center_box(_pause)
	box.add_child(_label("Paused", 56, Color.WHITE))
	box.add_child(_button("Resume", _close_pause))
	box.add_child(_toggle("Sound effects", Sfx.sfx_enabled, func(on):
		Sfx.sfx_enabled = on
		Sfx.save_settings()))
	box.add_child(_toggle("Rain and water sounds", Sfx.ambience_enabled, func(on):
		Sfx.ambience_enabled = on
		Sfx.save_settings()))
	if Desktop.is_desktop():
		box.add_child(_toggle("Fullscreen (F11)", Desktop.fullscreen, func(on):
			Desktop.set_fullscreen(on)))
	box.add_child(_button("Credits", func():
		_pause.visible = false
		_credits.visible = true))
	_reset_button = _button("Start over", _on_reset)
	box.add_child(_reset_button)
	if Desktop.is_desktop():
		# Phones close apps from the system; a PC game needs its own exit.
		box.add_child(_button("Save and quit", func():
			GameState.save_game()
			get_tree().quit()))


func _open_pause() -> void:
	if _title.visible:
		return
	Sfx.play(&"click", 0.0)
	_reset_armed = false
	_reset_button.text = "Start over"
	_pause.visible = true
	get_tree().paused = true


func _close_pause() -> void:
	Sfx.play(&"click", 0.0)
	_pause.visible = false
	_credits.visible = false
	get_tree().paused = false


## Two taps to erase a save: a mis-tap should never cost someone two hours.
func _on_reset() -> void:
	if not _reset_armed:
		_reset_armed = true
		_reset_button.text = ("Click" if Desktop.is_desktop() else "Tap") + " again to erase everything"
		return
	_pause.visible = false
	get_tree().paused = false
	GameState.reset_game()


# --- Credits -----------------------------------------------------------------

func _build_credits() -> void:
	_credits = _overlay()
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	_credits.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	margin.add_child(col)
	col.add_child(_label("Credits", 48, Color.WHITE))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("normal_font_size", 20)
	text.add_theme_font_size_override("bold_font_size", 24)
	text.text = _credits_text()
	scroll.add_child(text)
	var back := _button("Back", func():
		_credits.visible = false
		_pause.visible = true)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(back)


func _credits_text() -> String:
	var lines := PackedStringArray([
		"[b]Fizzarium[/b]",
		"Made by Bart, built together with Claude.",
		"",
		"[b]Art[/b]",
		"Fish Pack, New Platformer Pack and Background Elements by Kenney (kenney.nl), CC0.",
		"",
		"[b]Sound[/b]",
		"Interface Sounds by Kenney (kenney.nl), CC0.",
		"Rain, water, gulp, bubble and the trick-shot chime were synthesized for this game.",
		"",
		"[b]Engine[/b]",
		"Made with Godot Engine (godotengine.org).",
		"",
		Engine.get_license_text(),
	])
	return "\n".join(lines)


# --- Small builders ----------------------------------------------------------

func _overlay() -> Control:
	var panel := ColorRect.new()
	panel.color = INK
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP  # block taps to the game
	panel.visible = false
	add_child(panel)
	return panel


func _center_box(parent: Control) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(center)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	return box


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, on_press: Callable, font_size := 28) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(420, 64)  # thumb-sized
	b.add_theme_font_size_override("font_size", font_size)
	b.pressed.connect(on_press)
	return b


func _toggle(text: String, on: bool, on_change: Callable) -> CheckButton:
	var t := CheckButton.new()
	t.text = text
	t.button_pressed = on
	t.custom_minimum_size = Vector2(420, 64)
	t.add_theme_font_size_override("font_size", 26)
	t.toggled.connect(on_change)
	return t
