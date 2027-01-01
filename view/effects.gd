extends Node3D
## Sonidos generados por código y polvo.

const JOIN := 0.15 # s que se solapan al repetir un ruido continuo

var sounds := {}
var dust := CPUParticles3D.new()
var cloud := CPUParticles3D.new() # el polvo fino que queda flotando


func _init() -> void:
	# Ruido filtrado: sin filtrar suena a lata. smooth, como en loop(): cuanto menor, más grave.
	sounds.dig = _takes(4, 0.34, func(t: float) -> float: return sin(minf(t / 0.04, 1.0) * PI / 2) * (exp(-t * 11) * 1.3 + smoothstep(0.1, 0.16, t) * exp(-t * 14) * 1.2), 0.14) # entra y arrastra
	sounds.pour = _takes(3, 0.4, func(t: float) -> float: return sin(t / 0.4 * PI) * exp(-t * 5) * 0.45, 0.45) # arena que cae en la carretilla
	sounds.step = _takes(4, 0.16, func(t: float) -> float: return sin(t / 0.16 * PI) * exp(-t * 12) * 0.55, 0.3)
	sounds.metal_step = _sound(0.2, func(t: float) -> float: return (sin(t * 900) + sin(t * 2470) * 0.4 + sin(t * 4130) * 0.15) * exp(-t * 30) * 0.2)
	sounds.splash = _takes(3, 0.35, func(t: float) -> float: return sin(t / 0.35 * PI) * exp(-t * 6) * 0.4, 0.6)
	sounds.sale = _sound(0.7, func(t: float) -> float: # monedas que caen una tras otra
		var sound := 0.0
		for i in 5:
			var since := t - i * 0.07
			if since > 0.0:
				var w: float = since * TAU * [880, 1109, 1319, 1760, 2217][i]
				sound += (sin(w) + sin(w * 2.76) * 0.3) * exp(-since * 11) * 0.16
		return sound)
	sounds.clang = _sound(0.5, func(t: float) -> float: return (sin(t * 3300) + sin(t * 5170) * 0.6) * exp(-t * 11) * 0.3)
	sounds.groan = _sound(1.8, func(t: float) -> float: 
		var w := t * 400 + 9 * sin(t * 5) + 2.5 * sin(t * 23) # chapa que se dobla: el tono sube y baja
		return (sin(w) + sin(w * 2.76) * 0.5 + sin(w * 5.4) * 0.25 + sin(w * 0.5) * 0.6) * sin(t / 1.8 * PI) * (0.75 + 0.25 * sin(t * 61)) * 0.25)
	sounds.knock = _sound(0.18, func(t: float) -> float: return (sin(t * 1150) + sin(t * 1890) * 0.4) * exp(-t * 38) * 0.4) # madera
	sounds.thump = _sound(0.45, func(t: float) -> float: return (sin(t * 430 + 3.0 * exp(-t * 30)) + sin(t * 1130) * 0.35 * exp(-t * 14) + sin(t * 2710) * 0.15 * exp(-t * 20)) * minf(t * 400, 1.0) * exp(-t * 10) * 0.5) # puñetazo en chapa hueca
	sounds.motor = _sound(0.3, func(t: float) -> float: return (sin(t * 560) + sin(t * 1120) * 0.3) * sin(t / 0.3 * PI) * 0.14) # zumbido grave
	sounds.beep = _sound(0.09, func(t: float) -> float: return sin(t * 4400) * sin(t / 0.09 * PI) * 0.13)
	sounds.coin = _sound(0.3, func(t: float) -> float: return sin(t * (5500 if t < 0.08 else 8300)) * exp(-t * 9) * 0.25)
	sounds.creak = _sound(0.8, _rough(0.08, func(t: float) -> float: return sin(t / 0.8 * PI) * (0.6 + 0.4 * sin(t * 45)) * 1.0))
	sounds.collapse = _sound(1.4, _rough(0.06, func(t: float) -> float: return 3.0 * sin(minf(t * 6, 1.0) * PI / 2) * exp(-t * 2.5)))
	var rumble := _rough(0.04, func(t: float) -> float: return 3.8 * minf(t * 80, 1.0) * exp(-t * 2.2))
	sounds.boom = _sound(2.6, func(t: float) -> float: # golpe grave que cae de tono, y el retumbo
		return rumble.call(t) + sin(70.0 * (1.0 - exp(-t * 5)) + t * 190) * exp(-t * 4) * 0.6 + randf_range(-1, 1) * exp(-t * 45) * 0.3)
	sounds.horn = _sound(3.0, func(t: float) -> float: return (sin(t * 580) + sin(t * 730) * 0.8 + sin(t * 1160) * 0.3) * minf(t * 6, 1.0) * minf((3.0 - t) * 3, 1.0) * 0.28)
	dust.emitting = false
	dust.one_shot = true
	dust.amount = 60
	dust.lifetime = 0.6
	dust.explosiveness = 1.0
	dust.direction = Vector3.UP
	dust.spread = 50.0
	dust.initial_velocity_min = 2.0
	dust.initial_velocity_max = 5.0
	var grain := BoxMesh.new()
	grain.size = Vector3.ONE * 0.025
	var grain_mat := StandardMaterial3D.new()
	grain_mat.vertex_color_use_as_albedo = true
	grain.material = grain_mat
	dust.mesh = grain
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
	_build_cloud()


func burst(pos: Vector3, color: Color) -> void:
	dust.global_position = pos
	dust.color = color
	dust.restart()
	cloud.global_position = pos
	cloud.color = Color(color, 0.3)
	cloud.restart()


func _build_cloud() -> void:
	cloud.emitting = false
	cloud.one_shot = true
	cloud.amount = 7
	cloud.lifetime = 1.1
	cloud.explosiveness = 0.95
	cloud.direction = Vector3.UP
	cloud.spread = 70.0
	cloud.gravity = Vector3(0.3, 0.1, 0)
	cloud.initial_velocity_min = 0.3
	cloud.initial_velocity_max = 1.0
	cloud.damping_min = 0.6
	cloud.damping_max = 0.9
	cloud.scale_amount_min = 0.5
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	cloud.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	cloud.color_ramp = fade
	var soft := Gradient.new()
	soft.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var round_ := GradientTexture2D.new()
	round_.gradient = soft
	round_.fill = GradientTexture2D.FILL_RADIAL
	round_.fill_from = Vector2(0.5, 0.5)
	round_.fill_to = Vector2(1.0, 0.5)
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = round_
	paint.vertex_color_use_as_albedo = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP # de noche, el polvo no brilla
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.9
	quad.material = paint
	cloud.mesh = quad
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cloud)


## loud: volumen, de 0 a 1.
func play(sound: String, loud := 1.0) -> void:
	sounds[sound].volume_linear = loud
	sounds[sound].pitch_scale = randf_range(0.9, 1.1)
	sounds[sound].play()


func _sound(seconds: float, wave: Callable) -> AudioStreamPlayer:
	var rate := 22050
	var data := PackedByteArray()
	data.resize(int(seconds * rate) * 2)
	for i in data.size() / 2:
		data.encode_s16(i * 2, int(clampf(wave.call(i / float(rate)), -1, 1) * 32000))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	var out := AudioStreamPlayer.new()
	out.stream = stream
	out.max_polyphony = 3 # que una palada no corte la anterior
	add_child(out)
	return out


## Varias tomas del mismo ruido, para que al repetirlo no suene igual.
func _takes(count: int, seconds: float, envelope: Callable, smooth: float) -> AudioStreamPlayer:
	var mix := AudioStreamRandomizer.new()
	var out: AudioStreamPlayer
	for i in count:
		if out:
			remove_child(out)
			out.free()
		out = _sound(seconds, _rough(smooth, envelope))
		mix.add_stream(-1, out.stream)
	mix.random_pitch = 1.15
	out.stream = mix
	return out


## Ruido grave con el volumen que diga envelope en cada instante.
static func _rough(smooth: float, envelope: Callable) -> Callable:
	var last := [0.0]
	return func(t: float) -> float:
		last[0] = lerpf(last[0], randf_range(-1, 1), smooth)
		return last[0] * envelope.call(t)


## Ruido continuo que empieza en silencio. smooth: 1 suena a lluvia; cerca de 0, a viento.
func loop(seconds: float, smooth: float) -> AudioStreamPlayer:
	var last := [0.0]
	var out := _sound(seconds + JOIN, func(_t: float) -> float:
		last[0] = lerpf(last[0], randf_range(-1, 1), smooth)
		return last[0] * 0.25 / sqrt(smooth))
	var data: PackedByteArray = out.stream.data # el final se funde con el principio: si no, cada vuelta da un chasquido
	var overlap := int(JOIN * out.stream.mix_rate)
	var size := data.size() - overlap * 2
	for i in overlap:
		var part := float(i) / overlap
		data.encode_s16(i * 2, int(data.decode_s16(i * 2) * sqrt(part) + data.decode_s16(size + i * 2) * sqrt(1.0 - part)))
	data.resize(size)
	out.stream.data = data
	return _repeat(out)


## Grillos: tres chirridos seguidos y una pausa.
func crickets() -> AudioStreamPlayer:
	return _repeat(_sound(1.6, func(t: float) -> float:
		return sin(t * TAU * 4200) * maxf(0.0, sin(t * TAU * 16)) * (1.0 if fposmod(t, 0.25) < 0.16 and t < 0.75 else 0.0) * 0.3))


func _repeat(out: AudioStreamPlayer) -> AudioStreamPlayer:
	out.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	out.stream.loop_end = out.stream.data.size() / 2
	out.volume_linear = 0.0
	out.autoplay = true
	return out
