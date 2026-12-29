extends Node3D
## Campamento: los puestos de venta, desguace y mejoras.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const Hud = preload("res://view/hud.gd")
const Z := 20.0

var state: GameState
var player: Player
var effects: Effects
var hud: Hud
var props_sign: Label3D
var signs := {} # id de mejora -> Label3D


func _init(game_state: GameState, the_player: Player, the_effects: Effects, the_hud: Hud) -> void:
	state = game_state
	player = the_player
	effects = the_effects
	hud = the_hud
	_counter("VENDER\narena y objetos", 0.0, Color(0.3, 0.65, 0.4), _sell_prompt, _sell).works_pushing = true
	_counter("DESMONTAR\nchatarra y motores\ndan piezas", 4.0, Color(0.35, 0.45, 0.65), _dismantle_prompt, _dismantle)
	props_sign = _counter("PUNTAL\nsostiene un túnel\n$ %s" % Hud.money(GameState.PROP_PRICE), 7.6, Color(0.6, 0.42, 0.24), _prop_prompt, _buy_prop).get_meta("label")
	var x := -4.0
	for id: String in GameState.UPGRADES:
		signs[id] = _counter("", x, Color(0.9, 0.6, 0.2), _buy_prompt.bind(id), _buy.bind(id)).get_meta("label")
		x -= 3.6


func _process(_delta: float) -> void:
	props_sign.modulate = Color.WHITE if state.money >= GameState.PROP_PRICE else Color(0.6, 0.62, 0.68)
	for id: String in signs:
		var u: Dictionary = GameState.UPGRADES[id]
		var level: int = state.levels[id]
		var text := "%s  nv. %d\n%s %s" % [u.name, level, Hud.decimal(state.stat(id)), u.unit]
		if level >= u.max:
			text += "\nAL MÁXIMO"
		else:
			text += " → %s %s\n$ %s%s" % [Hud.decimal(state.effect(id, level + 1)), u.unit, Hud.money(state.cost(id)), "  y  1 pieza" if u.parts else ""]
		signs[id].text = text
		signs[id].modulate = Color.WHITE if state.can_buy(id) else Color(0.6, 0.62, 0.68)


func _sell() -> void:
	if state.held_item:
		var item: Dictionary = GameState.ITEMS[state.held_item]
		state.sell_item()
		hud.say("Vendido: %s  +$ %s" % [item.name, Hud.money(item.value)], 3.0)
		effects.play("coin")
	elif player.pushing and state.load_kg > 0.0:
		var kg := state.load_kg
		hud.say("Vendidos %s de arena  +$ %s" % [Hud.weight(kg), Hud.money(state.sell_sand())], 3.0)
		effects.play("coin")


func _sell_prompt() -> String:
	if state.held_item:
		return "E: vender por $ %s" % Hud.money(GameState.ITEMS[state.held_item].value)
	if player.pushing:
		return "E: vender la arena por $ %s" % Hud.money(state.load_kg * GameState.PRICE) if state.load_kg > 0.0 else "La carretilla está vacía"
	return "Trae la carretilla o un objeto"


func _dismantle() -> void:
	var item := state.held_item
	if state.dismantle():
		hud.say("%s desmontado: +%d piezas" % [GameState.ITEMS[item].name, GameState.ITEMS[item].parts], 3.0)
		effects.play("clang")


func _dismantle_prompt() -> String:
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


func _buy_prop() -> void:
	if state.buy_prop():
		effects.play("coin")
		hud.say("Tienes %d. Dentro de un túnel, F lo pone y E lo quita." % state.prop_stock, 4.0)


func _prop_prompt() -> String:
	return "E: comprar" if state.money >= GameState.PROP_PRICE else "Te falta dinero"


func _counter(text: String, x: float, color: Color, prompt: Callable, interact: Callable) -> Interactable:
	var body := Interactable.new(self, Vector3(3.2, 2.8, 0.9), Vector3(x, 1.4, Z))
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
	body.set_meta("label", label)
	return body
