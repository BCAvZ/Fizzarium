class_name Seagull
extends Node2D
## A seagull that now and then glides across the sky above the tank. A
## fruit kicked up out of the water that hits it pulls off a "Gull shot!"
## trick: the fruit bounces off, and the gull looks shocked, loses a
## feather and flaps off in a fluster. Drawn in code (no sprite needed).

const RADIUS := 40.0
const SCALE := 1.4
const SPEED := 150.0
## Seconds between visits.
const GAP_MIN := 10.0
const GAP_MAX := 20.0

var world: Node2D
var _active := false
var _dir := 1.0
var _wait := 6.0
var _time := 0.0
var _base_y := 0.0
## Seconds left of the shocked look (0 = calm).
var _shock := 0.0
var _feathers: Array[Vector4] = []  # x, y, age, spin


func _process(delta: float) -> void:
	_time += delta
	_update_feathers(delta)
	if not _active:
		_wait -= delta
		if _wait <= 0.0 and GameState.is_day() and not world.fish.scripted:
			_start()
		queue_redraw()
		return
	_shock = maxf(_shock - delta, 0.0)
	# Glide, with a slow bob. Shocked: a burst of speed and a climb.
	var speed := SPEED * (2.2 if _shock > 0.0 else 1.0)
	position.x += _dir * speed * delta
	if _shock > 0.0:
		_base_y -= 60.0 * delta
	position.y = _base_y + sin(_time * 1.6) * 10.0
	var w: float = world.get_viewport_rect().size.x
	if position.x < -120.0 or position.x > w + 120.0:
		_active = false
		_wait = randf_range(GAP_MIN, GAP_MAX)
	queue_redraw()


func _start() -> void:
	_active = true
	_shock = 0.0
	_dir = 1.0 if randf() < 0.5 else -1.0
	var w: float = world.get_viewport_rect().size.x
	position.x = -100.0 if _dir > 0.0 else w + 100.0
	# Up in the air above the water, low enough for a good kick to reach.
	var surface: float = world.water_surface_y()
	_base_y = surface - randf_range(55.0, 105.0)
	position.y = _base_y
	Sfx.play(&"bubble", 0.1, -10.0, 1.8)  # a little "kee" chirp


func is_flying() -> bool:
	return _active


## Called by World for each fruit in the air. Returns true on a hit.
func try_hit(fruit: Fruit) -> bool:
	if not _active or _shock > 0.0:
		return false
	var d := fruit.position - position
	if d.length() > RADIUS + fruit.seed.fruit_radius:
		return false
	var n := d.normalized() if d.length() > 0.1 else Vector2.DOWN
	if n.y < 0.2:
		n = (n + Vector2(0, 0.6)).normalized()  # always knock it back down
	fruit.velocity = fruit.velocity.bounce(-n) if fruit.velocity.dot(n) < 0.0 else fruit.velocity
	fruit.velocity = fruit.velocity.normalized() * maxf(fruit.velocity.length(), 300.0)
	fruit.add_trick("Gull shot!")
	_shock = 1.4
	for k in 4:
		_feathers.append(Vector4(position.x + randf_range(-12, 12), position.y + randf_range(-8, 8), 0.0, randf_range(-3, 3)))
	Sfx.play(&"bubble", 0.0, -2.0, 2.2)
	return true


func _update_feathers(delta: float) -> void:
	for i in _feathers.size():
		var f := _feathers[i]
		f.z += delta
		f.x += sin(f.z * 3.0 + f.w) * 30.0 * delta
		f.y += 40.0 * delta
		_feathers[i] = f
	_feathers = _feathers.filter(func(f): return f.z < 2.0)


func _draw() -> void:
	for f in _feathers:
		var a := 1.0 - f.z / 2.0
		draw_set_transform(Vector2(f.x, f.y) - position, sin(f.z * 4.0 + f.w) * 0.8, Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([Vector2(-7, 0), Vector2(0, -2.5), Vector2(7, 0), Vector2(0, 2.5)]), Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO)
	if not _active:
		return
	var shocked := _shock > 0.0
	# Face the way it flies; shocked = a wobble.
	var tilt := sin(_time * 30.0) * 0.25 * minf(_shock, 1.0)
	draw_set_transform(Vector2.ZERO, tilt, Vector2(_dir, 1.0) * SCALE)
	var ink := Color(0.25, 0.28, 0.35)
	var flap := sin(_time * (14.0 if shocked else 5.0))
	# Far wing, body, near wing.
	_wing(Vector2(-4, -6), flap, Color(0.78, 0.8, 0.85), ink)
	var body := PackedVector2Array()
	for k in 16:
		var a := k / 16.0 * TAU
		body.append(Vector2(cos(a) * 26.0, sin(a) * 12.0))
	draw_colored_polygon(body, Color.WHITE)
	draw_polyline(body + PackedVector2Array([body[0]]), ink, 2.0, true)
	# Tail.
	draw_colored_polygon(PackedVector2Array([Vector2(-22, -4), Vector2(-38, -10), Vector2(-36, 6), Vector2(-22, 4)]), Color(0.9, 0.91, 0.94))
	# Head.
	var head := Vector2(24, -8)
	draw_circle(head, 11.0, Color.WHITE)
	draw_arc(head, 11.0, 0, TAU, 20, ink, 2.0, true)
	# Beak: open wide when shocked.
	var beak := Color("ffb347")
	if shocked:
		draw_colored_polygon(PackedVector2Array([head + Vector2(8, -4), head + Vector2(24, -9), head + Vector2(10, -1)]), beak)
		draw_colored_polygon(PackedVector2Array([head + Vector2(8, 2), head + Vector2(22, 8), head + Vector2(10, 0)]), beak)
	else:
		draw_colored_polygon(PackedVector2Array([head + Vector2(8, -3), head + Vector2(22, 1), head + Vector2(8, 3)]), beak)
	# Eye: a calm dot, or big round shocked eyes with tiny pupils.
	if shocked:
		draw_circle(head + Vector2(2, -3), 5.5, Color.WHITE)
		draw_arc(head + Vector2(2, -3), 5.5, 0, TAU, 16, ink, 1.5, true)
		draw_circle(head + Vector2(3, -3), 1.6, ink)
	else:
		draw_circle(head + Vector2(3, -3), 2.2, ink)
	_wing(Vector2(2, -4), flap, Color(0.86, 0.88, 0.92), ink)
	draw_set_transform(Vector2.ZERO)
	if shocked:
		# A "!" above its head, on screen-up whatever way it faces.
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(22 * _dir - 6, -40), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("ff5a5a"))


func _wing(root: Vector2, flap: float, col: Color, ink: Color) -> void:
	var tip := root + Vector2(-14, -34 * flap)
	var pts := PackedVector2Array([root + Vector2(10, 0), tip + Vector2(6, 0), tip, tip + Vector2(-10, 4 * signf(flap)), root + Vector2(-12, 0)])
	draw_colored_polygon(pts, col)
	draw_polyline(pts + PackedVector2Array([pts[0]]), ink, 1.5, true)
	# Grey-black wing tip, like a real gull.
	draw_circle(tip, 4.0, Color(0.3, 0.32, 0.38))
