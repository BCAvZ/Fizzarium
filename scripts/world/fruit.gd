class_name Fruit
extends Node2D
## A harvested fruit. Pops off the plant and sinks slowly. The player can
## flick it: it then glides through the water, slowed by drag, bouncing off
## the glass. A hungry fish nearby will chase it.

## Water drag per second (fraction of speed kept is exp(-DRAG * dt)).
const DRAG := 1.1
## Drag multiplier after a trick (bounce, splash, shell...) in the same throw.
const TRICK_GLIDE := 0.45
const SINK_ACCEL := 60.0
const DROP_GRAVITY := 1100.0
const MAX_SINK := 50.0
## Out of the water, things fall properly.
const AIR_GRAVITY := 900.0
## Upward speed needed to break through the water surface.
const EXIT_SPEED := 260.0

var velocity := Vector2.ZERO
## Which seed grew this fruit: sets its look and how much it pays.
var seed: SeedData
## True from a flick until the fruit slows down. A thrown fruit that hits
## the fish is always eaten.
var thrown := false
## Every different trick this throw has pulled off so far (bank off the
## glass, splash, shell, ring, starfish). Eaten afterwards, it pays the
## trick-shot bonus; more different tricks in one throw pay more.
var tricks: Array[String] = []
var trick_name: String:
	get: return _trick_label()
var trick_shot: bool:
	get: return not tricks.is_empty()
var trick_count: int:
	get: return tricks.size()
## Bubble wand: the fruit rides a bubble straight to Zzz. Counts as thrown
## (so it is always eaten on contact) but never as a trick shot.
var bubbled := false
## Grown golden: pays 4x when eaten as a trick shot, normal otherwise.
var golden := false
const BUBBLE_SPEED := 150.0
const BUBBLE_RING := preload("res://assets/sprites/bubble_ring.png")
## True once it has fallen outside the bowl and is fading away.
var _lost := false
## Set by World so the fruit knows the water's shape.
var world: Node2D
var _time := randf() * TAU
## Fruit left lying on the sand fades away after this long, so the tank
## doesn't fill up with old fruit.
const SAND_LIFE := 16.0
var _on_sand := 0.0
## Held still while the player aims it and Fi runs over to kick it. Lets
## go by itself after a few seconds in case the kick never comes.
## Shaken off a plant: falls quickly to the sand (no water drag) and
## lands with a little bounce, ready to be kicked.
var dropping := false
var held := false:
	set(v):
		held = v
		_held_for = 0.0
var _held_for := 0.0


func pop_from(start: Vector2) -> void:
	position = start
	velocity = Vector2(randf_range(-30, 30), -60)
	scale = Vector2.ZERO
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE * 1.3, 0.12)
	tween.tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)


func flick(v: Vector2) -> void:
	dropping = false
	velocity = v
	thrown = true
	clear_tricks()


func add_trick(name: String) -> void:
	if thrown and not tricks.has(name):
		tricks.append(name)
		queue_redraw()


func clear_tricks() -> void:
	tricks.clear()


func _trick_label() -> String:
	match tricks.size():
		0: return ""
		1: return tricks[0]
		2: return "Double trick!"
		3: return "Triple trick!"
	return "Mega trick!"


func is_moving() -> bool:
	return velocity.length() > 40.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if held:
		_held_for += delta
		if _held_for < 6.0:
			return
		held = false
	if _lost:
		return
	if bubbled:
		_float_to_fish(delta)
		return
	var r := seed.fruit_radius
	var in_water: bool = world.is_in_water(position)
	if in_water:
		# Drag slows it smoothly; exp() keeps it frame-rate independent.
		# Once a throw has pulled off a trick, it glides more freely, so a
		# bank shot still has the legs to reach the fish.
		if dropping:
			velocity.y += DROP_GRAVITY * delta
			velocity.x *= exp(-2.0 * delta)
		else:
			var drag := DRAG * (TRICK_GLIDE if thrown and not tricks.is_empty() else 1.0)
			velocity *= exp(-drag * delta)
			velocity.y = minf(velocity.y + SINK_ACCEL * delta, maxf(velocity.y, MAX_SINK))
	else:
		velocity.y += AIR_GRAVITY * delta
	var next := position + velocity * delta

	if in_water:
		var leaving_top: bool = next.y < world.water_surface_y() and velocity.y < -EXIT_SPEED
		if not world.is_in_water(next) and not leaving_top:
			var clamped: Vector2 = world.clamp_to_water(next, r)
			# Hit the glass or floor: lose speed and bounce back a bit.
			var normal := (clamped - next).normalized()
			# A normal pointing mostly up means the floor; anything else is glass.
			var floor_hit := normal.y <= -0.7
			if thrown and not floor_hit and velocity.length() > 150.0:
				add_trick("Bank shot!")
			var bounciness := 0.8 if thrown else 0.6
			if dropping and floor_hit:
				# Little bounces under gravity until it settles on the sand.
				bounciness = 0.3
				if velocity.y < 150.0:
					dropping = false
					bounciness = 0.0
				else:
					world.burst_bubbles(clamped, 2)
					Sfx.play(&"plant", 0.1, -6.0, 1.3)
			if floor_hit and thrown and velocity.y > 200.0:
				# Slammed into the sand: it springs back up. Into the mouth
				# from there is a Ground pound.
				add_trick("Ground pound!")
				bounciness = 0.8
				world.burst_bubbles(clamped, 4)
			velocity = velocity.bounce(normal) * bounciness if normal != Vector2.ZERO else Vector2.ZERO
			if not floor_hit and world.props:
				world.props.glass_hit(self, clamped)
			next = clamped
		if thrown and velocity.length() < 40.0:
			thrown = false
			clear_tricks()
	else:
		if world.is_in_water(next):
			# Splashing back down: water soaks up most of the speed.
			velocity *= 0.35
			world.burst_bubbles(next, 5)
			Sfx.play(&"bubble", 0.15)
			if thrown:
				add_trick("Splash shot!")
		elif world.crosses_glass(position, next):
			var normal: Vector2 = world.glass_normal(position)
			velocity = velocity.bounce(normal) * 0.6
			next = position
			if thrown and velocity.length() > 150.0:
				add_trick("Bank shot!")
		elif not world.is_inside_bowl(next) and next.y >= world.ground_y():
			# Landed on the beach outside the bowl: it sinks into the sand.
			_lost = true
			var tween := create_tween()
			tween.tween_property(self, "modulate:a", 0.0, 0.8)
			tween.tween_callback(queue_free)
	if in_water and world.props:
		next = world.props.touch(self, next)
	position = next
	if in_water and not thrown and not bubbled and position.y >= world.floor_y() - seed.fruit_radius - 4.0:
		_on_sand += delta
		if _on_sand > SAND_LIFE - 1.5:
			modulate.a = clampf((SAND_LIFE - _on_sand) / 1.5, 0.0, 1.0)
		if _on_sand >= SAND_LIFE:
			_lost = true
			queue_free()
	else:
		_on_sand = 0.0
		modulate.a = 1.0


func bubble() -> void:
	bubbled = true
	thrown = true
	clear_tricks()


## Drift toward Zzz with a little wobble. At night (Zzz asleep) the bubble
## pops and the fruit sinks like any other.
func _float_to_fish(delta: float) -> void:
	if not GameState.is_day():
		bubbled = false
		thrown = false
		velocity = Vector2.ZERO
		return
	var to_fish: Vector2 = world.fish.position - position
	var desired := to_fish.normalized() * BUBBLE_SPEED + Vector2(0, sin(_time * 4.0) * 25.0)
	velocity = velocity.lerp(desired, minf(1.0, 3.0 * delta))
	position += velocity * delta


func _draw() -> void:
	var wobble := sin(_time * 3.0) * 1.5 if velocity.length() > 5.0 and not _lost else 0.0
	var r := seed.fruit_radius
	if trick_shot:
		draw_circle(Vector2(wobble, 0), r + 7, Color(0.6, 1, 0.7, 0.45))
	draw_circle(Vector2(wobble, 0), r, Plant.GOLD if golden else seed.fruit_color)
	draw_circle(Vector2(wobble - r * 0.3, -r * 0.3), r * 0.3, Color(1, 1, 1, 0.6))
	draw_line(Vector2(wobble, -r + 1), Vector2(wobble + 3, -r - 5), seed.leaf_color, 3)
	if golden:
		var tw := 4.0 + sin(_time * 6.0) * 2.0
		var sp := Vector2(wobble + r * 0.6, -r * 0.6)
		draw_line(sp - Vector2(tw, 0), sp + Vector2(tw, 0), Color(1, 1, 0.85), 2.0, true)
		draw_line(sp - Vector2(0, tw), sp + Vector2(0, tw), Color(1, 1, 0.85), 2.0, true)
	if bubbled:
		draw_circle(Vector2.ZERO, r + 10, Color(0.8, 0.95, 1.0, 0.15))
		var ring := (r + 12) * 2.0
		draw_texture_rect(BUBBLE_RING, Rect2(-ring / 2.0, -ring / 2.0, ring, ring), false, Color(1, 1, 1, 0.75))
