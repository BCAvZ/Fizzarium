extends Node
## Global game state, registered as the `GameState` autoload.
##
## Gameplay and UI never reference each other directly: they change state here
## and listen to the signals. That keeps scenes swappable (world 1 -> 2 -> 3)
## and gives save/load a single place to read from.
##
## Saving: anything in the "persist" group implements
##   save_state() -> Dictionary   and   load_state(data: Dictionary)
## and GameState stores each under the node's name in one JSON file.

signal coins_changed(new_total: int)
## Emitted when day turns to night (is_day = false) and back.
signal phase_changed(is_day: bool)
signal upgrades_changed
signal seed_selected(seed: SeedData)
signal growth_changed(fraction: float)
## The night panel asks the world to play the leap to the next world.
signal leap_requested
signal ending_requested
## The first-game hint changed (or finished).
signal tutorial_changed
## Today's goal moved forward (or a new one was picked).
signal goal_changed
## Today's goal was reached; the reward is already added.
signal goal_completed(reward: int)
## A lifetime milestone was reached: its text, for a toast.
signal milestone_reached(text: String)

enum Phase { DAY, NIGHT }

const BALANCE_PATH := "res://data/balance.tres"
const SAVE_PATH := "user://save.json"
## Bump when the save layout changes, so old saves can be migrated.
const SAVE_VERSION := 2
const AUTOSAVE_SEC := 10.0

var balance: Balance = preload(BALANCE_PATH)
## All shop upgrades, in shop order.
var upgrade_list: Array[UpgradeData] = [
	preload("res://data/upgrades/more_spots.tres"),
	preload("res://data/upgrades/longer_days.tres"),
	preload("res://data/upgrades/faster_growth.tres"),
	preload("res://data/upgrades/juicier_fruit.tres"),
	preload("res://data/upgrades/seed_bubble_pod.tres"),
	preload("res://data/upgrades/kick_boots.tres"),
	preload("res://data/upgrades/seed_golden_coral.tres"),
	preload("res://data/upgrades/shell_basket.tres"),
	preload("res://data/upgrades/bubble_wand.tres"),
	preload("res://data/upgrades/bubble_speed.tres"),
	preload("res://data/upgrades/trick_shells.tres"),
	preload("res://data/upgrades/trick_ring.tres"),
	preload("res://data/upgrades/trick_star.tres"),
	preload("res://data/upgrades/trick_showman.tres"),
	preload("res://data/upgrades/quick_feet.tres"),
	preload("res://data/upgrades/crowd.tres"),
	preload("res://data/upgrades/sweet_fruit.tres"),
	preload("res://data/upgrades/rich_sand.tres"),
	preload("res://data/upgrades/gold_dust.tres"),
	preload("res://data/upgrades/fruit_feast.tres"),
	preload("res://data/upgrades/compost.tres"),
	preload("res://data/upgrades/warm_water.tres"),
	preload("res://data/upgrades/morning_tip.tres"),
	preload("res://data/upgrades/long_dusk.tres"),
	preload("res://data/upgrades/hungry_fish.tres"),
	preload("res://data/upgrades/sunny_luck.tres"),
	preload("res://data/upgrades/sprinter.tres"),
	preload("res://data/upgrades/lucky_water.tres"),
	preload("res://data/upgrades/encore.tres"),
	preload("res://data/upgrades/glass_starfish.tres"),
	preload("res://data/upgrades/auto_drop.tres"),
]
var seed_list: Array[SeedData] = [
	preload("res://data/seeds/kelp_berry.tres"),
	preload("res://data/seeds/bubble_pod.tres"),
	preload("res://data/seeds/golden_coral.tres"),
]
## The worlds in order. world_index points into this.
var worlds: Array[WorldData] = [
	preload("res://data/worlds/world_1_fishbowl.tres"),
	preload("res://data/worlds/world_2_pond.tres"),
	preload("res://data/worlds/world_3_ocean.tres"),
]
## True once the player has seen the ending; after that it's free play.
var finished := false
var world_index := 0
## Zzz's growth in the current world, in value-weighted meals.
var zzz_growth := 0.0
## Set for one load after a leap, so the new world plays its arrival.
var just_arrived := false
## Seed the player plants next.
var selected_seed: SeedData = seed_list[0]
## upgrade id -> level bought
var upgrade_levels: Dictionary = {}
var coins: int = 0
var phase := Phase.DAY
var day_number := 1
## Seconds into the current day.
var day_time := 0.0
## Coins earned from feeding today, shown in the night summary.
var earned_today := 0
## Per-node saved sections, read once at startup. Nodes in "persist" pull
## their section from here in their own _ready().
var loaded_sections: Dictionary = {}

## First-game hints, one at a time. Each step waits for the action it asks
## for. TUTORIAL_DONE once finished (and for saves from before hints).
const TUTORIAL := [
	{"wait": "harvested", "text": "Tap the ripe plant: Fi shakes the fruit down"},
	{"wait": "fed", "text": "Swipe the fruit on the sand: Fi kicks it to the fish"},
	{"wait": "planted", "text": "Tap an empty sandy spot to plant another seed"},
	{"wait": "", "text": "Bounce fruit off the glass into its mouth for trick shots!"},
]
const TUTORIAL_DONE := 99
var tutorial_step := 0


## Gameplay reports actions; the hint moves on when it sees the one it asked for.
func tutorial_event(what: String) -> void:
	if tutorial_step >= TUTORIAL.size():
		return
	if TUTORIAL[tutorial_step].wait != what:
		# Players skip ahead (kick a fruit straight off the plant): catch up.
		for i in range(tutorial_step + 1, TUTORIAL.size()):
			if TUTORIAL[i].wait == what:
				tutorial_step = i
				break
		if TUTORIAL[tutorial_step].wait != what:
			return
	tutorial_step += 1
	tutorial_changed.emit()
	if tutorial_step == TUTORIAL.size() - 1:
		# The last tip has nothing to wait for: show it a while, then finish.
		get_tree().create_timer(6.0).timeout.connect(func():
			tutorial_step = TUTORIAL_DONE
			tutorial_changed.emit())


func tutorial_text() -> String:
	return TUTORIAL[tutorial_step].text if tutorial_step < TUTORIAL.size() else ""


## One small goal per day, for something to aim at besides "feed the fish".
## kind: what counts, target: how many, progress, done.
var goal: Dictionary = {}
const GOALS := [
	{"kind": "tricks", "text": "Land %d trick shots", "targets": [2, 3, 5]},
	{"kind": "meals", "text": "Feed the fish %d times", "targets": [6, 10, 14]},
	{"kind": "combo", "text": "Reach a x%d combo", "targets": [3, 4, 5]},
	{"kind": "chain", "text": "Pull off a Double trick", "targets": [1, 1, 1]},
	{"kind": "golden", "text": "Trick-shot a golden fruit", "targets": [1, 1, 1]},
]


func _ready() -> void:
	coins = balance.starting_coins
	_load_game()
	if goal.is_empty():
		new_goal()
	var timer := Timer.new()
	timer.wait_time = AUTOSAVE_SEC
	timer.autostart = true
	timer.timeout.connect(save_game)
	add_child(timer)


func _notification(what: int) -> void:
	# Phones rarely "quit": the OS pauses the app and may kill it later
	# without warning. So save the moment we go to the background.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_game()


func _process(delta: float) -> void:
	if phase != Phase.DAY:
		return
	day_time += delta
	if day_time >= day_length():
		day_time = day_length()
		phase = Phase.NIGHT
		phase_changed.emit(false)
		save_game()


func is_day() -> bool:
	return phase == Phase.DAY


## 0 at sunrise, 1 at sunset.
func day_progress() -> float:
	return day_time / day_length()


## Called from the night screen: sleep and start the next day.
func start_next_day() -> void:
	day_number += 1
	day_time = 0.0
	earned_today = 0
	new_goal()
	# Morning tip: a little pocket money to start the day.
	var tip := int(round(stat(&"morning") * current_world().value_mult))
	if tip > 0:
		add_coins(tip)
	phase = Phase.DAY
	phase_changed.emit(true)
	save_game()


## Picks today's goal. Day 1 is always the gentle "feed" goal; later days
## rotate, and the targets step up with each world.
func new_goal() -> void:
	var options := GOALS.duplicate()
	if day_number <= 1:
		options = [GOALS[1]]
	elif day_number < 4:
		options = options.filter(func(g): return g.kind != "golden" and g.kind != "chain")
	var g: Dictionary = options[(day_number * 7 + world_index * 3) % options.size()]
	var target: int = g.targets[mini(world_index, 2)]
	goal = {"kind": g.kind, "target": target, "progress": 0, "done": false,
			"text": g.text % target if "%d" in g.text else g.text}
	goal_changed.emit()


## Gameplay reports what happened; counts and "best so far" kinds differ.
## Lifetime milestones: permanent little bonuses for things you keep doing
## anyway, so every session ticks something forward. Same stats as the
## skill web's small nodes.
const MILESTONES := [
	{"kind": "meals", "n": 10, "stat": &"value", "amount": 0.05, "text": "10 meals: fruit worth 5% more"},
	{"kind": "tricks", "n": 5, "stat": &"trick", "amount": 0.1, "text": "5 trick shots: tricks pay 10% more"},
	{"kind": "combo", "n": 3, "stat": &"growth", "amount": 0.05, "text": "x3 combo: plants grow 5% faster"},
	{"kind": "meals", "n": 50, "stat": &"value", "amount": 0.05, "text": "50 meals: fruit worth 5% more"},
	{"kind": "chain", "n": 1, "stat": &"trick", "amount": 0.1, "text": "First Double trick: tricks pay 10% more"},
	{"kind": "golden", "n": 3, "stat": &"golden", "amount": 0.02, "text": "3 golden fruit: +2% golden chance"},
	{"kind": "tricks", "n": 25, "stat": &"day", "amount": 3.0, "text": "25 trick shots: days last 3 s longer"},
	{"kind": "combo", "n": 6, "stat": &"growth", "amount": 0.1, "text": "x6 combo: plants grow 10% faster"},
	{"kind": "meals", "n": 200, "stat": &"value", "amount": 0.1, "text": "200 meals: fruit worth 10% more"},
	{"kind": "chain", "n": 10, "stat": &"trick", "amount": 0.15, "text": "10 multi-tricks: tricks pay 15% more"},
	{"kind": "golden", "n": 15, "stat": &"value", "amount": 0.1, "text": "15 golden fruit: fruit worth 10% more"},
	{"kind": "tricks", "n": 100, "stat": &"golden", "amount": 0.03, "text": "100 trick shots: +3% golden chance"},
]
## Lifetime counts per kind (combo keeps the best), and reached milestones.
var lifetime: Dictionary = {}
var milestones_done: Array = []


func _count_lifetime(kind: String, value: int) -> void:
	if kind == "combo":
		lifetime[kind] = maxi(int(lifetime.get(kind, 0)), value)
	else:
		lifetime[kind] = int(lifetime.get(kind, 0)) + value
	for i in MILESTONES.size():
		var m: Dictionary = MILESTONES[i]
		if m.kind == kind and not milestones_done.has(i) and int(lifetime[kind]) >= m.n:
			milestones_done.append(i)
			milestone_reached.emit(m.text)


func goal_event(kind: String, value := 1) -> void:
	_count_lifetime(kind, value)
	if goal.is_empty() or goal.done or goal.kind != kind:
		return
	if kind == "combo":
		goal.progress = maxi(goal.progress, value)
	else:
		goal.progress += value
	if goal.progress >= goal.target:
		goal.progress = goal.target
		goal.done = true
		var reward := feed_coins() * 10
		add_coins(reward, true)
		goal_completed.emit(reward)
	goal_changed.emit()


func goal_text() -> String:
	if goal.is_empty():
		return ""
	if goal.done:
		return "Goal done: %s" % goal.text
	if goal.target > 1:
		return "Goal: %s  (%d/%d)" % [goal.text, goal.progress, goal.target]
	return "Goal: %s" % goal.text


func level_of(id: StringName) -> int:
	return int(upgrade_levels.get(String(id), 0))


## Price of the next level. Repeatable upgrades scale with the world's prices,
## so coins stay meaningful after the leap; one-time unlocks keep their price.
func upgrade_cost(up: UpgradeData) -> int:
	var cost := up.cost_at(level_of(up.id))
	if up.max_level > 1:
		cost = int(round(cost * current_world().cost_mult))
	return cost


## Buys the next level if affordable. Returns true on success.
func buy_upgrade(up: UpgradeData) -> bool:
	var level := level_of(up.id)
	if level >= up.max_level or not is_available(up) or not spend_coins(upgrade_cost(up)):
		return false
	upgrade_levels[String(up.id)] = level + 1
	upgrades_changed.emit()
	save_game()
	return true


func current_world() -> WorldData:
	return worlds[mini(world_index, worlds.size() - 1)]


## 0..1 progress toward leaving the current world.
func growth_fraction() -> float:
	return clampf(zzz_growth / current_world().meals_to_leave, 0.0, 1.0)


## Zzz is fully grown in the ocean and the ending hasn't been shown yet.
func can_finish() -> bool:
	return growth_fraction() >= 1.0 and world_index + 1 >= worlds.size() and not finished


func can_leap() -> bool:
	return growth_fraction() >= 1.0 and world_index + 1 < worlds.size()


func add_growth(meals: float) -> void:
	zzz_growth += meals
	growth_changed.emit(growth_fraction())


## Move to the next world. Coins, seeds, tools and upgrades carry over; the
## new world starts empty (Bart's call, 2026-12-04).
func advance_world() -> void:
	world_index += 1
	zzz_growth = 0.0
	just_arrived = true
	loaded_sections.erase("World")
	day_time = 0.0
	earned_today = 0
	phase = Phase.DAY
	get_tree().reload_current_scene()
	# Save once the new world exists, so its fresh state is what's stored.
	get_tree().create_timer(0.5).timeout.connect(save_game)


func seed_cost(sd: SeedData) -> int:
	return int(round(sd.cost * current_world().cost_mult))


func has(id: StringName) -> bool:
	return level_of(id) > 0


## Seconds of daylight: short by default, "Longer days" adds 5 s a level so
## each day earns more before the shop opens.
func day_length() -> float:
	return balance.day_length_sec + 5.0 * level_of(&"longer_days") + stat(&"day")


## Whether this upgrade can be bought yet: a starting node, or next to one
## you own in the skill web.
func is_available(up: UpgradeData) -> bool:
	var ls := up.all_links()
	if ls.is_empty():
		return true
	for id in ls:
		if has(id):
			return true
	return false


## Shown in the web: owned or buyable. Everything else is fog.
func is_revealed(up: UpgradeData) -> bool:
	return has(up.id) or is_available(up)


## Just past the fog: a dim "?" next to something revealed, a hint that the
## web goes on.
func is_teased(up: UpgradeData) -> bool:
	if is_revealed(up):
		return false
	for id in up.all_links():
		var other := upgrade_by_id(id)
		if other and is_revealed(other):
			return true
	return false


func upgrade_by_id(id: StringName) -> UpgradeData:
	for up in upgrade_list:
		if up.id == id:
			return up
	return null


## Sum of all owned "stat" nodes of a kind (growth, value, trick, golden,
## walk, morning, day, hunger).
func stat(name: StringName) -> float:
	var total := 0.0
	for up in upgrade_list:
		if up.stat == name:
			total += up.amount * level_of(up.id)
	for i in milestones_done:
		if i < MILESTONES.size() and MILESTONES[i].stat == name:
			total += MILESTONES[i].amount
	return total


## Seconds between bubble-wand deliveries: 3 s, 20% quicker per level.
func bubble_interval() -> float:
	return 3.0 * pow(0.8, level_of(&"bubble_speed"))


func unlocked_seeds() -> Array[SeedData]:
	var out: Array[SeedData] = []
	for sd in seed_list:
		if sd.unlocked_by == &"" or has(sd.unlocked_by):
			out.append(sd)
	return out


func seed_by_id(id: String) -> SeedData:
	for sd in seed_list:
		if String(sd.id) == id:
			return sd
	return seed_list[0]


func select_seed(sd: SeedData) -> void:
	selected_seed = sd
	seed_selected.emit(sd)


# --- Effective values: balance numbers with upgrades applied. Gameplay
# --- reads these, never the raw balance, so upgrades apply everywhere.

func plant_slot_count() -> int:
	return balance.starting_plant_slots + level_of(&"more_spots")


func grow_time() -> float:
	return balance.plant_grow_time_sec * pow(0.85, level_of(&"faster_growth")) / (1.0 + stat(&"growth"))


func fruit_time() -> float:
	return balance.fruit_regrow_time_sec * pow(0.85, level_of(&"faster_growth")) / (1.0 + stat(&"growth"))


func feed_coins() -> int:
	return int(round(balance.coins_per_feed * pow(1.15, level_of(&"juicier_fruit")) * current_world().value_mult * (1.0 + stat(&"value"))))


func add_coins(amount: int, earned := false) -> void:
	coins += amount
	if earned:
		earned_today += amount
	coins_changed.emit(coins)


## Returns false (and changes nothing) when the player can't afford it.
func spend_coins(amount: int) -> bool:
	if amount > coins:
		return false
	coins -= amount
	coins_changed.emit(coins)
	return true


func save_game() -> void:
	var sections := {}
	for node in get_tree().get_nodes_in_group("persist"):
		sections[String(node.name)] = node.save_state()
	var data := {
		"version": SAVE_VERSION, "coins": coins, "sections": sections,
		"day": day_number, "day_time": day_time, "night": phase == Phase.NIGHT,
		"earned_today": earned_today, "upgrades": upgrade_levels,
		"world": world_index, "zzz_growth": zzz_growth, "finished": finished,
		"goal": goal, "tutorial": tutorial_step,
		"lifetime": lifetime, "milestones": milestones_done,
	}
	# Write to a temp file, then rename: if the app dies mid-write, the old
	# save survives instead of being left half-written.
	var tmp := SAVE_PATH + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(data))
	file.close()
	DirAccess.rename_absolute(tmp, SAVE_PATH)


## Wipes the save and restarts the scene. Used by the DEV panel.
func reset_game() -> void:
	DirAccess.remove_absolute(SAVE_PATH)
	loaded_sections = {}
	coins = balance.starting_coins
	day_number = 1
	day_time = 0.0
	earned_today = 0
	phase = Phase.DAY
	upgrade_levels = {}
	lifetime = {}
	milestones_done = []
	selected_seed = seed_list[0]
	world_index = 0
	zzz_growth = 0.0
	finished = false
	tutorial_step = 0
	new_goal()
	coins_changed.emit(coins)
	get_tree().reload_current_scene()


func _load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Save file unreadable, starting fresh")
		return
	if int(parsed.get("version", 0)) < 2:
		# Pre-shop saves used a different plant spot layout: start fresh.
		push_warning("Old save version, starting fresh")
		return
	coins = int(parsed.get("coins", coins))
	upgrade_levels = parsed.get("upgrades", {})
	world_index = int(parsed.get("world", 0))
	zzz_growth = float(parsed.get("zzz_growth", 0.0))
	finished = bool(parsed.get("finished", false))
	tutorial_step = int(parsed.get("tutorial", TUTORIAL_DONE))
	day_number = int(parsed.get("day", 1))
	day_time = float(parsed.get("day_time", 0.0))
	phase = Phase.NIGHT if parsed.get("night", false) else Phase.DAY
	earned_today = int(parsed.get("earned_today", 0))
	goal = parsed.get("goal", {})
	lifetime = parsed.get("lifetime", {})
	milestones_done = []
	for i in parsed.get("milestones", []):
		milestones_done.append(int(i))
	if not goal.is_empty():
		goal.target = int(goal.target)  # JSON numbers load as floats
		goal.progress = int(goal.progress)
	loaded_sections = parsed.get("sections", {})
