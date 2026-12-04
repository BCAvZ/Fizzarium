extends VBoxContainer
## The night shop: one row per upgrade with its level and a buy button.
## Rebuilt whenever coins or upgrades change, which is cheap for a few rows.


func _ready() -> void:
	GameState.coins_changed.connect(func(_c): _rebuild())
	GameState.upgrades_changed.connect(_rebuild)
	_rebuild()


func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	for up in GameState.upgrade_list:
		if GameState.is_available(up):
			add_child(_make_row(up))


func _make_row(up: UpgradeData) -> Control:
	var level := GameState.level_of(up.id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := Label.new()
	name_label.text = "%s  %d/%d" % [up.display_name, level, up.max_level]
	name_label.add_theme_font_size_override("font_size", 22)
	var desc := Label.new()
	desc.text = up.description
	desc.add_theme_font_size_override("font_size", 16)
	desc.modulate.a = 0.7
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(name_label)
	info.add_child(desc)
	row.add_child(info)

	var button := Button.new()
	button.custom_minimum_size = Vector2(110, 56)
	button.add_theme_font_size_override("font_size", 22)
	if level >= up.max_level:
		button.text = "Max"
		button.disabled = true
	else:
		var cost := GameState.upgrade_cost(up)
		button.text = "%d" % cost
		button.disabled = GameState.coins < cost
		button.pressed.connect(func():
			if GameState.buy_upgrade(up):
				Sfx.play(&"buy", 0.0))
	row.add_child(button)
	return row
