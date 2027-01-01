extends Node3D
## La cinta: sale del kiosko, crece por tramos y termina en una tolva. La arena se descarga en la tolva o en cualquier punto de la cinta.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Excavator = preload("res://view/excavator.gd")
const Player = preload("res://view/player.gd")
const Hud = preload("res://view/hud.gd")
const SAND := Color(1.0, 0.79, 0.4)
const STEEL := Color(0.55, 0.58, 0.62)
const BLUE := Color(0.2, 0.45, 0.65)
const FUNNEL := Vector3(2.0, 1.7, 2.0)
const LUMP_GAP := 1.0 # m entre montones de arena
const LUMP_SPEED := 2.5

var state: GameState
var player: Player
var effects: Effects
var hud: Hud
var points: Array[Vector3] = [] # los que se están mostrando
var sections: Array[Interactable] = []
var legs: Array[MeshInstance3D] = []
var funnel: Interactable
var heap: MeshInstance3D
var hum: AudioStreamPlayer
var moved := 0.0
var far := INF # m desde el kiosko hasta lo más lejos que se ha echado arena; al cargar la partida, toda la cinta
var drop := Vector3.INF # dónde se echó la última, o INF si fue en la tolva


func _init(game_state: GameState, the_player: Player, the_effects: Effects, the_hud: Hud) -> void:
	state = game_state
	player = the_player
	effects = the_effects
	hud = the_hud
	hum = effects.loop(0.5, 0.08)


func _ready() -> void:
	_process(0.0) # la pantalla principal está en pausa


func _process(delta: float) -> void:
	var now := state.chain_points("belt")
	if now.size() != points.size():
		_rebuild(now.size() - 1)
	if now != points:
		points = now
		_lay_all()
	var running := state.belt_running()
	hum.volume_linear = move_toward(hum.volume_linear, 0.3 if running else 0.0, delta)
	if not funnel:
		return
	if running:
		moved = fmod(moved + delta * LUMP_SPEED, LUMP_GAP)
	if state.belt_kg <= 0.0:
		far = 0.0
		drop = Vector3.INF
	var loaded := state.carried_sand(player.driving, player.pushing) > 0.0
	var ahead := 0.0 # m de cinta entre el tramo y el kiosko
	for section in sections:
		section.works_pushing = loaded # sin arena, E suelta la carretilla o baja de la excavadora
		var end: float = ahead + section.get_meta("long")
		for lump: Node3D in section.get_meta("model").get_meta("lumps"):
			lump.visible = running and lump.get_meta("at") < section.get_meta("long") - LUMP_GAP and end - lump.get_meta("at") - moved < far
			lump.position.z = section.get_meta("long") / 2 - lump.get_meta("at") - moved
		ahead = end
	var fill := state.belt_kg / state.funnel_size()
	heap.visible = fill > 0.0
	heap.scale = Vector3(1.1, 0.15 + fill * 0.75, 0.6) if drop == Vector3.INF else Vector3(0.55, 0.15 + fill * 0.5, 0.9)
	heap.position = funnel.position + Vector3(0, 0.45, 0) if drop == Vector3.INF else drop + Vector3.UP * 0.4 * heap.scale.y # apoyado en la cinta


func _rebuild(count: int) -> void:
	if points and player.is_inside_tree(): # al cargar la partida no suena
		effects.play("knock")
	points = []
	for old in get_children():
		remove_child(old)
		old.queue_free()
	sections.clear()
	legs.clear()
	funnel = null
	if count == 0:
		return
	for i in count:
		var body := Interactable.new(self, Vector3(1.0, 0.5, 1.0), Vector3.ZERO)
		body.collision_layer = 4 # se puede apuntar, pero no cierra el paso
		body.prompt = _section_prompt
		body.interact = _use_section.bind(i)
		var made := section()
		body.add_child(made)
		body.set_meta("model", made)
		sections.append(body)
		legs.append(Build.box(self, Vector3(0.7, 1.0, 0.12), Vector3.ZERO, STEEL))
	funnel = Interactable.new(self, FUNNEL, Vector3.ZERO)
	funnel.collision_layer = 4
	funnel.works_pushing = true
	funnel.prompt = _funnel_prompt
	funnel.interact = func() -> void:
		if _unload():
			far = INF
			drop = Vector3.INF
	Excavator.build_hopper(funnel, Vector3(0, 0.45, 0), BLUE)
	for x in [-0.8, 0.8]:
		Build.box(funnel, Vector3(0.12, 0.95, 0.9), Vector3(x, -0.4, 0), STEEL)
	heap = Build.ball(self, 0.7, Vector3.ZERO, SAND)


func _lay_all() -> void:
	for i in sections.size():
		var from := points[i + 1]
		var to := points[i]
		lay(sections[i], from, to)
		sections[i].shape.shape.size.z = from.distance_to(to)
		sections[i].set_meta("long", from.distance_to(to))
		stretch(sections[i].get_meta("model"), from.distance_to(to))
		legs[i].position = from - Vector3(0, 0.55, 0)
	if funnel:
		var end := points[-1]
		funnel.position = Vector3(end.x, end.y - GameState.BUILDABLES.belt.tall + FUNNEL.y / 2, end.z)
		funnel.rotation.y = atan2(points[-2].x - end.x, points[-2].z - end.z)
		heap.rotation.y = funnel.rotation.y
		drop = Vector3.INF # los tramos han cambiado de sitio


## Pone un nodo entre dos puntos, mirando hacia to.
static func lay(node: Node3D, from: Vector3, to: Vector3) -> void:
	node.transform = Transform3D(Basis.looking_at(to - from), (from + to) / 2)


## Un tramo de 1 m; stretch() le da su largo. La arena avanza hacia −Z.
static func section() -> Node3D:
	var made := Node3D.new()
	var lumps := []
	Build.box(made, Vector3(0.8, 0.1, 1.0), Vector3.ZERO, Color(0.17, 0.18, 0.2))
	for x in [-0.45, 0.45]:
		Build.box(made, Vector3(0.1, 0.24, 1.0), Vector3(x, 0, 0), BLUE)
	for i in int(GameState.CHAINS.belt.length):
		var lump := Build.ball(made, 0.26, Vector3(0, 0.08, 0), SAND)
		lump.scale.y = 0.6
		lump.visible = false
		lump.set_meta("at", i * LUMP_GAP)
		lumps.append(lump)
	made.set_meta("lumps", lumps)
	return made


static func stretch(made: Node3D, long: float) -> void:
	for i in 3:
		made.get_child(i).scale.z = long


func _use_section(i: int) -> void:
	if state.carried_sand(player.driving, player.pushing) > 0.0:
		var from := points[i]
		var spot := Geometry3D.get_closest_point_to_segment(player.ray.get_collision_point(), from, points[i + 1])
		var away := from.distance_to(spot)
		for before in i:
			away += points[before].distance_to(points[before + 1])
		if _unload():
			far = maxf(far, away)
			drop = spot
	elif not player.hands_busy() and _can_take():
		state.take_belt()


## Con arena en marcha no se recoge: así, pulsar E dos veces al descargar no desmonta la cinta.
func _can_take() -> bool:
	return state.belt_kg <= 0.0 or state.belt_trouble() != ""


func _section_prompt() -> String:
	if state.carried_sand(player.driving, player.pushing) > 0.0:
		return _funnel_prompt()
	if player.hands_busy():
		return tr("Tienes las manos ocupadas")
	var trouble := state.belt_trouble()
	if not _can_take():
		return tr("Quedan %s por llevar") % Hud.weight(state.belt_kg)
	return (trouble + "    " if trouble else "") + tr("[E]: recoger el último tramo")


func _funnel_prompt() -> String:
	var kg := state.carried_sand(player.driving, player.pushing)
	var trouble := state.belt_trouble()
	if kg > 0.0 and state.funnel_size() - state.belt_kg < 1.0:
		return trouble if trouble else tr("La cinta está llena: espera a que la lleve")
	if kg > 0.0:
		return tr("[E]: echar la arena en la cinta") + ("    " + trouble if trouble else "")
	if trouble:
		return trouble
	return tr("Quedan %s por llevar") % Hud.weight(state.belt_kg) if state.belt_kg > 0.0 else tr("Descarga aquí la arena: la cinta la lleva a vender")


func _unload() -> bool:
	var before := state.belt_value
	var kg := state.feed_belt(player.driving, player.pushing)
	if kg > 0.0:
		effects.play("dig")
		hud.say(tr("%s en la cinta: te darán $ %s") % [Hud.weight(kg), Hud.money(state.belt_value - before)], 3.0)
	return kg > 0.0
