class_name Avatar
extends Node2D
## The fish kid the player controls. Swims to wherever the player taps.
##
## Movement eases in and out (smoothstep-like) instead of moving at a constant
## speed: underwater things should glide, not march.

signal arrived

@export var swim_speed: float = 320.0
@export var body_color: Color = Color("ff9f6b")

var _target := Vector2.ZERO
var _moving := false
var _facing := 1.0
var _time := 0.0


func _ready() -> void:
	_target = position


func swim_to(target: Vector2) -> void:
	_target = target
	_moving = true
	if absf(target.x - position.x) > 4.0:
		_facing = signf(target.x - position.x)


## Turn left (negative) or right (positive) without moving.
func face(direction_x: float) -> void:
	if absf(direction_x) > 1.0:
		_facing = signf(direction_x)


func _process(delta: float) -> void:
	_time += delta
	if _moving:
		var to_target := _target - position
		var dist := to_target.length()
		# Slow down over the last 80 px so it settles instead of stopping dead.
		var speed := swim_speed * clampf(dist / 80.0, 0.25, 1.0)
		if dist <= speed * delta:
			position = _target
			_moving = false
			arrived.emit()
		else:
			position += to_target / dist * speed * delta
	queue_redraw()


func _draw() -> void:
	# Idle bob, faster wiggle while swimming.
	var bob := sin(_time * (8.0 if _moving else 2.5)) * (3.0 if _moving else 4.0)
	draw_set_transform(Vector2(0, bob), 0, Vector2(_facing, 1))
	# Tail fin
	draw_colored_polygon(PackedVector2Array([Vector2(-22, 0), Vector2(-44, -16), Vector2(-44, 16)]), body_color.darkened(0.15))
	# Body
	draw_circle(Vector2.ZERO, 26, body_color)
	# Little head fin, like a tuft of hair
	draw_colored_polygon(PackedVector2Array([Vector2(-6, -24), Vector2(8, -38), Vector2(12, -22)]), body_color.darkened(0.15))
	# Cheek, eye and smile
	draw_circle(Vector2(14, 8), 6, Color(1, 0.6, 0.6, 0.6))
	draw_circle(Vector2(10, -6), 7, Color.WHITE)
	draw_circle(Vector2(12, -6), 4, Color("2b2b3a"))
	draw_arc(Vector2(14, 4), 6, deg_to_rad(20), deg_to_rad(120), 8, Color("2b2b3a"), 2, true)
