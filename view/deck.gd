extends Node3D
## Lo que se usa en la cubierta: las escotillas, con una sorpresa cada una, y la grúa rota.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Merged = preload("res://support/merged.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const Hud = preload("res://view/hud.gd")
const HATCH := Vector3(1.8, 0.6, 1.8)
const DARK := Color(0.12, 0.13, 0.16)
const YELLOW := Color(0.92, 0.7, 0.2)
const RUST := Color(0.55, 0.33, 0.2)

var state: GameState
var player: Player
var effects: Effects
var hud: Hud
var lids: Array[Node3D] = []
var arm: Node3D


func _init(game_state: GameState, the_player: Player, the_effects: Effects, the_hud: Hud) -> void:
	state = game_state
	player = the_player
	effects = the_effects
	hud = the_hud


## Hasta aquí no se sabe la etapa: la partida se carga después de crear las vistas.
func _ready() -> void:
	set_process(state.stage >= 2)
	if state.stage < 2:
		return
	for i in GameState.HATCHES.size():
		_build_hatch(i)
	_build_crane()
	_process(100.0) # lo ya abierto aparece abierto


func _process(delta: float) -> void:
	for i in lids.size():
		lids[i].rotation.x = move_toward(lids[i].rotation.x, -1.9 if state.hatches.has(i) else 0.0, delta * 2.0)
	arm.rotation.x = move_toward(arm.rotation.x, 0.5 if state.crane else -1.2, delta * 0.4)
	if state.crane:
		arm.rotation.y = sin(state.time * 0.1) * 0.8


func _build_hatch(i: int) -> void:
	var body := Interactable.new(self, HATCH, state.hatch_spot(i) + Vector3(0, HATCH.y / 2, 0))
	body.collision_layer = 4 # se puede apuntar, pero no estorba a la excavadora
	body.works_pushing = true # también desde la cabina
	body.prompt = func() -> String: return "" if state.hatches.has(i) else tr("[E]: abrir la escotilla")
	body.interact = _open.bind(i)
	Build.box(body, Vector3(1.8, 0.4, 1.8), Vector3(0, -0.1, 0), YELLOW.darkened(0.15))
	Build.box(body, Vector3(1.4, 0.02, 1.4), Vector3(0, 0.11, 0), DARK)
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.12, -0.8)
	body.add_child(lid)
	Build.box(lid, Vector3(1.6, 0.1, 1.6), Vector3(0, 0.05, 0.8), YELLOW)
	for turn in [0.0, PI / 2]: # volante
		Build.box(lid, Vector3(0.8, 0.07, 0.1), Vector3(0, 0.16, 0.8), RUST).rotation.y = turn
	lids.append(lid)


func _open(i: int) -> void:
	var gift := state.open_hatch(i)
	if gift:
		effects.play("groan")
		effects.play("coin")
		hud.say("%s\n%s" % [tr(GameState.GIFTS[gift].name), tr(GameState.GIFTS[gift].gives)], 10.0)


func _build_crane() -> void:
	var tall := GameState.CRANE_TALL
	var body := Interactable.new(self, Vector3(1.0, tall, 1.0), GameState.CRANE + Vector3(0, tall / 2, 0))
	body.works_pushing = true
	body.prompt = _crane_prompt
	body.interact = _repair
	var base := Merged.new()
	base.tube(0.95, 0.75, 1.2, Vector3(0, 0.6 - tall / 2, 0), DARK, Vector3.ZERO, 16)
	base.tube(0.42, 0.34, tall, Vector3.ZERO, YELLOW, Vector3.ZERO, 16)
	for i in 9: # escalera
		base.box(Vector3(0.5, 0.05, 0.06), Vector3(0, 1.4 - tall / 2 + i * 0.5, 0.45), DARK)
	base.show(body)
	arm = Node3D.new()
	arm.position.y = tall / 2
	arm.rotation_order = EULER_ORDER_YXZ
	body.add_child(arm)
	var boom := Merged.new()
	boom.box(Vector3(1.0, 0.9, 1.1), Vector3.ZERO, YELLOW) # cabina
	boom.box(Vector3(0.86, 0.42, 0.06), Vector3(0, 0.14, -0.55), Color(0.16, 0.34, 0.5))
	for x: float in [-0.5, 0.5]:
		boom.box(Vector3(0.06, 0.42, 0.7), Vector3(x, 0.14, -0.1), Color(0.16, 0.34, 0.5))
		boom.rod(Vector3(x * 0.5, -0.35, -0.4), Vector3(x * 0.5, -0.1, -5.4), 0.06, YELLOW) # la pluma, de celosía
		for i in 8:
			var z := -0.5 - i * 0.6
			boom.rod(Vector3(x * 0.5, -0.33 + i * 0.03, z), Vector3(0, 0.3 - i * 0.03, z - 0.3), 0.03, YELLOW)
			boom.rod(Vector3(0, 0.3 - i * 0.03, z - 0.3), Vector3(x * 0.5, -0.3 + i * 0.03, z - 0.6), 0.03, YELLOW)
	boom.rod(Vector3(0, 0.35, -0.5), Vector3(0, 0.05, -5.4), 0.06, YELLOW)
	boom.box(Vector3(0.8, 0.7, 0.9), Vector3(0, -0.05, 0.95), DARK) # contrapeso
	boom.rod(Vector3(0, 0.0, -5.4), Vector3(0, -0.9, -5.4), 0.03, DARK)
	boom.ring(0.1, 0.22, Vector3(0, -1.05, -5.4), RUST, Vector3(0, 0, PI / 2))
	boom.show(arm)


func _crane_prompt() -> String:
	if state.crane:
		return tr("La grúa protege la cubierta de las tormentas")
	if not state.crane_free():
		return tr("Grúa rota: desentierra su base para repararla")
	if state.parts < GameState.CRANE_PARTS:
		return tr("Grúa rota: necesita %d piezas y tienes %d. Salen de desmontar objetos en el reciclaje") % [GameState.CRANE_PARTS, state.parts]
	return tr("[E]: reparar la grúa con %d piezas") % GameState.CRANE_PARTS


func _repair() -> void:
	if state.repair_crane():
		effects.play("clang")
		effects.play("groan")
		hud.say(tr("¡La grúa funciona!\nSostiene un toldo: las tormentas devuelven la mitad de arena."), 10.0)
