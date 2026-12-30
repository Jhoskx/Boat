extends Node3D
## Sonidos generados por código y polvo.

var sounds := {}
var dust := CPUParticles3D.new()


func _init() -> void:
	# Ruido filtrado: sin filtrar suena a lata. smooth, como en loop(): cuanto menor, más grave.
	sounds.dig = _sound(0.3, _rough(0.12, func(t: float) -> float: return sin(minf(t / 0.05, 1.0) * PI / 2) * exp(-t * 11) * 1.5))
	sounds.clang = _sound(0.5, func(t: float) -> float: return (sin(t * 3300) + sin(t * 5170) * 0.6) * exp(-t * 11) * 0.3)
	sounds.groan = _sound(1.8, func(t: float) -> float: return signf(sin(t * (330 + 50 * sin(t * 9)))) * sin(t / 1.8 * PI) * 0.22 + randf_range(-1, 1) * 0.06)
	sounds.knock = _sound(0.18, func(t: float) -> float: return (sin(t * 1150) + sin(t * 1890) * 0.4) * exp(-t * 38) * 0.4) # madera
	sounds.motor = _sound(0.3, func(t: float) -> float: return (sin(t * 560) + sin(t * 1120) * 0.3) * sin(t / 0.3 * PI) * 0.14) # zumbido grave
	sounds.beep = _sound(0.09, func(t: float) -> float: return sin(t * 4400) * sin(t / 0.09 * PI) * 0.13)
	sounds.coin = _sound(0.3, func(t: float) -> float: return sin(t * (5500 if t < 0.08 else 8300)) * exp(-t * 9) * 0.25)
	sounds.creak = _sound(0.8, _rough(0.08, func(t: float) -> float: return sin(t / 0.8 * PI) * (0.6 + 0.4 * sin(t * 45)) * 1.0))
	sounds.collapse = _sound(1.4, _rough(0.06, func(t: float) -> float: return 3.0 * sin(minf(t * 6, 1.0) * PI / 2) * exp(-t * 2.5)))
	sounds.boom = _sound(2.0, _rough(0.04, func(t: float) -> float: return 6.0 * minf(t * 80, 1.0) * exp(-t * 2.8)))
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


func burst(pos: Vector3, color: Color) -> void:
	dust.global_position = pos
	dust.color = color
	dust.restart()


func play(sound: String) -> void:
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
	add_child(out)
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
	var out := _sound(seconds, func(_t: float) -> float:
		last[0] = lerpf(last[0], randf_range(-1, 1), smooth)
		return last[0] * 0.25 / sqrt(smooth))
	out.stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	out.stream.loop_end = out.stream.data.size() / 2
	out.volume_linear = 0.0
	out.autoplay = true
	return out
