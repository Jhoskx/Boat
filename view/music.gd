extends Node
## Música de fondo que se compone sola: acordes largos, notas sueltas y silencios. Cambia con la noche, las tormentas y el final.

const GameState = preload("res://model/game_state.gd")
const BUS := &"Música"
const RATE := 11025
const VOICES := 20
const CHORD_SECONDS := 7.0
const BEATS := 12 # por acorde
const PLAY_CHORDS := Vector2i(12, 20) # acordes seguidos antes de callar
const REST := Vector2(35.0, 75.0) # segundos de silencio, para que no canse
## Acordes en semitonos desde la3. Solo usan notas de la misma escala, así que cualquiera puede seguir a otro.
const DAY: Array[Array] = [[3, 7, 10, 14], [-2, 5, 10, 14], [0, 7, 10, 15], [-4, 3, 8, 15], [3, 10, 15, 19]]
const NIGHT: Array[Array] = [[0, 7, 10, 15], [-4, 3, 8, 12], [-7, 0, 5, 15], [-5, 2, 10, 14]]
const STORM: Array[Array] = [[-12, -5, 0], [-16, -4, 3]]

static var notes := {} # instrumento -> sonido; se conservan al cambiar de etapa

var state: GameState
var voices: Array[AudioStreamPlayer] = []
var task := -1
var chord: Array = []
var beat := 0
var wait := 1.5
var chords_left := randi_range(PLAY_CHORDS.x, PLAY_CHORDS.y)


func _init(game_state: GameState) -> void:
	state = game_state
	process_mode = PROCESS_MODE_ALWAYS # sigue en los menús
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
		var echo := AudioEffectReverb.new()
		echo.room_size = 0.85
		echo.wet = 0.35
		echo.damping = 0.6
		AudioServer.add_bus_effect(AudioServer.bus_count - 1, echo)
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = BUS
		voices.append(voice)
		add_child(voice)


func _ready() -> void:
	if not notes: # en segundo plano: tarda más que lo que dura un parpadeo
		task = WorkerThreadPool.add_task(_make_notes)


func _exit_tree() -> void:
	_join()


func _join() -> void:
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1


func _process(delta: float) -> void:
	if task >= 0:
		if not WorkerThreadPool.is_task_completed(task):
			return
		_join()
	wait -= delta
	if wait > 0.0:
		return
	wait = CHORD_SECONDS / BEATS
	if beat == 0 and not _next_chord():
		return
	var stormy: bool = state.weather.kind == "storm"
	var chance := 0.0 if stormy else 0.55 if state.sailed else 0.16 if state.sunlight() <= 0.0 else 0.28
	if beat % 2 == 0:
		chance *= 1.6 # las notas caen más en los tiempos fuertes
	if randf() < chance:
		_play("pluck", chord.pick_random() + 12 * randi_range(0, 1), randf_range(0.1, 0.22))
	beat = (beat + 1) % BEATS


## Devuelve false si toca callar. Navegando no calla.
func _next_chord() -> bool:
	chords_left -= 1
	if chords_left < 0 and not state.sailed:
		chords_left = randi_range(PLAY_CHORDS.x, PLAY_CHORDS.y)
		wait = randf_range(REST.x, REST.y)
		return false
	var mood := STORM if state.weather.kind == "storm" else NIGHT if state.sunlight() <= 0.0 and not state.sailed else DAY
	var next: Array = mood.pick_random()
	chord = next if next != chord else mood.pick_random()
	for note: int in chord:
		_play("pad", note, 0.13)
	_play("pad", chord[0] - 12, 0.17)
	return true


func _play(instrument: String, semitones: int, loud: float) -> void:
	for voice in voices:
		if not voice.playing:
			voice.stream = notes[instrument]
			voice.pitch_scale = pow(2.0, semitones / 12.0)
			voice.volume_linear = loud
			voice.play()
			return


## La nota la3 (220 Hz) de cada instrumento; las demás salen de cambiarle la velocidad.
static func _make_notes() -> void:
	var made := {}
	made.pad = _note(11.0, func(t: float) -> float:
		var sound := 0.0
		for voice: float in [0.9965, 1.0, 1.0041]: # tres voces un poco desafinadas: suena ancho
			var w := t * TAU * 220.0 * voice
			sound += sin(w) + sin(w * 2.0) * 0.28 + sin(w * 3.0) * 0.1
		return sound * 0.22 * smoothstep(0.0, 2.5, t) * smoothstep(11.0, 5.5, t))
	made.pluck = _note(3.0, func(t: float) -> float: # como una kalimba
		var w := t * TAU * 220.0
		return (sin(w) * exp(-t * 2.2) + sin(w * 3.01) * 0.25 * exp(-t * 7.0) + sin(w * 5.4) * 0.12 * exp(-t * 16.0)) * 0.7 * minf(t * 250.0, 1.0) * smoothstep(3.0, 2.5, t))
	notes = made


static func _note(seconds: float, wave: Callable) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(int(seconds * RATE) * 2)
	for i in data.size() / 2:
		data.encode_s16(i * 2, int(clampf(wave.call(i / float(RATE)), -1, 1) * 32000))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
