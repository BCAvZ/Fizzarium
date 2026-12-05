extends Node2D
## One world: draws the backdrop and container from WorldData, and turns taps
## inside the water into avatar movement.
##
## Placeholder art is drawn in code with _draw() so the layout can be tuned
## before any sprites exist. Step 12 swaps these shapes for Kenney art.

@export var data: WorldData

## How close (px, horizontally) a tap must be to a plant spot to count.
## Generous on purpose: fingers are fat.
const SPOT_TAP_RADIUS := 42.0  # thumb-sized

@onready var avatar: Avatar = $Avatar
@onready var tap_marker: Node2D = $TapMarker
@onready var plants_node: Node2D = $Plants
@onready var fruits_node: Node2D = $Fruits
@onready var fish: Fish = $Fish
@onready var aim_line: Line2D = $AimLine
@onready var darkness: CanvasModulate = $Darkness

## Centre of the bowl in local coordinates, recomputed when the screen resizes.
var bowl_center := Vector2.ZERO
## Drawn by a 3D stage (Stage3D) instead of straight to the screen: the sky,
## beach and glass then come from 3D, and this only draws what's in the
## tank's play plane. Taps reach us through screen_to_world.
var in_3d := false
## Screen point -> world point (set by the 3D stage; plain 2D otherwise).
var screen_to_world := Callable()
var world_to_screen := Callable()
## spot index -> Plant
var plants: Dictionary[int, Plant] = {}
## What to do when the avatar reaches its target (empty = nothing).
var _on_arrival := Callable()
## 0..1, smoothed toward their targets every frame so dusk and dawn fade.
var _rain := 0.0
var _dark := 0.0
var _rain_drops: Array[Vector3] = []  # x, y, speed
var _ripples: Array[Vector2] = []  # x on the surface, time it started
const RIPPLE_LIFE := 1.4
var _time := 0.0
## Fruit currently being dragged for a flick, and where the drag started.
var _dragged: Fruit
var _drag_start := Vector2.ZERO
## A drag shorter than this (px) is a tap, not a flick.
const FLICK_MIN_DRAG := 24.0
## Flick speed per px of drag, and the cap.
const FLICK_POWER := 6.0
const FLICK_MAX_SPEED := 1300.0
## Kick-harvest: press on a ripe plant, hold to charge, swipe to aim. On
## release Fi runs over, jumps and kicks the fruit off in that direction.
var _kick_plant: Plant
var _kick_charge_start := 0.0
var _kick_point := Vector2.ZERO
const KICK_CHARGE_TIME := 0.8
const KICK_MIN_SPEED := 380.0
## Bubble wand countdown to the next automatic delivery.
var _bubble_timer := 0.0
## Rising air bubbles: x, y, speed, size. Ambient ones drift up from the
## floor; bursts mark meals and splashes.
var _bubbles: Array[Vector4] = []
var _ambient_bubble_timer := 0.0
const BUBBLE_TEX := preload("res://assets/sprites/bubble_small.png")
const SKY := {
	"clouds": [preload("res://assets/sprites/bg_cloud1.png"), preload("res://assets/sprites/bg_cloud2.png"),
			preload("res://assets/sprites/bg_cloud3.png"), preload("res://assets/sprites/bg_cloud4.png")],
	"sun": preload("res://assets/sprites/bg_sun.png"),
	"moon": preload("res://assets/sprites/bg_moon.png"),
	"palm": preload("res://assets/sprites/bg_palm.png"),
	"bush": preload("res://assets/sprites/bg_bush.png"),
	"bush_alt": preload("res://assets/sprites/bg_bush_alt.png"),
	"hills": preload("res://assets/sprites/bg_hills.png"),
}
const WATER_FX := preload("res://shaders/water_fx.gdshader")
const GRADE := preload("res://shaders/grade.gdshader")
## Light in the water (shafts, caustics, depth) and a full-screen finish
## (vignette, dusk warmth). Built in code so the scene file stays simple.
var _fx: Polygon2D
var _grade: ColorRect
var _glow: GradientTexture2D
## Night plankton: x, y, phase. Soft glowing dots that drift in the dark.
var _plankton: Array[Vector3] = []
## Stars and plankton draw here: unshaded + additive, so the night
## darkening doesn't dim them and they read as real glow.
var _glow_layer: Node2D
## Shells, rings and starfish from the Tricks branch.
var props: TrickProps
## The occasional seagull overhead: kick a fruit into it for a Gull shot.
var gull: Seagull
const DECOR := {
	"rock_a": preload("res://assets/sprites/rock_a.png"),
	"rock_b": preload("res://assets/sprites/rock_b.png"),
	"bg_seaweed_a": preload("res://assets/sprites/bg_seaweed_a.png"),
	"bg_seaweed_c": preload("res://assets/sprites/bg_seaweed_c.png"),
}


func _ready() -> void:
	# The current world (bowl, pond, ocean) comes from the save.
	data = GameState.current_world()
	get_viewport().size_changed.connect(_layout)
	avatar.arrived.connect(_handle_arrival)
	_layout()
	_setup_fx()
	props = TrickProps.new()
	props.world = self
	add_child(props)
	move_child(props, 2)  # over the water light, under plants, fish and Fi
	gull = Seagull.new()
	gull.world = self
	gull.z_index = 5
	add_child(gull)
	avatar.world = self
	avatar.position = floor_point(bowl_center.x)
	fish.world = self
	fish.position = bowl_center + Vector2(-data.bowl_radius * 0.3, 0)
	fish.base_size = data.zzz_size
	fish.ate.connect(_on_fish_ate)
	GameState.upgrades_changed.connect(queue_redraw)
	add_to_group("persist")
	if GameState.loaded_sections.has(String(name)):
		load_state(GameState.loaded_sections[String(name)])
	elif GameState.world_index == 0 and GameState.day_number <= 1:
		_starter_garden()
	GameState.leap_requested.connect(_play_leap)
	GameState.phase_changed.connect(func(is_day): if not is_day: combo = 0)
	if GameState.just_arrived:
		GameState.just_arrived = false
		_play_arrival()


func _process(delta: float) -> void:
	_time += delta
	# Rain starts in the last 15% of the day: a calm, telegraphed close.
	var p := GameState.day_progress()
	var rain_target := 1.0 if not GameState.is_day() else clampf((p - 0.85) / 0.15, 0.0, 1.0)
	var dark_target := 1.0 if not GameState.is_day() else clampf((p - 0.9) / 0.1, 0.0, 1.0) * 0.6
	_rain = move_toward(_rain, rain_target, delta * 0.5)
	_dark = move_toward(_dark, dark_target, delta * 0.4)
	darkness.color = Color.WHITE.lerp(Color(0.32, 0.38, 0.62), _dark)
	_update_rain(delta)
	_update_bubble_wand(delta)
	if gull.is_flying():
		for f in fruits_node.get_children():
			if f.thrown and not is_in_water(f.position):
				gull.try_hit(f)
	_update_bubbles(delta)
	if _kick_plant:
		_update_kick_aim()  # the line grows as the charge builds
	Sfx.set_rain(_rain)
	_update_fx()
	_update_juice(delta)
	_glow_layer.queue_redraw()
	queue_redraw()


# --- Juice: impacts, dust, shake, hit-stop ------------------------------------

## Short-lived effects drawn above everything in the world: kind, pos, age, dir.
var _effects: Array[Dictionary] = []
var _overlay: Node2D
var _shake := 0.0
const SHAKE_TIME := 0.18


## The kick connects: flash ring, a burst of streaks along the kick, a tiny
## screen shake and a hit-stop (the world freezes for a blink). Freezing for
## ~60 ms is what makes hits in games feel solid.
func _kick_impact(at: Vector2, v: Vector2) -> void:
	var power := clampf(v.length() / FLICK_MAX_SPEED, 0.3, 1.0)
	_effects.append({"kind": "ring", "pos": at, "age": 0.0, "dir": v.normalized(), "power": power})
	_effects.append({"kind": "streaks", "pos": at, "age": 0.0, "dir": v.normalized(), "power": power})
	_shake = SHAKE_TIME * power
	Sfx.play(&"plant", 0.05, 2.0, 0.7)  # low thump under the swish
	if Engine.time_scale == 1.0:
		Engine.time_scale = 0.05
		get_tree().create_timer(0.06 * power, true, false, true).timeout.connect(func():
			Engine.time_scale = 1.0)


func _on_fi_landed() -> void:
	_effects.append({"kind": "dust", "pos": avatar.position, "age": 0.0, "dir": Vector2.ZERO, "power": 1.0})


func _update_sparks(delta: float) -> void:
	for sp in _sparks:
		sp[0] += sp[1] * delta
		sp[1] = sp[1] * exp(-1.6 * delta) + Vector2(0, 160.0 * delta)
		sp[2] -= delta
	_sparks = _sparks.filter(func(sp): return sp[2] > 0.0)


func _update_juice(delta: float) -> void:
	_update_sparks(delta)
	for e in _effects:
		e.age += delta
	_effects = _effects.filter(func(e): return e.age < 0.5)
	if _shake > 0.0:
		_shake -= delta
		var mag := 7.0 * maxf(_shake, 0.0) / SHAKE_TIME
		position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * mag
	elif position != Vector2.ZERO:
		position = Vector2.ZERO
	# Plants bend when Fi walks through them or a fast fruit brushes past.
	for i in plants:
		var p: Plant = plants[i]
		var top := p.position.y - Plant.MAX_HEIGHT * p.growth
		if avatar._moving and absf(avatar.position.x - p.position.x) < 22.0:
			p.poke(avatar._facing * 500.0 * delta)
		for f in fruits_node.get_children():
			if f.velocity.length() > 150.0 and absf(f.position.x - p.position.x) < 20.0 and f.position.y > top and f.position.y < p.position.y:
				p.poke(f.velocity.x * 3.0 * delta)
	_overlay.queue_redraw()


func _draw_overlay() -> void:
	for sp in _sparks:
		var a: float = clampf(sp[2] / 1.3, 0.0, 1.0)
		var col: Color = sp[3]
		_overlay.draw_circle(sp[0], 3.5 * a + 1.0, Color(col, a))
		_overlay.draw_line(sp[0], sp[0] - (sp[1] as Vector2) * 0.05, Color(col, a * 0.6), 2.0, true)
	for e in _effects:
		var t: float = e.age / 0.5
		var pos: Vector2 = e.pos
		match e.kind:
			"ring":
				var r: float = lerpf(10.0, 70.0 * e.power, sqrt(t))
				_overlay.draw_circle(pos, r * 0.6, Color(1, 1, 0.9, 0.35 * (1.0 - t)))
				_overlay.draw_arc(pos, r, 0, TAU, 32, Color(1, 1, 1, 0.9 * (1.0 - t)), 4.0 * (1.0 - t) + 1.0, true)
			"streaks":
				var dir: Vector2 = e.dir
				for k in 7:
					var a := dir.angle() + PI + (k - 3) * 0.32  # fan out behind the kick
					var d := Vector2(cos(a), sin(a))
					var r0: float = 14.0 + t * 60.0 * e.power
					_overlay.draw_line(pos + d * r0, pos + d * (r0 + 18.0 * (1.0 - t)), Color("ffe27a", 1.0 - t), 3.0, true)
			"dust":
				for k in 6:
					var side := -1.0 if k % 2 == 0 else 1.0
					var off := Vector2(side * (8.0 + t * 40.0 * (1.0 + k * 0.2)), -t * 14.0 - k * 2.0)
					_overlay.draw_circle(pos + off, 5.0 + t * 6.0, Color(0.95, 0.88, 0.7, 0.6 * (1.0 - t)))


func _setup_fx() -> void:
	_fx = Polygon2D.new()
	var m := ShaderMaterial.new()
	m.shader = WATER_FX
	_fx.material = m
	add_child(_fx)
	move_child(_fx, 0)  # above the water drawing, below plants, fish and Fi
	_glow_layer = Node2D.new()
	var lm := CanvasItemMaterial.new()
	lm.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	lm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow_layer.material = lm
	_glow_layer.draw.connect(_draw_glow)
	add_child(_glow_layer)
	move_child(_glow_layer, 1)
	_grade = ColorRect.new()
	var gm := ShaderMaterial.new()
	gm.shader = GRADE
	_grade.material = gm
	_grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grade.z_index = 50
	add_child(_grade)
	_overlay = Node2D.new()
	_overlay.z_index = 20
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	avatar.landed.connect(_on_fi_landed)
	# A soft round glow, reused for the sun and the plankton.
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	_glow = GradientTexture2D.new()
	_glow.gradient = g
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 64
	_glow.height = 64
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 26:
		_plankton.append(Vector3(rng.randf(), rng.randf(), rng.randf() * TAU))


func _update_fx() -> void:
	_fx.polygon = _water_polygon()
	var m := _fx.material as ShaderMaterial
	m.set_shader_parameter("surface_y", _water_surface_y())
	m.set_shader_parameter("floor_y", _floor_y())
	m.set_shader_parameter("daylight", 1.0 - _dark)
	m.set_shader_parameter("deep_color", data.water_color.darkened(0.7))
	_grade.size = get_viewport_rect().size
	_grade.visible = not in_3d
	_fx.visible = not in_3d
	var p := GameState.day_progress()
	var warm := clampf((p - 0.72) / 0.12, 0.0, 1.0) * (1.0 - _dark) if GameState.is_day() else 0.0
	(_grade.material as ShaderMaterial).set_shader_parameter("warmth", warm)


func _update_rain(delta: float) -> void:
	var size := get_viewport_rect().size
	var wanted := int(240 * _rain)
	while _rain_drops.size() < wanted:
		_rain_drops.append(Vector3(randf() * size.x, randf() * -size.y, randf_range(480, 680)))
	while _rain_drops.size() > wanted:
		_rain_drops.pop_back()
	for i in _rain_drops.size():
		var d := _rain_drops[i]
		d.y += d.z * delta
		# Drops hitting the glass stop there; only the opening lets rain in.
		var dx := d.x - bowl_center.x
		var hits_glass := data.has_glass and not data.is_tank and absf(dx) < data.bowl_radius \
				and absf(dx) > data.opening_width * 0.5 \
				and d.y > bowl_center.y - _sq() * sqrt(data.bowl_radius ** 2 - dx * dx)
		var surface := _water_surface_y()
		var hits_water := d.y >= surface and d.y - d.z * delta < surface and is_in_water(Vector2(d.x, surface + 3.0))
		if hits_water and _ripples.size() < 60:
			# A soft ring where the drop lands, instead of falling through.
			_ripples.append(Vector2(d.x, _time))
		if d.y > size.y or hits_glass or hits_water:
			d = Vector3(randf() * size.x, randf_range(-60, 0), d.z)
		_rain_drops[i] = d


## Where Zzz sleeps: tucked under the big background leaf.
func sleep_spot() -> Vector2:
	# Right under the middle of the leaf blade, clear of the sand.
	var blade := _bed_leaf_blade_center()
	var half_height := Fish.TEXTURE.get_height() * 0.5 * Fish.SPRITE_SCALE * fish.size()
	return Vector2(blade.x, minf(blade.y + half_height + 6.0, floor_y() - half_height - 12.0))


func floor_y() -> float:
	return _floor_y()


## The bed leaf grows from the floor on the left and arches over; its blade
## sits high enough that a sleeping Zzz fits underneath.
func _bed_leaf_base() -> Vector2:
	return Vector2(bowl_center.x - data.bowl_radius * 0.62, _floor_y())


func _bed_leaf_height() -> float:
	var half_height := Fish.TEXTURE.get_height() * 0.5 * Fish.SPRITE_SCALE * fish.size()
	# High in the water, like a canopy: well above the plants, with room for
	# the fish to tuck in underneath.
	var depth := _floor_y() - _water_surface_y()
	return clampf(maxf(half_height * 2.0 + 130.0, depth * 0.66), 200.0, depth * 0.85)


func _bed_leaf_blade_center() -> Vector2:
	# Underside of the blade's middle.
	return _bed_leaf_base() + Vector2(130.0, -_bed_leaf_height() + 15.0 + 14.0)


func _layout() -> void:
	# With stretch aspect "expand", a wide phone gets a wider viewport than
	# 1280. Re-centre so the bowl stays in the middle on every screen.
	var size := get_viewport_rect().size
	var old_center := bowl_center
	bowl_center = Vector2(size.x * 0.5, size.y * data.center_y)
	# The screen can change size after start (a phone rotating from portrait
	# to landscape). Move everything that lives in the water along with it,
	# or the fish ends up outside the tank.
	var shift := bowl_center - old_center
	if old_center != Vector2.ZERO and shift != Vector2.ZERO:
		if is_instance_valid(fish) and fish.world:
			fish.position = clamp_to_water(fish.position + shift, 30.0 * fish.size())
			fish._target = fish.position  # pick a fresh wander target in the new tank
		if is_instance_valid(fruits_node):
			for f in fruits_node.get_children():
				f.position = clamp_to_water(f.position + shift, f.seed.fruit_radius)
	var spots := plant_spot_positions()
	for i in plants:
		plants[i].position = spots[i]
	if is_instance_valid(avatar):
		avatar.position = floor_point(avatar.position.x)
	queue_redraw()


## Where a mouse/touch event lands in this world's coordinates.
func event_point(event: InputEvent) -> Vector2:
	if screen_to_world.is_valid():
		return screen_to_world.call((event as InputEventMouse).position)
	return make_input_local(event).position


## Where a world point shows up on screen (tests use it to tap things).
func screen_point(p: Vector2) -> Vector2:
	if world_to_screen.is_valid():
		return world_to_screen.call(p)
	return get_global_transform_with_canvas() * p


func _unhandled_input(event: InputEvent) -> void:
	if props.arranging:
		return  # the props handle dragging while arranging
	# At night the pond rests; the night screen handles input.
	if not GameState.is_day() or fish.scripted:
		return
	if event is InputEventMouseMotion and _dragged:
		_update_aim(event_point(event))
		return
	if event is InputEventMouseMotion and _kick_plant:
		_kick_point = event_point(event)
		_update_kick_aim()
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var point: Vector2 = event_point(event)
	if not event.pressed:
		if _dragged:
			_release_flick(point)
		elif _kick_plant:
			_release_kick(point)
		return
	var fruit := _fruit_at(point)
	if fruit:
		# Grab the fruit: it waits in place while the swipe aims it and Fi
		# dashes over; on release Fi leaps up and kicks it (only Fi's kick
		# ever launches fruit). The aim line previews where it will go.
		_dragged = fruit
		_drag_start = point
		fruit.held = true
		fruit.velocity = Vector2.ZERO
		_on_arrival = Callable()
		var fx := fruit.position.x
		avatar.walk_to(floor_point(fx + (-24.0 if avatar.position.x < fx else 24.0)), true)
		_update_aim(point)
		return
	var spot := _spot_at(point)
	var target: Vector2
	if spot >= 0:
		# Stand beside the plant (on the side Fi comes from), then act.
		var spot_x := plant_spot_positions()[spot].x
		var side := -1.0 if avatar.position.x < spot_x else 1.0
		target = floor_point(spot_x + side * 20.0)
		_on_arrival = _interact_with_spot.bind(spot)
	else:
		# Fi walks on the floor, so only the tap's x matters.
		target = floor_point(point.x)
		_on_arrival = Callable()
	avatar.walk_to(target)
	_show_tap_marker(target)


func kick_charge() -> float:
	if not _kick_plant:
		return 0.0
	return clampf((_time - _kick_charge_start) / KICK_CHARGE_TIME, 0.0, 1.0)


func _kick_velocity(point: Vector2, charge: float) -> Vector2:
	var drag := point - _drag_start
	if drag.length() < FLICK_MIN_DRAG:
		return Vector2.ZERO
	return drag.normalized() * lerpf(KICK_MIN_SPEED, FLICK_MAX_SPEED, charge)


func _update_kick_aim() -> void:
	aim_line.clear_points()
	if not is_instance_valid(_kick_plant):
		return
	var v := _kick_velocity(_kick_point, kick_charge())
	if v == Vector2.ZERO:
		return
	var from := to_local(_kick_plant.fruit_position())
	aim_line.add_point(from)
	aim_line.add_point(from + v * 0.35)


func _release_kick(point: Vector2) -> void:
	var plant := _kick_plant
	var charge := kick_charge()
	_kick_plant = null
	aim_line.clear_points()
	if not is_instance_valid(plant) or not plant.is_ripe():
		return
	var v := _kick_velocity(point, charge)
	if v == Vector2.ZERO:
		# No swipe: a plain tap still harvests the gentle way.
		_on_arrival = _interact_with_spot.bind(plant.spot_index)
	else:
		_on_arrival = _do_kick.bind(plant, v)
	if not avatar._moving:
		_handle_arrival()


## Fi leaps to the fruit and kicks it away along v. A kicked fruit counts as
## thrown, so it can bank, splash and score combos like a flick.
func _do_kick(plant: Plant, v: Vector2) -> void:
	if not is_instance_valid(plant) or not plant.is_ripe():
		return
	avatar.face(v.x)
	var height := clampf(avatar.position.y - to_local(plant.fruit_position()).y - 30.0, 20.0, 160.0)
	avatar.jump_kick(height, func():
		if not plant.is_ripe():
			return
		var fruit := _harvest(plant)
		fruit.position = to_local(plant.fruit_position())
		fruit.scale = Vector2.ONE
		fruit.flick(v)
		burst_bubbles(fruit.position, 6)
		_kick_impact(fruit.position, v)
		plant.poke(v.x * 0.5)
		Sfx.play(&"swish", 0.12))


func _fruit_at(point: Vector2) -> Fruit:
	# Touch targets need slack: a 13 px fruit gets a ~45 px grab radius.
	var best: Fruit = null
	var best_d := 45.0
	for f in fruits_node.get_children():
		var d := point.distance_to(f.position)
		if d < best_d:
			best = f
			best_d = d
	return best


func _update_aim(point: Vector2) -> void:
	var v := _flick_velocity(point)
	aim_line.clear_points()
	if v == Vector2.ZERO or not is_instance_valid(_dragged):
		return
	aim_line.add_point(_dragged.position)
	aim_line.add_point(_dragged.position + v * 0.35)


func _flick_velocity(point: Vector2) -> Vector2:
	var drag := point - _drag_start
	if drag.length() < FLICK_MIN_DRAG:
		return Vector2.ZERO
	return (drag * FLICK_POWER).limit_length(FLICK_MAX_SPEED)


func _release_flick(point: Vector2) -> void:
	var fruit := _dragged
	_dragged = null
	aim_line.clear_points()
	if not is_instance_valid(fruit):
		return
	var v := _flick_velocity(point)
	if v == Vector2.ZERO:
		if GameState.has(&"kick_boots"):
			v = _perfect_kick(fruit)
		else:
			# Plain tap on a fruit: a little hop toward the fish, so a tap
			# still does something friendly.
			v = (fish.position - fruit.position).normalized() * 250.0
	_on_arrival = _kick_loose.bind(fruit, v)
	if not avatar._moving:
		_handle_arrival()


## Fi leaps up to a loose fruit and kicks it along v.
func _kick_loose(fruit: Fruit, v: Vector2) -> void:
	if not is_instance_valid(fruit):
		return
	avatar.face(v.x)
	var height := clampf(avatar.position.y - fruit.position.y - 30.0, 10.0, 420.0)
	var kick := func(on_hit: Callable):
		# Fruit on the sand gets the big wind-up kick; fruit up in the
		# water gets the leap.
		if height < 50.0:
			avatar.big_kick(on_hit)
		else:
			avatar.jump_kick(height, on_hit)
	kick.call(func():
		if not is_instance_valid(fruit):
			return
		fruit.held = false
		fruit.flick(v)
		burst_bubbles(fruit.position, 6)
		_kick_impact(fruit.position, v)
		Sfx.play(&"swish", 0.12))


## Speed that carries a fruit to Zzz. With drag k, a fruit launched at
## speed v glides about v / k before stopping, so v = distance * k
## (plus a little extra to make up for sinking).
func _perfect_kick(fruit: Fruit) -> Vector2:
	var to_fish := fish.position - fruit.position
	return to_fish.normalized() * minf(to_fish.length() * Fruit.DRAG * 1.25, 1400.0)


## Trick shots in a row build a combo: the 1st pays x2, the 2nd x3, up to
## x6. A plain meal you fed (or Zzz snatched) breaks the chain; bubble-wand
## meals don't count either way, so automation never punishes you.
const MAX_COMBO := 5
## Four or more different tricks in one throw: a huge bonus and fireworks.
const MEGA_TRICKS := 4
const MEGA_BONUS := 3
## Firework sparks: pos, vel, life, colour.
var _sparks: Array = []


func _mega_celebration(at: Vector2) -> void:
	FloatingText.spawn(self, at + Vector2(-200, -140), "MEGA BAZOOKA BONUS! x%d" % MEGA_BONUS, Color("ffd34d"), 2.4, 90.0, 52)
	_shake = SHAKE_TIME * 2.0
	var top := _water_surface_y()
	for b in 6:
		get_tree().create_timer(b * 0.28).timeout.connect(func():
			var c := Vector2(bowl_center.x + randf_range(-0.8, 0.8) * data.bowl_radius, top - randf_range(30.0, 130.0))
			var col := Color.from_hsv(randf(), 0.6, 1.0)
			Sfx.play(&"firework", 0.25, randf_range(-4.0, 2.0))
			for k in 36:
				var a := k / 36.0 * TAU
				_sparks.append([c, Vector2(cos(a), sin(a)) * randf_range(160.0, 300.0), 1.3, col]))
var combo := 0


func _on_fish_ate(at: Vector2, trick_name: String, trick_count: int, value_mult: float, bubbled: bool) -> void:
	var amount := maxi(1, int(round(GameState.feed_coins() * value_mult)))
	Sfx.play(&"gulp", 0.1)
	if trick_name != "":
		combo = mini(combo + 1, MAX_COMBO)
		# Each extra different trick in the same throw adds one more step,
		# and Showman adds 20% per level on top.
		amount *= 1 + combo + (trick_count - 1)
		if trick_count >= MEGA_TRICKS:
			amount *= MEGA_BONUS
			_mega_celebration(at)
		amount = int(round(amount * (1.0 + 0.2 * GameState.level_of(&"trick_showman") + GameState.stat(&"trick"))))
		var label := trick_name if combo == 1 else "%s  Combo x%d!" % [trick_name, combo + 1]
		FloatingText.spawn(self, at + Vector2(-60, -40), label, Color("9dffb0"))
		# The chime climbs a step with every link in the chain.
		Sfx.play(&"trick", 0.0, 0.0, pow(1.06, combo - 1))
		burst_bubbles(at, 8 + combo * 3)
	else:
		if not bubbled and combo > 0:
			FloatingText.spawn(self, at + Vector2(-40, -40), "Combo lost", Color(1, 1, 1, 0.7), 1.2)
			combo = 0
		Sfx.play(&"coin", 0.05)
	GameState.add_coins(amount, true)
	GameState.add_growth(value_mult)
	GameState.goal_event("meals")
	GameState.tutorial_event("fed")
	if trick_name != "":
		GameState.goal_event("tricks")
		GameState.goal_event("combo", combo + 1)
		if trick_count >= 2:
			GameState.goal_event("chain")
		if trick_name.begins_with("Golden"):
			GameState.goal_event("golden")
	FloatingText.spawn(self, at, "+%d" % amount, Color("ffe27a"))


func _handle_arrival() -> void:
	if _on_arrival.is_valid():
		var action := _on_arrival
		_on_arrival = Callable()
		action.call()


## Index of the plant spot under a tap, or -1. A grown plant's whole height
## counts, so tapping the fruit at the top works too.
func _spot_at(point: Vector2) -> int:
	var spots := plant_spot_positions()
	for i in spots.size():
		var spot := spots[i]
		var top := spot.y - (Plant.MAX_HEIGHT + 40.0 if plants.has(i) else 50.0)
		if absf(point.x - spot.x) <= SPOT_TAP_RADIUS and point.y >= top and point.y <= spot.y + 40.0:
			return i
	return -1


func _interact_with_spot(spot: int) -> void:
	avatar.face(plant_spot_positions()[spot].x - avatar.position.x)
	avatar.hop()
	if not plants.has(spot):
		_try_plant(spot)
	elif plants[spot].is_ripe():
		# Fi shakes the plant and the fruit drops to the sand.
		var plant := plants[spot]
		avatar.shake(plant.position.x, func():
			if GameState.has(&"shell_basket"):
				# Shell basket: one shake drops every ripe fruit in the tank.
				for i in plants:
					if plants[i].is_ripe():
						_drop_fruit(plants[i])
			elif plant.is_ripe():
				_drop_fruit(plant))
		for k in 4:
			get_tree().create_timer(k * 0.07).timeout.connect(func(): plant.poke(260.0 if k % 2 == 0 else -260.0))


## Everything about this world that should survive closing the app.
## Positions are stored relative to the bowl centre, because the centre moves
## with screen size.
func save_state() -> Dictionary:
	var plant_list := []
	for i in plants:
		var p := plants[i]
		plant_list.append({"spot": i, "growth": p.growth, "fruit": p.fruit_progress, "seed": String(p.seed.id)})
	var fruit_list := []
	for f in fruits_node.get_children():
		var off: Vector2 = f.position - bowl_center
		fruit_list.append([off.x, off.y, String(f.seed.id)])
	var fish_off := fish.position - bowl_center
	return {
		"plants": plant_list,
		"fruits": fruit_list,
		"fish": [fish_off.x, fish_off.y, fish.since_meal],
		"fi_x": avatar.position.x - bowl_center.x,
		"props": props.save_state(),
	}


func load_state(state: Dictionary) -> void:
	for entry in state.get("plants", []):
		var plant := _add_plant(int(entry["spot"]), GameState.seed_by_id(entry.get("seed", "kelp_berry")))
		plant.growth = float(entry["growth"])
		plant.fruit_progress = float(entry["fruit"])
	for xy in state.get("fruits", []):
		_add_fruit(bowl_center + Vector2(xy[0], xy[1]), GameState.seed_by_id(xy[2] if xy.size() > 2 else "kelp_berry"))
	var f: Array = state.get("fish", [])
	if f.size() == 3:
		fish.position = bowl_center + Vector2(f[0], f[1])
		fish.since_meal = f[2]
	if state.has("fi_x"):
		avatar.position = floor_point(bowl_center.x + float(state["fi_x"]))
	props.load_state(state.get("props", []))
	queue_redraw()


## A brand-new game starts with a grown plant whose fruit is ripe and a
## second one sprouting, so there's something to kick in the first seconds
## (an empty tank made the opening feel slow).
func _starter_garden() -> void:
	var sd: SeedData = GameState.seed_list[0]
	var first := _add_plant(0, sd)
	first.growth = 1.0
	first.fruit_progress = 1.0
	var second := _add_plant(1, sd)
	second.growth = 0.6


func _add_plant(spot: int, sd: SeedData) -> Plant:
	var plant := Plant.new()
	plant.seed = sd
	plant.spot_index = spot
	plant.position = plant_spot_positions()[spot]
	plants_node.add_child(plant)
	plants[spot] = plant
	plant.ripened.connect(_on_plant_ripened.bind(plant))
	return plant


func _add_fruit(at: Vector2, sd: SeedData) -> Fruit:
	var fruit := Fruit.new()
	fruit.seed = sd
	fruit.world = self
	fruit.position = at
	fruits_node.add_child(fruit)
	return fruit


func _try_plant(spot: int) -> void:
	if plants.has(spot):
		return
	var at := plant_spot_positions()[spot]
	var sd := GameState.selected_seed
	var cost := GameState.seed_cost(sd)
	if not GameState.spend_coins(cost):
		FloatingText.spawn(self, at, "Need %d" % cost, Color("ff8a8a"))
		Sfx.play(&"click", 0.0, -4.0)
		return
	var plant := _add_plant(spot, sd)
	plant.pop_in()
	burst_bubbles(at, 4)
	GameState.tutorial_event("planted")
	Sfx.play(&"plant")
	FloatingText.spawn(self, at, "-%d" % cost, Color("ffe27a"))
	queue_redraw()


## Shakes a fruit loose: it drops to the sand, ready to kick.
func _drop_fruit(plant: Plant) -> Fruit:
	var fruit := _harvest(plant)
	fruit.velocity = Vector2(randf_range(-40.0, 40.0), 120.0)
	fruit.dropping = true
	return fruit


## Auto-drop upgrade: ripe fruit falls off by itself after a moment.
func _on_plant_ripened(plant: Plant) -> void:
	GameState.tutorial_event("ripe")
	if GameState.has(&"auto_drop"):
		get_tree().create_timer(0.8).timeout.connect(func():
			if is_instance_valid(plant) and plant.is_ripe():
				_drop_fruit(plant))


func _harvest(plant: Plant) -> Fruit:
	var fruit := _add_fruit(Vector2.ZERO, plant.seed)
	fruit.golden = plant.golden
	GameState.tutorial_event("harvested")
	fruit.pop_from(to_local(plant.fruit_position()))
	plant.harvest()
	Sfx.play(&"harvest", 0.12)
	return fruit


## A puff of bubbles at a point (Zzz eating, a fruit splashing down).
func burst_bubbles(at: Vector2, count: int) -> void:
	for i in count:
		_bubbles.append(Vector4(at.x + randf_range(-14, 14), at.y + randf_range(-8, 8), randf_range(70, 140), randf_range(0.35, 0.8)))


func _update_bubbles(delta: float) -> void:
	_ambient_bubble_timer -= delta
	if _ambient_bubble_timer <= 0.0:
		# A thin stream from the floor; a little more often in bigger worlds.
		_ambient_bubble_timer = randf_range(0.5, 1.4) * 300.0 / data.bowl_radius
		var spread := data.bowl_radius * 0.7
		var p := floor_point(bowl_center.x + randf_range(-spread, spread))
		_bubbles.append(Vector4(p.x, p.y - 6, randf_range(40, 70), randf_range(0.3, 0.6)))
	var surface := water_surface_y()
	for i in range(_bubbles.size() - 1, -1, -1):
		var b := _bubbles[i]
		b.y -= b.z * delta
		b.x += sin(_time * 3.0 + b.y * 0.05) * 12.0 * delta
		if b.y < surface + 4.0:
			_bubbles.remove_at(i)
		else:
			_bubbles[i] = b


## Rocks and pale background seaweed along the floor. Placed with a seeded
## random generator so each world looks the same every time it loads.
func _draw_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234 + GameState.world_index
	var spread := data.bowl_radius * (0.8 if data.has_glass else 0.9)
	var count := 3 + int(data.bowl_radius / 150.0)
	for i in count:
		var x := bowl_center.x + lerpf(-spread, spread, (i + rng.randf_range(0.1, 0.9)) / count)
		var base := floor_point(x)
		var is_rock := rng.randf() < 0.45
		var key: String = ("rock_a" if rng.randf() < 0.5 else "rock_b") if is_rock else ("bg_seaweed_a" if rng.randf() < 0.5 else "bg_seaweed_c")
		var tex: Texture2D = DECOR[key]
		var k := rng.randf_range(0.35, 0.55) if is_rock else rng.randf_range(0.7, 1.1)
		var tint := Color(1, 1, 1, 0.9) if is_rock else Color(0.75, 0.95, 1.0, 0.45)
		var sz := tex.get_size() * k
		draw_texture_rect(tex, Rect2(base.x - sz.x / 2.0, base.y - sz.y + 6.0, sz.x, sz.y), false, tint)


## Bubble wand automation: every few seconds by day, the ripe fruit nearest
## Zzz is blown into a bubble and floats over to be eaten. The player can
## still flick for trick-shot bonuses; the wand keeps things ticking.
func _update_bubble_wand(delta: float) -> void:
	if not GameState.has(&"bubble_wand") or not GameState.is_day() or fish.scripted:
		return
	_bubble_timer -= delta
	if _bubble_timer > 0.0:
		return
	var best: Plant = null
	for i in plants:
		var p := plants[i]
		if p.is_ripe() and (best == null or p.position.distance_to(fish.position) < best.position.distance_to(fish.position)):
			best = p
	if best == null:
		_bubble_timer = 0.5  # nothing ripe: check again soon
		return
	_harvest(best).bubble()
	Sfx.play(&"bubble", 0.1)
	_bubble_timer = GameState.bubble_interval()


# --- Container geometry ------------------------------------------------------
# Containers are ellipses: the bowl is a circle (height_ratio 1), the pond a
# wide flat one. The maths is done in "circle space", where the ellipse is
# squashed back into a circle of radius bowl_radius, so every formula stays
# the simple circle version.

## Height / width of the container.
func _sq() -> float:
	return data.height_ratio


func _to_c(p: Vector2) -> Vector2:
	return (p - bowl_center) * Vector2(1.0, 1.0 / _sq())


func _from_c(q: Vector2) -> Vector2:
	return bowl_center + q * Vector2(1.0, _sq())


## Nearest point inside the water, keeping `margin` px from glass, surface
## and floor. Default margin fits the avatar.
func clamp_to_water(point: Vector2, margin := -1.0) -> Vector2:
	if margin < 0.0:
		margin = data.swim_margin
	if data.is_tank:
		var hw := data.bowl_radius - margin
		return Vector2(clampf(point.x, bowl_center.x - hw, bowl_center.x + hw),
				clampf(point.y, _water_surface_y() + margin, _floor_y() - margin * 0.6))
	var r := data.bowl_radius - margin
	var q := _to_c(point)
	if q.length() > r:
		q = q.limit_length(r)
	var surface_c := (_water_surface_y() + margin - bowl_center.y) / _sq()
	var floor_c := (_floor_y() - margin * 0.6 - bowl_center.y) / _sq()
	if q.y < surface_c or q.y > floor_c:
		q.y = clampf(q.y, surface_c, floor_c)
		# Up near the surface or down at the floor the container is narrower.
		var half_width := sqrt(maxf(r * r - q.y * q.y, 0.0))
		q.x = clampf(q.x, -half_width, half_width)
	return _from_c(q)


## Positions of the unlocked plant spots on the floor. Spots unlock in
## data.spot_unlock_order (middle first), so buying "More plant spots" never
## moves a plant that's already in the ground.
func plant_spot_positions() -> PackedVector2Array:
	var spots := PackedVector2Array()
	var r := data.bowl_radius
	var floor_y := bowl_center.y + r * 0.78 * _sq()
	var half := sqrt(r * r - (r * 0.78) ** 2)
	if data.is_tank:
		floor_y = _floor_y() + 8.0
		half = r - 50.0
	var count := mini(GameState.plant_slot_count() + data.extra_spots, data.plant_spots.size())
	for i in count:
		var f := data.plant_spots[data.spot_unlock_order[i]]
		spots.append(Vector2(bowl_center.x - half + 2.0 * half * f, floor_y))
	return spots


func _floor_y() -> float:
	if data.is_tank:
		# Sand fills the bottom of the tank.
		return _tank_bottom() - 40.0
	return bowl_center.y + data.bowl_radius * 0.74 * _sq()


func _tank_top() -> float:
	return bowl_center.y - data.bowl_radius * _sq()


func _tank_bottom() -> float:
	return bowl_center.y + data.bowl_radius * _sq()


## The point on the floor at x, kept away from the container's edge.
func floor_point(x: float) -> Vector2:
	var r := data.bowl_radius
	var half := sqrt(maxf(r * r - (r * 0.74) ** 2, 0.0)) - 30.0
	if data.is_tank:
		half = r - 30.0
	return Vector2(clampf(x, bowl_center.x - half, bowl_center.x + half), _floor_y())


# --- Geometry helpers used by fruit physics -------------------------------

func water_surface_y() -> float:
	return _water_surface_y()


func is_in_water(p: Vector2) -> bool:
	return p.y >= _water_surface_y() and p.y <= _floor_y() and is_inside_bowl(p)


func is_inside_bowl(p: Vector2) -> bool:
	if data.is_tank:
		return absf(p.x - bowl_center.x) <= data.bowl_radius and p.y >= _tank_top() and p.y <= _tank_bottom()
	return _to_c(p).length() <= data.bowl_radius


## True where the open top is: things pass the rim here. A pond is all top.
func in_opening(p: Vector2) -> bool:
	if not data.has_glass:
		return p.y < bowl_center.y
	if data.is_tank:
		return p.y <= _tank_top() + 2.0
	return p.y < bowl_center.y and absf(p.x - bowl_center.x) < data.opening_width * 0.5


## Moving from a to b passes through the container wall (not the opening).
func crosses_glass(a: Vector2, b: Vector2) -> bool:
	if is_inside_bowl(a) == is_inside_bowl(b):
		return false
	return not (in_opening(a) or in_opening(b))


## Surface normal of the wall at p, pointing toward p's side.
func glass_normal(p: Vector2) -> Vector2:
	if data.is_tank:
		# Side walls are the only glass a fruit can hit from outside or inside.
		var side := signf(p.x - bowl_center.x)
		var inside := is_inside_bowl(p)
		return Vector2(-side if inside else side, 0)
	var out := (_to_c(p) * Vector2(1.0, 1.0 / _sq())).normalized()
	return -out if is_inside_bowl(p) else out


## Height of the ground outside the container.
func ground_y() -> float:
	return bowl_center.y + data.bowl_radius * data.horizon * _sq()


func _opening_half_angle() -> float:
	return asin(clampf(data.opening_width * 0.5 / data.bowl_radius, 0.0, 1.0))


func _water_surface_y() -> float:
	if data.is_tank:
		return _tank_top() + (_tank_bottom() - _tank_top()) * data.water_line
	return bowl_center.y + (-data.bowl_radius + 2.0 * data.bowl_radius * data.water_line) * _sq()


func _draw() -> void:
	var size := get_viewport_rect().size
	var horizon := ground_y()
	var p := GameState.day_progress()
	if in_3d:
		_draw_play_plane()
		return
	_draw_sky(size, horizon, p)
	# Ground: a little lighter at the far edge, deeper toward the viewer.
	var gc := data.ground_color
	draw_polygon(PackedVector2Array([Vector2(0, horizon), Vector2(size.x, horizon), Vector2(size.x, size.y), Vector2(0, size.y)]),
			PackedColorArray([gc.lightened(0.12), gc.lightened(0.12), gc.darkened(0.12), gc.darkened(0.12)]))
	# The sun arcs from left to right over the day.
	if GameState.is_day():
		# Rises from just above the horizon, peaks near the top of the screen.
		var low := minf(horizon - 50.0, 230.0)
		if data.is_tank:
			low = _tank_top() - 20.0  # keep the sun in the sky above the tank
		# With a high horizon, start further right so the sun clears the HUD.
		var x0 := 0.06 if low > 200.0 and not data.is_tank else 0.3
		var sun := Vector2(lerpf(size.x * x0, size.x * 0.94, p), low - sin(p * PI) * maxf(low - 70.0, 30.0))
		draw_texture_rect(_glow, Rect2(sun - Vector2(110, 110), Vector2(220, 220)), false, Color(1, 0.92, 0.6, 0.55))
		var sun_tex: Texture2D = SKY["sun"]
		draw_texture(sun_tex, sun - sun_tex.get_size() / 2.0, Color(1, 0.93, 0.55))
	else:
		var moon_tex: Texture2D = SKY["moon"]
		var moon := Vector2(size.x * 0.85, 90)
		draw_texture_rect(_glow, Rect2(moon - Vector2(90, 90), Vector2(180, 180)), false, Color(0.8, 0.9, 1.0, 0.35))
		draw_texture(moon_tex, moon - moon_tex.get_size() / 2.0)
	_draw_scenery(size, horizon)
	_draw_play_plane()


## Everything in the tank's play plane: water, leaf, decor, floor, glass,
## seed mounds, the kick charge, bubbles, rain and ripples. In 3D the stage
## supplies the glass and the light, so those parts are left out.
func _draw_play_plane() -> void:
	var r := data.bowl_radius
	if in_3d:
		pass
	elif data.is_tank:
		_draw_tank_back()
	elif data.has_glass:
		# Shadow under the bowl.
		draw_set_transform(bowl_center + Vector2(0, r * 0.95 * _sq()), 0, Vector2(1, 0.18))
		draw_circle(Vector2.ZERO, r * 0.85, Color(0, 0, 0, 0.15))
		draw_set_transform(Vector2.ZERO)
	else:
		# Pond: a muddy bank around the dip in the ground.
		draw_colored_polygon(_circle_below(ground_y() - 4.0, r + 26.0), data.bank_color)

	# In 3D the stage's water volume carries the colour; a flat sheet of
	# water in the middle of the glass box looked odd.
	if not in_3d:
		draw_colored_polygon(_water_polygon(), data.water_color)
	if data.back_waves:
		_draw_back_waves()
	_draw_bed_leaf()
	_draw_decor()
	draw_colored_polygon(_floor_polygon(), data.floor_color)
	if not in_3d:
		_draw_shadows()
	# A bright line where water meets air: the meniscus.
	var line := PackedVector2Array()
	var surf := _water_surface_y()
	var edge := _circle_below(surf)
	var wl := bowl_center.x - data.bowl_radius if data.is_tank else edge[edge.size() - 1].x
	var wr := bowl_center.x + data.bowl_radius if data.is_tank else edge[0].x
	var n := int((wr - wl) / 16.0)
	for i in n + 1:
		var x := lerpf(wl, wr, float(i) / n)
		line.append(Vector2(x, surf + _wave(x)))
	draw_polyline(line, Color(1, 1, 1, 0.55), 3.0, true)
	if in_3d:
		pass
	elif data.is_tank:
		_draw_tank_glass()
	elif data.has_glass:
		# Glass rim with an opening at the top (rain gets in, fruit can fly out),
		# and a highlight streak.
		var a := _opening_half_angle()
		draw_set_transform(bowl_center, 0, Vector2(1, _sq()))
		draw_arc(Vector2.ZERO, r, -PI / 2 + a, 3 * PI / 2 - a, 96, data.glass_color, 6, true)
		for side in [-1.0, 1.0]:
			draw_circle(Vector2(cos(-PI / 2 + side * a), sin(-PI / 2 + side * a)) * r, 6, data.glass_color)
		draw_arc(Vector2.ZERO, r - 22, deg_to_rad(200), deg_to_rad(245), 24, Color(1, 1, 1, 0.5), 10, true)
		draw_set_transform(Vector2.ZERO)
	else:
		_draw_reeds()
	# Empty spots show a little seed mound so it's obvious where to tap.
	var spots := plant_spot_positions()
	for i in spots.size():
		if not plants.has(i):
			draw_circle(spots[i], 12, Color(0.55, 0.42, 0.25, 0.5))
			draw_circle(spots[i] + Vector2(0, -4), 5, Color("8a6a3a"))
	if is_instance_valid(_kick_plant):
		# Charge ring around the fruit: fills over KICK_CHARGE_TIME.
		var at := to_local(_kick_plant.fruit_position())
		var c := kick_charge()
		draw_arc(at, 30.0, 0, TAU, 32, Color(1, 1, 1, 0.25), 4.0, true)
		draw_arc(at, 30.0, -PI / 2, -PI / 2 + TAU * c, 32, Color("ffe27a").lerp(Color("ff8a5a"), c), 5.0, true)
	for b in _bubbles:
		var bs := BUBBLE_TEX.get_size() * b.w
		draw_texture_rect(BUBBLE_TEX, Rect2(b.x - bs.x / 2.0, b.y - bs.y / 2.0, bs.x, bs.y), false, Color(1, 1, 1, 0.7))
	# Rain streaks, plus little rings where drops hit the water surface.
	var rain_color := Color(0.5, 0.62, 0.85, 0.6 * _rain).lerp(Color(0.85, 0.92, 1.0, 0.55 * _rain), _dark)
	for d in ([] if in_3d else _rain_drops):
		draw_line(Vector2(d.x, d.y), Vector2(d.x - 2, d.y - 22), rain_color, 1.5)
	var surface := _water_surface_y()
	var alive: Array[Vector2] = []
	for rp in _ripples:
		var t := (_time - rp.y) / RIPPLE_LIFE
		if t >= 1.0:
			continue
		alive.append(rp)
		draw_set_transform(Vector2(rp.x, surface + _wave(rp.x)), 0, Vector2(1, 0.28))
		draw_arc(Vector2.ZERO, 4.0 + t * 30.0, 0, TAU, 24, Color(1, 1, 1, (1.0 - t) * 0.55), 2.0)
		if t > 0.25:
			draw_arc(Vector2.ZERO, t * 18.0, 0, TAU, 20, Color(1, 1, 1, (1.0 - t) * 0.35), 1.5)
	draw_set_transform(Vector2.ZERO)
	_ripples = alive


## A big background leaf on the left: Zzz's bed at night.
func _draw_bed_leaf() -> void:
	var base := _bed_leaf_base()
	var h := _bed_leaf_height()
	var col := Color(0.2, 0.5, 0.35, 0.85)
	# A stem rising from the sand with a gentle curve, then a broad blade
	# reaching out to the right like a roof: Zzz's bedroom.
	var sway := sin(_time * 0.7) * 4.0
	var pts := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		pts.append(base + Vector2(sin(t * PI * 0.5) * 30.0 + sway * t, -h * t))
	draw_polyline(pts, col, 8.0, true)
	var start := base + Vector2(10.0 + sway, -h)
	var end := base + Vector2(250.0 + sway * 1.5, -h + 30.0)
	var blade := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		blade.append(start.lerp(end, t) + Vector2(0, -sin(t * PI) * 30.0))
	for i in range(16, -1, -1):
		var t := i / 16.0
		blade.append(start.lerp(end, t) + Vector2(0, sin(t * PI) * 14.0))
	draw_colored_polygon(blade, Color(0.25, 0.6, 0.4, 0.9))
	# Midrib down the blade.
	draw_line(start, end, Color(0.18, 0.45, 0.3, 0.9), 3.0, true)


## Reeds at both ends of the pond.
func _draw_reeds() -> void:
	var r := data.bowl_radius
	for side in [-1.0, 1.0]:
		for k in 5:
			var x: float = bowl_center.x + side * (r + 10.0 - k * 14.0)
			# On the grass beside the pond's widest point, clear of the HUD.
			var y := bowl_center.y + 10.0
			var h := 70.0 + (k * 37 % 50)
			var sway := sin(_time * 1.3 + k) * 4.0
			draw_line(Vector2(x, y), Vector2(x + sway, y - h), Color("4f7a3a"), 4.0, true)
			if k % 2 == 0:
				draw_set_transform(Vector2(x + sway, y - h + 10), 0, Vector2(0.5, 1.4))
				draw_circle(Vector2.ZERO, 8, Color("6b4a2b"))
				draw_set_transform(Vector2.ZERO)


## The part of the container below a horizontal line, as a polygon.
## radius_override draws a bigger ellipse (the pond's bank).
func _circle_below(y_line: float, radius_override := -1.0) -> PackedVector2Array:
	var r := data.bowl_radius if radius_override < 0.0 else radius_override
	var dy := (y_line - bowl_center.y) / _sq()
	var start := asin(clampf(dy / r, -1.0, 1.0))  # angle where the line meets the circle
	var points := PackedVector2Array()
	var steps := 64
	for i in steps + 1:
		var a := lerpf(start, PI - start, float(i) / steps)
		points.append(_from_c(Vector2(cos(a), sin(a)) * r))
	return points


## The water body, with a gently moving wavy surface. Physics still uses the
## flat surface; the waves are only a few px tall, so nobody can tell.
func _water_polygon() -> PackedVector2Array:
	var surface := _water_surface_y()
	var pts: PackedVector2Array
	if data.is_tank:
		var hw := data.bowl_radius
		pts = PackedVector2Array([Vector2(bowl_center.x + hw, surface), Vector2(bowl_center.x + hw, _tank_bottom()),
				Vector2(bowl_center.x - hw, _tank_bottom()), Vector2(bowl_center.x - hw, surface)])
	else:
		pts = _circle_below(surface)
	# _circle_below runs from the right end of the surface, under the bottom,
	# to the left end. Close the shape with a wave from left back to right.
	var left := pts[pts.size() - 1].x
	var right := pts[0].x
	var steps := int((right - left) / 16.0)
	for i in range(1, steps):
		var x := lerpf(left, right, float(i) / steps)
		pts.append(Vector2(x, surface + _wave(x)))
	return pts


func _wave(x: float) -> float:
	return (sin(x * 0.025 + _time * 1.6) * 0.6 + sin(x * 0.061 - _time * 2.3) * 0.4) * data.wave_height


func _floor_polygon() -> PackedVector2Array:
	if data.is_tank:
		var hw := data.bowl_radius
		return PackedVector2Array([Vector2(bowl_center.x - hw, _floor_y()), Vector2(bowl_center.x + hw, _floor_y()),
				Vector2(bowl_center.x + hw, _tank_bottom()), Vector2(bowl_center.x - hw, _tank_bottom())])
	return _circle_below(_floor_y())


# --- Scenery ------------------------------------------------------------------

## Drifting clouds for every world, plus palms and bushes on the beach and
## rolling hills behind the pond. Kenney Background Elements (CC0).
func _draw_scenery(size: Vector2, horizon: float) -> void:
	var clouds: Array = SKY["clouds"]
	for i in 5:
		var tex: Texture2D = clouds[i % clouds.size()]
		var speed := 6.0 + i * 3.0  # nearer clouds drift faster: parallax
		var span := size.x + tex.get_width() * 2.0
		var x := fposmod(i * 340.0 + _time * speed, span) - tex.get_width()
		var y := 18.0 + (i * 53) % 90
		var k := 0.55 + (i % 3) * 0.2
		draw_texture_rect(tex, Rect2(x, y, tex.get_width() * k, tex.get_height() * k), false, Color(1, 1, 1, 0.85))
	if not data.has_glass and not data.back_waves:
		# Pond: soft hills along the horizon, behind everything else.
		var hills: Texture2D = SKY["hills"]
		var h := hills.get_height() * 0.45
		var x0 := 0.0
		while x0 < size.x:
			draw_texture_rect(hills, Rect2(x0, horizon - h + 6.0, hills.get_width() * 0.45, h), false, Color(0.85, 1.0, 0.85, 0.9))
			x0 += hills.get_width() * 0.45
	if data.is_tank:
		# Beach: a palm on each side of the tank, bushes in the sand.
		var palm: Texture2D = SKY["palm"]
		var sway := sin(_time * 0.8) * 0.02
		for side in [-1.0, 1.0]:
			var px: float = size.x * 0.5 + side * (data.bowl_radius + 45.0)
			var base := Vector2(px, horizon + 40.0)
			draw_set_transform_matrix(Transform2D(Vector2(side * -1.0 * 0.8, 0), Vector2(sway * 0.8, 0.8), base))
			draw_texture(palm, Vector2(-palm.get_width() / 2.0, -palm.get_height()))
			draw_set_transform(Vector2.ZERO)
		var bush: Texture2D = SKY["bush"]
		draw_texture(bush, Vector2(size.x * 0.5 - data.bowl_radius - 150.0, horizon + 20.0))
		var bush2: Texture2D = SKY["bush_alt"]
		draw_texture(bush2, Vector2(size.x * 0.5 + data.bowl_radius + 20.0, horizon + 110.0))


## Sky: deeper blue overhead fading to a pale horizon, warming to peach at
## dusk. Stars fade in at night.
func _draw_sky(size: Vector2, horizon: float, p: float) -> void:
	var top := data.sky_color.darkened(0.12)
	top.b = minf(top.b + 0.08, 1.0)
	var low := data.sky_color.lightened(0.35)
	if GameState.is_day():
		var dusk := clampf((p - 0.75) / 0.2, 0.0, 1.0)
		low = low.lerp(Color(1.0, 0.72, 0.52), dusk * 0.8)
		top = top.lerp(Color(0.45, 0.45, 0.75), dusk * 0.5)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, horizon), Vector2(0, horizon)]),
			PackedColorArray([top, top, low, low]))


## Soft shadows on the floor under Zzz and Fi: the simplest depth cue.
## Zzz's shadow grows fainter the higher it swims.
func _draw_shadows() -> void:
	var fy := _floor_y() + 4.0
	var fw: float = Fish.TEXTURE.get_width() * Fish.SPRITE_SCALE * fish.size()
	var height := clampf((fy - fish.position.y) / 400.0, 0.0, 1.0)
	draw_set_transform(Vector2(fish.position.x, fy), 0, Vector2(1, 0.14))
	draw_texture_rect(_glow, Rect2(-fw * 0.5, -fw * 0.5, fw, fw), false, Color(0, 0.05, 0.1, 0.35 * (1.0 - height * 0.7)))
	draw_set_transform(Vector2(avatar.position.x, avatar.position.y + 2.0), 0, Vector2(1, 0.25))
	draw_texture_rect(_glow, Rect2(-34, -34, 68, 68), false, Color(0, 0.05, 0.1, 0.35))
	draw_set_transform(Vector2.ZERO)


## Glowing plankton that drifts in the water at night: something calm to
## look at while the shop is open.
func _draw_glow() -> void:
	_draw_motes()
	if _dark < 0.05:
		return
	var size := get_viewport_rect().size
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var sky_bottom := _tank_top() - 10.0 if data.is_tank else ground_y()
	for i in (0 if in_3d else 70):
		var at := Vector2(rng.randf() * size.x, rng.randf() * sky_bottom * 0.9)
		var tw := 0.5 + 0.5 * sin(_time * rng.randf_range(0.6, 1.8) + i)
		_glow_layer.draw_circle(at, rng.randf_range(0.8, 1.8), Color(0.8, 0.85, 1.0, 0.55 * _dark * tw))
	_draw_plankton()


## By day, tiny specks drift in the light shafts, like dust in a sunbeam.
func _draw_motes() -> void:
	var day := 1.0 - _dark
	if day < 0.05:
		return
	var top := _water_surface_y() + 20.0
	var bottom := _floor_y() - 30.0
	var hw := data.bowl_radius * (0.95 if data.is_tank else 0.8)
	for pk in _plankton:
		var x := bowl_center.x + (fposmod(pk.x + _time * 0.004 * (1.0 + pk.z * 0.1), 1.0) * 2.0 - 1.0) * hw
		var y := lerpf(top, bottom, pk.y) + sin(_time * 0.4 + pk.z * 2.0) * 25.0
		if not is_in_water(Vector2(x, y)):
			continue
		var tw := 0.5 + 0.5 * sin(_time * 0.9 + pk.z * 5.0)
		_glow_layer.draw_circle(Vector2(x, y), 1.6, Color(1.0, 0.95, 0.75, 0.35 * tw * day))


func _draw_plankton() -> void:
	var top := _water_surface_y() + 30.0
	var bottom := _floor_y() - 20.0
	var hw := data.bowl_radius * (0.95 if data.is_tank else 0.8)
	for pk in _plankton:
		var x := bowl_center.x + (pk.x * 2.0 - 1.0) * hw + sin(_time * 0.3 + pk.z) * 30.0
		var y := lerpf(top, bottom, pk.y) + sin(_time * 0.5 + pk.z * 2.0) * 18.0
		if not is_in_water(Vector2(x, y)):
			continue
		var pulse := 0.55 + 0.45 * sin(_time * 1.3 + pk.z * 3.0)
		var col := Color(0.25, 0.7, 0.6, 0.6 * pulse * _dark)
		_glow_layer.draw_texture_rect(_glow, Rect2(x - 14, y - 14, 28, 28), false, col)
		_glow_layer.draw_circle(Vector2(x, y), 2.2, Color(0.5, 0.9, 0.85, 0.8 * pulse * _dark))


# --- Tank and ocean drawing -----------------------------------------------------

## Shadow on the sand and a faint back pane, drawn behind the water.
func _draw_tank_back() -> void:
	var hw := data.bowl_radius
	draw_set_transform(Vector2(bowl_center.x, _tank_bottom() + 6.0), 0, Vector2(1, 0.12))
	draw_circle(Vector2.ZERO, hw * 1.05, Color(0, 0, 0, 0.16))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(bowl_center.x - hw, _tank_top(), hw * 2.0, _tank_bottom() - _tank_top()), Color(1, 1, 1, 0.08))


## Glass walls, a thick bottom pane, rim caps and a highlight streak.
func _draw_tank_glass() -> void:
	var hw := data.bowl_radius
	var top := _tank_top()
	var bottom := _tank_bottom()
	var g := data.glass_color
	var frame := Color(0.16, 0.36, 0.42)
	for side in [-1.0, 1.0]:
		var x: float = bowl_center.x + side * hw
		draw_line(Vector2(x, top), Vector2(x, bottom), g, 8.0)
		# Corner posts: a dark frame with a light edge, like a real tank.
		draw_rect(Rect2(x - 7.0, top - 8.0, 14.0, 16.0), frame)
		draw_rect(Rect2(x - 7.0, top - 8.0, 14.0, 3.0), frame.lightened(0.35))
	# Top rim (open, so only a thin lip) and a solid base.
	draw_line(Vector2(bowl_center.x - hw, top - 2.0), Vector2(bowl_center.x + hw, top - 2.0), Color(1, 1, 1, 0.35), 3.0)
	var base := Rect2(bowl_center.x - hw - 10.0, bottom - 4.0, hw * 2.0 + 20.0, 22.0)
	draw_rect(base, frame)
	draw_rect(Rect2(base.position, Vector2(base.size.x, 4.0)), frame.lightened(0.35))
	draw_rect(Rect2(base.position + Vector2(0, base.size.y - 5.0), Vector2(base.size.x, 5.0)), frame.darkened(0.3))
	# Highlight streaks on the front pane sell "glass" at a glance.
	draw_line(Vector2(bowl_center.x - hw + 40.0, top + 30.0), Vector2(bowl_center.x - hw + 110.0, top + 160.0), Color(1, 1, 1, 0.35), 10.0)
	draw_line(Vector2(bowl_center.x - hw + 70.0, top + 30.0), Vector2(bowl_center.x - hw + 100.0, top + 85.0), Color(1, 1, 1, 0.25), 5.0)


## Rolling rows of waves between the shore and the horizon. Each row moves
## at its own speed and the far ones are smaller and paler: cheap parallax.
func _draw_back_waves() -> void:
	var width := get_viewport_rect().size.x
	var top := _water_surface_y()
	for row in 4:
		var depth := row / 3.0  # 0 = far, 1 = near
		var y := top + 10.0 + row * 22.0
		var amp := lerpf(2.0, 6.0, depth)
		var speed := lerpf(12.0, 40.0, depth)
		var length := lerpf(60.0, 140.0, depth)
		var col := Color(1, 1, 1, lerpf(0.18, 0.4, depth))
		var pts := PackedVector2Array()
		var x := -length
		while x < width + length:
			var phase := (x + _time * speed * (1.0 if row % 2 == 0 else -0.7)) / length * TAU
			pts.append(Vector2(x, y + sin(phase) * amp))
			x += 12.0
		draw_polyline(pts, col, lerpf(1.5, 3.0, depth), true)


# --- World change ------------------------------------------------------------

## Zzz swims to Fi, Fi climbs on, and Zzz leaps out of the top of the
## container toward the next world. Then the scene reloads into it.
func _play_leap() -> void:
	Sfx.play(&"leap", 0.0)
	fish.scripted = true
	fish.sleeping = false
	avatar.set_process(false)
	var tw := create_tween()
	# 1. Swim down to Fi.
	tw.tween_property(fish, "position", avatar.position + Vector2(0, -20.0 * fish.size()), 1.6) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# 2. Fi hops on.
	tw.tween_callback(avatar.hop)
	tw.tween_interval(0.4)
	tw.tween_callback(func(): _riding = true)
	# 3. Rise to just under the surface, centre.
	var launch := Vector2(bowl_center.x - 60.0, _water_surface_y() + 20.0 * fish.size())
	tw.tween_property(fish, "position", launch, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# 4. Leap: a parabola up through the opening and off screen to the right.
	tw.tween_method(_leap_arc.bind(launch), 0.0, 1.0, 1.8)
	tw.tween_callback(func(): FloatingText.spawn(self, bowl_center + Vector2(0, -data.bowl_radius * _sq()), "Off to %s!" % data.next_name, Color.WHITE, 1.6, 60.0, 44))
	tw.tween_interval(1.0)
	tw.tween_callback(GameState.advance_world)


var _riding := false


func _leap_arc(t: float, start: Vector2) -> void:
	var end := Vector2(get_viewport_rect().size.x + 200.0, start.y - 120.0)
	var peak := 380.0 + data.bowl_radius * _sq()
	fish.position = start.lerp(end, t) + Vector2(0, -4.0 * peak * t * (1.0 - t))
	fish.rotation = lerpf(-0.6, 0.6, t)


## On arrival in a new world: Zzz (with Fi) drops in from above with a splash.
func _play_arrival() -> void:
	fish.scripted = true
	avatar.set_process(false)
	_riding = true
	var land := Vector2(bowl_center.x, _water_surface_y() + 40.0 * fish.size() * 0.5)
	fish.position = Vector2(bowl_center.x - 300.0, -150.0)
	var tw := create_tween()
	tw.tween_property(fish, "position", land, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): FloatingText.spawn(self, land + Vector2(-80, -60), "Splash! Welcome to the %s" % data.display_name.to_lower(), Color.WHITE, 2.0, 80.0, 40))
	tw.tween_property(fish, "position", clamp_to_water(bowl_center, 30.0 * fish.size()), 1.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		_riding = false
		avatar.position = floor_point(bowl_center.x)
		avatar.set_process(true)
		avatar.hop()
		fish.scripted = false)


func _physics_process(_delta: float) -> void:
	if _riding:
		avatar.position = fish.position + Vector2(-4.0 * fish.size(), -14.0 * fish.size())


func _show_tap_marker(at: Vector2) -> void:
	tap_marker.position = at
	tap_marker.scale = Vector2.ONE * 0.3
	tap_marker.modulate.a = 1.0
	var tween := create_tween().set_parallel()
	tween.tween_property(tap_marker, "scale", Vector2.ONE, 0.4).set_ease(Tween.EASE_OUT)
	tween.tween_property(tap_marker, "modulate:a", 0.0, 0.4)
