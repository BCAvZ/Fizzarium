class_name Stage3D
extends Node3D
## The 3D stage around the 2D game. The game itself (Fi, the fish, plants,
## fruit, tricks) still runs in World's 2D plane: we render that plane into
## a texture and stand it inside a real glass tank on a 3D beach, seen by a
## tilted camera. Taps are turned back into plane coordinates with a ray.
##
## Why this split: every rule and feel number stays as tuned in 2D, while
## the look gets real depth, light, shadows and a camera that moves.
##
## Units: 1 metre = 100 px of the 2D world. +x right, +y up, +z toward the
## viewer. The play plane is z = 0, the middle of the tank.

const PX := 0.01
## How deep the tank is, front glass to back glass.
const TANK_DEPTH := 3.2
## Extra 2D area rendered around the screen, so fruit flying above the
## tank isn't cut off at the edge of the play-plane texture.
const MARGIN := Vector2(320, 260)
const SKY := {
	"palm": preload("res://assets/sprites/bg_palm.png"),
	"bush": preload("res://assets/sprites/bg_bush.png"),
	"bush_alt": preload("res://assets/sprites/bg_bush_alt.png"),
	"rock": preload("res://assets/sprites/bg_rock.png"),
	"sun": preload("res://assets/sprites/bg_sun.png"),
	"moon": preload("res://assets/sprites/bg_moon.png"),
	"clouds": [preload("res://assets/sprites/bg_cloud1.png"), preload("res://assets/sprites/bg_cloud2.png"),
			preload("res://assets/sprites/bg_cloud3.png"), preload("res://assets/sprites/bg_cloud4.png")],
}
const SEA_SHADER := preload("res://shaders/sea.gdshader")

var world: Node2D
var camera: Camera3D
var _view: SubViewport
var _plane: MeshInstance3D
var _sun_light: DirectionalLight3D
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _sun: Sprite3D
var _moon: Sprite3D
var _clouds: Array[Sprite3D] = []
var _rain: CPUParticles3D
var _cam_x := 0.0
var _time := 0.0
## The 2D point at the 3D origin (the tank's centre when built).
var _origin := Vector2.ZERO


## Takes over drawing `w`: hides it from the screen and shows it on the
## play plane instead.
func setup(w: Node2D) -> void:
	world = w
	world.in_3d = true
	world.screen_to_world = screen_to_world
	world.world_to_screen = world_to_screen
	# Layer 2 = "only the 3D stage's texture draws this". The screen leaves
	# layer 2 out; the play-plane viewport shares the same 2D world and
	# draws everything.
	world.visibility_layer = 2
	get_viewport().set_canvas_cull_mask_bit(1, false)
	_build()
	get_viewport().size_changed.connect(_rebuild)


func _rebuild() -> void:
	for c in get_children():
		c.queue_free()
	_clouds.clear()
	_build.call_deferred()


func _build() -> void:
	_origin = world.bowl_center
	_build_play_plane()
	_build_environment()
	_build_tank()
	_build_beach()
	_build_camera()


# --- Coordinates -------------------------------------------------------------

func to_3d(p: Vector2, z := 0.0) -> Vector3:
	return Vector3((p.x - _origin.x) * PX, -(p.y - _origin.y) * PX, z)


func to_2d(v: Vector3) -> Vector2:
	return Vector2(v.x / PX + _origin.x, -v.y / PX + _origin.y)


## A screen point -> where its ray hits the play plane, in 2D world coords.
func screen_to_world(at: Vector2) -> Vector2:
	if not camera:
		return at
	var from := camera.project_ray_origin(at)
	var dir := camera.project_ray_normal(at)
	if absf(dir.z) < 0.0001:
		return world.bowl_center
	# A tap on the sand in front of the play plane means "that spot on the
	# floor": that's where people tap to plant or walk.
	var sand := to_3d(Vector2(0, world.floor_y())).y
	if dir.y < -0.0001:
		var ts := (sand - from.y) / dir.y
		var hit := from + dir * ts
		if ts > 0.0 and hit.z > 0.0 and hit.z < TANK_DEPTH * 0.5 + 0.3:
			return to_2d(Vector3(hit.x, sand, 0))
	var t := -from.z / dir.z
	return to_2d(from + dir * t)


func world_to_screen(p: Vector2) -> Vector2:
	return camera.unproject_position(to_3d(p)) if camera else p


# --- Building ------------------------------------------------------------------

func _build_play_plane() -> void:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	_view = SubViewport.new()
	_view.size = Vector2i(vs + MARGIN * 2.0)
	_view.world_2d = get_viewport().world_2d
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.canvas_cull_mask = 0xFFFFF
	_view.disable_3d = true
	add_child(_view)
	_view.canvas_transform = Transform2D(0.0, MARGIN)  # only once it's in the tree
	var quad := QuadMesh.new()
	quad.size = Vector2(_view.size) * PX
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA
	m.albedo_texture = _view.get_texture()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 0
	_plane = MeshInstance3D.new()
	_plane.mesh = quad
	_plane.material_override = m
	_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The texture's centre is the screen's centre in 2D coordinates.
	_plane.position = to_3d(vs * 0.5)
	add_child(_plane)


func _build_environment() -> void:
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_curve = 0.12
	_sky_mat.ground_bottom_color = Color("c9b27c")
	_sky_mat.ground_horizon_color = Color("e9d8a8")
	_sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.62, 0.68, 0.8)
	_env.ambient_light_energy = 0.55
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.fog_enabled = true
	_env.fog_density = 0.0015
	_env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun_light = DirectionalLight3D.new()
	_sun_light.rotation_degrees = Vector3(-48, -28, 0)
	_sun_light.shadow_enabled = true
	_sun_light.directional_shadow_max_distance = 60.0
	add_child(_sun_light)


func _mat(col: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _box(size: Vector3, at: Vector3, m: Material, shadow := true) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = m
	mi.position = at
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _pane(size: Vector2, at: Vector3, rot_y: float, m: Material) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position = at
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## The glass tank: sand bed, tinted water volume, glass panes, a dark frame.
func _build_tank() -> void:
	var hw: float = world.data.bowl_radius * PX
	var hd := TANK_DEPTH * 0.5
	var top := to_3d(Vector2(0, world._tank_top())).y
	var bottom := to_3d(Vector2(0, world._tank_bottom())).y
	var sand := to_3d(Vector2(0, world.floor_y())).y
	var surface := to_3d(Vector2(0, world.water_surface_y())).y
	# Sand: a solid bed the whole depth of the tank. Its top meets the play
	# plane exactly where Fi stands.
	_box(Vector3(hw * 2.0, sand - bottom, TANK_DEPTH), Vector3(0, (sand + bottom) * 0.5, 0), _mat(world.data.floor_color.darkened(0.12)))
	# Water: a light tint on the front and the surface (the play plane
	# carries the real water colour and light shafts), a deeper back wall.
	var wc: Color = world.data.water_color
	var back := _mat(Color(wc.darkened(0.15), 1.0), 0.3)
	back.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	back.render_priority = -1
	_pane(Vector2(hw * 2.0, top - sand), Vector3(0, (top + sand) * 0.5, -hd + 0.01), 0.0, back)
	var front := _mat(Color(wc, 0.15), 0.1)
	front.render_priority = 1
	_pane(Vector2(hw * 2.0, surface - sand), Vector3(0, (surface + sand) * 0.5, hd - 0.01), 0.0, front)
	for side in [-1.0, 1.0]:
		var sm := _mat(Color(wc, 0.5), 0.1)
		sm.render_priority = 1
		_pane(Vector2(TANK_DEPTH, surface - sand), Vector3(side * (hw - 0.01), (surface + sand) * 0.5, 0), PI * 0.5, sm)
	var top_m := _mat(Color(wc.lightened(0.35), 0.3), 0.05)
	top_m.render_priority = 1
	var surf := _pane(Vector2(hw * 2.0, TANK_DEPTH), Vector3(0, surface, 0), 0.0, top_m)
	surf.rotation.x = -PI * 0.5
	# Glass: faint, glossy panes.
	var glass := _mat(Color(0.85, 0.97, 1.0, 0.07), 0.02)
	glass.metallic_specular = 1.0
	glass.render_priority = 2
	_pane(Vector2(hw * 2.0, top - bottom), Vector3(0, (top + bottom) * 0.5, hd), 0.0, glass)
	for side in [-1.0, 1.0]:
		_pane(Vector2(TANK_DEPTH, top - bottom), Vector3(side * hw, (top + bottom) * 0.5, 0), PI * 0.5, glass)
	# Frame: corner posts, a top rim and a solid base.
	var frame := _mat(Color(0.16, 0.36, 0.42), 0.5)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(0.1, top - bottom, 0.1), Vector3(sx * hw, (top + bottom) * 0.5, sz * hd), frame, false)
		_box(Vector3(0.08, 0.06, TANK_DEPTH), Vector3(sx * hw, top, 0), frame, false)
	for sz in [-1.0, 1.0]:
		_box(Vector3(hw * 2.0, 0.06, 0.08), Vector3(0, top, sz * hd), frame, false)
	_box(Vector3(hw * 2.0 + 0.3, 0.24, TANK_DEPTH + 0.3), Vector3(0, bottom - 0.12, 0), frame)
	# A highlight streak on the front glass.
	var shine := _mat(Color(1, 1, 1, 0.22), 0.0)
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.render_priority = 3
	for k in 2:
		var s := _pane(Vector2(0.12 - k * 0.05, 1.6 - k * 0.7), Vector3(-hw + 0.8 + k * 0.3, top - 1.0 - k * 0.3, hd + 0.01), 0.0, shine)
		s.rotation.z = 0.45


## Sand, sea, palms, bushes, rocks, clouds, sun and moon around the tank.
func _build_beach() -> void:
	var ground_y := to_3d(Vector2(0, world._tank_bottom())).y - 0.24
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 220)
	ground.mesh = pm
	ground.material_override = _mat(world.data.ground_color.darkened(0.18))
	ground.position = Vector3(0, ground_y, 80)
	add_child(ground)
	# The sea starts behind the beach and runs to the horizon.
	var sea := MeshInstance3D.new()
	var sp := PlaneMesh.new()
	sp.size = Vector2(800, 400)
	sp.subdivide_width = 80
	sp.subdivide_depth = 40
	sea.mesh = sp
	var sm := ShaderMaterial.new()
	sm.shader = SEA_SHADER
	sea.material_override = sm
	sea.position = Vector3(0, ground_y + 0.05, -30 - 200)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	# Palms and bushes at different depths: real parallax as the camera moves.
	var hw: float = world.data.bowl_radius * PX
	var spots := [
		["palm", Vector3(-hw - 2.2, 0, -1.5), 0.016], ["palm", Vector3(hw + 2.0, 0, -2.5), 0.015],
		["palm", Vector3(-hw - 7.0, 0, -9.0), 0.018], ["palm", Vector3(hw + 9.0, 0, -12.0), 0.02],
		["palm", Vector3(-3.0, 0, -16.0), 0.017], ["palm", Vector3(6.0, 0, -22.0), 0.019],
		["bush", Vector3(-hw - 1.2, 0, 1.6), 0.012], ["bush_alt", Vector3(hw + 1.0, 0, 2.2), 0.012],
		["bush", Vector3(hw + 4.0, 0, -5.0), 0.013], ["bush_alt", Vector3(-hw - 4.5, 0, -4.0), 0.012],
		["rock", Vector3(-hw - 0.6, 0, 3.2), 0.008], ["rock", Vector3(hw + 2.6, 0, 0.5), 0.007],
	]
	for s in spots:
		var tex: Texture2D = SKY[s[0]]
		var spr := _sprite(tex, s[2], true)
		var at: Vector3 = s[1]
		spr.position = Vector3(at.x, ground_y, at.z)
		spr.offset = Vector2(0, tex.get_height() * 0.5 - 4.0)
		if s[0] == "palm" and at.x > 0.0:
			spr.flip_h = true
	var clouds: Array = SKY["clouds"]
	for i in 7:
		var c := _sprite(clouds[i % clouds.size()], 0.09 + (i % 3) * 0.03, false)
		c.position = Vector3(-120 + i * 40.0, 28.0 + (i * 13) % 22, -160.0 - (i % 3) * 30.0)
		c.modulate = Color(1, 1, 1, 0.9)
		c.shaded = false
		_clouds.append(c)
	_sun = _sprite(SKY["sun"], 0.12, false)
	_sun.shaded = false
	_sun.modulate = Color(1, 0.93, 0.6)
	_moon = _sprite(SKY["moon"], 0.1, false)
	_moon.shaded = false
	# Rain: thin streaks falling round the tank.
	_rain = CPUParticles3D.new()
	_rain.amount = 700
	_rain.lifetime = 1.2
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(16, 0.5, 9)
	_rain.position = Vector3(0, 9, 0)
	_rain.direction = Vector3(-0.05, -1, 0)
	_rain.spread = 2.0
	_rain.gravity = Vector3(0, -12, 0)
	_rain.initial_velocity_min = 12.0
	_rain.initial_velocity_max = 15.0
	var drop := QuadMesh.new()
	drop.size = Vector2(0.015, 0.35)
	var dm := _mat(Color(0.8, 0.9, 1.0, 0.45), 1.0)
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	dm.render_priority = 4
	drop.material = dm
	_rain.mesh = drop
	_rain.emitting = false
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain)


func _sprite(tex: Texture2D, px: float, fixed_y: bool) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = px
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if fixed_y else BaseMaterial3D.BILLBOARD_ENABLED
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Unshaded keeps the painted colours; the stage tints them for night.
	s.shaded = false
	add_child(s)
	return s


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 38.0
	camera.near = 0.1
	camera.far = 600.0
	add_child(camera)
	camera.make_current()
	_place_camera(0.0)


## Frames the tank so it nearly fills the width, from a little above, so
## the sand and the water surface show their depth.
func _place_camera(x: float) -> void:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var aspect := vs.x / vs.y
	var hw: float = world.data.bowl_radius * PX + 0.3
	var half_h := deg_to_rad(camera.fov * 0.5)
	var dist := hw / 0.9 / (tan(half_h) * aspect)
	var top := to_3d(Vector2(0, world._tank_top())).y
	var bottom := to_3d(Vector2(0, world._tank_bottom())).y
	var mid := (top + bottom) * 0.5
	dist = maxf(dist, (top - bottom) * 0.5 / 0.78 / tan(half_h))
	# Nearly straight on: a steep tilt squashes swipes and makes the flat
	# play plane read as a sheet inside the box.
	camera.position = Vector3(x, mid + dist * 0.1, TANK_DEPTH * 0.5 + dist)
	camera.look_at(Vector3(x * 0.8, mid - 0.05, 0))


# --- Every frame ----------------------------------------------------------------

func _process(delta: float) -> void:
	if not camera or not is_instance_valid(world):
		return
	_time += delta
	# The camera drifts after Fi: a slow follow that keeps the tank framed
	# but makes the world feel bigger than the screen.
	# It holds still while you aim or Fi kicks: a moving camera would shift
	# the swipe under your finger.
	var busy: bool = world._dragged != null or world._kick_plant != null or world.avatar._kicking or world.props.arranging
	if not busy:
		var fi_x: float = to_3d(world.avatar.position).x
		var want := clampf(fi_x * 0.12, -0.8, 0.8)
		_cam_x = lerpf(_cam_x, want, 1.0 - exp(-1.0 * delta))
	_place_camera(_cam_x)
	_update_light()
	for i in _clouds.size():
		var c := _clouds[i]
		c.position.x = fposmod(-120.0 + i * 40.0 + _time * (0.6 + i * 0.15) + 140.0, 280.0) - 140.0
	_rain.emitting = world._rain > 0.08


func _update_light() -> void:
	var dark: float = world._dark
	var p := GameState.day_progress()
	var dusk := clampf((p - 0.75) / 0.2, 0.0, 1.0) if GameState.is_day() else 0.0
	var sky: Color = world.data.sky_color
	var top := sky.darkened(0.12).lerp(Color(0.45, 0.45, 0.75), dusk * 0.5)
	var low := sky.lightened(0.35).lerp(Color(1.0, 0.72, 0.52), dusk * 0.8)
	var night_top := Color(0.05, 0.07, 0.18)
	var night_low := Color(0.16, 0.2, 0.38)
	_sky_mat.sky_top_color = top.lerp(night_top, dark)
	_sky_mat.sky_horizon_color = low.lerp(night_low, dark)
	_sky_mat.ground_horizon_color = Color("e9d8a8").lerp(night_low, dark)
	_sky_mat.ground_bottom_color = Color("c9b27c").lerp(night_top, dark)
	_env.fog_light_color = _sky_mat.sky_horizon_color
	_env.ambient_light_energy = lerpf(0.55, 0.3, dark)
	_sun_light.light_color = Color(1, 0.96, 0.88).lerp(Color(1, 0.7, 0.45), dusk).lerp(Color(0.55, 0.65, 1.0), dark)
	_sun_light.light_energy = lerpf(0.6, 0.15, dark)
	# The sun arcs across the far sky over the day; the moon sits up at night.
	_sun.visible = GameState.is_day()
	_moon.visible = not GameState.is_day()
	_sun.position = Vector3(lerpf(-90.0, 90.0, p), 12.0 + sin(p * PI) * 45.0, -220.0)
	_moon.position = Vector3(70.0, 50.0, -220.0)
