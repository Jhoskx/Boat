extends Node3D
## Campamento: el kiosko, donde se vende la arena y se abre la tienda, y el contenedor de reciclaje, donde se vende lo demás.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const Hud = preload("res://view/hud.gd")
const Shop = preload("res://view/shop.gd")
const PLACE := Vector3(0, 1.4, 20)
const BIN := Vector3(2.0, 1.4, 1.2)
const BIN_PLACE := Vector3(-3.4, 0.7, 19.6)

var state: GameState
var player: Player
var effects: Effects
var hud: Hud
var shop: Shop
var pole: Node3D # de la red eléctrica


func _init(game_state: GameState, the_player: Player, the_effects: Effects, the_hud: Hud, the_shop: Shop) -> void:
	state = game_state
	player = the_player
	effects = the_effects
	hud = the_hud
	shop = the_shop
	var kiosk := Interactable.new(self, Vector3(3.2, 2.8, 0.9), PLACE)
	kiosk.rotation.y = PI
	kiosk.prompt = _prompt
	kiosk.interact = _use
	kiosk.works_pushing = true
	_build_kiosk(kiosk)
	var bin := Interactable.new(self, BIN, BIN_PLACE)
	bin.rotation.y = PI
	bin.prompt = _bin_prompt
	bin.interact = func() -> void: shop.open(true)
	_build_bin(bin)
	pole = build_pole()
	pole.position = Vector3(-6.2, 0, 21.5)
	add_child(pole)


func _process(_delta: float) -> void:
	pole.visible = state.has("grid")


func _ready() -> void:
	_process(0.0) # la pantalla principal está en pausa


## Poste de la luz, con su contador, y otro a lo lejos del que viene el cable.
static func build_pole() -> Node3D:
	var made := Node3D.new()
	var wood := Color(0.45, 0.32, 0.2)
	for z in [0.0, 14.0]:
		Build.box(made, Vector3(0.2, 5.6, 0.2), Vector3(0, 2.8, z), wood)
		Build.box(made, Vector3(1.6, 0.14, 0.14), Vector3(0, 5.2, z), wood)
		for x in [-0.65, 0.65]:
			Build.box(made, Vector3(0.1, 0.2, 0.1), Vector3(x, 5.36, z), Color(0.85, 0.9, 0.92), false)
	for x in [-0.65, 0.65]:
		Build.box(made, Vector3(0.03, 0.03, 14.0), Vector3(x, 5.46, 7.0), Color(0.1, 0.1, 0.12), false)
	Build.box(made, Vector3(0.45, 0.6, 0.22), Vector3(0, 1.5, -0.2), Color(0.7, 0.73, 0.76))
	Build.box(made, Vector3(0.26, 0.2, 0.03), Vector3(0, 1.62, -0.32), Color(0.2, 0.5, 0.35), false)
	return made


func _bin_prompt() -> String:
	if player.driving:
		return "E: bajar de la excavadora"
	return "E: vender lo que llevas" if state.held_item else "E: vender lo que ya no uses"


## Contenedor verde con la tapa entreabierta y chatarra que asoma.
func _build_bin(body: Interactable) -> void:
	var green := Color(0.25, 0.6, 0.35)
	Build.box(body, Vector3(2.0, 1.1, 1.2), Vector3(0, -0.1, 0), green)
	for x in [-0.7, -0.23, 0.23, 0.7]:
		Build.box(body, Vector3(0.1, 1.0, 0.06), Vector3(x, -0.1, 0.62), green.darkened(0.2), false)
	for x in [-0.8, 0.8]:
		Build.box(body, Vector3(0.2, 0.12, 1.1), Vector3(x, -0.66, 0), Color(0.2, 0.21, 0.24))
	for i in 4:
		Build.box(body, Vector3(0.5, 0.1, 0.35), Vector3(-0.6 + i * 0.4, 0.5, 0.2), Color(0.6, 0.63, 0.68).darkened(0.12 * (i % 3))).rotation = Vector3(0.5 * i, 0.8 * i, 0.4)
	Build.box(body, Vector3(2.05, 0.08, 1.2), Vector3(0, 0.95, -0.4), green.darkened(0.15)).rotation.x = 0.75
	Build.box(body, Vector3(1.7, 0.42, 0.05), Vector3(0, -0.05, 0.67), Color(0.93, 0.95, 0.9))
	var label := Label3D.new()
	label.text = "RECICLAJE"
	label.font_size = 48
	label.pixel_size = 0.005
	label.modulate = green.darkened(0.4)
	label.outline_size = 0
	label.position = Vector3(0, -0.05, 0.71)
	body.add_child(label)


## Lo que se lleva se vende sin abrir nada; sin arena, se abre la tienda.
func _use() -> void:
	var kg := _carried_kg()
	if kg == 0.0:
		if not player.pushing:
			shop.open()
		return
	var earned := state.sell_hopper() if player.driving else state.sell_sand() if player.pushing else state.sell_pack()
	hud.say("Vendidos %s de arena  +$ %s" % [Hud.weight(kg), Hud.money(earned)], 3.0)
	effects.play("coin")


## Arena que se vendería ahora: la de la tolva, la de la carretilla y la bolsa, o la de la bolsa sola.
func _carried_kg() -> float:
	return state.carried_sand(player.driving, player.pushing)


func _prompt() -> String:
	if _carried_kg() > 0.0:
		return "E: vender la arena por $ %s" % Hud.money(state.sand_value(_carried_kg()))
	if player.pushing:
		return "La carretilla está vacía"
	return "E: abrir la tienda"


## Caseta con toldo, balanza y montones de arena. El cartel va encima del toldo.
func _build_kiosk(body: Interactable) -> void:
	var wood := Color(0.55, 0.38, 0.22)
	Build.box(body, Vector3(3.0, 1.0, 0.9), Vector3(0, -0.9, 0), Color(0.72, 0.5, 0.3))
	for i in 7: # tablas
		Build.box(body, Vector3(0.38, 0.92, 0.04), Vector3((i - 3) * 0.42, -0.9, 0.46), Color(0.72, 0.5, 0.3).darkened(0.08 * (i % 2)), false)
	Build.box(body, Vector3(3.0, 1.1, 0.12), Vector3(0, 2.02, 0.1), Color(0.15, 0.18, 0.25)) # cartel
	var label := Label3D.new()
	label.text = "KIOSKO\ncompra y venta"
	label.font_size = 44
	label.pixel_size = 0.005
	label.position = Vector3(0, 2.02, 0.2)
	body.add_child(label)
	Build.box(body, Vector3(3.6, 2.9, 0.12), Vector3(0, 0.05, -1.6), Color(0.86, 0.76, 0.58)) # fondo
	for x in [-1.75, 1.75]:
		Build.box(body, Vector3(0.12, 2.9, 1.6), Vector3(x, 0.05, -0.8), Color(0.8, 0.68, 0.5))
		Build.box(body, Vector3(0.14, 2.7, 0.14), Vector3(x, -0.05, 0.9), wood)
	Build.box(body, Vector3(3.3, 0.1, 1.15), Vector3(0, -0.36, 0.05), wood) # mostrador
	var awning := Node3D.new()
	awning.position = Vector3(0, 1.5, -0.25)
	awning.rotation.x = 0.16
	body.add_child(awning)
	for i in 8:
		Build.box(awning, Vector3(0.5, 0.08, 2.9), Vector3((i - 3.5) * 0.5, 0, 0), Color(0.85, 0.3, 0.25) if i % 2 else Color(0.95, 0.93, 0.88), false)
	# Balanza
	Build.box(body, Vector3(0.5, 0.14, 0.4), Vector3(-0.9, -0.24, 0.1), Color(0.35, 0.4, 0.45))
	Build.box(body, Vector3(0.08, 0.5, 0.08), Vector3(-0.9, 0.05, 0.0), Color(0.35, 0.4, 0.45))
	Build.box(body, Vector3(0.7, 0.05, 0.4), Vector3(-0.9, 0.3, 0.1), Color(0.75, 0.77, 0.8))
	# Arena en venta
	for i in 3:
		var heap := Build.ball(body, 0.26, Vector3(0.1 + i * 0.6, -0.31, 0.1), Color(0.93, 0.78, 0.5))
		heap.scale.y = 0.8 + i * 0.25
