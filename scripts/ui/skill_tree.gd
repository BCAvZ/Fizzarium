class_name SkillTree
extends Control
## The night shop as a skill tree: four branches side by side, one round
## icon per upgrade, lines from each upgrade to the one it unlocks. Tap a
## node to see it in the card beside the tree (NightPanel buys it).
## Drawn in code, so adding an upgrade is just a .tres with branch + tier.

signal selected(up: UpgradeData)

const BRANCHES: Array[StringName] = [&"sun", &"garden", &"tools", &"tricks"]
const BRANCH_NAMES := {&"sun": "Sun", &"garden": "Garden", &"tools": "Tools", &"tricks": "Tricks"}
const BRANCH_COLORS := {
	&"sun": Color("ffc857"), &"garden": Color("7bd389"),
	&"tools": Color("6cb4ee"), &"tricks": Color("ff8fab"),
}
const NODE_R := 34.0
const HEADER_H := 44.0

var current: UpgradeData
var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	GameState.coins_changed.connect(func(_c): queue_redraw())
	GameState.upgrades_changed.connect(queue_redraw)
	resized.connect(queue_redraw)


func _process(delta: float) -> void:
	_time += delta
	if is_visible_in_tree():
		queue_redraw()  # the "you can buy this" pulse


## Picks something sensible to show first: the cheapest thing you can buy
## right now, else the first node.
func select_default() -> void:
	var best: UpgradeData
	for up in GameState.upgrade_list:
		if _state(up) == &"buyable" and (best == null or GameState.upgrade_cost(up) < GameState.upgrade_cost(best)):
			best = up
	select(best if best else GameState.upgrade_list[0])


func select(up: UpgradeData) -> void:
	current = up
	selected.emit(up)
	queue_redraw()


func node_position(up: UpgradeData) -> Vector2:
	var col := BRANCHES.find(up.branch)
	var col_w := size.x / BRANCHES.size()
	var rows := 4.0
	var row_h := (size.y - HEADER_H) / rows
	return Vector2(col_w * (col + 0.5), HEADER_H + row_h * (up.tier + 0.5))


## locked (prerequisite missing), maxed, buyable (affordable) or available.
func _state(up: UpgradeData) -> StringName:
	if not GameState.is_available(up):
		return &"locked"
	if GameState.level_of(up.id) >= up.max_level:
		return &"maxed"
	if GameState.coins >= GameState.upgrade_cost(up):
		return &"buyable"
	return &"available"


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for up in GameState.upgrade_list:
			if event.position.distance_to(node_position(up)) <= NODE_R + 10.0:
				Sfx.play(&"click", 0.05)
				select(up)
				accept_event()
				return


func _draw() -> void:
	var font := get_theme_default_font()
	var col_w := size.x / BRANCHES.size()
	for i in BRANCHES.size():
		var b := BRANCHES[i]
		var col: Color = BRANCH_COLORS[b]
		# A faint lane behind each branch.
		draw_rect(Rect2(col_w * i + 8.0, 0, col_w - 16.0, size.y), Color(col, 0.07))
		draw_string(font, Vector2(col_w * i, 30), BRANCH_NAMES[b], HORIZONTAL_ALIGNMENT_CENTER, col_w, 24, col)
	# Lines first, so nodes sit on top of them.
	for up in GameState.upgrade_list:
		if up.requires == &"":
			continue
		var from_up := _find(up.requires)
		if from_up == null:
			continue
		var a := node_position(from_up)
		var b := node_position(up)
		var owned := GameState.has(up.requires)
		var lc: Color = BRANCH_COLORS[up.branch] if owned else Color(1, 1, 1, 0.18)
		draw_line(a + Vector2(0, NODE_R), b - Vector2(0, NODE_R), lc, 5.0 if owned else 3.0, true)
	for up in GameState.upgrade_list:
		_draw_node(up, font)


func _draw_node(up: UpgradeData, font: Font) -> void:
	var c := node_position(up)
	var col: Color = BRANCH_COLORS[up.branch]
	var st := _state(up)
	var level := GameState.level_of(up.id)
	if up == current:
		draw_circle(c, NODE_R + 9.0, Color(1, 1, 1, 0.25))
	if st == &"buyable":
		var pulse := 0.5 + 0.5 * sin(_time * 3.0)
		draw_arc(c, NODE_R + 5.0 + pulse * 3.0, 0, TAU, 40, Color(col, 0.6 + 0.4 * pulse), 3.0, true)
	var fill := col.darkened(0.55)
	if level > 0:
		fill = col.darkened(0.15)
	if st == &"locked":
		fill = Color(0.25, 0.27, 0.32)
	draw_circle(c, NODE_R, fill)
	draw_arc(c, NODE_R, 0, TAU, 40, Color("ffe27a") if st == &"maxed" else col.lightened(0.2), 3.0, true)
	if up.icon:
		var s := NODE_R * 1.15
		var tint := Color(1, 1, 1, 0.3) if st == &"locked" else Color.WHITE
		draw_texture_rect(up.icon, Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s)), false, tint)
	# Level pips under the node (a "2/5" label for long ones).
	var y := c.y + NODE_R + 14.0
	if up.max_level <= 5:
		for k in up.max_level:
			var px := c.x + (k - (up.max_level - 1) / 2.0) * 12.0
			draw_circle(Vector2(px, y), 4.0, col if k < level else Color(1, 1, 1, 0.2))
	else:
		draw_string(font, Vector2(c.x - 40, y + 6), "%d/%d" % [level, up.max_level], HORIZONTAL_ALIGNMENT_CENTER, 80, 16, Color(1, 1, 1, 0.8))


func _find(id: StringName) -> UpgradeData:
	for up in GameState.upgrade_list:
		if up.id == id:
			return up
	return null
