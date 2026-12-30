extends Node3D
## Lo que se usa en el casco, en la etapa 3: compuertas que vacían las bodegas, escaleras para salir de ellas y el motor del barco.

const GameState = preload("res://model/game_state.gd")
const SandField = preload("res://model/sand_field.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const Hud = preload("res://view/hud.gd")
const DOOR := Vector3(2.0, 10.5, 4.0) # tan gruesa como el costado
const ENGINE := Vector3(0.5, 2.6, 3.0)
const LADDER := Vector3(0.3, 11.0, 1.2)
const YELLOW := Color(0.92, 0.7, 0.2)
const STEEL := Color(0.55, 0.58, 0.62)
const DARK := Color(0.12, 0.13, 0.16)

var state: GameState
var player: Player
var effects: Effects
var hud: Hud
var doors: Array[Interactable] = []
var pistons: Array[MeshInstance3D] = []
var smoke := CPUParticles3D.new()
var hum: AudioStreamPlayer


func _init(game_state: GameState, the_player: Player, the_effects: Effects, the_hud: Hud) -> void:
	state = game_state
	player = the_player
	effects = the_effects
	hud = the_hud
	hum = effects.loop(0.5, 0.02)


## Hasta aquí no se sabe la etapa: la partida se carga después de crear las vistas.
func _ready() -> void:
	set_process(state.stage >= 3)
	if state.stage < 3:
		return
	for i in SandField.GATES.size():
		_build_door(i)
		_build_ladder(i)
	_build_engine()
	_process(100.0) # lo ya abierto aparece abierto


func _process(delta: float) -> void:
	for i in doors.size():
		var open := i in state.gates
		doors[i].shape.disabled = open
		var door: Node3D = doors[i].get_child(1)
		door.position.z = move_toward(door.position.z, -4.2 if open else 0.0, delta * 1.5)
	hum.volume_linear = move_toward(hum.volume_linear, clampf(0.5 - player.position.distance_to(GameState.ENGINE) * 0.015, 0.05, 0.4) if state.engine else 0.0, delta)
	smoke.emitting = state.engine
	for i in pistons.size():
		pistons[i].position.y = 0.5 + (sin(state.time * 12.0 + i * 1.6) * 0.15 if state.engine else 0.0)


func _build_door(i: int) -> void:
	var gate := SandField.GATES[i]
	var center := gate.get_center()
	var body := Interactable.new(self, DOOR, Vector3(center.x, SandField.HOLD_FLOOR + DOOR.y / 2, center.y))
	body.works_pushing = true # también desde la excavadora
	body.prompt = func() -> String: return "E: abrir la compuerta de la bodega %d. ¡Apártate!" % (i + 1) if state.gate_free(i) else "Compuerta atascada: quita la arena de delante, unos 3 m más abajo"
	body.interact = func() -> void:
		if state.open_gate(i):
			effects.play("groan")
			effects.play("collapse")
			hud.say("La compuerta %d está abierta: la bodega se vacía sola.\nCuanto más hondo caves aquí delante, más arena saldrá." % (i + 1), 8.0)
	var door := Node3D.new() # se desliza por fuera del casco
	body.add_child(door)
	Build.box(door, Vector3(0.3, DOOR.y, DOOR.z), Vector3(-1.1, 0, 0), YELLOW.darkened(0.1))
	for y in [-3.5, 0.0, 3.5]:
		Build.box(door, Vector3(0.2, 0.4, DOOR.z), Vector3(-1.3, y, 0), DARK)
	for turn in [0.0, PI / 2]: # volante
		Build.box(door, Vector3(0.12, 1.4, 0.14), Vector3(-1.45, 3.6, 0), Color(0.75, 0.2, 0.18)).rotation.x = turn
	doors.append(body)


## Sirve también para sacar la excavadora si se cae dentro.
func _build_ladder(i: int) -> void:
	var z := SandField.HOLDS[i].get_center().y
	var body := Interactable.new(self, LADDER, Vector3(4.8, SandField.HOLD_FLOOR + LADDER.y / 2, z))
	body.collision_layer = 4
	body.works_pushing = true
	body.prompt = func() -> String: return "E: subir a la cubierta"
	body.interact = func() -> void:
		player.position = Vector3(6.0, SandField.DECK_Y + 0.1, z)
		player.velocity = Vector3.ZERO
	for side in [-0.5, 0.5]:
		Build.box(body, Vector3(0.1, LADDER.y, 0.1), Vector3(0, 0, side), YELLOW)
	for y in 18:
		Build.box(body, Vector3(0.08, 0.08, 1.0), Vector3(0, -5.2 + y * 0.6, 0), YELLOW, false)


func _build_engine() -> void:
	var body := Interactable.new(self, ENGINE, GameState.ENGINE + Vector3(0.25, ENGINE.y / 2, 0))
	body.works_pushing = true
	body.prompt = _engine_prompt
	body.interact = func() -> void:
		if state.repair_engine():
			effects.play("clang")
			effects.play("groan")
			hud.say("¡El motor del barco arranca!\nDa %d W de día y de noche, también si te quedas quieto." % GameState.ENGINE_WATTS, 10.0)
	build_engine(body)
	pistons.assign(body.get_child(1).get_meta("pistons"))
	smoke.position = Vector3(1.8, 1.4, -1.6) # sale por la chimenea del puente
	smoke.amount = 40
	smoke.lifetime = 3.0
	smoke.direction = Vector3.UP
	smoke.spread = 12.0
	smoke.gravity = Vector3(0.4, 0.6, 0)
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 2.0
	var puff := SphereMesh.new()
	puff.radius = 0.22
	puff.height = 0.4
	var gray := StandardMaterial3D.new()
	gray.albedo_color = Color(0.35, 0.35, 0.37)
	puff.material = gray
	smoke.mesh = puff
	add_child(smoke)


static func build_engine(parent: Node3D) -> void:
	var made := Node3D.new()
	parent.add_child(made)
	Build.box(made, Vector3(0.5, 2.6, 3.0), Vector3.ZERO, DARK)
	Build.box(made, Vector3(0.6, 1.2, 2.6), Vector3(0.1, -0.5, 0), Color(0.3, 0.5, 0.42))
	var moving := []
	for z in [-0.9, -0.3, 0.3, 0.9]:
		moving.append(Build.box(made, Vector3(0.45, 0.7, 0.4), Vector3(0.2, 0.5, z), STEEL))
	made.set_meta("pistons", moving)


func _engine_prompt() -> String:
	if state.engine:
		return "El motor del barco da %d W" % GameState.ENGINE_WATTS
	if not state.engine_free():
		return "Motor del barco: quita la arena de delante para llegar a él"
	if state.parts < GameState.ENGINE_PARTS:
		return "Motor averiado: necesita %d piezas y tienes %d. En las bodegas hay contenedores con motores para desmontar" % [GameState.ENGINE_PARTS, state.parts]
	return "E: reparar el motor con %d piezas" % GameState.ENGINE_PARTS
