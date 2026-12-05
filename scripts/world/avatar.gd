class_name Avatar
extends Node2D
## Fi, the player character: a small two-legged fish creature who walks along
## the bottom of the bowl. Fi is deliberately smaller than the pet fish; the
## size gap is the early hint that the fish will one day carry Fi out.
##
## The node's origin is at Fi's feet, so `position` is a point on the floor.

signal arrived
## Fi touched down after a jump-kick (World puffs some sand).
signal landed

## Fi is Kenney's yellow helmet buddy (New Platformer Pack, CC0).
const FRAMES := {
	"idle": preload("res://assets/sprites/fi_idle.png"),
	"walk_a": preload("res://assets/sprites/fi_walk_a.png"),
	"walk_b": preload("res://assets/sprites/fi_walk_b.png"),
	"jump": preload("res://assets/sprites/fi_jump.png"),
}
const FRAME_SCALE := 0.5

## Seconds of no player input before Fi starts pottering around on their own.
const IDLE_WANDER_MIN := 3.0
const IDLE_WANDER_MAX := 6.0

@export var walk_speed: float = 200.0
## Fi is tiny next to Zzz on purpose: it sells the scale of the world.
@export var size: float = 0.7
## Set by World; Fi uses it to pick spots to wander to between the plants.
var world: Node2D

var _target := Vector2.ZERO
var _moving := false
var _facing := 1.0
var _time := 0.0
var _hop := 0.0  # current hop height, animated by hop()
## True during a jump-kick: legs swing into a kick pose.
var _kicking := false
## Kick animation: a crouch before the leap (squash), a forward flip in the
## air (spin) and a squash on landing.
var _squash := 1.0
var _spin := 0.0
var _idle_timer := randf_range(IDLE_WANDER_MIN, IDLE_WANDER_MAX)
var _wandering := false
var _dashing := false


func _ready() -> void:
	_target = position


## fast: a dash (to kick a fruit before it drifts off).
func walk_to(target: Vector2, fast := false) -> void:
	_wandering = false
	_dashing = fast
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


## Fi grabs the plant and shakes it hard: a quick side-to-side wobble with
## a squash on each tug. on_drop runs at the strongest shake.
func shake(plant_x: float, on_drop: Callable) -> void:
	face(plant_x - position.x)
	_kicking = true
	var tween := create_tween()
	tween.tween_property(self, "_squash", 0.8, 0.06)
	for i in 4:
		var lean := (0.28 if i % 2 == 0 else -0.28) * (1.0 + i * 0.15)
		tween.tween_property(self, "_spin", lean, 0.07)
		tween.parallel().tween_property(self, "_squash", 0.85 if i % 2 == 0 else 1.1, 0.07)
		if i == 2:
			tween.tween_callback(on_drop)
	tween.tween_property(self, "_spin", 0.0, 0.08)
	tween.tween_property(self, "_squash", 1.0, 0.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func(): _kicking = false)


## The big ground kick: a long wind-up (lean back, deep crouch), then a
## full spinning swing with a stretch and a hop. on_hit runs mid-swing.
func big_kick(on_hit: Callable) -> void:
	_kicking = true
	_spin = 0.0
	var tween := create_tween()
	# Wind-up: lean way back and crouch low.
	tween.tween_property(self, "_spin", _facing * 0.5, 0.16).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "_squash", 0.55, 0.16)
	tween.tween_interval(0.06)
	# Swing: whip through, stretch tall, leave the ground.
	tween.tween_property(self, "_spin", -_facing * PI * 0.9, 0.12).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(self, "_squash", 1.35, 0.12)
	tween.parallel().tween_property(self, "_hop", 40.0, 0.12).set_ease(Tween.EASE_OUT)
	tween.tween_callback(on_hit)
	# Follow-through: finish the spin and drop back down.
	tween.tween_property(self, "_spin", -_facing * TAU, 0.28)
	tween.parallel().tween_property(self, "_hop", 0.0, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(self, "_squash", 1.0, 0.28)
	tween.tween_callback(func():
		_spin = 0.0
		landed.emit())
	tween.tween_property(self, "_squash", 0.7, 0.05)
	tween.tween_property(self, "_squash", 1.0, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func(): _kicking = false)


## The jump-kick: Fi leaps up to `height`, calls on_peak at the top (the
## kick itself), then drops back down with a little squash on landing.
func jump_kick(height: float, on_peak: Callable) -> void:
	_kicking = true
	_spin = 0.0
	var tween := create_tween()
	# Wind-up: crouch.
	tween.tween_property(self, "_squash", 0.7, 0.08).set_ease(Tween.EASE_OUT)
	# Launch: stretch tall and fly up, starting the flip.
	tween.tween_property(self, "_squash", 1.15, 0.06)
	tween.parallel().tween_property(self, "_hop", height, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(self, "_spin", -_facing * PI, 0.22)
	tween.tween_callback(on_peak)
	# Finish the flip on the way down.
	tween.tween_property(self, "_hop", 0.0, 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(self, "_spin", -_facing * TAU, 0.3)
	tween.parallel().tween_property(self, "_squash", 1.0, 0.3)
	tween.tween_callback(func():
		_spin = 0.0
		landed.emit())
	# Landing squash and recover.
	tween.tween_property(self, "_squash", 0.75, 0.05)
	tween.tween_property(self, "_squash", 1.0, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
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
		var speed := walk_speed * (0.6 if _wandering else 2.2 if _dashing else 1.0) * (1.0 + GameState.stat(&"walk"))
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
	# Pick the frame: in the air -> jump, walking -> alternate two steps
	# (8 steps a second), otherwise idle with a slow breathing bob.
	var frame: Texture2D = FRAMES["idle"]
	var squash := Vector2.ONE
	if _hop > 4.0 or _kicking:
		frame = FRAMES["jump"]
	elif _moving:
		frame = FRAMES["walk_a"] if int(_time * 8.0) % 2 == 0 else FRAMES["walk_b"]
	else:
		var breath := sin(_time * 2.5) * 0.02
		squash = Vector2(1.0 - breath, 1.0 + breath)
	var k := size * FRAME_SCALE
	squash *= Vector2(1.0 / sqrt(_squash), _squash)  # squash keeps volume: wider when shorter
	if _spin != 0.0:
		# Flip around Fi's middle, not the feet.
		var mid := frame.get_height() * k * 0.5
		draw_set_transform(Vector2(0, -_hop - mid), _spin, Vector2(_facing * k, k) * squash)
		draw_texture(frame, Vector2(-frame.get_width() / 2.0, -frame.get_height() / 2.0))
		return
	draw_set_transform(Vector2(0, -_hop), 0, Vector2(_facing * k, k) * squash)
	# Frames are 256 px with the feet on the bottom edge, so (−128, −256)
	# puts Fi's feet on the node's origin, which sits on the floor.
	draw_texture(frame, Vector2(-frame.get_width() / 2.0, -frame.get_height()))
