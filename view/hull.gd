extends Node3D
## Lo que se usa en el casco, en la etapa 3: compuertas, escaleras de las bodegas, el motor del barco y las bombas que echan la arena por la chimenea.

const GameState = preload("res://model/game_state.gd")
const SandField = preload("res://model/sand_field.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const Hud = preload("res://view/hud.gd")
const DOOR := Vector3(2.0, 10.5, 4.0) # tan gruesa como el costado
const ENGINE := Vector3(0.5, 2.6, 3.0)
const SOCKET := Vector3(1.2, 1.4, 1.3)
const FUNNEL := Vector3(1.7, 1.9, -1.4) # chimenea, sobre el puente
const Placed = preload("res://view/placed.gd")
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
var sockets: Array[Interactable] = []
var jet := CPUParticles3D.new() # la arena que sale por la chimenea
var roar: AudioStreamPlayer
var left := [0.0, 0.0, 0.0, 0.0] # kg de cada bodega; contarlos es caro
var count_wait := 0.0


func _init(game_state: GameState, the_player: Player, the_effects: Effects, the_hud: Hud) -> void:
	state = game_state
	player = the_player
	effects = the_effects
	hud = the_hud
	hum = effects.loop(0.5, 0.02)
	roar = effects.loop(0.7, 0.15)


## Hasta aquí no se sabe la etapa: la partida se carga después de crear las vistas.
func _ready() -> void:
	set_process(state.stage >= 3)
	if state.stage < 3:
		return
	for i in SandField.GATES.size():
		_build_door(i)
		_build_ladder(i)
		_build_socket(i)
	_build_engine()
	_build_funnel()
	_process(100.0) # lo ya abierto aparece abierto


func _process(delta: float) -> void:
	for i in doors.size():
		var open := i in state.gates
		doors[i].shape.disabled = open
		var door: Node3D = doors[i].get_child(1)
		door.position.z = move_toward(door.position.z, -4.2 if open else 0.0, delta * 1.5)
	hum.volume_linear = move_toward(hum.volume_linear, clampf(0.5 - player.position.distance_to(GameState.ENGINE) * 0.015, 0.05, 0.4) if state.engine else 0.0, delta)
	smoke.emitting = state.engine
	var flow := 0.0
	count_wait -= delta
	for i in sockets.size():
		if state.hold_pumping(i):
			flow += GameState.SHIP_MOTORS[state.hold_motors[i]].rate
		var parts: Dictionary = sockets[i].get_meta("parts")
		for kind: String in GameState.SHIP_MOTORS:
			parts[kind].visible = state.hold_motors[i] == kind
		if state.hold_pumping(i):
			parts[state.hold_motors[i]].position.x = randf_range(-0.015, 0.015)
		parts.lever.rotation.x = move_toward(parts.lever.rotation.x, 0.9 if state.hold_levers[i] else -0.9, delta * 5.0)
	if count_wait <= 0.0:
		count_wait = 1.0
		for i in 4:
			left[i] = state.hold_kg(i)
	jet.emitting = flow > 0.0
	jet.initial_velocity_max = 15.0 + minf(flow, 12000.0) / 12000.0 * 6.0 # con más presión, más alto
	roar.volume_linear = move_toward(roar.volume_linear, clampf(flow / 12000.0 + 0.15, 0.0, 0.5) * clampf(1.2 - player.position.distance_to(FUNNEL) * 0.02, 0.1, 1.0) if flow > 0.0 else 0.0, delta)
	for i in pistons.size():
		pistons[i].position.y = 0.5 + (sin(state.time * 12.0 + i * 1.6) * 0.15 if state.engine else 0.0)


func _build_door(i: int) -> void:
	var gate := SandField.GATES[i]
	var center := gate.get_center()
	var body := Interactable.new(self, DOOR, Vector3(center.x, SandField.HOLD_FLOOR + DOOR.y / 2, center.y))
	body.works_pushing = true # también desde la excavadora
	body.prompt = func() -> String: return tr("[E]: abrir la compuerta de la bodega %d. ¡Apártate!") % (i + 1) if state.gate_free(i) else tr("Compuerta atascada: quita la arena de delante, unos 3 m más abajo")
	body.interact = func() -> void:
		if state.open_gate(i):
			effects.play("groan")
			effects.play("collapse")
			hud.say(tr("La compuerta %d está abierta: la arena de la bodega cae hacia aquí.\nY si la bodega está más vacía que esto, entrará la de fuera.") % (i + 1), 8.0)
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
	body.prompt = func() -> String: return tr("[E]: subir a la cubierta")
	body.interact = func() -> void:
		player.position = Vector3(6.0, SandField.DECK_Y + 0.1, z)
		player.velocity = Vector3.ZERO
	for side in [-0.5, 0.5]:
		Build.box(body, Vector3(0.1, LADDER.y, 0.1), Vector3(0, 0, side), YELLOW)
	for y in 18:
		Build.box(body, Vector3(0.08, 0.08, 1.0), Vector3(0, -5.2 + y * 0.6, 0), YELLOW)


## La toma de la bomba de una bodega: aquí se pone el motor y está la palanca.
func _build_socket(i: int) -> void:
	var z := SandField.HOLDS[i].get_center().y + 2.2
	var body := Interactable.new(self, SOCKET, Vector3(6.1, SandField.DECK_Y + SOCKET.y / 2, z))
	body.collision_layer = 4 # no corta el pasillo
	body.works_pushing = true
	body.prompt = _socket_prompt.bind(i)
	body.interact = _use_socket.bind(i)
	Build.box(body, Vector3(1.1, 0.3, 1.2), Vector3(0, -0.55, 0), DARK)
	Build.box(body, Vector3(0.3, 0.3, 1.0), Vector3(-0.9, -0.5, 0), STEEL) # el conducto, hacia la bodega
	var parts := {}
	for kind: String in GameState.SHIP_MOTORS:
		parts[kind] = Placed.model(kind, 0.9)
		parts[kind].position.y = 0.05
		body.add_child(parts[kind])
	parts.lever = Node3D.new()
	parts.lever.position = Vector3(0, -0.3, 0.55)
	parts.lever.rotation.x = -0.9
	body.add_child(parts.lever)
	Build.box(parts.lever, Vector3(0.07, 0.8, 0.07), Vector3(0, 0.4, 0), STEEL)
	Build.ball(parts.lever, 0.1, Vector3(0, 0.8, 0), Color(0.85, 0.2, 0.15))
	body.set_meta("parts", parts)
	sockets.append(body)


func _socket_prompt(i: int) -> String:
	var has_ := state.hold_motors[i] as String
	var motor := state.motor_for(i)
	if motor:
		return (tr("[E]: cambiar por el motor turbo en la bodega %d") if has_ and motor == "ship_turbo" else tr("[E]: cambiar por el motor en la bodega %d") if has_ else tr("[E]: instalar el motor turbo en la bodega %d") if motor == "ship_turbo" else tr("[E]: instalar el motor en la bodega %d")) % (i + 1)
	if not has_:
		return tr("Bomba de la bodega %d: le falta el motor. Se vende en Bombas") % (i + 1)
	if left[i] < 2000.0 and not state.hold_levers[i]:
		return tr("Bodega %d vacía") % (i + 1)
	if state.hold_levers[i]:
		return tr("%s    Quedan %s    [E]: subir la palanca") % [tr("Bombeando") if state.battery > 0.0 else tr("Sin batería"), Hud.weight(left[i])]
	return tr("[E]: bajar la palanca. Quedan %s en la bodega %d") % [Hud.weight(left[i]), i + 1]


func _use_socket(i: int) -> void:
	if state.install_motor(i):
		effects.play("clang")
		return
	state.pull_lever(i)
	if state.hold_motors[i]:
		effects.play("knock")
		if state.hold_levers[i]:
			effects.play("groan")
			hud.say(tr("¡La arena de la bodega %d sale por la chimenea!") % (i + 1), 5.0)


func _build_funnel() -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 0.5
	tube.bottom_radius = 0.6
	tube.height = 1.9
	Build.mesh(self, tube, FUNNEL, Color(1.0, 0.45, 0.12))
	var stripe := CylinderMesh.new()
	stripe.top_radius = 0.56
	stripe.bottom_radius = 0.58
	stripe.height = 0.4
	Build.mesh(self, stripe, FUNNEL, Color(0.97, 0.93, 0.84))
	var band := CylinderMesh.new()
	band.top_radius = 0.54
	band.bottom_radius = 0.56
	band.height = 0.35
	Build.mesh(self, band, FUNNEL + Vector3(0, 0.6, 0), DARK)
	jet.position = FUNNEL + Vector3(0, 1.0, 0)
	jet.amount = 500
	jet.lifetime = 3.2
	jet.direction = Vector3(-0.1, 1.0, 0.45) # cae detrás del kiosko, donde la compran
	jet.spread = 5.0
	jet.initial_velocity_min = 14.0
	jet.initial_velocity_max = 16.0
	jet.scale_amount_min = 0.6
	jet.scale_amount_max = 1.6
	var grain := BoxMesh.new()
	grain.size = Vector3.ONE * 0.16
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color(1.0, 0.79, 0.4)
	grain.material = sand
	jet.mesh = grain
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(jet)


func _build_engine() -> void:
	var body := Interactable.new(self, ENGINE, GameState.ENGINE + Vector3(0.25, ENGINE.y / 2, 0))
	body.works_pushing = true
	body.prompt = _engine_prompt
	body.interact = func() -> void:
		if state.repair_engine():
			effects.play("clang")
			effects.play("groan")
			hud.say(tr("¡El motor del barco arranca!\nDa %d W de día y de noche, también si te quedas quieto.") % GameState.ENGINE_WATTS, 10.0)
	build_engine(body)
	pistons.assign(body.get_child(1).get_meta("pistons"))
	smoke.position = FUNNEL + Vector3(0, 1.0, 0)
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
		return tr("El motor del barco da %d W") % GameState.ENGINE_WATTS
	if not state.engine_free():
		return tr("Motor del barco: quita la arena de delante para llegar a él")
	if state.parts < GameState.ENGINE_PARTS:
		return tr("Motor averiado: necesita %d piezas y tienes %d. En las bodegas hay contenedores con motores para desmontar") % [GameState.ENGINE_PARTS, state.parts]
	return tr("[E]: reparar el motor con %d piezas") % GameState.ENGINE_PARTS
