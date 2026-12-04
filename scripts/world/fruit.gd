class_name Fruit
extends Node2D
## A harvested fruit. Pops off the plant and sinks slowly. The player can
## flick it: it then glides through the water, slowed by drag, bouncing off
## the glass. A hungry fish nearby will chase it.

const RADIUS := 13.0
## Water drag per second (fraction of speed kept is exp(-DRAG * dt)).
const DRAG := 1.6
const SINK_ACCEL := 60.0
const MAX_SINK := 50.0

var velocity := Vector2.ZERO
## True from a flick until the fruit slows down. A thrown fruit that hits
## the fish is always eaten.
var thrown := false
## Set when a thrown fruit bounces off the glass: eaten afterwards, it pays
## the trick-shot bonus.
var trick_shot := false
## Set by World so the fruit knows the water's shape.
var world: Node2D
var _time := randf() * TAU


func pop_from(start: Vector2) -> void:
	position = start
	velocity = Vector2(randf_range(-30, 30), -60)
	scale = Vector2.ZERO
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE * 1.3, 0.12)
	tween.tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)


func flick(v: Vector2) -> void:
	velocity = v
	thrown = true
	trick_shot = false


func is_moving() -> bool:
	return velocity.length() > 40.0


func _process(delta: float) -> void:
	_time += delta
	# Drag slows it smoothly; exp() keeps it frame-rate independent.
	velocity *= exp(-DRAG * delta)
	velocity.y = minf(velocity.y + SINK_ACCEL * delta, maxf(velocity.y, MAX_SINK))
	var next := position + velocity * delta
	var clamped: Vector2 = world.clamp_to_water(next, RADIUS)
	if not clamped.is_equal_approx(next):
		# Hit the glass, surface or floor: lose most speed, bounce back a bit.
		var normal := (clamped - next).normalized()
		# A normal pointing mostly up means the floor; anything else is glass.
		if thrown and normal.y > -0.7 and velocity.length() > 150.0:
			trick_shot = true
		velocity = velocity.bounce(normal) * 0.6 if normal != Vector2.ZERO else Vector2.ZERO
	position = clamped
	if thrown and velocity.length() < 40.0:
		thrown = false
		trick_shot = false
	queue_redraw()


func _draw() -> void:
	var wobble := sin(_time * 3.0) * 1.5 if velocity.length() > 5.0 else 0.0
	if trick_shot:
		draw_circle(Vector2(wobble, 0), RADIUS + 7, Color(0.6, 1, 0.7, 0.45))
	draw_circle(Vector2(wobble, 0), RADIUS, Color("ff5d73"))
	draw_circle(Vector2(wobble - 4, -4), 4, Color(1, 1, 1, 0.6))
	draw_line(Vector2(wobble, -12), Vector2(wobble + 3, -18), Color("2e8b57"), 3)
