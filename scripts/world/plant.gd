class_name Plant
extends Node2D
## A seaweed-like plant on one floor spot. Grows once, then keeps producing
## fruit forever (plants are permanent, per the design doc).

signal ripened

const MAX_HEIGHT := 120.0
const MAX_WIDTH := 64.0

var spot_index := -1
var seed: SeedData
## 0..1: how grown the plant itself is. Reaches 1 once and stays.
var growth := 0.0
## 0..1: progress of the next fruit. Only advances when fully grown.
var fruit_progress := 0.0

var _sway_time := randf() * TAU
## Now and then a fruit grows golden: it pays 4x, but only as a trick shot.
var golden := false
const GOLDEN_CHANCE := 0.15
const GOLD := Color("ffd54a")

## Springy bend: pokes (Fi walking through, fruit brushing past, a kick)
## push the top sideways and it wobbles back. A damped spring, so it settles.
var _bend := 0.0
var _bend_vel := 0.0
const BEND_STIFFNESS := 60.0
const BEND_DAMPING := 5.0
## Leaf bits that fly off on harvest: pos, vel, life, spin.
var _bits: Array[Dictionary] = []
## Seconds since the fruit ripened, for the "ready!" pop and wiggle rhythm.
var _ripe_time := -1.0
var _popped_in := false


func is_ripe() -> bool:
	return growth >= 1.0 and fruit_progress >= 1.0


## World position where the fruit hangs.
func fruit_position() -> Vector2:
	return global_position + Vector2(0, -MAX_HEIGHT * growth - 8)


## Pushes the plant sideways (positive = right). Strength in px/s.
func poke(strength: float) -> void:
	_bend_vel += strength


## Grows in from nothing with a springy overshoot when first planted.
func pop_in() -> void:
	scale = Vector2(0.2, 0.0)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.25, 1.3), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func harvest() -> void:
	fruit_progress = 0.0
	_ripe_time = -1.0
	poke(randf_range(-160.0, 160.0))
	# A few leaf bits flutter off.
	var tip := Vector2(_bend, -lerpf(14.0, MAX_HEIGHT, growth))
	for i in 5:
		_bits.append({"pos": tip + Vector2(randf_range(-8, 8), randf_range(-10, 10)),
				"vel": Vector2(randf_range(-90, 90), randf_range(-160, -60)),
				"life": randf_range(0.6, 1.0), "spin": randf() * TAU})
	golden = GameState.day_number >= 2 and randf() < GOLDEN_CHANCE + GameState.stat(&"golden")
	# A quick squash-and-stretch so the tap feels like it did something.
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.25, 0.8), 0.08)
	tween.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_sway_time += delta
	# Spring: accelerate back toward straight, lose a little energy each step.
	_bend_vel += (-BEND_STIFFNESS * _bend - BEND_DAMPING * _bend_vel) * delta
	_bend += _bend_vel * delta
	_bend = clampf(_bend, -40.0, 40.0)
	if _ripe_time >= 0.0:
		_ripe_time += delta
	elif is_ripe():
		_ripe_time = 0.5  # ripe from a save: wiggle, but no "just ripened" pop
	for b in _bits:
		b.vel.y += 160.0 * delta  # slow sink in water
		b.vel *= exp(-2.0 * delta)
		b.pos += b.vel * delta
		b.life -= delta
		b.spin += delta * 6.0
	_bits = _bits.filter(func(b): return b.life > 0.0)
	queue_redraw()
	# Plants grow from sunlight, so nothing grows at night.
	if not GameState.is_day():
		return
	if growth < 1.0:
		growth = minf(growth + delta / (GameState.grow_time() * seed.time_mult), 1.0)
		if growth >= 1.0:
			# Fully grown: a happy stretch.
			var tween := create_tween()
			tween.tween_property(self, "scale", Vector2(0.85, 1.18), 0.12)
			tween.tween_property(self, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	elif fruit_progress < 1.0:
		fruit_progress = minf(fruit_progress + delta / (GameState.fruit_time() * seed.time_mult), 1.0)
		if fruit_progress >= 1.0:
			_ripe_time = 0.0
			poke(120.0 if randf() < 0.5 else -120.0)
			ripened.emit()


func _draw() -> void:
	var height := lerpf(14.0, MAX_HEIGHT, growth)
	var sway := sin(_sway_time * 1.6) * 6.0 * growth + _bend
	# Ripe plants do a little shimmy every couple of seconds: "pick me!"
	if _ripe_time >= 0.0:
		var beat := fmod(_ripe_time, 2.2)
		if beat < 0.45:
			sway += sin(beat * 40.0) * 5.0 * (1.0 - beat / 0.45)
	# The seaweed sprite is stretched to the plant's height and sheared for the
	# sway (the base stays put, the top moves). Young plants are paler.
	var tex := seed.plant_texture
	var k := height / tex.get_height()
	# Columns of the matrix: x axis (width), y axis (height + shear), origin.
	# A sprite pixel at y = -tex height ends up `sway` px to the side.
	# Width follows height, but wide sprites (coral) are capped so one plant
	# doesn't swallow its neighbours.
	var kx := minf(k * lerpf(0.55, 0.9, growth), MAX_WIDTH / tex.get_width())
	draw_set_transform_matrix(Transform2D(Vector2(kx, 0), Vector2(-sway / tex.get_height(), k), Vector2.ZERO))
	draw_texture(tex, Vector2(-tex.get_width() / 2.0, -tex.get_height()), Color(1, 1, 1, lerpf(0.6, 1.0, growth)))
	draw_set_transform(Vector2.ZERO)
	if growth >= 1.0 and fruit_progress > 0.05:
		# Fruit swells as it ripens; glows a little when ready.
		var r := lerpf(3.0, seed.fruit_radius, fruit_progress)
		var tip := Vector2(sway, -height - 8)
		if _ripe_time >= 0.0:
			# Pops a size up the moment it ripens, then settles with a bob.
			var pop := maxf(0.0, 0.3 - _ripe_time) * 1.6
			r *= 1.0 + pop
			tip.y += sin(_sway_time * 3.0) * 1.5
		if fruit_progress >= 1.0:
			draw_circle(tip, r + 6 + sin(_sway_time * 4.0) * 2.0, Color(1, 0.9, 0.5, 0.35))
		draw_circle(tip, r, GOLD if golden else seed.fruit_color)
		if golden:
			_draw_sparkle(tip + Vector2(r * 0.6, -r * 0.7), 5.0 + sin(_sway_time * 5.0) * 2.0)
		draw_circle(tip + Vector2(-r * 0.35, -r * 0.35), r * 0.3, Color(1, 1, 1, 0.6))
	_draw_bits()


func _draw_bits() -> void:
	for b in _bits:
		var a: float = clampf(b.life * 1.5, 0.0, 1.0)
		var d := Vector2(cos(b.spin), sin(b.spin)) * 5.0
		draw_line(b.pos - d, b.pos + d, Color(0.35, 0.8, 0.45, a), 4.0, true)


## A four-point twinkle, used on golden fruit.
func _draw_sparkle(at: Vector2, size: float) -> void:
	var c := Color(1, 1, 0.85, 0.9)
	draw_line(at - Vector2(size, 0), at + Vector2(size, 0), c, 2.0, true)
	draw_line(at - Vector2(0, size), at + Vector2(0, size), c, 2.0, true)
