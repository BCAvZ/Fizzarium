class_name Fruit
extends Node2D
## A harvested fruit. Pops off the plant, then sinks slowly to the floor and
## waits there. Step 4 lets the player flick it toward the fish.

var floor_y := 0.0
var _sink_speed := 0.0
var _time := randf() * TAU


func pop_from(start: Vector2, rest_floor_y: float) -> void:
	position = start
	floor_y = rest_floor_y
	scale = Vector2.ZERO
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE * 1.3, 0.12)
	tween.tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(self, "position:y", start.y - 30.0, 0.25).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_time += delta
	if position.y < floor_y:
		# Water drag: fall at a gentle capped speed.
		_sink_speed = minf(_sink_speed + 60.0 * delta, 50.0)
		position.y = minf(position.y + _sink_speed * delta, floor_y)
	queue_redraw()


func _draw() -> void:
	var wobble := sin(_time * 3.0) * 1.5 if position.y < floor_y else 0.0
	draw_circle(Vector2(wobble, 0), 13, Color("ff5d73"))
	draw_circle(Vector2(wobble - 4, -4), 4, Color(1, 1, 1, 0.6))
	draw_line(Vector2(wobble, -12), Vector2(wobble + 3, -18), Color("2e8b57"), 3)
