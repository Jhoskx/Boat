extends Node3D
## El cielo: día y noche, nubes, lluvia y tormentas de arena, con su luz y su sonido.

const GameState = preload("res://model/game_state.gd")
const SandField = preload("res://model/sand_field.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const CLOUDS := 18
const HAZE := 0.0009 # calima de un día normal: lo lejano se funde con el cielo
const SEA_HEARD := 110.0 # m

var state: GameState
var player: Player
var env: Environment
var sun: DirectionalLight3D
var disc := MeshInstance3D.new() # el sol, y de noche la luna
var disc_material := StandardMaterial3D.new()
var rain := _particles(500, Vector3(0.02, 0.6, 0.02), Color(0.65, 0.78, 0.9))
var dust := _particles(350, Vector3(0.25, 0.05, 0.05), Color(0.85, 0.66, 0.4))
var clouds: Array[Node3D] = []
var cloud_material := StandardMaterial3D.new()
var wind_sound: AudioStreamPlayer
var rain_sound: AudioStreamPlayer
var sea_sound: AudioStreamPlayer
var cricket_sound: AudioStreamPlayer
## Cuánto se nota cada cosa ahora mismo, de 0 a 1: así no cambian de golpe.
var rain_now := 0.0
var storm_now := 0.0
var warning_now := 0.0
var repaint := 0.0 # repintar el cielo es caro: unas 10 veces por segundo


func _init(game_state: GameState, the_player: Player, effects: Effects) -> void:
	state = game_state
	player = the_player
	rain.direction = Vector3.DOWN
	rain.initial_velocity_min = 16.0
	rain.initial_velocity_max = 20.0
	rain.lifetime = 0.6
	dust.direction = Vector3.RIGHT
	dust.spread = 8.0
	dust.initial_velocity_min = 14.0
	dust.initial_velocity_max = 22.0
	dust.lifetime = 1.0
	add_child(rain)
	add_child(dust)
	wind_sound = effects.loop(3.0, 0.03)
	rain_sound = effects.loop(2.0, 0.6)
	sea_sound = effects.loop(2.5, 0.25)
	cricket_sound = effects.crickets()
	_build_clouds()
	_build_disc()


func _ready() -> void:
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY # el disco de Godot sale más oscuro que el cielo con una luz tan suave
	_paint_sky() # la pantalla principal está en pausa


func _process(delta: float) -> void:
	var blend := 1.0 - exp(-delta * 1.2)
	rain_now = lerpf(rain_now, 1.0 if state.raining() else 0.0, blend)
	storm_now = lerpf(storm_now, 1.0 if state.weather.kind == "storm" else 0.0, blend)
	warning_now = lerpf(warning_now, 1.0 if state.weather.kind == "warning" else 0.0, blend)
	repaint -= delta
	if repaint <= 0.0:
		repaint = 0.1
		_paint_sky()
	wind_sound.volume_linear = storm_now + warning_now * 0.45 + rain_now * 0.1 + 0.04 + 0.1 * state.wind()
	var calm := (1.0 - storm_now) * (1.0 - rain_now)
	var near_sea := clampf(1.0 - (player.position.z - SandField.SHORE) / SEA_HEARD, 0.0, 1.0)
	sea_sound.volume_linear = near_sea * (0.16 + 0.12 * sin(state.time * 0.9)) # las olas van y vienen
	cricket_sound.volume_linear = move_toward(cricket_sound.volume_linear, 0.07 * calm if state.sunlight() <= 0.0 and not state.sailed else 0.0, delta * 0.05)
	rain_sound.volume_linear = rain_now * 0.8
	rain.emitting = state.raining()
	dust.emitting = state.weather.kind == "storm"
	rain.position = player.position + Vector3(0, 9, 0)
	dust.position = player.position + Vector3(-10, 2.5, 0)


func _paint_sky() -> void:
	var height := state.sun_height()
	var day := smoothstep(-0.12, 0.25, height)
	var cover: float = state.weather.clouds
	var dusk := exp(-pow(height / 0.2, 2.0)) * (1.0 - cover)
	var gray := Color(0.55, 0.59, 0.64) * lerpf(0.16, lerpf(1.0, 0.7, rain_now), day)
	var top := Color(0.03, 0.05, 0.14).lerp(Color(0.05, 0.4, 0.88), day).lerp(gray, cover * 0.9)
	var horizon := Color(0.1, 0.13, 0.26).lerp(Color(0.6, 0.83, 0.98), day)
	horizon = horizon.lerp(Color(0.95, 0.5, 0.28), dusk * 0.75).lerp(gray * 1.1, cover * 0.9)
	var sky: ProceduralSkyMaterial = env.sky.sky_material
	sky.sky_top_color = top
	sky.sky_horizon_color = horizon
	sky.ground_horizon_color = horizon
	sky.ground_bottom_color = horizon # el mar acaba antes que el horizonte: sin esto queda una raya oscura

	# De noche, la misma luz hace de luna, por el lado contrario.
	var angle := (state.day_time() - 0.25) * TAU
	var side := cos(angle) if height >= 0.0 else -cos(angle)
	sun.look_at_from_position(Vector3(side, maxf(absf(height), 0.2), 0.45), Vector3.ZERO)
	disc.position = player.position + Vector3(side, absf(height), 0.45).normalized() * 520.0
	disc.scale = Vector3.ONE * (1.0 if height >= 0.0 else 0.55)
	disc_material.albedo_color = (Color(1, 0.95, 0.8).lerp(Color(1, 0.6, 0.3), dusk) if height >= 0.0 else Color(0.75, 0.8, 0.95)) * (1.0 - 0.85 * cover) * (1.0 - storm_now)
	var strength := minf(1.0, absf(height) * 6.0) * (1.0 - 0.65 * cover) * (1.0 - 0.5 * storm_now)
	sun.light_energy = strength * (0.78 if height >= 0.0 else 0.12)
	sun.light_color = Color(1, 0.95, 0.85).lerp(Color(1, 0.6, 0.35), dusk) if height >= 0.0 else Color(0.6, 0.7, 1.0)
	env.ambient_light_color = Color(0.4, 0.5, 0.95).lerp(Color(0.76, 0.82, 1.0), day) # azulada: así son las sombras
	env.ambient_light_energy = lerpf(0.22, 0.62, day)

	env.fog_density = HAZE + storm_now * 0.09 + (rain_now + warning_now) * 0.012
	var thick := clampf(storm_now + rain_now + warning_now, 0.0, 1.0)
	env.fog_sky_affect = 0.7 * thick # la calima no tapa el cielo
	var sandy := clampf(storm_now + warning_now, 0.0, 1.0)
	env.fog_light_color = horizon.lerp(gray, thick).lerp(Color(0.73, 0.53, 0.31) * lerpf(0.2, 1.0, day), sandy)

	cloud_material.albedo_color = Color(0.12, 0.13, 0.2).lerp(Color(1, 1, 1).lerp(Color(0.62, 0.65, 0.7) * lerpf(1.0, 0.55, rain_now), cover), day).lerp(Color(1, 0.7, 0.55), dusk * 0.5)
	for i in clouds.size():
		var amount := clampf(cover * CLOUDS - i, 0.0, 1.0)
		clouds[i].visible = amount > 0.02
		clouds[i].scale = Vector3.ONE * maxf(amount, 0.02)
		var start: Vector3 = clouds[i].get_meta("start")
		clouds[i].position = Vector3(wrapf(start.x + state.time * 1.5, -260, 260), start.y, start.z)


func _build_disc() -> void:
	var glow := Gradient.new()
	glow.offsets = PackedFloat32Array([0.0, 0.26, 0.3, 1.0])
	glow.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(0.35, 0.35, 0.35), Color.BLACK])
	var texture := GradientTexture2D.new()
	texture.gradient = glow
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 256
	texture.height = 256
	disc_material.albedo_texture = texture
	disc_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD # solo aclara el cielo, nunca lo mancha
	disc_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	disc_material.billboard_keep_scale = true
	disc_material.disable_fog = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 130.0
	quad.material = disc_material
	disc.mesh = quad
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)


func _build_clouds() -> void:
	cloud_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud_material.disable_fog = true
	var shade := Gradient.new() # blancas arriba y azuladas en la base
	shade.offsets = PackedFloat32Array([0.45, 1.0])
	shade.colors = PackedColorArray([Color.WHITE, Color(0.72, 0.82, 0.93)])
	var texture := GradientTexture2D.new()
	texture.gradient = shade
	texture.fill_to = Vector2(0, 1)
	texture.width = 4
	cloud_material.albedo_texture = texture
	cloud_material.cull_mode = BaseMaterial3D.CULL_DISABLED # son medias bolas: desde abajo se ve el hueco
	for i in CLOUDS:
		var cloud := Node3D.new()
		var z := randf_range(110, 260) * (-1.0 if i % 3 else 1.0)
		cloud.set_meta("start", Vector3(-260 + 520.0 * (i * 7 % CLOUDS) / CLOUDS, randf_range(55, 95), z))
		for k in 6:
			var puff := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = [7.0, 10.0, 13.0, 12.0, 9.0, 6.0][k] * randf_range(0.85, 1.15)
			ball.is_hemisphere = true
			ball.height = ball.radius * 0.8
			ball.material = cloud_material
			puff.mesh = ball
			puff.position = Vector3((k - 2.5) * 8.5, 0, randf_range(-4, 4))
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cloud.add_child(puff)
		clouds.append(cloud)
		add_child(cloud)


static func _particles(amount: int, size: Vector3, color: Color) -> CPUParticles3D:
	var node := CPUParticles3D.new()
	node.emitting = false
	node.amount = amount
	node.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	node.emission_box_extents = Vector3(9, 2, 9)
	node.gravity = Vector3.ZERO
	node.spread = 2.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = material
	node.mesh = box
	return node
