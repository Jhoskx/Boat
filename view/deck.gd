extends Node3D
## Lo que se usa en la cubierta: las escotillas, con una sorpresa cada una, y la grúa rota.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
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
	var body := Interactable.new(self, HATCH, GameState.HATCHES[i] + Vector3(0, HATCH.y / 2, 0))
	body.collision_layer = 4 # se puede apuntar, pero no estorba a la excavadora
	body.works_pushing = true # también desde la cabina
	body.prompt = func() -> String: return "" if state.hatches.has(i) else "E: abrir la escotilla"
	body.interact = _open.bind(i)
	Build.box(body, Vector3(1.8, 0.4, 1.8), Vector3(0, -0.1, 0), YELLOW.darkened(0.15))
	Build.box(body, Vector3(1.4, 0.02, 1.4), Vector3(0, 0.11, 0), DARK, false)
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
		hud.say("%s\n%s" % [GameState.GIFTS[gift].name, GameState.GIFTS[gift].gives], 10.0)


func _build_crane() -> void:
	var tall := GameState.CRANE_TALL
	var body := Interactable.new(self, Vector3(1.0, tall, 1.0), GameState.CRANE + Vector3(0, tall / 2, 0))
	body.works_pushing = true
	body.prompt = _crane_prompt
	body.interact = _repair
	Build.box(body, Vector3(0.6, tall, 0.6), Vector3.ZERO, YELLOW)
	Build.box(body, Vector3(1.5, 1.2, 1.5), Vector3(0, 0.6 - tall / 2, 0), RUST)
	arm = Node3D.new()
	arm.position.y = tall / 2
	arm.rotation_order = EULER_ORDER_YXZ
	body.add_child(arm)
	Build.box(arm, Vector3(0.8, 0.6, 0.8), Vector3.ZERO, RUST)
	Build.box(arm, Vector3(0.35, 0.35, 5.0), Vector3(0, 0, -2.5), YELLOW)
	Build.box(arm, Vector3(0.7, 0.5, 0.9), Vector3(0, 0, 0.7), DARK)


func _crane_prompt() -> String:
	if state.crane:
		return "La grúa protege la cubierta de las tormentas"
	if not state.crane_free():
		return "Grúa rota: desentierra su base para repararla"
	if state.parts < GameState.CRANE_PARTS:
		return "Grúa rota: necesita %d piezas y tienes %d. Salen de desmontar objetos en el reciclaje" % [GameState.CRANE_PARTS, state.parts]
	return "E: reparar la grúa con %d piezas" % GameState.CRANE_PARTS


func _repair() -> void:
	if state.repair_crane():
		effects.play("clang")
		effects.play("groan")
		hud.say("¡La grúa funciona!\nSostiene un toldo: las tormentas devuelven la mitad de arena.", 10.0)
