extends Node2D
## Step 1 placeholder: tap anywhere for +1 coin with a pop-up number.
## Its only job is to prove the build runs and touch works on a phone.
## The real world 1 scene replaces it in step 2.

@onready var coin_label: Label = %CoinLabel


func _ready() -> void:
	GameState.coins_changed.connect(_on_coins_changed)
	_on_coins_changed(GameState.coins)


func _unhandled_input(event: InputEvent) -> void:
	# Godot turns a finger tap into a mouse click by default
	# (input_devices/pointing/emulate_mouse_from_touch), so this one check
	# covers both the phone and the PC.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		GameState.add_coins(1)
		_spawn_pop(event.position, "+1")


func _on_coins_changed(total: int) -> void:
	coin_label.text = "Coins: %d" % total


func _spawn_pop(at: Vector2, text: String) -> void:
	var pop := Label.new()
	pop.text = text
	pop.add_theme_font_size_override("font_size", 40)
	pop.position = at - Vector2(20, 30)
	add_child(pop)
	# Float up and fade out, then free itself.
	var tween := create_tween().set_parallel()
	tween.tween_property(pop, "position:y", pop.position.y - 80.0, 0.6).set_ease(Tween.EASE_OUT)
	tween.tween_property(pop, "modulate:a", 0.0, 0.6).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(pop.queue_free)
