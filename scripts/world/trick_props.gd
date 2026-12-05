class_name TrickProps
extends Node2D
## Trick-shot toys bought in the skill tree's Tricks branch:
## - Bouncy shell: fruit banks off it ("Shell shot!").
## - Bubble ring: fruit that flies through it ("Ring shot!").
## - Starfish bumper: kicks fruit back faster ("Star shot!").
## At night the player can drag them anywhere in the water ("arrange mode")
## to set up shots for the next day. Positions are stored relative to the
## water's size, so they survive a different screen or world.

signal arranging_changed(on: bool)

const SHELL_R := 26.0
const STAR_R := 30.0
const RING_R := 40.0
const STAR_KICK := 1.35  # starfish returns fruit 35% faster
const STAR_MIN_SPEED := 520.0
const RING_TEX := preload("res://assets/sprites/bubble_ring.png")

## Defaults for each new prop, in water units: x in bowl radii from the
## middle, y in half-depths from the middle (+ = down).
const DEFAULTS := {
	&"shell": [Vector2(-0.55, 0.35), Vector2(0.55, 0.25), Vector2(0.0, 0.45)],
	&"ring": [Vector2(-0.2, -0.25), Vector2(0.3, -0.35)],
	&"star": [Vector2(0.7, -0.1), Vector2(-0.75, -0.05)],
}
const UPGRADE_OF := {&"shell": &"trick_shells", &"ring": &"trick_ring", &"star": &"trick_star"}
## Glass starfish: stuck to the inside of the side glass, half-way down.
## A fruit that banks off the glass right there gets a "Starfish smack!".
const WALL_STAR_R := 34.0
const WALL_REACH := 58.0
var _wall_hit_time := {}

var world: Node2D
## Each prop: {kind: StringName, u: Vector2 (water units)}.
var props: Array[Dictionary] = []
var arranging := false:
	set(v):
		arranging = v
		_dragging = -1
		_ui.visible = v
		arranging_changed.emit(v)
var _dragging := -1
var _time := 0.0
## Per prop: time of the last hit, for a little squash flash.
var _hit_time: Dictionary = {}
var _ui: CanvasLayer


func _ready() -> void:
	_build_ui()
	GameState.upgrades_changed.connect(sync_with_upgrades)
	sync_with_upgrades()


## Adds a prop for every level bought (never removes: levels only go up).
func sync_with_upgrades() -> void:
	for kind in UPGRADE_OF:
		var want := mini(GameState.level_of(UPGRADE_OF[kind]), DEFAULTS[kind].size())
		var have := props.filter(func(p): return p.kind == kind).size()
		for i in range(have, want):
			props.append({"kind": kind, "u": DEFAULTS[kind][i]})
	queue_redraw()


func save_state() -> Array:
	return props.map(func(p): return [String(p.kind), p.u.x, p.u.y])


func load_state(list: Array) -> void:
	props.clear()
	for e in list:
		props.append({"kind": StringName(e[0]), "u": Vector2(e[1], e[2])})
	sync_with_upgrades()


# --- Geometry ------------------------------------------------------------------

func _half_depth() -> float:
	return (world.floor_y() - world.water_surface_y()) * 0.5


func _mid() -> Vector2:
	return Vector2(world.bowl_center.x, (world.floor_y() + world.water_surface_y()) * 0.5)


func pos_of(p: Dictionary) -> Vector2:
	var u: Vector2 = p.u
	return _place(_mid() + Vector2(u.x * world.data.bowl_radius, u.y * _half_depth()), _radius(p.kind))


func _to_units(at: Vector2) -> Vector2:
	var d := at - _mid()
	return Vector2(d.x / world.data.bowl_radius, d.y / _half_depth())


## Keeps a prop fully in the water, below the surface and above the sand.
func _place(at: Vector2, r: float) -> Vector2:
	var q: Vector2 = world.clamp_to_water(at, r + 6.0)
	q.y = clampf(q.y, world.water_surface_y() + r + 20.0, world.floor_y() - r - 10.0)
	return q


func _radius(kind: StringName) -> float:
	match kind:
		&"shell": return SHELL_R
		&"star": return STAR_R
	return RING_R


# --- Fruit contact ---------------------------------------------------------------

## Called by a fruit in the water each step with where it wants to go.
## Returns where it actually goes, after bouncing off shells and stars.
func touch(fruit: Fruit, next: Vector2) -> Vector2:
	var fr: float = fruit.seed.fruit_radius
	for i in props.size():
		var p := props[i]
		var c := pos_of(p)
		var d := next - c
		var dist := d.length()
		if p.kind == &"ring":
			# Through the middle counts; brushing the edge doesn't.
			if dist < RING_R * 0.7 and fruit.is_moving():
				fruit.add_trick("Ring shot!")
			continue
		var reach := _radius(p.kind) + fr
		if dist >= reach or dist == 0.0:
			continue
		var n := d / dist
		if fruit.velocity.dot(n) < 0.0:
			fruit.velocity = fruit.velocity.bounce(n)
			if p.kind == &"star":
				fruit.velocity = fruit.velocity.normalized() * maxf(fruit.velocity.length() * STAR_KICK, STAR_MIN_SPEED if fruit.thrown else 0.0)
				fruit.add_trick("Star shot!")
			else:
				fruit.velocity *= 0.9
				fruit.add_trick("Shell shot!")
			if fruit.thrown:
				_hit_time[i] = _time
				Sfx.play(&"bubble", 0.2, -4.0, 1.4 if p.kind == &"star" else 1.1)
		next = c + n * reach  # push out so it can't sink into the prop
	return next


## Where the glass starfish sit (right side first, then left).
func wall_stars() -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := mini(GameState.level_of(&"glass_starfish"), 2)
	var mid := _mid()
	for i in n:
		var side := 1.0 if i == 0 else -1.0
		var far := Vector2(world.bowl_center.x + side * (world.data.bowl_radius + 200.0), mid.y - _half_depth() * 0.2)
		var edge: Vector2 = world.clamp_to_water(far, 4.0)
		out.append(edge - Vector2(side * WALL_STAR_R * 0.55, 0))
	return out


## Called by a fruit when it banks off the glass at `at`.
func glass_hit(fruit: Fruit, at: Vector2) -> void:
	var stars := wall_stars()
	for i in stars.size():
		if stars[i].distance_to(at) <= WALL_REACH and fruit.thrown:
			fruit.add_trick("Starfish smack!")
			fruit.velocity *= STAR_KICK
			_wall_hit_time[i] = _time
			Sfx.play(&"bubble", 0.2, -3.0, 1.5)
			world.burst_bubbles(stars[i], 5)
			return


# --- Arrange mode ------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not arranging:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var at: Vector2 = world.event_point(event)
		if event.pressed:
			_dragging = _prop_at(at)
		else:
			if _dragging >= 0:
				Sfx.play(&"click", 0.0)
			_dragging = -1
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging >= 0:
		var p := props[_dragging]
		var at := _place(world.event_point(event), _radius(p.kind))
		p.u = _to_units(at)
		queue_redraw()
		get_viewport().set_input_as_handled()


func _prop_at(at: Vector2) -> int:
	var best := -1
	var best_d := INF
	for i in props.size():
		var d := at.distance_to(pos_of(props[i]))
		if d < _radius(props[i].kind) + 30.0 and d < best_d:
			best = i
			best_d = d
	return best


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 6
	_ui.visible = false
	add_child(_ui)
	var hint := Label.new()
	hint.text = "Drag shells, rings and starfish to set up tomorrow's trick shots"
	hint.add_theme_font_size_override("font_size", 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	hint.offset_top = 24.0
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_ui.add_child(hint)
	var done := Button.new()
	done.text = "Done"
	done.add_theme_font_size_override("font_size", 28)
	done.custom_minimum_size = Vector2(180, 64)
	done.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	done.offset_left = -204.0
	done.offset_top = -88.0
	done.offset_right = -24.0
	done.offset_bottom = -24.0
	done.pressed.connect(func():
		Sfx.play(&"click", 0.0)
		arranging = false)
	_ui.add_child(done)


# --- Drawing ----------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if not props.is_empty():
		queue_redraw()


func _draw() -> void:
	var ws := wall_stars()
	for i in ws.size():
		var since: float = _time - _wall_hit_time.get(i, -10.0)
		var pop := 1.0 + maxf(0.0, 0.3 - since) * 2.0
		_draw_wall_star(ws[i], pop, 1.0 if i == 0 else -1.0)
	for i in props.size():
		var p := props[i]
		var c := pos_of(p)
		var since: float = _time - _hit_time.get(i, -10.0)
		var pop := 1.0 + maxf(0.0, 0.25 - since) * 1.6  # brief swell on a hit
		match p.kind:
			&"shell": _draw_shell(c, pop)
			&"star": _draw_star(c, pop)
			&"ring": _draw_ring(c)
		if arranging:
			var r := _radius(p.kind) + 14.0
			var a := 0.5 + 0.3 * sin(_time * 4.0 + i)
			draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, a), 3.0, true)
			if _dragging == i:
				draw_circle(c, r, Color(1, 1, 1, 0.12))


## A thin kelp stalk anchors shells and stars to the sand.
func _draw_stalk(c: Vector2, r: float) -> void:
	var base := Vector2(c.x + sin(c.x) * 10.0, world.floor_y() + 4.0)
	var pts := PackedVector2Array()
	for k in 9:
		var t := k / 8.0
		var sway := sin(_time * 1.2 + c.x * 0.01 + t * 2.0) * 5.0 * t
		pts.append(base.lerp(c + Vector2(0, r * 0.6), t) + Vector2(sway, 0))
	draw_polyline(pts, Color(0.2, 0.5, 0.3, 0.9), 4.0, true)


func _draw_shell(c: Vector2, pop: float) -> void:
	_draw_stalk(c, SHELL_R)
	var r := SHELL_R * pop
	# A scallop: a fan of rounded ribs from the hinge.
	var hinge := c + Vector2(0, r * 0.7)
	var fan := PackedVector2Array([hinge])
	for k in 25:
		var a := lerpf(-PI * 0.92, -PI * 0.08, k / 24.0)
		var bump := 1.0 + 0.06 * absf(sin(k * PI / 4.0))
		fan.append(hinge + Vector2(cos(a), sin(a)) * r * 1.45 * bump)
	draw_colored_polygon(fan, Color("f4a7a0"))
	for k in 7:
		var a := lerpf(-PI * 0.85, -PI * 0.15, k / 6.0)
		draw_line(hinge, hinge + Vector2(cos(a), sin(a)) * r * 1.35, Color("d9776f"), 2.5, true)
	draw_rect(Rect2(hinge + Vector2(-r * 0.35, -4.0), Vector2(r * 0.7, 9.0)), Color("e58c84"))
	draw_circle(c + Vector2(-r * 0.3, -r * 0.2), r * 0.18, Color(1, 1, 1, 0.35))


func _draw_star(c: Vector2, pop: float) -> void:
	_draw_stalk(c, STAR_R)
	var r := STAR_R * pop
	var spin := sin(_time * 0.8) * 0.15
	var pts := PackedVector2Array()
	for k in 10:
		var a := spin - PI / 2.0 + k * PI / 5.0
		var rr := r * (1.25 if k % 2 == 0 else 0.55)
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, Color("ff9f4a"))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color("d86a1f"), 2.5, true)
	for k in 5:
		var a := spin - PI / 2.0 + k * TAU / 5.0
		draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.65, 3.0, Color("ffe2b0"))
	draw_circle(c, r * 0.25, Color("ffd08a"))


## A starfish clinging to the glass, arms splayed, waving one gently.
func _draw_wall_star(c: Vector2, pop: float, side: float) -> void:
	var r := WALL_STAR_R * pop
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI / 2.0 + k * PI / 5.0
		var rr := r * (1.2 if k % 2 == 0 else 0.5)
		if k == 2 or k == 8:
			a += sin(_time * 2.0 + side) * 0.12  # a little wave
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, Color("ff5f93"))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color("c94a78"), 2.5, true)
	for k in 5:
		var a := -PI / 2.0 + k * TAU / 5.0
		for j in 3:
			draw_circle(c + Vector2(cos(a), sin(a)) * r * (0.35 + j * 0.25), 2.2, Color("ffd1e0"))
	# Two little eyes, looking out at the fish.
	draw_circle(c + Vector2(-6, -3), 3.5, Color.WHITE)
	draw_circle(c + Vector2(6, -3), 3.5, Color.WHITE)
	draw_circle(c + Vector2(-6 - side, -3), 1.6, Color(0.2, 0.2, 0.3))
	draw_circle(c + Vector2(6 - side, -3), 1.6, Color(0.2, 0.2, 0.3))


func _draw_ring(c: Vector2) -> void:
	var bob := Vector2(0, sin(_time * 1.1 + c.x * 0.01) * 4.0)
	var s := RING_R * 2.3
	draw_texture_rect(RING_TEX, Rect2(c + bob - Vector2(s, s) / 2.0, Vector2(s, s)), false, Color(0.85, 1.0, 1.0, 0.95))
	draw_arc(c + bob, RING_R * 0.92, 0, TAU, 48, Color(0.7, 0.95, 1.0, 0.5), 4.0, true)
