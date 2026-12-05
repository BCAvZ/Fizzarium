class_name SkillTree
extends Control
## The night shop as a skill web. Every upgrade is a round node at its
## `pos` in the web, joined to its neighbours (`links`). It starts almost
## all fog: only the starting nodes show. Buying a node reveals its
## neighbours, and the ones just past those show as dim "?" hints, so the
## web keeps opening up the further you go. The view zooms and pans by
## itself to fit what's revealed, so a small web looks big and a big one
## still fits. Tap a node to see it in the card beside the web
## (NightPanel buys it).

signal selected(up: UpgradeData)

const BRANCH_COLORS := {
	&"sun": Color("ffc857"), &"garden": Color("7bd389"),
	&"tools": Color("6cb4ee"), &"tricks": Color("ff8fab"),
}
const MAX_UNIT := 150.0
const MIN_UNIT := 76.0
const PAD := 56.0
const POP_TIME := 0.45

var current: UpgradeData
var _time := 0.0
## View: grid units -> pixels, and which grid point sits in the middle.
var _unit := 150.0
var _center := Vector2.ZERO
## When each node was first revealed, for the pop-in.
var _revealed_at: Dictionary = {}
var _started := false
## Dragging pans the web when it's bigger than the panel.
var _pan := Vector2.ZERO
var _press_at := Vector2.ZERO
var _pressing := false
var _dragged := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	GameState.coins_changed.connect(func(_c): queue_redraw())
	GameState.upgrades_changed.connect(_on_upgrades_changed)
	resized.connect(queue_redraw)


func _process(delta: float) -> void:
	_time += delta
	if not is_visible_in_tree():
		return
	if not _started:
		_started = true
		_note_reveals(false)
		_snap_view()
	# Ease the view toward fitting everything shown.
	var target := _fit()
	var k := 1.0 - exp(-4.0 * delta)
	_unit = lerpf(_unit, target.x, k)
	_center = _center.lerp(Vector2(target.y, target.z), k)
	_pan = _clamp_pan(_pan)
	queue_redraw()


func _on_upgrades_changed() -> void:
	_note_reveals(true)
	queue_redraw()


## Remember newly revealed nodes so they pop in (and get a sparkle).
func _note_reveals(animate: bool) -> void:
	for up in GameState.upgrade_list:
		if GameState.is_revealed(up) and not _revealed_at.has(up.id):
			_revealed_at[up.id] = _time if animate else -10.0


func _shown(up: UpgradeData) -> bool:
	return GameState.is_revealed(up) or GameState.is_teased(up)


## Returns (unit, center.x, center.y) that fits every shown node.
func _fit() -> Vector3:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for up in GameState.upgrade_list:
		if _shown(up):
			lo = lo.min(_web_pos(up))
			hi = hi.max(_web_pos(up))
	if lo.x == INF:
		return Vector3(_unit, 0, 0)
	var span := hi - lo
	var room := size - Vector2(PAD, PAD) * 2.0
	var unit := MAX_UNIT
	if span.x > 0.0:
		unit = minf(unit, room.x / span.x)
	if span.y > 0.0:
		unit = minf(unit, room.y / span.y)
	unit = clampf(unit, MIN_UNIT, MAX_UNIT)
	var c := (lo + hi) * 0.5
	return Vector3(unit, c.x, c.y)


func _snap_view() -> void:
	var f := _fit()
	_unit = f.x
	_center = Vector2(f.y, f.z)


func node_radius() -> float:
	return clampf(_unit * 0.3, 22.0, 36.0)


func node_position(up: UpgradeData) -> Vector2:
	return size * 0.5 + (_web_pos(up) - _center) * _unit + _pan


## Grid position nudged a little per node, so the web looks grown rather
## than laid out on graph paper.
func _web_pos(up: UpgradeData) -> Vector2:
	if up.pos == Vector2.ZERO:
		return up.pos
	var h := absi(hash(String(up.id)))
	var j := Vector2(float(h % 1000) / 1000.0 - 0.5, float((h / 1000) % 1000) / 1000.0 - 0.5)
	return up.pos + j * 0.28


## How far the web may be dragged: just enough to see its edges.
func _clamp_pan(p: Vector2) -> Vector2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for up in GameState.upgrade_list:
		if _shown(up):
			lo = lo.min(_web_pos(up))
			hi = hi.max(_web_pos(up))
	if lo.x == INF:
		return Vector2.ZERO
	var extra := ((hi - lo) * _unit + Vector2(PAD, PAD) * 2.0 - size).max(Vector2.ZERO) * 0.5
	return p.clamp(-extra, extra)


## Picks something sensible to show first: the cheapest thing you can buy
## right now, else the cheapest revealed node.
func select_default() -> void:
	var best: UpgradeData
	var best_any: UpgradeData
	for up in GameState.upgrade_list:
		if not GameState.is_revealed(up):
			continue
		var st := _state(up)
		if st == &"buyable" and (best == null or GameState.upgrade_cost(up) < GameState.upgrade_cost(best)):
			best = up
		if st != &"maxed" and (best_any == null or GameState.upgrade_cost(up) < GameState.upgrade_cost(best_any)):
			best_any = up
	if best == null:
		best = best_any
	select(best if best else GameState.upgrade_list[0])


func select(up: UpgradeData) -> void:
	current = up
	selected.emit(up)
	queue_redraw()


## locked (not next to anything owned), maxed, buyable (affordable) or available.
func _state(up: UpgradeData) -> StringName:
	if not GameState.is_available(up):
		return &"locked"
	if GameState.level_of(up.id) >= up.max_level:
		return &"maxed"
	if GameState.coins >= GameState.upgrade_cost(up):
		return &"buyable"
	return &"available"


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _pressing:
		if event.position.distance_to(_press_at) > 12.0:
			_dragged = true
		if _dragged:
			_pan = _clamp_pan(_pan + event.relative)
			accept_event()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressing = true
			_dragged = false
			_press_at = event.position
			accept_event()
			return
		_pressing = false
		if _dragged:
			accept_event()
			return
		# A tap (not a drag): pick the node under it.
		var best: UpgradeData
		var best_d := node_radius() + 14.0
		for up in GameState.upgrade_list:
			if not GameState.is_revealed(up):
				continue
			var d: float = event.position.distance_to(node_position(up))
			if d <= best_d:
				best = up
				best_d = d
		if best:
			Sfx.play(&"click", 0.05)
			select(best)
			accept_event()


func _draw() -> void:
	var font := get_theme_default_font()
	_draw_backdrop()
	# Links first, so nodes sit on top of them. Each pair once.
	var done := {}
	for up in GameState.upgrade_list:
		if not _shown(up):
			continue
		for id in up.all_links():
			var other := GameState.upgrade_by_id(id)
			if other == null or not _shown(other):
				continue
			var key := [String(up.id), String(id)]
			key.sort()
			if done.has(key):
				continue
			done[key] = true
			_draw_link(up, other)
	for up in GameState.upgrade_list:
		if GameState.is_revealed(up):
			_draw_node(up, font)
		elif GameState.is_teased(up):
			_draw_tease(up, font)


## A faint dot grid that moves with the view: makes panning and zooming read.
func _draw_backdrop() -> void:
	var step := _unit * 0.5
	var origin := size * 0.5 - _center * _unit + _pan
	var x0 := fposmod(origin.x, step)
	var y0 := fposmod(origin.y, step)
	var y := y0
	while y < size.y:
		var x := x0
		while x < size.x:
			draw_circle(Vector2(x, y), 1.5, Color(1, 1, 1, 0.07))
			x += step
		y += step


func _draw_link(a: UpgradeData, b: UpgradeData) -> void:
	var pa := node_position(a)
	var pb := node_position(b)
	var dir := (pb - pa).normalized()
	var r := node_radius()
	var owned_a := GameState.has(a.id)
	var owned_b := GameState.has(b.id)
	var col := Color(1, 1, 1, 0.12)
	var w := 3.0
	if owned_a and owned_b:
		col = BRANCH_COLORS[b.branch]
		w = 5.0
	elif owned_a or owned_b:
		col = Color(BRANCH_COLORS[(b if owned_a else a).branch], 0.55)
		w = 4.0
	draw_line(pa + dir * r, pb - dir * r, col, w, true)


## Pop-in scale for a node revealed a moment ago.
func _pop(up: UpgradeData) -> float:
	var t: float = (_time - _revealed_at.get(up.id, -10.0)) / POP_TIME
	if t >= 1.0:
		return 1.0
	t = clampf(t, 0.0, 1.0)
	# Overshoot a little, like a bubble popping up.
	return 1.0 + 0.3 * sin(t * PI) - (1.0 - t) * (1.0 - t)


func _draw_tease(up: UpgradeData, font: Font) -> void:
	var c := node_position(up)
	var r := node_radius() * 0.6
	draw_circle(c, r, Color(0.2, 0.23, 0.3, 0.6))
	draw_arc(c, r, 0, TAU, 32, Color(1, 1, 1, 0.18), 2.0, true)
	draw_string(font, c + Vector2(-r, r * 0.45), "?", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(r * 1.2), Color(1, 1, 1, 0.35))


func _draw_node(up: UpgradeData, font: Font) -> void:
	var c := node_position(up)
	var col: Color = BRANCH_COLORS[up.branch]
	var st := _state(up)
	var level := GameState.level_of(up.id)
	var pop := _pop(up)
	if pop <= 0.0:
		return
	var r := node_radius() * pop
	var since: float = _time - _revealed_at.get(up.id, -10.0)
	if since < 0.9:
		# A ring of light spreads out as a node is revealed.
		var t := since / 0.9
		draw_arc(c, r + t * 40.0, 0, TAU, 40, Color(col, 0.8 * (1.0 - t)), 3.0, true)
	if up == current:
		draw_circle(c, r + 9.0, Color(1, 1, 1, 0.25))
	if st == &"buyable":
		var pulse := 0.5 + 0.5 * sin(_time * 3.0)
		draw_arc(c, r + 5.0 + pulse * 3.0, 0, TAU, 40, Color(col, 0.6 + 0.4 * pulse), 3.0, true)
	var fill := col.darkened(0.55)
	if level > 0:
		fill = col.darkened(0.15)
	draw_circle(c, r, fill)
	draw_arc(c, r, 0, TAU, 40, Color("ffe27a") if st == &"maxed" else col.lightened(0.2), 3.0, true)
	if up.icon:
		var s := r * 1.15
		draw_texture_rect(up.icon, Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)), false, Color.WHITE)
	# Level pips under the node (a "2/5" label for long ones).
	var y := c.y + r + 12.0
	if up.max_level <= 5:
		for k in up.max_level:
			var px := c.x + (k - (up.max_level - 1) / 2.0) * 10.0
			draw_circle(Vector2(px, y), 3.5, col if k < level else Color(1, 1, 1, 0.2))
	else:
		draw_string(font, Vector2(c.x - 40, y + 6), "%d/%d" % [level, up.max_level], HORIZONTAL_ALIGNMENT_CENTER, 80, 15, Color(1, 1, 1, 0.8))


func _find(id: StringName) -> UpgradeData:
	return GameState.upgrade_by_id(id)
