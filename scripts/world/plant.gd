class_name Plant
extends Node2D
## A seaweed-like plant on one floor spot. Grows once, then keeps producing
## fruit forever (plants are permanent, per the design doc).

signal ripened

const MAX_HEIGHT := 120.0

var spot_index := -1
var seed: SeedData
## 0..1: how grown the plant itself is. Reaches 1 once and stays.
var growth := 0.0
## 0..1: progress of the next fruit. Only advances when fully grown.
var fruit_progress := 0.0

var _sway_time := randf() * TAU


func is_ripe() -> bool:
	return growth >= 1.0 and fruit_progress >= 1.0


## World position where the fruit hangs.
func fruit_position() -> Vector2:
	return global_position + Vector2(0, -MAX_HEIGHT * growth - 8)


func harvest() -> void:
	fruit_progress = 0.0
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
	var green := seed.leaf_color.lightened(0.2).lerp(seed.leaf_color, growth)
	# Two leaf blades drawn as curved polylines.
	for side in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for i in 9:
			var t := i / 8.0
			pts.append(Vector2(side * 16.0 * t * t + sway * t * t, -height * t * (0.8 if side < 0 else 1.0)))
		draw_polyline(pts, green, lerpf(4.0, 10.0, growth), true)
	if growth >= 1.0 and fruit_progress > 0.05:
		# Fruit swells as it ripens; glows a little when ready.
		var r := lerpf(3.0, seed.fruit_radius, fruit_progress)
		var tip := Vector2(sway, -height - 8)
		if fruit_progress >= 1.0:
			draw_circle(tip, r + 6 + sin(_sway_time * 4.0) * 2.0, Color(1, 0.9, 0.5, 0.35))
		draw_circle(tip, r, seed.fruit_color)
		draw_circle(tip + Vector2(-r * 0.35, -r * 0.35), r * 0.3, Color(1, 1, 1, 0.6))
