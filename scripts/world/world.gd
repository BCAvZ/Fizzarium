extends Node2D
## One world: draws the backdrop and container from WorldData, and turns taps
## inside the water into avatar movement.
##
## Placeholder art is drawn in code with _draw() so the layout can be tuned
## before any sprites exist. Step 12 swaps these shapes for Kenney art.

@export var data: WorldData

## How close (px, horizontally) a tap must be to a plant spot to count.
## Generous on purpose: fingers are fat.
const SPOT_TAP_RADIUS := 26.0

@onready var avatar: Avatar = $Avatar
@onready var tap_marker: Node2D = $TapMarker
@onready var plants_node: Node2D = $Plants
@onready var fruits_node: Node2D = $Fruits
@onready var fish: Fish = $Fish
@onready var aim_line: Line2D = $AimLine
@onready var darkness: CanvasModulate = $Darkness

## Centre of the bowl in local coordinates, recomputed when the screen resizes.
var bowl_center := Vector2.ZERO
## spot index -> Plant
var plants: Dictionary[int, Plant] = {}
## What to do when the avatar reaches its target (empty = nothing).
var _on_arrival := Callable()
## 0..1, smoothed toward their targets every frame so dusk and dawn fade.
var _rain := 0.0
var _dark := 0.0
var _rain_drops: Array[Vector3] = []  # x, y, speed
var _time := 0.0
## Fruit currently being dragged for a flick, and where the drag started.
var _dragged: Fruit
var _drag_start := Vector2.ZERO
## A drag shorter than this (px) is a tap, not a flick.
const FLICK_MIN_DRAG := 24.0
## Flick speed per px of drag, and the cap.
const FLICK_POWER := 6.0
const FLICK_MAX_SPEED := 900.0


func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	avatar.arrived.connect(_handle_arrival)
	_layout()
	avatar.world = self
	avatar.position = floor_point(bowl_center.x)
	fish.world = self
	fish.position = bowl_center + Vector2(-data.bowl_radius * 0.3, 0)
	fish.ate.connect(_on_fish_ate)
	GameState.upgrades_changed.connect(queue_redraw)
	add_to_group("persist")
	if GameState.loaded_sections.has(String(name)):
		load_state(GameState.loaded_sections[String(name)])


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
	queue_redraw()


func _update_rain(delta: float) -> void:
	var size := get_viewport_rect().size
	var wanted := int(160 * _rain)
	while _rain_drops.size() < wanted:
		_rain_drops.append(Vector3(randf() * size.x, randf() * -size.y, randf_range(700, 1000)))
	while _rain_drops.size() > wanted:
		_rain_drops.pop_back()
	for i in _rain_drops.size():
		var d := _rain_drops[i]
		d.y += d.z * delta
		# Drops hitting the glass stop there; only the opening lets rain in.
		var dx := d.x - bowl_center.x
		var hits_glass := absf(dx) < data.bowl_radius and absf(dx) > data.opening_width * 0.5 \
				and d.y > bowl_center.y - sqrt(data.bowl_radius ** 2 - dx * dx)
		if d.y > size.y or hits_glass:
			d = Vector3(randf() * size.x, randf_range(-60, 0), d.z)
		_rain_drops[i] = d


## Where Zzz sleeps: tucked under the big background leaf.
func sleep_spot() -> Vector2:
	return clamp_to_water(bowl_center + Vector2(-data.bowl_radius * 0.3, data.bowl_radius * 0.7), 75.0)


func _layout() -> void:
	# With stretch aspect "expand", a wide phone gets a wider viewport than
	# 1280. Re-centre so the bowl stays in the middle on every screen.
	var size := get_viewport_rect().size
	bowl_center = Vector2(size.x * 0.5, size.y * 0.52)
	var spots := plant_spot_positions()
	for i in plants:
		plants[i].position = spots[i]
	if is_instance_valid(avatar):
		avatar.position = floor_point(avatar.position.x)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	# At night the pond rests; the night screen handles input.
	if not GameState.is_day():
		return
	if event is InputEventMouseMotion and _dragged:
		_update_aim(make_input_local(event).position)
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var point: Vector2 = make_input_local(event).position
	if not event.pressed:
		if _dragged:
			_release_flick(point)
		return
	var fruit := _fruit_at(point)
	if fruit:
		# Grab the fruit; on release it flies in the drag direction, like a
		# throw. The aim line previews where it will go.
		_dragged = fruit
		_drag_start = point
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
			avatar.hop()
		else:
			# Plain tap on a fruit: a little hop toward the fish, so a tap
			# still does something friendly.
			v = (fish.position - fruit.position).normalized() * 250.0
	fruit.flick(v)
	# The avatar turns to watch it go.
	avatar.face(v.x)


## Speed that carries a fruit to Zzz. With drag k, a fruit launched at
## speed v glides about v / k before stopping, so v = distance * k
## (plus a little extra to make up for sinking).
func _perfect_kick(fruit: Fruit) -> Vector2:
	var to_fish := fish.position - fruit.position
	return to_fish.normalized() * minf(to_fish.length() * Fruit.DRAG * 1.25, 1400.0)


func _on_fish_ate(at: Vector2, trick_name: String, value_mult: float) -> void:
	var amount := maxi(1, int(round(GameState.feed_coins() * value_mult)))
	if trick_name != "":
		amount *= GameState.balance.trick_shot_multiplier
		FloatingText.spawn(self, at + Vector2(-40, -40), trick_name, Color("9dffb0"))
	GameState.add_coins(amount, true)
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


## The point on the bowl floor at x, kept away from the glass.
func floor_point(x: float) -> Vector2:
	var y := _floor_y()
	var half := sqrt(maxf(data.bowl_radius ** 2 - (y - bowl_center.y) ** 2, 0.0)) - 30.0
	return Vector2(clampf(x, bowl_center.x - half, bowl_center.x + half), y)


func _interact_with_spot(spot: int) -> void:
	avatar.face(plant_spot_positions()[spot].x - avatar.position.x)
	avatar.hop()
	if not plants.has(spot):
		_try_plant(spot)
	elif plants[spot].is_ripe():
		if GameState.has(&"shell_basket"):
			# Shell basket: one tap picks every ripe fruit in the bowl.
			for i in plants:
				if plants[i].is_ripe():
					_harvest(plants[i])
		else:
			_harvest(plants[spot])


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
	queue_redraw()


func _add_plant(spot: int, sd: SeedData) -> Plant:
	var plant := Plant.new()
	plant.seed = sd
	plant.spot_index = spot
	plant.position = plant_spot_positions()[spot]
	plants_node.add_child(plant)
	plants[spot] = plant
	return plant


func _add_fruit(at: Vector2, sd: SeedData) -> Fruit:
	var fruit := Fruit.new()
	fruit.seed = sd
	fruit.world = self
	fruit.position = at
	fruits_node.add_child(fruit)
	return fruit


func _try_plant(spot: int) -> void:
	var at := plant_spot_positions()[spot]
	var sd := GameState.selected_seed
	var cost := sd.cost
	if not GameState.spend_coins(cost):
		FloatingText.spawn(self, at, "Need %d" % cost, Color("ff8a8a"))
		return
	_add_plant(spot, sd)
	FloatingText.spawn(self, at, "-%d" % cost, Color("ffe27a"))
	queue_redraw()


func _harvest(plant: Plant) -> void:
	var fruit := _add_fruit(Vector2.ZERO, plant.seed)
	fruit.pop_from(to_local(plant.fruit_position()))
	plant.harvest()


## Nearest point inside the water, keeping `margin` px from glass, surface
## and floor. Default margin fits the avatar.
func clamp_to_water(point: Vector2, margin := -1.0) -> Vector2:
	if margin < 0.0:
		margin = data.swim_margin
	var r := data.bowl_radius - margin
	var offset := point - bowl_center
	if offset.length() > r:
		offset = offset.limit_length(r)
	var surface_y := _water_surface_y() + margin - bowl_center.y
	var floor_y := _floor_y() - margin * 0.6 - bowl_center.y
	if offset.y < surface_y or offset.y > floor_y:
		offset.y = clampf(offset.y, surface_y, floor_y)
		# Below the surface the bowl is narrower, so clamp x again.
		var half_width := sqrt(maxf(r * r - offset.y * offset.y, 0.0))
		offset.x = clampf(offset.x, -half_width, half_width)
	return bowl_center + offset


## Positions of the unlocked plant spots on the bowl floor. Spots unlock in
## data.spot_unlock_order (middle first), so buying "More plant spots" never
## moves a plant that's already in the ground.
func plant_spot_positions() -> PackedVector2Array:
	var spots := PackedVector2Array()
	var floor_y := bowl_center.y + data.bowl_radius * 0.78
	var half := sqrt(data.bowl_radius ** 2 - (floor_y - bowl_center.y) ** 2)
	var count := mini(GameState.plant_slot_count(), data.plant_spots.size())
	for i in count:
		var f := data.plant_spots[data.spot_unlock_order[i]]
		spots.append(Vector2(bowl_center.x - half + 2.0 * half * f, floor_y))
	return spots


func _floor_y() -> float:
	return bowl_center.y + data.bowl_radius * 0.74


# --- Geometry helpers used by fruit physics -------------------------------

func water_surface_y() -> float:
	return _water_surface_y()


func is_in_water(p: Vector2) -> bool:
	return p.y >= _water_surface_y() and p.y <= _floor_y() \
			and p.distance_to(bowl_center) <= data.bowl_radius


func is_inside_bowl(p: Vector2) -> bool:
	return p.distance_to(bowl_center) <= data.bowl_radius


## True where the open top of the bowl is: things pass the rim here.
func in_opening(p: Vector2) -> bool:
	return p.y < bowl_center.y and absf(p.x - bowl_center.x) < data.opening_width * 0.5


## Moving from a to b passes through the glass (not the opening).
func crosses_glass(a: Vector2, b: Vector2) -> bool:
	if is_inside_bowl(a) == is_inside_bowl(b):
		return false
	return not (in_opening(a) or in_opening(b))


## Surface normal of the glass at p, pointing toward p's side.
func glass_normal(p: Vector2) -> Vector2:
	var out := (p - bowl_center).normalized()
	return -out if is_inside_bowl(p) else out


## Height of the beach outside the bowl.
func ground_y() -> float:
	return bowl_center.y + data.bowl_radius * 0.6


func _opening_half_angle() -> float:
	return asin(clampf(data.opening_width * 0.5 / data.bowl_radius, 0.0, 1.0))


func _water_surface_y() -> float:
	return bowl_center.y - data.bowl_radius + 2.0 * data.bowl_radius * data.water_line


func _draw() -> void:
	var size := get_viewport_rect().size
	var horizon := bowl_center.y + data.bowl_radius * 0.6
	draw_rect(Rect2(0, 0, size.x, horizon), data.sky_color)
	draw_rect(Rect2(0, horizon, size.x, size.y - horizon), data.ground_color)
	# Sky darkens toward night; the sun arcs from left to right over the day.
	var p := GameState.day_progress()
	if GameState.is_day():
		var sun := Vector2(lerpf(size.x * 0.06, size.x * 0.94, p), 230.0 - sin(p * PI) * 170.0)
		draw_circle(sun, 56, Color(1, 0.9, 0.5, 0.25))
		draw_circle(sun, 44, Color("ffe27a"))
	else:
		draw_circle(Vector2(size.x * 0.85, 90), 34, Color("f4f1d0"))

	var r := data.bowl_radius
	# Shadow under the bowl.
	draw_set_transform(bowl_center + Vector2(0, r * 0.95), 0, Vector2(1, 0.18))
	draw_circle(Vector2.ZERO, r * 0.85, Color(0, 0, 0, 0.15))
	draw_set_transform(Vector2.ZERO)

	draw_colored_polygon(_water_polygon(), data.water_color)
	_draw_bed_leaf()
	draw_colored_polygon(_floor_polygon(), data.floor_color)
	# Glass rim and a highlight streak.
	# Glass rim with an opening at the top (rain gets in, fruit can fly out).
	var a := _opening_half_angle()
	draw_arc(bowl_center, r, -PI / 2 + a, 3 * PI / 2 - a, 96, data.glass_color, 6, true)
	for side in [-1.0, 1.0]:
		var lip := bowl_center + Vector2(cos(-PI / 2 + side * a), sin(-PI / 2 + side * a)) * r
		draw_circle(lip, 6, data.glass_color)
	draw_arc(bowl_center, r - 22, deg_to_rad(200), deg_to_rad(245), 24, Color(1, 1, 1, 0.5), 10, true)
	# Empty spots show a little seed mound so it's obvious where to tap.
	var spots := plant_spot_positions()
	for i in spots.size():
		if not plants.has(i):
			draw_circle(spots[i], 12, Color(0.55, 0.42, 0.25, 0.5))
			draw_circle(spots[i] + Vector2(0, -4), 5, Color("8a6a3a"))
	# Rain streaks, plus little rings where drops hit the water surface.
	var rain_color := Color(0.5, 0.62, 0.85, 0.6 * _rain).lerp(Color(0.85, 0.92, 1.0, 0.55 * _rain), _dark)
	for d in _rain_drops:
		draw_line(Vector2(d.x, d.y), Vector2(d.x - 3, d.y - 16), rain_color, 2.0)
	if _rain > 0.05:
		var surface := _water_surface_y()
		for k in 5:
			var t := fmod(_time * 0.9 + k * 0.37, 1.0)
			var rx := bowl_center.x + sin(k * 12.9 + floor(_time * 0.9 + k * 0.37) * 7.1) * data.opening_width * 0.45
			draw_set_transform(Vector2(rx, surface), 0, Vector2(1, 0.3))
			draw_arc(Vector2.ZERO, 6 + t * 26, 0, TAU, 24, Color(1, 1, 1, (1.0 - t) * 0.6 * _rain), 2.0)
		draw_set_transform(Vector2.ZERO)


## A big background leaf on the left: Zzz's bed at night.
func _draw_bed_leaf() -> void:
	var base := bowl_center + Vector2(-data.bowl_radius * 0.62, data.bowl_radius * 0.74)
	var col := Color(0.2, 0.5, 0.35, 0.8)
	var pts := PackedVector2Array()
	# Stem up and arching over to the right, wide leaf blade on top.
	for i in 13:
		var t := i / 12.0
		pts.append(base + Vector2(t * 170.0, -sin(t * PI * 0.8) * 200.0 - t * 30.0))
	draw_polyline(pts, col, 7.0, true)
	var tip := pts[pts.size() - 1]
	var blade := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		blade.append(base + Vector2(40, -200).lerp(tip - base + Vector2(30, 10), t) + Vector2(0, -sin(t * PI) * 26.0))
	for i in range(16, -1, -1):
		var t := i / 16.0
		blade.append(base + Vector2(40, -200).lerp(tip - base + Vector2(30, 10), t) + Vector2(0, sin(t * PI) * 22.0))
	draw_colored_polygon(blade, Color(0.25, 0.6, 0.4, 0.85))


## The part of the bowl circle below a horizontal line, as a polygon.
func _circle_below(y_line: float) -> PackedVector2Array:
	var r := data.bowl_radius
	var dy := y_line - bowl_center.y
	var start := asin(clampf(dy / r, -1.0, 1.0))  # angle where the line meets the circle
	var points := PackedVector2Array()
	var steps := 64
	for i in steps + 1:
		var a := lerpf(start, PI - start, float(i) / steps)
		points.append(bowl_center + Vector2(cos(a), sin(a)) * r)
	return points


func _water_polygon() -> PackedVector2Array:
	return _circle_below(_water_surface_y())


func _floor_polygon() -> PackedVector2Array:
	return _circle_below(_floor_y())


func _show_tap_marker(at: Vector2) -> void:
	tap_marker.position = at
	tap_marker.scale = Vector2.ONE * 0.3
	tap_marker.modulate.a = 1.0
	var tween := create_tween().set_parallel()
	tween.tween_property(tap_marker, "scale", Vector2.ONE, 0.4).set_ease(Tween.EASE_OUT)
	tween.tween_property(tap_marker, "modulate:a", 0.0, 0.4)
