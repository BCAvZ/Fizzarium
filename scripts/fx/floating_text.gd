class_name FloatingText
extends Label
## "+12" style pop-up that floats up and fades. Use FloatingText.spawn().


static func spawn(parent: Node, at: Vector2, text: String, color := Color.WHITE,
		duration := 0.7, rise := 70.0, font_size := 34) -> void:
	var label := FloatingText.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
	label.add_theme_constant_override("outline_size", 6)
	label.position = at - Vector2(24, 40)
	parent.add_child(label)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y - rise, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(label, "modulate:a", 0.0, duration).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)
