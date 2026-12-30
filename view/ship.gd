extends Node3D
## Lo que se desentierra del carguero: el mástil, el puente y, desde la etapa 2, la cubierta; en la 3, el casco con las bodegas huecas.

const GameState = preload("res://model/game_state.gd")
const SandField = preload("res://model/sand_field.gd")
const Build = preload("res://support/build.gd")

var state: GameState
var radar := Node3D.new()


## Antes de esto no se sabe la etapa: la partida se carga después de crear las vistas.
func _ready() -> void:
	if state.stage < 2:
		return
	if state.stage >= 3:
		_build_hull()
		return
	var deck := SandField.DECK
	var bottom := state.field.origin.y
	var size := Vector3(deck.size.x, SandField.DECK_Y - bottom, deck.size.y)
	var center := Vector3(deck.get_center().x, (SandField.DECK_Y + bottom) / 2, deck.get_center().y)
	Build.box(self, size, center, Color(0.62, 0.27, 0.2))
	Build.collider(self, size, center)
	for i in 4: # tapas de las bodegas
		Build.box(self, Vector3(9.0, 0.12, 6.5), Vector3(0, SandField.DECK_Y, -8.0 - i * 8.0), Color(0.4, 0.45, 0.5))


## El casco como lo cuenta SandField: suelo, costados con el hueco de cada compuerta y mamparos entre bodegas.
func _build_hull() -> void:
	if state.stage >= 4:
		_build_belts()
	var deck := SandField.DECK
	var floor_ := SandField.HOLD_FLOOR
	_wall(deck, state.field.origin.y if state.stage == 3 else SandField.KEEL, floor_)
	_wall(Rect2(5, deck.position.y, 2, deck.size.y), floor_, SandField.DECK_Y)
	var z := deck.end.y
	for i in SandField.HOLDS.size():
		var hold := SandField.HOLDS[i]
		var gate := SandField.GATES[i]
		_wall(Rect2(-5, hold.end.y, 10, z - hold.end.y), floor_, SandField.DECK_Y)
		_wall(Rect2(-7, gate.end.y, 2, (z if i == 0 else SandField.GATES[i - 1].position.y) - gate.end.y), floor_, SandField.DECK_Y)
		_wall(gate, SandField.DECK_Y - 0.5, SandField.DECK_Y) # el paso por encima de la compuerta
		z = hold.position.y
	_wall(Rect2(-5, deck.position.y, 10, z - deck.position.y), floor_, SandField.DECK_Y)
	_wall(Rect2(-7, deck.position.y, 2, SandField.GATES[-1].position.y - deck.position.y), floor_, SandField.DECK_Y)


## Con bloques de 2 m, la arena se queda a 1 m del casco: estos refuerzos llenan el hueco, menos en las compuertas y el motor.
func _build_belts() -> void:
	var deck := SandField.DECK
	var engine := Rect2(7, GameState.ENGINE.z - 1.6, 1, 3.2)
	for side: Array in [[7.0, [engine], GameState.ENGINE.y], [-8.0, SandField.GATES, SandField.HOLD_FLOOR]]:
		var z := deck.end.y
		for gap: Rect2 in side[1]:
			_wall(Rect2(side[0], gap.end.y, 1, z - gap.end.y), SandField.KEEL, SandField.DECK_Y)
			_wall(Rect2(side[0], gap.position.y, 1, gap.size.y), SandField.KEEL, side[2])
			_wall(Rect2(side[0], gap.position.y, 1, gap.size.y), SandField.DECK_Y - 0.5, SandField.DECK_Y)
			z = gap.position.y
		_wall(Rect2(side[0], deck.position.y, 1, z - deck.position.y), SandField.KEEL, SandField.DECK_Y)


func _wall(area: Rect2, bottom: float, top: float) -> void:
	var size := Vector3(area.size.x, top - bottom, area.size.y)
	var center := Vector3(area.get_center().x, (top + bottom) / 2, area.get_center().y)
	Build.box(self, size, center, Color(0.62, 0.27, 0.2), false)
	Build.collider(self, size, center)


func _init(game_state: GameState) -> void:
	state = game_state
	var white := Color(0.93, 0.93, 0.9)
	var steel := Color(0.55, 0.58, 0.62)
	var red := Color(0.8, 0.25, 0.18)
	var house := SandField.HOUSE
	var deep := Vector3(house.x, house.y - SandField.DECK_Y, house.z) # baja hasta la cubierta
	var center := Vector3(0, (house.y + SandField.DECK_Y) / 2, 0)
	Build.box(self, deep, center, white)
	Build.collider(self, deep, center)
	for z in [-1.0, 1.0]: # ventanas del puente
		for x in 5:
			Build.box(self, Vector3(0.75, 0.45, 0.06), Vector3(-2.0 + x, 0.55, z * house.z / 2), Color(0.15, 0.3, 0.42), false)
	for x in [-1.0, 1.0]:
		for z in 4:
			Build.box(self, Vector3(0.06, 0.45, 0.7), Vector3(x * house.x / 2, 0.55, -1.5 + z), Color(0.15, 0.3, 0.42), false)
	Build.box(self, Vector3(1.0, 0.5, 0.8), Vector3(-1.6, house.y + 0.25, -1.2), red)

	Build.box(self, Vector3(0.35, 8.0, 0.35), Vector3(0, 4.5, 0), steel)
	Build.collider(self, Vector3(0.35, 8.0, 0.35), Vector3(0, 4.5, 0))
	Build.box(self, Vector3(3.0, 0.14, 0.14), Vector3(0, 6.2, 0), steel)
	Build.box(self, Vector3(1.8, 0.12, 0.12), Vector3(0, 7.4, 0), steel)
	Build.ball(self, 0.22, Vector3(0, 8.6, 0), red)
	radar.position = Vector3(0, 5.2, 0.35)
	radar.rotation.y = 0.5
	add_child(radar)
	Build.box(radar, Vector3(1.6, 0.25, 0.15), Vector3.ZERO, white)
	Build.box(self, Vector3(1.0, 0.6, 0.04), Vector3(0.95, 6.9, 0), Color(1, 0.75, 0.15)) # bandera
