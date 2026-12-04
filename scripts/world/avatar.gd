class_name Avatar
extends Node2D
## Fi, the player character: a small two-legged fish creature who walks along
## the bottom of the bowl. Fi is deliberately smaller than the pet fish; the
## size gap is the early hint that the fish will one day carry Fi out.
##
## The node's origin is at Fi's feet, so `position` is a point on the floor.

signal arrived

## Seconds of no player input before Fi starts pottering around on their own.
const IDLE_WANDER_MIN := 3.0
const IDLE_WANDER_MAX := 6.0

@export var walk_speed: float = 200.0
## Fi is tiny next to Zzz on purpose: it sells the scale of the world.
@export var size: float = 0.7
## Set by World; Fi uses it to pick spots to wander to between the plants.
var world: Node2D
@export var body_color: Color = Color("ff9f6b")

var _target := Vector2.ZERO
var _moving := false
var _facing := 1.0
var _time := 0.0
var _hop := 0.0  # current hop height, animated by hop()
var _idle_timer := randf_range(IDLE_WANDER_MIN, IDLE_WANDER_MAX)
var _wandering := false


func _ready() -> void:
	_target = position


func walk_to(target: Vector2) -> void:
	_wandering = false
	_idle_timer = randf_range(IDLE_WANDER_MIN, IDLE_WANDER_MAX)
	_set_target(target)


func _set_target(target: Vector2) -> void:
	_target = target
	_moving = true
	face(target.x - position.x)


## Turn left (negative) or right (positive) without moving.
func face(direction_x: float) -> void:
	if absf(direction_x) > 1.0:
		_facing = signf(direction_x)


## A little jump, used when Fi harvests or plants.
func hop() -> void:
	var tween := create_tween()
	tween.tween_property(self, "_hop", 28.0, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, "_hop", 0.0, 0.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _process(delta: float) -> void:
	_time += delta
	if not _moving and world:
		_idle_timer -= delta
		if _idle_timer <= 0.0:
			# Potter off to a random spot, often darting between the plants.
			_idle_timer = randf_range(IDLE_WANDER_MIN, IDLE_WANDER_MAX)
			_wandering = true
			_set_target(world.floor_point(position.x + randf_range(-160.0, 160.0)))
	if _moving:
		var speed := walk_speed * (0.6 if _wandering else 1.0)
		var to_target := _target - position
		var dist := to_target.length()
		if dist <= speed * delta:
			position = _target
			_moving = false
			if not _wandering:
				arrived.emit()
			_wandering = false
		else:
			position += to_target / dist * speed * delta
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0, -_hop), 0, Vector2(_facing * size, size))
	var ink := Color("2b2b3a")
	# Legs: swing back and forth while walking, stand still otherwise.
	var swing := sin(_time * 14.0) * 7.0 if _moving else 0.0
	var hip := Vector2(0, -16)
	for side in [-1.0, 1.0]:
		var foot := Vector2(side * 4.0 + swing * side, 0)
		draw_line(hip + Vector2(side * 4.0, 0), foot, ink, 3.0, true)
		draw_line(foot, foot + Vector2(6, 0), ink, 3.0, true)
	var bob := sin(_time * (14.0 if _moving else 2.5)) * (1.5 if _moving else 1.0)
	var c := Vector2(0, -30 + bob)
	# Tail fin, body, head fin
	draw_colored_polygon(PackedVector2Array([c + Vector2(-12, 0), c + Vector2(-24, -9), c + Vector2(-24, 9)]), body_color.darkened(0.15))
	draw_circle(c, 15, body_color)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -14), c + Vector2(4, -23), c + Vector2(7, -13)]), body_color.darkened(0.15))
	# Eye, cheek, smile
	draw_circle(c + Vector2(6, -4), 4.5, Color.WHITE)
	draw_circle(c + Vector2(7, -4), 2.5, ink)
	draw_circle(c + Vector2(9, 5), 3.5, Color(1, 0.6, 0.6, 0.6))
	draw_arc(c + Vector2(8, 2), 3.5, deg_to_rad(20), deg_to_rad(120), 6, ink, 1.5, true)
