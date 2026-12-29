extends Node3D
## Campamento: postes con cables, palanca y puestos. No se mueve con el barco.

signal tugged(result: Dictionary)

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const Ship = preload("res://view/ship.gd")
const Hud = preload("res://view/hud.gd")
const TENSE_SECONDS := 2.5
const POST_Z := 20.0

var state: GameState
var player: Player
var effects: Effects
var ship: Ship
var hud: Hud
var drums: Array[Node3D] = []
var cables: Array[MeshInstance3D] = []
var lever := Node3D.new()
var signs := {} # id de mejora -> Label3D


func _init(game_state: GameState, the_player: Player, the_effects: Effects, the_ship: Ship, the_hud: Hud) -> void:
	state = game_state
	player = the_player
	effects = the_effects
	ship = the_ship
	hud = the_hud
	_build_winches_and_lever()
	_build_counters()


func _process(delta: float) -> void:
	if player.tension >= 0.0:
		if Input.is_physical_key_pressed(KEY_E):
			player.tension = minf(1.0, player.tension + delta / TENSE_SECONDS)
			player.shake = maxf(player.shake, player.tension * 0.03)
			if player.tension > state.safe_tension() + 0.02:
				_release()
		else:
			_release()
	lever.rotation.x = lerpf(-0.5, 0.7, maxf(0.0, player.tension))
	_update_cables()
	_update_signs()


# --- Cables y palanca ---

func _take_cable(side: int) -> void:
	if player.held_cable == side:
		player.held_cable = -1
	elif not player.hands_busy() and not state.attached[side]:
		player.held_cable = side


func _winch_prompt(side: int) -> String:
	if player.held_cable == side:
		return "E: dejar el cable"
	if state.attached[side]:
		return "Cable enganchado"
	return "Tienes las manos ocupadas" if player.hands_busy() else "E: tomar el cable %s" % GameState.SIDE_NAMES[side]


func _start_tension() -> void:
	if not player.hands_busy() and state.force() > 0.0:
		player.tension = 0.0


func _lever_prompt() -> String:
	if player.hands_busy():
		return "Tienes las manos ocupadas"
	return "Mantén E: tensar los cables" if state.force() > 0.0 else "Primero engancha un cable a la proa"


func _release() -> void:
	var result := state.tug(player.tension)
	player.tension = -1.0
	tugged.emit(result)


func _update_cables() -> void:
	for side in 2:
		var level: int = state.levels[GameState.WINCHES[side]]
		drums[side].visible = level > 0
		drums[side].scale = Vector3.ONE * (0.8 + 0.06 * level)
		cables[side].visible = state.attached[side] or player.held_cable == side
		if cables[side].visible:
			var a := Vector3(-7.0 if side == 0 else 7.0, 1.0, POST_Z)
			var b := ship.hooks[side].global_position if state.attached[side] else player.camera.global_transform * Vector3(0.3, -0.35, -0.7)
			var along := b - a
			var up := along.normalized()
			var x := up.cross(Vector3.FORWARD).normalized()
			cables[side].global_transform = Transform3D(Basis(x, along, x.cross(up)), (a + b) / 2)


# --- Puestos ---

func _sell() -> void:
	var item := state.held_item
	if item:
		hud.say("Vendido: %s  +$ %s" % [GameState.ITEMS[item].name, Hud.money(state.value(item))], 3.0)
		state.sell(item)
		state.held_item = ""
		effects.play("coin")


func _sell_prompt() -> String:
	return "E: vender por $ %s" % Hud.money(state.value(state.held_item)) if state.held_item else "Trae algo para vender"


func _keep() -> void:
	var item := state.held_item
	if item and state.keep(item):
		hud.say("%s desmontado: +%d piezas" % [GameState.ITEMS[item].name, GameState.ITEMS[item].parts], 3.0)
		state.held_item = ""
		effects.play("clang")


func _keep_prompt() -> String:
	if not state.held_item:
		return "Trae chatarra o motores"
	var parts: int = GameState.ITEMS[state.held_item].parts
	return "E: desmontar por %d piezas" % parts if parts else "De esto no salen piezas: véndelo"


func _buy(id: String) -> void:
	if state.buy(id):
		effects.play("coin")


func _buy_prompt(id: String) -> String:
	if state.levels[id] >= GameState.UPGRADES[id].max:
		return "Ya está al máximo"
	return "E: comprar" if state.can_buy(id) else "Te falta dinero o piezas"


func _update_signs() -> void:
	for id: String in signs:
		var u: Dictionary = GameState.UPGRADES[id]
		var price := "AL MÁXIMO" if state.levels[id] >= u.max else "$ %s%s" % [Hud.money(state.cost(id)), "  y  1 pieza" if u.parts else ""]
		signs[id].text = "%s  nv. %d\n%s\n%s" % [u.name, state.levels[id], u.desc, price]
		signs[id].modulate = Color.WHITE if state.can_buy(id) else Color(0.6, 0.62, 0.68)


# --- Construcción ---

func _build_winches_and_lever() -> void:
	var wood := Color(0.55, 0.38, 0.22)
	for side in 2:
		var x := -7.0 if side == 0 else 7.0
		var post := Interactable.new(self, Vector3(1.6, 1.8, 1.6), Vector3(x, 0.9, POST_Z))
		post.prompt = _winch_prompt.bind(side)
		post.interact = _take_cable.bind(side)
		Build.box(post, Vector3(0.45, 1.8, 0.45), Vector3.ZERO, wood)
		var drum := Node3D.new()
		post.add_child(drum)
		var roll := CylinderMesh.new()
		roll.top_radius = 0.5
		roll.bottom_radius = 0.5
		roll.height = 1.3
		Build.mesh(drum, roll, Vector3(0, 0, -0.3), Color(0.85, 0.65, 0.15)).rotation.z = PI / 2
		Build.box(drum, Vector3(1.7, 0.3, 1.4), Vector3(0, -0.75, -0.1), Color(0.3, 0.32, 0.38))
		drums.append(drum)
		var rope := CylinderMesh.new()
		rope.top_radius = 0.05
		rope.bottom_radius = 0.05
		rope.height = 1.0
		cables.append(Build.mesh(self, rope, Vector3.ZERO, Color(0.75, 0.6, 0.35)))

	var stand := Interactable.new(self, Vector3(1.2, 1.8, 1.2), Vector3(0, 0.9, POST_Z))
	stand.prompt = _lever_prompt
	stand.interact = _start_tension
	Build.box(stand, Vector3(0.9, 0.8, 0.9), Vector3(0, -0.5, 0), Color(0.3, 0.32, 0.38))
	lever.position.y = -0.2
	stand.add_child(lever)
	Build.box(lever, Vector3(0.1, 1.1, 0.1), Vector3(0, 0.5, 0), Color(0.8, 0.8, 0.82))
	Build.ball(lever, 0.16, Vector3(0, 1.1, 0), Color(0.85, 0.2, 0.15))


func _build_counters() -> void:
	_counter("VENDER\nllévalo aquí", Vector3(-12, 0, 26), Color(0.3, 0.65, 0.4), _sell_prompt, _sell)
	_counter("DESMONTAR\nchatarra y motores\ndan piezas", Vector3(-7.5, 0, 27.5), Color(0.35, 0.45, 0.65), _keep_prompt, _keep)
	var x := 9.3
	for id: String in GameState.UPGRADES:
		signs[id] = _counter("", Vector3(x, 0, 28), Color(0.9, 0.6, 0.2), _buy_prompt.bind(id), _buy.bind(id))
		x -= 3.6


func _counter(text: String, pos: Vector3, color: Color, prompt: Callable, interact: Callable) -> Label3D:
	var body := Interactable.new(self, Vector3(3.2, 2.8, 0.9), pos + Vector3(0, 1.4, 0))
	body.prompt = prompt
	body.interact = interact
	body.rotation.y = PI
	Build.box(body, Vector3(3.0, 1.0, 0.9), Vector3(0, -0.9, 0), color)
	Build.box(body, Vector3(3.2, 1.6, 0.12), Vector3(0, 0.6, -0.3), Color(0.15, 0.18, 0.25))
	var label := Label3D.new()
	label.text = text
	label.font_size = 44
	label.pixel_size = 0.005
	label.position = Vector3(0, 0.6, -0.2)
	body.add_child(label)
	return label
