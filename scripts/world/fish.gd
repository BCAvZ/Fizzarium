class_name Fish
extends Node2D
## Zzz, the pet fish (the "zzz" in Fizzarium). Wanders lazily; when hungry it chases fruit it can see and
## eats it for coins. Flicked (moving) fruit is noticed from further away,
## which is what makes flicking toward the fish worth doing.

signal ate(at: Vector2, trick_name: String, trick_count: int, value_mult: float, bubbled: bool)

const NOTICE_RADIUS := 360.0
## Kenney Fish Pack sprite (CC0, recoloured goldfish orange so it stands out
## against blue water). Drawn at SPRITE_SCALE so it matches the
## old placeholder's size; EYE and MOUTH are in sprite pixels from its centre.
const TEXTURE := preload("res://assets/sprites/zzz.png")
const SPRITE_SCALE := 0.55
const EYE := Vector2(37.5, -0.6)
const MOUTH := Vector2(52, 12)
const BODY_COLOR := Color8(255, 168, 49)
const INK := Color8(124, 86, 28)
## The tail is drawn as its own slice that swings around this joint (sprite
## pixels from the centre); the rest of the body stays put.
const TAIL_JOINT := -24.0
const NOTICE_RADIUS_MOVING := 560.0
## Draw scale on arrival in this world (set by World from WorldData). Zzz
## grows up to +60% as it eats, then it's big enough to leave.
var base_size := 2.6

@export var wander_speed: float = 55.0
@export var color: Color = Color("5aa9ff")

var world: Node2D
## Seconds since the last meal. Hungry once it passes feed_cooldown_sec.
var since_meal := 999.0
var _target := Vector2.ZERO
var _wander_timer := 0.0
var _facing := 1.0
var _time := randf() * TAU
var _chasing: Fruit
var sleeping := false
## When true, World is steering Zzz (the leap); normal behaviour pauses.
var scripted := false
var _z_timer := 0.0

## Hunting is a readable rhythm so players can play around it:
## AIM (stops, wiggles, eyes locked: about to go), DART (straight lunge at
## where the fruit was), REST (coasts and catches its breath). A shot
## thrown during REST, or past Zzz mid-AIM, can still be turned into a
## trick shot before Zzz gets to it.
enum Hunt { NONE, AIM, DART, REST }
const AIM_TIME := 0.45
const DART_SPEED := 720.0
const DART_DRAG := 3.2
const REST_TIME := 1.1
var hunt := Hunt.NONE
var _hunt_timer := 0.0
var _dart_velocity := Vector2.ZERO


func size() -> float:
	return base_size * (1.0 + 0.6 * GameState.growth_fraction())


## Where the mouth is in world space (fruit near it counts as in reach).
func mouth_position() -> Vector2:
	return position + Vector2(_facing * MOUTH.x, MOUTH.y) * SPRITE_SCALE * size()


func can_reach(p: Vector2) -> bool:
	return position.distance_to(p) <= eat_distance() or mouth_position().distance_to(p) <= eat_distance() * 0.6


func eat_distance() -> float:
	return 22.0 * size()


func is_hungry() -> bool:
	return since_meal >= GameState.balance.feed_cooldown_sec / (1.0 + GameState.stat(&"hunger"))


func _ready() -> void:
	_target = position


func _ready_for_morning() -> void:
	sleeping = false
	# Hunger resets each morning: Zzz wakes up hungry.
	since_meal = 999.0


func _process(delta: float) -> void:
	_time += delta
	if scripted:
		queue_redraw()
		return
	_breathe_bubbles(delta)
	if not GameState.is_day():
		_night_process(delta)
		return
	if sleeping:
		_ready_for_morning()
	since_meal += delta
	# A thrown fruit that reaches the fish is eaten, hungry or not.
	for f in world.fruits_node.get_children():
		var fruit := f as Fruit
		if fruit and fruit.thrown and not fruit.is_queued_for_deletion() \
				and can_reach(fruit.position):
			# Bart's rule: a trick only counts if the fruit flies right into
			# the mouth. Bumping Zzz's body makes it a plain meal.
			# Straight into the mouth, without the fish lunging for it,
			# pays a 1.5x bonus on top.
			var in_mouth := mouth_position().distance_to(fruit.position) <= eat_distance() * 0.6
			if not in_mouth:
				fruit.clear_tricks()
			_eat(fruit, in_mouth and hunt != Hunt.DART)
	if _hunt_process(delta):
		queue_redraw()
		return
	var speed := wander_speed
	_wander_timer -= delta
	if _wander_timer <= 0.0 or position.distance_to(_target) < 8.0:
		_wander_timer = randf_range(2.0, 4.0)
		var offset: Vector2 = Vector2(randf_range(-1, 1), randf_range(-0.6, 0.6)) * world.data.bowl_radius * Vector2(1.0, world.data.height_ratio)
		_target = _swim_space(world.bowl_center + offset)
	var to_target := _target - position
	var step := minf(speed * delta, to_target.length())
	if to_target.length() > 0.5:
		position += to_target.normalized() * step
		if absf(to_target.x) > 3.0:
			_facing = signf(to_target.x)
	queue_redraw()


## Runs the AIM/DART/REST rhythm. Returns true while it is in charge of
## movement (so wandering is skipped).
func _hunt_process(delta: float) -> bool:
	match hunt:
		Hunt.NONE:
			if not is_hungry():
				return false
			_chasing = _pick_fruit()
			if _chasing == null:
				return false
			hunt = Hunt.AIM
			_hunt_timer = AIM_TIME
			return true
		Hunt.AIM:
			if not is_instance_valid(_chasing) or _chasing.is_queued_for_deletion():
				_end_hunt(0.3)
				return true
			_face(_chasing.position.x - position.x)
			_hunt_timer -= delta
			if _hunt_timer <= 0.0:
				# Lunge at where the fruit is now: a moving fruit can slip past.
				# Leads a slowly sinking fruit a little, but not a fast flick:
				# a well-thrown fruit should be able to beat Zzz.
				var lead := _chasing.velocity.limit_length(60.0) * 0.4
				var to := _chasing.position + lead - position
				# Fast enough to cover the gap before drag stops it.
				_dart_velocity = to.normalized() * minf(DART_SPEED, to.length() * DART_DRAG * 1.15 + 120.0)
				hunt = Hunt.DART
			return true
		Hunt.DART:
			_dart_velocity *= exp(-DART_DRAG * delta)
			position = _swim_space(position + _dart_velocity * delta)
			_face(_dart_velocity.x)
			# Anything in reach of the mouth during the lunge is eaten.
			for f in world.fruits_node.get_children():
				var fruit := f as Fruit
				if fruit and not fruit.is_queued_for_deletion() and can_reach(fruit.position):
					fruit.clear_tricks()  # Zzz went and got it: plain meal
					_eat(fruit)
					_end_hunt(REST_TIME)
					return true
			if _dart_velocity.length() < 40.0:
				_end_hunt(REST_TIME * 0.6)  # missed: a shorter breather
			return true
		Hunt.REST:
			_hunt_timer -= delta
			# Coast gently; the slow wiggle shows it's catching its breath.
			_target = position
			if _hunt_timer <= 0.0:
				hunt = Hunt.NONE
			return true
	return false


## Where Zzz may swim: in the water and never down in the sand. Half the
## sprite's height plus a little gap stays clear of the floor.
func _swim_space(p: Vector2) -> Vector2:
	var q: Vector2 = world.clamp_to_water(p, 30.0 * size())
	var half_height := TEXTURE.get_height() * 0.5 * SPRITE_SCALE * size()
	q.y = minf(q.y, world.floor_y() - half_height - 12.0)
	return q


func _end_hunt(rest: float) -> void:
	hunt = Hunt.REST
	_hunt_timer = rest
	_chasing = null
	_dart_velocity = Vector2.ZERO


func _face(dx: float) -> void:
	if absf(dx) > 3.0:
		_facing = signf(dx)


## At night Zzz swims under the big background leaf and falls asleep,
## blowing z bubbles (the "zzz" in Fizzarium).
func _night_process(delta: float) -> void:
	hunt = Hunt.NONE
	_chasing = null
	var bed: Vector2 = world.sleep_spot()
	var to_bed := bed - position
	if to_bed.length() > 4.0:
		sleeping = false
		position += to_bed.limit_length(wander_speed * 1.5 * delta)
		if absf(to_bed.x) > 3.0:
			_facing = signf(to_bed.x)
	else:
		sleeping = true
		_z_timer -= delta
		if _z_timer <= 0.0:
			_z_timer = 1.3
			var mouth := position + Vector2(_facing * 30.0 * size(), -10.0)
			FloatingText.spawn(world, mouth, "z", Color(1, 1, 1, 0.9), 2.2, 110.0, randi_range(24, 38))
	queue_redraw()


func _pick_fruit() -> Fruit:
	var best: Fruit = null
	var best_dist := INF
	for f in world.fruits_node.get_children():
		var fruit := f as Fruit
		if fruit == null or fruit.is_queued_for_deletion():
			continue
		var d := position.distance_to(fruit.position)
		var radius := NOTICE_RADIUS_MOVING if fruit.is_moving() else NOTICE_RADIUS
		if d <= radius and d < best_dist:
			best = fruit
			best_dist = d
	return best


## Bonus for a fruit that flies straight into the mouth.
const STRAIGHT_BONUS := 1.5


func _eat(fruit: Fruit, straight := false) -> void:
	var trick := fruit.trick_name
	var count := fruit.trick_count
	var value := fruit.seed.value_mult
	if straight and not fruit.bubbled:
		value *= STRAIGHT_BONUS
		FloatingText.spawn(world, mouth_position() + Vector2(-70, -80), "Straight in! x1.5", Color("ffe27a"), 1.0, 60.0, 28)
	if fruit.golden and trick != "":
		value *= 4.0
		trick = "Golden " + trick
	var bubbled := fruit.bubbled
	fruit.queue_free()
	world.burst_bubbles(fruit.position, 6)
	since_meal = 0.0
	_chasing = null
	ate.emit(position, trick, count, value, bubbled)
	# Chomp: quick squash.
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.3, 0.75), 0.07)
	tween.tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


var _bubble_timer := 2.0


func _breathe_bubbles(delta: float) -> void:
	_bubble_timer -= delta
	if _bubble_timer <= 0.0:
		_bubble_timer = randf_range(2.5, 5.0)
		world.burst_bubbles(mouth_position() + Vector2(_facing * 6.0, -4.0), 2 if sleeping else 1)


func _draw() -> void:
	# A gentle skew back and forth reads as swimming without any animation
	# frames: faster when chasing, barely at all when asleep.
	# Wiggle speed tells the player what Zzz is about to do: a fast shiver
	# while aiming, slow while resting.
	var wiggle_speed := 3.0
	match hunt:
		Hunt.AIM: wiggle_speed = 22.0
		Hunt.DART: wiggle_speed = 9.0
		Hunt.REST: wiggle_speed = 1.5
	if sleeping:
		wiggle_speed = 1.0
	var wiggle := sin(_time * wiggle_speed) * (0.2 if hunt == Hunt.AIM else 0.12)
	var s := Vector2(_facing * size(), size()) * SPRITE_SCALE
	# Breathing: a slow swell, slower and deeper when asleep, and a gentle bob.
	var breath := sin(_time * (1.2 if sleeping else 2.4)) * (0.04 if sleeping else 0.025)
	s *= Vector2(1.0 + breath * 0.5, 1.0 + breath)
	var bob := Vector2(0, sin(_time * 1.7) * (1.5 if sleeping else 3.0))
	var m := Transform2D(0.0, s, wiggle, bob)
	_draw_fin(m, wiggle_speed, true)
	_draw_body(m, wiggle_speed)
	draw_set_transform_matrix(m)
	_draw_fin(m, wiggle_speed, false)
	draw_set_transform_matrix(m)
	var ink := INK
	if sleeping:
		# Paint over the open eye, then draw a closed one, and a closed,
		# content little mouth.
		draw_circle(EYE, 5.0, BODY_COLOR)
		draw_arc(EYE, 6.0, deg_to_rad(20), deg_to_rad(160), 8, ink, 3.0, true)
		draw_arc(MOUTH + Vector2(-4, -3), 5.0, deg_to_rad(20), deg_to_rad(120), 6, ink, 2.5, true)
		return
	# Blink every few seconds.
	if fmod(_time, 3.7) < 0.12:
		draw_circle(EYE, 5.0, BODY_COLOR)
		draw_line(EYE + Vector2(-5, 0), EYE + Vector2(5, 0), ink, 2.5, true)
	# By day the mouth is open, gulping gently; wide open when hungry,
	# a smaller "o" while it's still full.
	var open := (6.5 if is_hungry() else 4.0) + sin(_time * 4.0) * 1.2
	if hunt == Hunt.AIM or hunt == Hunt.DART:
		open = 8.0  # jaws wide for the lunge
	draw_set_transform_matrix(m * Transform2D(0.0, Vector2(0.8, 1.0), 0.0, MOUTH))
	draw_circle(Vector2.ZERO, open, ink)
	draw_circle(Vector2(0, open * 0.25), open * 0.5, Color(0.85, 0.3, 0.3, 0.8))  # a hint of tongue



## Tail slice first, swinging with the swim speed, then the body over it so
## the joint never shows a gap. A soft light on the back and a shadow on the
## belly give the flat sprite some roundness.
func _draw_body(m: Transform2D, swim_speed: float) -> void:
	var ts := TEXTURE.get_size()
	var half := ts / 2.0
	var joint_px := half.x + TAIL_JOINT  # joint in texture pixels
	var swing := sin(_time * swim_speed * 1.3) * (0.08 if sleeping else 0.28)
	var pivot := Vector2(TAIL_JOINT, 0)
	# Rotate the tail slice around the joint: move joint to origin, turn, move back.
	draw_set_transform_matrix(m * Transform2D(swing, pivot) * Transform2D(0.0, -pivot))
	var tail_w := joint_px + 6.0
	draw_texture_rect_region(TEXTURE, Rect2(-half.x, -half.y, tail_w, ts.y), Rect2(0, 0, tail_w, ts.y))
	draw_set_transform_matrix(m)
	var body_w := ts.x - joint_px
	draw_texture_rect_region(TEXTURE, Rect2(-half.x + joint_px, -half.y, body_w, ts.y), Rect2(joint_px, 0, body_w, ts.y))


## A small side fin that flaps: behind the body (far fin) or in front.
func _draw_fin(m: Transform2D, swim_speed: float, far: bool) -> void:
	var flap := sin(_time * swim_speed * 1.6 + (PI if far else 0.0)) * 0.5
	var base := Vector2(6, 14) if not far else Vector2(10, 10)
	draw_set_transform_matrix(m * Transform2D(0.6 + flap, base))
	var col := BODY_COLOR.darkened(0.25) if far else BODY_COLOR.lightened(0.2)
	# A rounded paddle fin: a teardrop from the body backwards.
	var pts := PackedVector2Array()
	for k in 13:
		var a := lerpf(-PI * 0.5, PI * 0.5, k / 12.0)
		pts.append(Vector2(-cos(a) * 18.0 - 2.0, sin(a) * 6.0 + cos(a) * 2.0))
	draw_colored_polygon(pts, col)
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(INK, 0.7), 2.0, true)
