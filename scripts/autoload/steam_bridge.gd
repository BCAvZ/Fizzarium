extends Node
## Steam achievements, only when the game runs with the GodotSteam
## GDExtension (added by the desktop CI build when the repo variable
## STEAM_APP_ID is set). Every other build skips this silently, so the
## game never depends on Steam.
##
## Achievement API names to create in Steamworks (Stats & Achievements):
##   MILESTONE_01 .. MILESTONE_12  the lifetime milestones, in MILESTONES order
##   REACH_POND, REACH_OCEAN       arriving in world 2 and 3
##   THE_END                       seeing the thank-you fireworks

var _steam: Object = null
var _unlocked := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Engine.has_singleton("Steam"):
		return
	var steam := Engine.get_singleton("Steam")
	var result = steam.call("steamInitEx")
	var status := int(result.get("status", 1)) if result is Dictionary else 1
	if status != 0:
		push_warning("Steam not running or no App ID; achievements off: %s" % str(result))
		return
	_steam = steam
	GameState.milestone_reached.connect(func(_t): sync())
	GameState.ending_requested.connect(func(): _unlock("THE_END"))
	# Catch progress from saves made before Steam was there, and world moves.
	var timer := Timer.new()
	timer.wait_time = 5.0
	timer.autostart = true
	timer.timeout.connect(sync)
	add_child(timer)
	sync.call_deferred()


func _process(_delta: float) -> void:
	if _steam:
		_steam.call("run_callbacks")


## Unlocks everything the current save has earned. Cheap: each name is sent
## to Steam once per run.
func sync() -> void:
	if not _steam:
		return
	for i in GameState.milestones_done:
		_unlock("MILESTONE_%02d" % (int(i) + 1))
	if GameState.world_index >= 1:
		_unlock("REACH_POND")
	if GameState.world_index >= 2:
		_unlock("REACH_OCEAN")
	if GameState.finished:
		_unlock("THE_END")


func _unlock(api_name: String) -> void:
	if not _steam or _unlocked.has(api_name):
		return
	_unlocked[api_name] = true
	_steam.call("setAchievement", api_name)
	_steam.call("storeStats")
