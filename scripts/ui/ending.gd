extends CanvasLayer
## The thank-you screen: fireworks over the night ocean and a picture of a
## very happy, very big Zzz with tiny Fi on top. Then endless free play.

const COLORS := [Color("ff7a8a"), Color("ffd36b"), Color("7ee0a0"), Color("8fd3f4"), Color("c9a7ff")]

var _sparks: Array = []  # [pos: Vector2, vel: Vector2, life: float, color: Color]
var _burst_timer := 0.0
var _time := 0.0

@onready var canvas: Control = $Canvas
@onready var continue_button: Button = %ContinueButton


func _ready() -> void:
	visible = false
	GameState.ending_requested.connect(_show)
	continue_button.pressed.connect(_on_continue)
	canvas.draw.connect(_draw_canvas)


func _show() -> void:
	visible = true
	canvas.modulate.a = 0.0
	create_tween().tween_property(canvas, "modulate:a", 1.0, 1.2)


func _on_continue() -> void:
	GameState.finished = true
	GameState.save_game()
	var tw := create_tween()
	tw.tween_property(canvas, "modulate:a", 0.0, 0.8)
	tw.tween_callback(func(): visible = false)
	GameState.start_next_day()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_burst_timer -= delta
	var size := canvas.size
	if _burst_timer <= 0.0:
		_burst_timer = randf_range(0.35, 0.8)
		var at := Vector2(randf_range(0.15, 0.85) * size.x, randf_range(0.1, 0.4) * size.y)
		var col: Color = COLORS.pick_random()
		Sfx.play(&"firework", 0.25, randf_range(-6.0, 0.0))
		for i in 40:
			var v := Vector2.from_angle(TAU * i / 40.0) * randf_range(120.0, 260.0)
			_sparks.append([at, v, 1.4, col])
	for spark in _sparks:
		spark[1].y += 120.0 * delta  # gentle gravity
		spark[1] *= exp(-1.2 * delta)
		spark[0] += spark[1] * delta
		spark[2] -= delta
	_sparks = _sparks.filter(func(sp): return sp[2] > 0.0)
	canvas.queue_redraw()


func _draw_canvas() -> void:
	var size := canvas.size
	canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.07, 0.18, 0.88))
	for sp in _sparks:
		var c: Color = sp[3]
		c.a = clampf(sp[2], 0.0, 1.0)
		canvas.draw_circle(sp[0], 3.5, c)
	# Happy fish picture: big Zzz, tiny Fi riding on top, both smiling.
	var center := Vector2(size.x * 0.5, size.y * 0.66)
	var bob := sin(_time * 2.0) * 6.0
	var s := 5.0
	var ink := Color("2b2b3a")
	# Zzz: the same Kenney sprite as in game, with a happy closed eye and grin.
	var zs := s * Fish.SPRITE_SCALE
	canvas.draw_set_transform(center + Vector2(0, bob), 0, Vector2(zs, zs))
	canvas.draw_texture(Fish.TEXTURE, -Fish.TEXTURE.get_size() / 2.0)
	canvas.draw_circle(Fish.EYE, 5.0, Fish.BODY_COLOR)
	canvas.draw_arc(Fish.EYE + Vector2(0, 3), 6.0, deg_to_rad(200), deg_to_rad(340), 8, ink, 3.0, true)
	canvas.draw_arc(Fish.MOUTH + Vector2(-8, -6), 12.0, deg_to_rad(10), deg_to_rad(120), 10, ink, 3.0, true)
	canvas.draw_circle(Fish.EYE + Vector2(-10, 14), 6.0, Color(1, 0.6, 0.6, 0.6))
	# Tiny Fi riding on top.
	var fi_scale := s * 0.07
	var fi_tex: Texture2D = Avatar.FRAMES["jump"]
	canvas.draw_set_transform(center + Vector2(-6 * s, -14 * s + bob), 0, Vector2(fi_scale, fi_scale))
	canvas.draw_texture(fi_tex, Vector2(-fi_tex.get_width() / 2.0, -fi_tex.get_height()))
	canvas.draw_set_transform(Vector2.ZERO)
