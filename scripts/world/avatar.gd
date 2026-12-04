class_name Avatar
extends Node2D
## Fi, the player character: a small two-legged fish creature who walks along
## the bottom of the bowl. Fi is deliberately smaller than the pet fish; the
## size gap is the early hint that the fish will one day carry Fi out.
##
## The node's origin is at Fi's feet, so `position` is a point on the floor.

signal arrived

## Kenney Fish Pack orange fish (CC0) as Fi's body.
const BODY := preload("res://assets/sprites/fi_body.png")
const BODY_SCALE := 0.45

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
## True during a jump-kick: legs swing into a kick pose.
var _kicking := false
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


## The jump-kick: Fi leaps up to `height`, calls on_peak at the top (the
## kick itself), then drops back down with a little squash on landing.
func jump_kick(height: float, on_peak: Callable) -> void:
	_kicking = true
	var tween := create_tween()
	tween.tween_property(self, "_hop", height, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(on_peak)
	tween.tween_property(self, "_hop", 0.0, 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(func(): _kicking = false)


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
	if _kicking:
		swing = 10.0  # one leg out front: the kick
	var hip := Vector2(0, -16)
	for side in [-1.0, 1.0]:
		var foot := Vector2(side * 4.0 + swing * side, 0)
		draw_line(hip + Vector2(side * 4.0, 0), foot, ink, 3.0, true)
		draw_line(foot, foot + Vector2(6, 0), ink, 3.0, true)
	var bob := sin(_time * (14.0 if _moving else 2.5)) * (1.5 if _moving else 1.0)
	var c := Vector2(0, -30 + bob)
	# Body: Kenney's orange fish (CC0), small, on code-drawn legs.
	draw_set_transform(Vector2(0, -_hop) + c * Vector2(_facing * size, size), 0, Vector2(_facing * size, size) * BODY_SCALE)
	draw_texture(BODY, -BODY.get_size() / 2.0)
	# Rosy cheek and a smile so Fi reads as a kid, not a snack.
	draw_circle(Vector2(30, 14), 8, Color(1, 0.55, 0.55, 0.55))
	draw_arc(Vector2(36, 8), 8, deg_to_rad(30), deg_to_rad(120), 6, ink, 3.0, true)
