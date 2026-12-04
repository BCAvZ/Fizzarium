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


func is_ripe() -> bool:
	return growth >= 1.0 and fruit_progress >= 1.0


## World position where the fruit hangs.
func fruit_position() -> Vector2:
	return global_position + Vector2(0, -MAX_HEIGHT * growth - 8)


func harvest() -> void:
	fruit_progress = 0.0
	golden = GameState.day_number >= 2 and randf() < GOLDEN_CHANCE
	# A quick squash-and-stretch so the tap feels like it did something.
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.25, 0.8), 0.08)
	tween.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_sway_time += delta
	queue_redraw()
	# Plants grow from sunlight, so nothing grows at night.
	if not GameState.is_day():
		return
	if growth < 1.0:
		growth = minf(growth + delta / (GameState.grow_time() * seed.time_mult), 1.0)
	elif fruit_progress < 1.0:
		fruit_progress = minf(fruit_progress + delta / (GameState.fruit_time() * seed.time_mult), 1.0)
		if fruit_progress >= 1.0:
			ripened.emit()


func _draw() -> void:
	var height := lerpf(14.0, MAX_HEIGHT, growth)
	var sway := sin(_sway_time * 1.6) * 6.0 * growth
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
		if fruit_progress >= 1.0:
			draw_circle(tip, r + 6 + sin(_sway_time * 4.0) * 2.0, Color(1, 0.9, 0.5, 0.35))
		draw_circle(tip, r, GOLD if golden else seed.fruit_color)
		if golden:
			_draw_sparkle(tip + Vector2(r * 0.6, -r * 0.7), 5.0 + sin(_sway_time * 5.0) * 2.0)
		draw_circle(tip + Vector2(-r * 0.35, -r * 0.35), r * 0.3, Color(1, 1, 1, 0.6))


## A four-point twinkle, used on golden fruit.
func _draw_sparkle(at: Vector2, size: float) -> void:
	var c := Color(1, 1, 0.85, 0.9)
	draw_line(at - Vector2(size, 0), at + Vector2(size, 0), c, 2.0, true)
	draw_line(at - Vector2(0, size), at + Vector2(0, size), c, 2.0, true)
