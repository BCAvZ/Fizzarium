class_name Fish
extends Node2D
## Zzz, the pet fish (the "zzz" in Fizzarium). Wanders lazily; when hungry it chases fruit it can see and
## eats it for coins. Flicked (moving) fruit is noticed from further away,
## which is what makes flicking toward the fish worth doing.

signal ate(at: Vector2, trick_name: String, value_mult: float)

const NOTICE_RADIUS := 200.0
## Kenney Fish Pack sprite (CC0). Drawn at SPRITE_SCALE so it matches the
## old placeholder's size; EYE and MOUTH are in sprite pixels from its centre.
const TEXTURE := preload("res://assets/sprites/zzz.png")
const SPRITE_SCALE := 0.55
const EYE := Vector2(37.5, -0.6)
const MOUTH := Vector2(52, 12)
const BODY_COLOR := Color(0.216, 0.647, 0.933)
const NOTICE_RADIUS_MOVING := 420.0
## Draw scale on arrival in this world (set by World from WorldData). Zzz
## grows up to +60% as it eats, then it's big enough to leave.
var base_size := 2.6

@export var wander_speed: float = 55.0
@export var chase_speed: float = 230.0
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


func size() -> float:
	return base_size * (1.0 + 0.6 * GameState.growth_fraction())


func eat_distance() -> float:
	return 22.0 * size()


func is_hungry() -> bool:
	return since_meal >= GameState.balance.feed_cooldown_sec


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
				and position.distance_to(fruit.position) <= eat_distance():
			_eat(fruit)
	_chasing = _pick_fruit() if is_hungry() else null
	var speed := wander_speed
	if _chasing:
		_target = _chasing.position
		speed = chase_speed
	else:
		_wander_timer -= delta
		if _wander_timer <= 0.0 or position.distance_to(_target) < 8.0:
			_wander_timer = randf_range(2.0, 4.0)
			var offset: Vector2 = Vector2(randf_range(-1, 1), randf_range(-0.6, 0.6)) * world.data.bowl_radius * Vector2(1.0, world.data.height_ratio)
			_target = world.clamp_to_water(world.bowl_center + offset, 30.0 * size())
	var to_target := _target - position
	var step := minf(speed * delta, to_target.length())
	if to_target.length() > 0.5:
		position += to_target.normalized() * step
		if absf(to_target.x) > 3.0:
			_facing = signf(to_target.x)
	if _chasing and position.distance_to(_chasing.position) <= eat_distance():
		_eat(_chasing)
	queue_redraw()


## At night Zzz swims under the big background leaf and falls asleep,
## blowing z bubbles (the "zzz" in Fizzarium).
func _night_process(delta: float) -> void:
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


func _eat(fruit: Fruit) -> void:
	var trick := fruit.trick_name
	var value := fruit.seed.value_mult
	fruit.queue_free()
	world.burst_bubbles(fruit.position, 6)
	since_meal = 0.0
	_chasing = null
	ate.emit(position, trick, value)
	# Chomp: quick squash.
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.3, 0.75), 0.07)
	tween.tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	# A gentle skew back and forth reads as swimming without any animation
	# frames: faster when chasing, barely at all when asleep.
	var wiggle := sin(_time * (9.0 if _chasing else (1.0 if sleeping else 3.0))) * 0.12
	var s := Vector2(_facing * size(), size()) * SPRITE_SCALE
	draw_set_transform_matrix(Transform2D(0.0, s, wiggle, Vector2.ZERO))
	draw_texture(TEXTURE, -TEXTURE.get_size() / 2.0)
	var ink := Color("1f4f73")
	if sleeping:
		# Paint over the open eye, then draw a closed one.
		draw_circle(EYE, 5.0, BODY_COLOR)
		draw_arc(EYE, 6.0, deg_to_rad(20), deg_to_rad(160), 8, ink, 3.0, true)
		return
	if is_hungry():
		# Mouth open = hungry, the only "tutorial" the player needs.
		draw_circle(MOUTH, 6.0, ink)
