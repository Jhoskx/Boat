extends RefCounted
## Modelo: reglas y datos de la partida, sin nada visual.
## El tiempo solo desmorona la arena: el avance y el dinero cambian únicamente con acciones del jugador.

const SandField = preload("res://model/sand_field.gd")

const SAVE_VERSION := 2 # la 1 era el juego de los tirones; no se puede convertir
## Lo que se guarda. Si cambia el formato, sube SAVE_VERSION y convierte las partidas viejas en from_dict().
const SAVED := ["time", "removed", "money", "parts", "digs", "trips", "levels", "sand", "loose", "held_item", "load_kg", "barrow_pos", "barrow_yaw"]

const TOTAL_KG := 1_000_000_000.0 # todo el juego
const GOAL_KG := 2000.0 # etapa 1
const DUNE_KG := 2200.0 # sobra un poco para no tener que buscar los últimos granos
const PRICE := 0.0625 # $ por kg: la primera palada (4 kg) vale 25 centavos
const BARROW_REACH := 12.0 # distancia a la que la pala alcanza la carretilla
const HITS_TO_OPEN := 3

## Las claves de UPGRADES e ITEMS identifican cada cosa en la partida: no las renombres.
## El efecto de cada nivel es base × factor^nivel.
const UPGRADES := {
	shovel = {name = "Pala", unit = "kg", base = 4.0, factor = 1.35, cost = 3.0, growth = 1.7, parts = 0, max = 7},
	barrow = {name = "Carretilla", unit = "kg", base = 40.0, factor = 1.4, cost = 5.0, growth = 1.7, parts = 0, max = 7},
	wheel = {name = "Rueda", unit = "m/s", base = 3.0, factor = 1.25, cost = 5.0, growth = 1.7, parts = 1, max = 4},
}
## parts = piezas que da si lo desmontas en vez de venderlo.
const ITEMS := {
	ducks = {name = "Patitos de goma", value = 6.0, parts = 0},
	sofa = {name = "Sofá", value = 9.0, parts = 0},
	scrap = {name = "Chatarra", value = 3.0, parts = 1},
	engine = {name = "Motor", value = 12.0, parts = 3},
	shoe = {name = "Zapato tibio", value = 20.0, parts = 0},
}
## Centro de cada contenedor enterrado. Hay uno por objeto.
const CRATE_SPOTS := [Vector3(3.9, 0.45, 1.2), Vector3(-3.9, 0.45, -1.4), Vector3(0.8, 0.45, 3.6), Vector3(-1.2, 0.45, -3.7), Vector3(1.6, 1.45, 1.0)]

var time := 0.0
var removed := 0.0 # kg
var money := 0.0
var parts := 0
var digs := 0
var trips := 0
var levels := {shovel = 0, barrow = 0, wheel = 0}
## Contenedores y objetos: {item, hits, pos}. Con hits > 0 es un contenedor cerrado.
var loose: Array[Dictionary] = []
var held_item := "" # vacío: nada en la mano
var load_kg := 0.0 # arena en la carretilla
var barrow_pos := Vector3(3.0, 0.0, 9.0)
var barrow_yaw := 0.0
var field := SandField.new(DUNE_KG)
var sand: PackedFloat32Array:
	get:
		return field.heights
	set(value):
		field.heights = value
		field.version += 1
		field.unstable = true


func _init() -> void:
	var items := ITEMS.keys()
	items.shuffle()
	for i in CRATE_SPOTS.size():
		loose.append({item = items[i], hits = HITS_TO_OPEN, pos = CRATE_SPOTS[i]})


func to_dict() -> Dictionary:
	var data := {version = SAVE_VERSION}
	for key: String in SAVED:
		data[key] = get(key)
	return data


## Devuelve false, sin cambiar nada, si los datos no son de una partida válida.
func from_dict(data: Dictionary) -> bool:
	if data.get("version") != SAVE_VERSION:
		return false
	for key: String in SAVED:
		if typeof(data.get(key)) != typeof(get(key)):
			return false
	if data.sand.size() != field.heights.size() or not data.levels.has_all(levels.keys()):
		return false
	if data.held_item and not ITEMS.has(data.held_item):
		return false
	for drop: Variant in data.loose:
		if not (drop is Dictionary and ITEMS.has(drop.get("item")) and drop.get("hits") is int and drop.get("pos") is Vector3):
			return false
	for key: String in SAVED:
		if key == "loose":
			loose.assign(data.loose)
		else:
			set(key, data[key])
	return true


func tick(delta: float) -> void:
	time += delta
	field.settle()


# --- Cavar y llevar arena ---

## Efecto de una mejora: kg por palada, kg de la carretilla o velocidad al empujarla.
func effect(id: String, level: int) -> float:
	return UPGRADES[id].base * pow(UPGRADES[id].factor, level)


func stat(id: String) -> float:
	return effect(id, levels[id])


func barrow_full() -> bool:
	return load_kg >= stat("barrow") - 0.01


func barrow_near(point: Vector3) -> bool:
	return Vector2(point.x - barrow_pos.x, point.z - barrow_pos.z).length() <= BARROW_REACH


## Echa una palada a la carretilla. Devuelve los kg.
func dig(point: Vector3) -> float:
	if barrow_full() or not barrow_near(point):
		return 0.0
	var kg := field.dig(point, minf(stat("shovel"), stat("barrow") - load_kg))
	if kg > 0.0:
		load_kg += kg
		removed += kg
		digs += 1
	return kg


## Vende la arena de la carretilla. Devuelve el dinero.
func sell_sand() -> float:
	var earned := load_kg * PRICE
	if load_kg > 0.0:
		trips += 1
	money += earned
	load_kg = 0.0
	return earned


func stage_done() -> bool:
	return removed >= GOAL_KG


# --- Contenedores y objetos ---

## Golpea un contenedor. Devuelve true si se abre.
func hit_crate(crate: Dictionary) -> bool:
	crate.hits -= 1
	return crate.hits <= 0


func pick_up(drop: Dictionary) -> void:
	loose.erase(drop)
	held_item = drop.item


func sell_item() -> void:
	if held_item:
		money += ITEMS[held_item].value
		held_item = ""


## Desmonta lo que llevas en la mano. Devuelve false si no da piezas.
func dismantle() -> bool:
	if not held_item or ITEMS[held_item].parts == 0:
		return false
	parts += ITEMS[held_item].parts
	held_item = ""
	return true


# --- Mejoras ---

func cost(id: String) -> float:
	return UPGRADES[id].cost * pow(UPGRADES[id].growth, levels[id])


func can_buy(id: String) -> bool:
	return levels[id] < UPGRADES[id].max and money >= cost(id) and parts >= UPGRADES[id].parts


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	money -= cost(id)
	parts -= UPGRADES[id].parts
	levels[id] += 1
	return true
