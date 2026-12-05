extends Node
## Sound effects and ambience. One place to play a sound by name, so game code
## says Sfx.play(&"gulp") and never deals with players or file paths.
##
## Sounds are a pool of AudioStreamPlayers: a sound that plays while another
## is still ringing grabs a free player instead of cutting it off.

const SOUNDS := {
	&"gulp": preload("res://assets/audio/gulp.wav"),
	&"trick": preload("res://assets/audio/trick_chime.wav"),
	&"bubble": preload("res://assets/audio/bubble.wav"),
	&"swish": preload("res://assets/audio/swish.wav"),
	&"harvest": preload("res://assets/audio/kenney_pluck_001.wav"),
	&"plant": preload("res://assets/audio/kenney_drop_002.wav"),
	&"coin": preload("res://assets/audio/kenney_glass_002.wav"),
	&"buy": preload("res://assets/audio/kenney_confirmation_001.wav"),
	&"click": preload("res://assets/audio/kenney_click_001.wav"),
	&"leap": preload("res://assets/audio/kenney_maximize_003.wav"),
	&"firework": preload("res://assets/audio/kenney_bong_001.wav"),
}
## Per-sound loudness (dB) so quiet and loud source files sit together.
const VOLUME := {
	&"coin": -12.0, &"bubble": -10.0, &"swish": -8.0, &"click": -6.0, &"harvest": -4.0,
	&"firework": -8.0, &"trick": -9.0,
}
const POOL_SIZE := 8

## Master switch for effects and ambience; step 13 puts these in settings.
var sfx_enabled := true
var ambience_enabled := true

var _pool: Array[AudioStreamPlayer] = []
var _water: AudioStreamPlayer
var _rain: AudioStreamPlayer


const SETTINGS_PATH := "user://settings.cfg"


## Settings live apart from the save game, so "Start over" keeps them.
func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)  # keep other sections (display) stored beside it
	cfg.set_value("audio", "sfx", sfx_enabled)
	cfg.set_value("audio", "ambience", ambience_enabled)
	cfg.save(SETTINGS_PATH)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		sfx_enabled = cfg.get_value("audio", "sfx", true)
		ambience_enabled = cfg.get_value("audio", "ambience", true)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_settings()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_water = _make_loop(preload("res://assets/audio/water_loop.wav"), -16.0)
	_rain = _make_loop(preload("res://assets/audio/rain_loop.wav"), -60.0)
	if OS.has_feature("web"):
		# Browsers keep playing a hidden tab's audio; listen for the page
		# being hidden (tab switch, phone locked, app minimised).
		_visibility_cb = JavaScriptBridge.create_callback(_on_visibility_changed)
		JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _visibility_cb)


## Keeps the JavaScript callback alive (it is freed if nothing holds it).
var _visibility_cb: JavaScriptObject


func _on_visibility_changed(_args: Array) -> void:
	set_background(JavaScriptBridge.eval("document.hidden", true))


## Silence everything while the game is in the background, and bring it
## back when the player returns. Muting the Master bus covers every sound.
func set_background(hidden: bool) -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), hidden)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			set_background(true)
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			set_background(false)


## Plays a sound once. pitch_jitter adds a little random pitch so repeated
## sounds (harvesting a row of plants) don't sound like a machine gun.
func play(sound: StringName, pitch_jitter := 0.06, volume_offset := 0.0, pitch := 1.0) -> void:
	if not sfx_enabled or not SOUNDS.has(sound):
		return
	var player := _free_player()
	player.stream = SOUNDS[sound]
	player.volume_db = VOLUME.get(sound, 0.0) + volume_offset
	player.pitch_scale = pitch + randf_range(-pitch_jitter, pitch_jitter)
	player.play()


## 0..1, from World's rain amount. Fades the rain loop in and the calm water
## loop down, so night sounds different without a hard switch.
func set_rain(amount: float) -> void:
	if not ambience_enabled:
		_water.volume_db = -80.0
		_rain.volume_db = -80.0
		return
	_rain.volume_db = lerpf(-50.0, -12.0, sqrt(clampf(amount, 0.0, 1.0)))
	# At night the water hum fades well back so only the soft rain is left.
	_water.volume_db = lerpf(-16.0, -34.0, amount)


func _free_player() -> AudioStreamPlayer:
	for p in _pool:
		if not p.playing:
			return p
	# All busy: reuse the one that started first (it is nearly finished).
	var oldest := _pool.pop_front() as AudioStreamPlayer
	_pool.append(oldest)
	return oldest


func _make_loop(stream: AudioStreamWAV, volume: float) -> AudioStreamPlayer:
	# Imported WAVs don't loop by default; loop the whole file. The files are
	# made with a crossfaded seam (tools/make_sounds.py) so there is no click.
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume
	add_child(p)
	p.play()
	return p
